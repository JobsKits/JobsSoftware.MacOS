//
//  FilePartsEngine.swift
//  JobsFileParts
//
//  Created by Jobs on 2026年11月24日，星期二.
//

import Darwin
import Foundation

enum FilePartsEngine {
    private static let files = FileManager.default
    private static let stagingPrefix = ".jobs-file-parts-"
    private static let bufferSize = 1024 * 1024

    private struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private struct Snapshot {
        let url: URL
        let metadata: stat

        var size: Int64 { metadata.st_size }

        func matches(_ current: stat) -> Bool {
            return metadata.st_dev == current.st_dev &&
                metadata.st_ino == current.st_ino &&
                size == current.st_size &&
                metadata.st_mtimespec.tv_sec == current.st_mtimespec.tv_sec &&
                metadata.st_mtimespec.tv_nsec == current.st_mtimespec.tv_nsec &&
                metadata.st_ctimespec.tv_sec == current.st_ctimespec.tv_sec &&
                metadata.st_ctimespec.tv_nsec == current.st_ctimespec.tv_nsec
        }
    }

    private struct Volume {
        let url: URL
        let name: String
        let index: Int
        let total: Int

        init?(_ url: URL) {
            let basename = url.lastPathComponent
            guard let separator = basename.lastIndex(of: "@") else {
                return nil
            }
            let name = String(basename[..<separator])
            let marker = basename[basename.index(after: separator)...]
            let numbers = marker.components(separatedBy: "of")
            guard !name.isEmpty, name != ".", name != "..", numbers.count == 2,
                  numbers.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
                  let index = Int(numbers[0]), let total = Int(numbers[1]) else {
                return nil
            }
            self.url = url
            self.name = name
            self.index = index
            self.total = total
        }
    }

    private struct Progress {
        let total: Int64
        let log: (String) -> Void
        var bytes: Int64 = 0
        var lastReport = ProcessInfo.processInfo.systemUptime

        mutating func advance(_ count: Int) {
            bytes += Int64(count)
            let now = ProcessInfo.processInfo.systemUptime
            if bytes == total || now - lastReport >= 0.5 {
                log("已处理 \(bytes) / \(total) 字节")
                lastReport = now
            }
        }
    }

    static func split(input: URL,
                      output: URL?,
                      limit: Int64,
                      log: @escaping (String) -> Void) throws {
        guard limit > 0 else {
            throw Failure(message: "分卷大小必须大于零。")
        }
        let source = try localURL(input)
        let destination = try checkedOutput(output)
        let type = try source.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
        guard type.isRegularFile == true || type.isDirectory == true else {
            throw Failure(message: "请选择普通文件或文件夹：\(source.path)")
        }
        let candidates = type.isDirectory == true ? try children(of: source, kind: .isRegularFileKey) : [source]
        let jobs = try candidates.map(snapshot).filter { $0.size > limit }.map { source in
            let parent = destination ?? source.url.deletingLastPathComponent()
            let filename = source.url.lastPathComponent
            let stem = source.url.deletingPathExtension().lastPathComponent
            let invalidStem = stem.isEmpty || stem == filename || stem == "." || stem == ".."
            let directoryName = invalidStem ? "\(filename).parts" : stem
            let target = parent.appendingPathComponent(directoryName, isDirectory: true)
            return (source: source, target: target)
        }
        try checkDestinations(jobs.map(\.target))
        guard !jobs.isEmpty else {
            log("没有超过 \(limit) 字节的文件。")
            return
        }
        for job in jobs {
            try splitFile(job.source, to: job.target, limit: limit, log: log)
        }
    }

    static func merge(input: URL,
                      output: URL?,
                      log: @escaping (String) -> Void) throws {
        let source = try localURL(input)
        let destination = try checkedOutput(output)
        let type = try source.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
        var jobs: [(parts: [Snapshot], target: URL)] = []
        if type.isRegularFile == true, let selected = Volume(source) {
            let directory = source.deletingLastPathComponent()
            let outputDirectory = destination ?? directory.deletingLastPathComponent()
            jobs = try mergeJobs(in: directory, to: outputDirectory, selecting: selected.name)
        } else if type.isDirectory == true {
            let directOutput = destination ?? source.deletingLastPathComponent()
            jobs = try mergeJobs(in: source, to: directOutput)
            for directory in try children(of: source, kind: .isDirectoryKey) {
                jobs += try mergeJobs(in: directory, to: destination ?? source)
            }
        }
        guard !jobs.isEmpty else {
            throw Failure(message: "未找到名为「原文件名@序号of总数」的分卷。")
        }
        try checkDestinations(jobs.map(\.target))
        for job in jobs {
            try mergeFiles(job.parts, to: job.target, log: log)
        }
    }

    private static func splitFile(_ source: Snapshot,
                                  to target: URL,
                                  limit: Int64,
                                  log: @escaping (String) -> Void) throws {
        // 沿用脚本的均分规则，最后一卷接收余数。
        let divisor = max(2, source.size / (limit + 1) + 1)
        let partSize = max(1, source.size / divisor)
        let total = (source.size - 1) / partSize + 1
        let width = max(3, String(total).count)
        let totalLabel = padded(total, width: width)
        let name = source.url.lastPathComponent
        let stage = try stagingDirectory(beside: target)
        defer { try? files.removeItem(at: stage) }

        log("正在拆分 \(name)，预计生成 \(total) 个分卷。")
        var progress = Progress(total: source.size, log: log)
        let reader = try open(source)
        defer { try? reader.close() }
        for index in 1...total {
            let label = padded(index, width: width)
            let part = stage.appendingPathComponent("\(name)@\(label)of\(totalLabel)")
            let writer = try createFile(at: part)
            defer { try? writer.close() }
            let size = min(partSize, source.size - progress.bytes)
            try transfer(size, from: reader, to: writer, progress: &progress)
            try writer.synchronize()
            try writer.close()
        }
        try verify(reader, matches: source)
        try publish(stage, as: target)
        log("拆分完成：\(target.path)")
    }

    private static func mergeJobs(in directory: URL,
                                  to output: URL,
                                  selecting name: String? = nil) throws -> [(parts: [Snapshot], target: URL)] {
        let volumes = try children(of: directory, kind: .isRegularFileKey).compactMap(Volume.init)
        let groups = Dictionary(grouping: volumes) { $0.name }
        let names = name.map { [$0] } ?? groups.keys.sorted()
        return try names.map { name in
            let parts = (groups[name] ?? []).sorted { $0.index < $1.index }
            guard let total = parts.first?.total, total >= 2, total == parts.count,
                  parts.enumerated().allSatisfy({ $0.element.index == $0.offset + 1 && $0.element.total == total }) else {
                throw Failure(message: "分卷缺失、重复或编号不一致：\(directory.appendingPathComponent(name).path)")
            }
            return (try parts.map { try snapshot($0.url) }, output.appendingPathComponent(name))
        }
    }

    private static func mergeFiles(_ parts: [Snapshot],
                                   to target: URL,
                                   log: @escaping (String) -> Void) throws {
        let total = try parts.reduce(Int64(0)) { size, part in
            let (sum, overflow) = size.addingReportingOverflow(part.size)
            guard !overflow else {
                throw Failure(message: "分卷总大小超过系统可表示范围。")
            }
            return sum
        }
        let stage = try stagingDirectory(beside: target)
        defer { try? files.removeItem(at: stage) }
        let pending = stage.appendingPathComponent("merged")
        let writer = try createFile(at: pending)
        defer { try? writer.close() }

        log("正在合并 \(target.lastPathComponent)，共 \(parts.count) 个分卷。")
        var progress = Progress(total: total, log: log)
        for part in parts {
            let reader = try open(part)
            defer { try? reader.close() }
            try transfer(part.size, from: reader, to: writer, progress: &progress)
            try verify(reader, matches: part)
        }
        try writer.synchronize()
        try writer.close()
        try publish(pending, as: target)
        log("合并完成：\(target.path)")
    }

    private static func children(of directory: URL, kind: URLResourceKey) throws -> [URL] {
        let keys: [URLResourceKey] = [kind, .isSymbolicLinkKey]
        return try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys)
            .filter { url in
                guard !url.lastPathComponent.hasPrefix(stagingPrefix) else {
                    return false
                }
                let values = try url.resourceValues(forKeys: Set(keys))
                return values.isSymbolicLink != true && values.allValues[kind] as? Bool == true
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private static func checkedOutput(_ output: URL?) throws -> URL? {
        guard let output else {
            return nil
        }
        let directory = try localURL(output)
        guard try directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw Failure(message: "请选择已有的输出文件夹：\(directory.path)")
        }
        return directory
    }

    private static func checkDestinations(_ targets: [URL]) throws {
        var seen: Set<String> = []
        for target in targets {
            let parent = target.deletingLastPathComponent()
            let caseSensitive = try parent.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
                .volumeSupportsCaseSensitiveNames == true
            let key = caseSensitive ? target.path : target.path.lowercased()
            guard seen.insert(key).inserted else {
                throw Failure(message: "多个任务会写入同一位置：\(target.path)")
            }
            var metadata = stat()
            let code = target.withUnsafeFileSystemRepresentation { path in
                guard let path else {
                    return EINVAL
                }
                return lstat(path, &metadata) == 0 ? 0 : errno
            }
            if code == 0 {
                throw Failure(message: "输出已存在，请选择其他输出文件夹：\(target.path)")
            }
            guard code == ENOENT else {
                throw posixError("无法检查输出", url: target, code: code)
            }
        }
    }

    private static func padded(_ number: Int64, width: Int) -> String {
        let label = String(number)
        return String(repeating: "0", count: width - label.count) + label
    }

    private static func snapshot(_ url: URL) throws -> Snapshot {
        var metadata = stat()
        let code = url.withUnsafeFileSystemRepresentation { path in
            guard let path else {
                return EINVAL
            }
            return lstat(path, &metadata) == 0 ? 0 : errno
        }
        guard code == 0 else {
            throw posixError("无法读取", url: url, code: code)
        }
        guard metadata.st_mode & S_IFMT == S_IFREG else {
            throw Failure(message: "请选择普通文件：\(url.path)")
        }
        return Snapshot(url: url, metadata: metadata)
    }

    private static func open(_ source: Snapshot) throws -> FileHandle {
        let (descriptor, code) = source.url.withUnsafeFileSystemRepresentation { path -> (Int32, Int32) in
            guard let path else {
                return (-1, EINVAL)
            }
            let descriptor = Darwin.open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            return (descriptor, errno)
        }
        guard descriptor >= 0 else {
            throw posixError("无法打开", url: source.url, code: code)
        }
        let reader = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        try verify(reader, matches: source)
        return reader
    }

    private static func verify(_ handle: FileHandle, matches source: Snapshot) throws {
        var current = stat()
        guard fstat(handle.fileDescriptor, &current) == 0, source.matches(current) else {
            throw Failure(message: "输入在处理期间发生变化：\(source.url.path)")
        }
    }

    private static func createFile(at url: URL) throws -> FileHandle {
        guard files.createFile(atPath: url.path, contents: nil) else {
            throw Failure(message: "无法创建临时输出文件：\(url.path)")
        }
        return try FileHandle(forWritingTo: url)
    }

    private static func transfer(_ byteCount: Int64,
                                 from reader: FileHandle,
                                 to writer: FileHandle,
                                 progress: inout Progress) throws {
        var remaining = byteCount
        while remaining > 0 {
            let count = Int(min(remaining, Int64(bufferSize)))
            let written = try autoreleasepool {
                guard let data = try reader.read(upToCount: count), !data.isEmpty else {
                    throw Failure(message: "输入提前结束，无法生成完整输出。")
                }
                try writer.write(contentsOf: data)
                return data.count
            }
            remaining -= Int64(written)
            progress.advance(written)
        }
    }

    private static func stagingDirectory(beside target: URL) throws -> URL {
        let parent = target.deletingLastPathComponent()
        let directory = parent.appendingPathComponent(stagingPrefix + UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: directory,
                                  withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
        return directory
    }

    private static func publish(_ source: URL, as target: URL) throws {
        // 在同一目标盘原子发布完整结果。不覆盖其他进程先生成的同名输出。
        let code = source.withUnsafeFileSystemRepresentation { sourcePath in
            return target.withUnsafeFileSystemRepresentation { targetPath in
                guard let sourcePath, let targetPath else {
                    return EINVAL
                }
                return renamex_np(sourcePath, targetPath, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
            }
        }
        if code == EEXIST {
            throw Failure(message: "输出已存在，请选择其他输出文件夹：\(target.path)")
        }
        guard code == 0 else {
            throw posixError("无法发布输出", url: target, code: code)
        }
    }

    private static func localURL(_ url: URL) throws -> URL {
        guard url.isFileURL, !url.path.contains("\0") else {
            throw Failure(message: "请选择有效的文件系统路径。")
        }
        return url.resolvingSymlinksInPath()
    }

    private static func posixError(_ operation: String, url: URL, code: Int32) -> Failure {
        let message = String(cString: strerror(code))
        return Failure(message: "\(operation) \(url.path)（\(message)）")
    }
}
