//
//  FilePartsPanel.swift
//  JobsFileParts
//
//  Created by Jobs on 2026年11月24日，星期二.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

private typealias ViewState<Value> = SwiftUI.State<Value>

private enum FilePartsMode: String, CaseIterable, Identifiable {
    case split
    case merge

    var id: String { rawValue }
    var title: PanelText { self == .split ? .split : .merge }
    var symbol: String { self == .split ? "square.split.2x1" : "rectangle.compress.vertical" }
    var inputHint: PanelText { self == .split ? .splitInputPlaceholder : .mergeInputPlaceholder }
    var outputHint: PanelText { self == .split ? .splitOutputPlaceholder : .mergeOutputPlaceholder }
}

private enum JobState {
    case idle
    case running
    case success
    case failure

    var title: PanelText {
        switch self {
        case .idle:
            return .idle
        case .running:
            return .running
        case .success:
            return .success
        case .failure:
            return .failure
        }
    }

    var symbol: String {
        switch self {
        case .idle:
            return "circle.dotted"
        case .running:
            return "clock"
        case .success:
            return "checkmark.circle"
        case .failure:
            return "exclamationmark.circle"
        }
    }
}

private final class FilePartsJob: ObservableObject {
    @Published var inputPath = ""
    @Published var outputPath = ""
    @Published var size = "50"
    @Published private(set) var state = JobState.idle
    @Published private(set) var log = ""

    let mode: FilePartsMode
    private let worker: DispatchQueue
    private let mib: Int64 = 1_048_576

    init(mode: FilePartsMode) {
        self.mode = mode
        worker = DispatchQueue(label: "com.jobs.fileparts.\(mode.rawValue)", qos: .userInitiated)
    }

    func start(strings: PanelPreferences) {
        guard state != .running else { return }

        log = ""
        guard let input = fileURL(inputPath) else {
            fail(strings.text(.invalidInput))
            return
        }
        let output = fileURL(outputPath)
        if !outputPath.isEmpty && output == nil {
            fail(strings.text(.invalidOutput))
            return
        }

        let limit: Int64
        if mode == .split {
            guard let value = Int64(size), value > 0, value <= Int64.max / mib else {
                fail(strings.text(.invalidSize))
                return
            }
            limit = value * mib
        } else {
            limit = 0
        }

        state = .running
        let mode = mode
        worker.async { [weak self] in
            let report: (String) -> Void = { message in
                DispatchQueue.main.async { [weak self] in
                    self?.append(message)
                }
            }
            do {
                switch mode {
                case .split:
                    try FilePartsEngine.split(input: input, output: output, limit: limit, log: report)
                case .merge:
                    try FilePartsEngine.merge(input: input, output: output, log: report)
                }
                DispatchQueue.main.async { [weak self] in
                    self?.state = .success
                }
            } catch {
                let diagnostic = error.localizedDescription
                DispatchQueue.main.async { [weak self] in
                    self?.fail(diagnostic)
                }
            }
        }
    }

    func reportInvalidDrop(_ message: String) {
        append(message)
    }

    func deleteLogSelection(_ range: NSRange) {
        if let selection = Range(range, in: log) {
            log.removeSubrange(selection)
        }
    }

    private func fileURL(_ path: String) -> URL? {
        let expanded = (path as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else { return nil }
        return URL(filePath: expanded, directoryHint: .inferFromPath)
    }

    private func fail(_ message: String) {
        append(message)
        state = .failure
    }

    private func append(_ message: String) {
        log += message + "\n"
        if log.utf8.count > 300_000 {
            let keep = log.utf8.index(log.utf8.endIndex, offsetBy: -250_000)
            if let nextLine = log.utf8[keep...].firstIndex(of: 10) {
                log = String(log[log.utf8.index(after: nextLine)...])
            } else {
                log = String(decoding: log.utf8[keep...], as: UTF8.self)
            }
        }
    }
}

private final class FilePartsAppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    static let windowID = "file-parts"
    let split = FilePartsJob(mode: .split)
    let merge = FilePartsJob(mode: .merge)

    @Published private(set) var colorScheme: ColorScheme = .light
    private var appearanceObservation: NSKeyValueObservation?

    func applicationWillFinishLaunching(_ notification: Notification) {
        let application = NSApplication.shared
        applyTheme(PanelPreferences().theme)
        appearanceObservation = application.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { [weak self] in
                self?.syncColorScheme()
            }
        }
    }

    func applyTheme(_ theme: PanelTheme) {
        NSApplication.shared.appearance = theme.appearance
        syncColorScheme()
    }

    private func syncColorScheme() {
        let application = NSApplication.shared
        let appearance = application.effectiveAppearance
        for window in application.windows where window.identifier?.rawValue == Self.windowID {
            if window.appearance?.name != appearance.name {
                window.appearance = appearance
            }
        }
        let resolved: ColorScheme = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
        if colorScheme != resolved {
            colorScheme = resolved
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return !hasRunningJob
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard hasRunningJob else { return .terminateNow }
        let strings = PanelPreferences()
        let alert = NSAlert()
        alert.messageText = strings.text(.quitRunning)
        alert.addButton(withTitle: strings.text(.cancel))
        if let window = sender.keyWindow {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
        return .terminateCancel
    }

    private var hasRunningJob: Bool {
        return split.state == .running || merge.state == .running
    }
}

@main
struct FilePartsApp: App {
    @NSApplicationDelegateAdaptor(FilePartsAppDelegate.self) private var appDelegate
    @AppStorage("theme") private var theme = PanelTheme.system
    @AppStorage("language") private var language = PanelLanguage.system
    @ViewState private var systemLocale = 0

    private let strings = PanelPreferences()

    var body: some Scene {
        Window(strings.text(.appTitle), id: FilePartsAppDelegate.windowID) {
            FilePartsWindow(
                appearance: appDelegate,
                split: appDelegate.split,
                merge: appDelegate.merge,
                theme: $theme,
                language: $language,
                strings: strings,
                systemLocale: systemLocale
            )
            .frame(minWidth: 760, minHeight: 530)
            .onAppear {
                appDelegate.applyTheme(theme)
            }
            .onChange(of: theme) { next in
                appDelegate.applyTheme(next)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                if language == .system {
                    systemLocale += 1
                }
            }
        }
        .defaultSize(width: 830, height: 590)
        .windowResizability(.contentMinSize)
    }
}

private struct FilePartsWindow: View {
    @ObservedObject var appearance: FilePartsAppDelegate
    @ObservedObject var split: FilePartsJob
    @ObservedObject var merge: FilePartsJob
    @Binding var theme: PanelTheme
    @Binding var language: PanelLanguage
    let strings: PanelPreferences
    let systemLocale: Int

    @ViewState private var mode = FilePartsMode.split

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                ForEach(FilePartsMode.allCases) { tab in
                    tabButton(tab, job: tab == .split ? split : merge)
                }
                Spacer(minLength: 8)
                preferencesMenus
            }
            ZStack {
                taskPage(split)
                taskPage(merge)
            }
        }
        .padding(24)
        .background(Color(nsColor: .windowBackgroundColor))
        .font(strings.resolvedLanguage == .tibetan ? .custom("Kailasa", size: 15) : .system(size: 13))
        // AppKit controls the window appearance, and SwiftUI follows the same effective scheme.
        .environment(\.colorScheme, appearance.colorScheme)
        .environment(\.locale, Locale(identifier: strings.resolvedLanguage.rawValue))
        .onChange(of: systemLocale) { _ in
            NSApp.keyWindow?.title = strings.text(.appTitle)
        }
        .onChange(of: language) { _ in
            NSApp.keyWindow?.title = strings.text(.appTitle)
        }
    }

    private func tabButton(_ tab: FilePartsMode, job: FilePartsJob) -> some View {
        Button {
            mode = tab
        } label: {
            HStack(spacing: 8) {
                Image(systemName: tab.symbol)
                Text(strings.text(tab.title))
                    .lineLimit(1)
                if job.state == .running {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityLabel(strings.text(.running))
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .contentShape(Rectangle())
            .foregroundStyle(mode == tab ? Color.accentColor : Color.primary)
            .background(mode == tab ? Color.accentColor.opacity(0.12) : .clear,
                        in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(mode == tab ? .isSelected : [])
        .accessibilityIdentifier("tab-\(tab.rawValue)")
    }

    private var preferencesMenus: some View {
        HStack(spacing: 12) {
            Menu {
                ForEach(PanelTheme.allCases, id: \.self) { option in
                    Button {
                        theme = option
                    } label: {
                        menuOption(strings.text(option.textKey), selected: theme == option)
                    }
                }
            } label: {
                Label(strings.text(.theme), systemImage: "circle.lefthalf.filled")
                    .fixedSize()
            }
            .accessibilityIdentifier("theme-menu")
            Menu {
                ForEach(PanelLanguage.allCases, id: \.self) { option in
                    Button {
                        language = option
                    } label: {
                        menuOption(option.menuTitle(in: strings), selected: language == option)
                            .accessibilityLabel(option.accessibilityTitle(in: strings))
                    }
                }
            } label: {
                Label(strings.text(.language), systemImage: "globe")
                    .fixedSize()
            }
            .accessibilityIdentifier("language-menu")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    @ViewBuilder private func menuOption(_ title: String, selected: Bool) -> some View {
        if selected {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }

    private func taskPage(_ job: FilePartsJob) -> some View {
        TaskPage(job: job, strings: strings)
            .opacity(mode == job.mode ? 1 : 0)
            .allowsHitTesting(mode == job.mode)
            .accessibilityHidden(mode != job.mode)
            .disabled(mode != job.mode)
    }
}

private struct TaskPage: View {
    @ObservedObject var job: FilePartsJob
    let strings: PanelPreferences

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 15) {
                pathField(output: false)
                pathField(output: true)
                HStack {
                    if job.mode == .split {
                        Text(strings.text(.splitSize))
                            .fontWeight(.medium)
                        TextField(strings.text(.splitSize), text: $job.size)
                            .labelsHidden()
                            .frame(width: 86)
                            .accessibilityIdentifier("split-size")
                            .disabled(job.state == .running)
                        Text("MiB")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(strings.text(.start)) {
                        job.start(strings: strings)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(job.state == .running)
                    .accessibilityIdentifier("start-\(job.mode.rawValue)")
                }
            }
            .padding(18)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(Color(nsColor: .separatorColor))
            }

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Label(strings.text(.log), systemImage: "terminal")
                        .fontWeight(.semibold)
                    Spacer()
                    Label(strings.text(job.state.title), systemImage: job.state.symbol)
                        .foregroundStyle(job.state == .failure ? Color(nsColor: .systemRed) : .secondary)
                        .accessibilityIdentifier("status-\(job.mode.rawValue)")
                }
                JobLogView(log: job.log, strings: strings, deleteSelection: job.deleteLogSelection)
                    .frame(minHeight: 144, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9).strokeBorder(Color(nsColor: .separatorColor))
                    }
            }
        }
    }

    private func pathField(output: Bool) -> some View {
        PathField(
            path: output ? $job.outputPath : $job.inputPath,
            title: strings.text(output ? .output : .input),
            placeholder: strings.text(output ? job.mode.outputHint : job.mode.inputHint),
            choose: strings.text(.choose),
            directoriesOnly: output,
            identifier: "\(job.mode.rawValue)-\(output ? "output" : "input")",
            onInvalidDrop: {
                job.reportInvalidDrop(strings.text(.invalidDrop))
            }
        )
        .disabled(job.state == .running)
    }
}

private struct PathField: View {
    @Binding var path: String
    let title: String
    let placeholder: String
    let choose: String
    let directoriesOnly: Bool
    let identifier: String
    let onInvalidDrop: () -> Void

    @ViewState private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .fontWeight(.semibold)
            HStack(spacing: 9) {
                Image(systemName: directoriesOnly ? "folder" : "arrow.down.doc")
                    .foregroundStyle(targeted ? Color.accentColor : .secondary)
                    .accessibilityHidden(true)
                TextField(title, text: $path, prompt: Text(placeholder))
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier(identifier)
                Button(choose + "…", action: showPicker)
                    .accessibilityIdentifier("choose-\(identifier)")
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .frame(minHeight: 39)
            .background(
                targeted ? Color.accentColor.opacity(0.12) : Color(nsColor: .textBackgroundColor),
                in: RoundedRectangle(cornerRadius: 7)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(targeted ? Color.accentColor : Color(nsColor: .separatorColor))
                    .allowsHitTesting(false)
            }
            .onDrop(of: [.fileURL], isTargeted: $targeted, perform: drop)
        }
    }

    private func showPicker() {
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = choose
        panel.canChooseFiles = !directoriesOnly
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let selected: (NSApplication.ModalResponse) -> Void = { response in
            if response == .OK, let url = panel.url {
                path = url.path
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: selected)
        } else {
            panel.begin(completionHandler: selected)
        }
    }

    private func drop(_ providers: [NSItemProvider]) -> Bool {
        guard providers.count == 1, let provider = providers.first else {
            onInvalidDrop()
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let url = (item as? URL)
                ?? (item as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                ?? (item as? String).flatMap { URL(string: $0) }
            DispatchQueue.main.async {
                guard let url, url.isFileURL else {
                    onInvalidDrop()
                    return
                }
                path = url.path
            }
        }
        return true
    }
}

private struct JobLogView: NSViewRepresentable {
    let log: String
    let strings: PanelPreferences
    let deleteSelection: (NSRange) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.backgroundColor = .textBackgroundColor
        let view = JobLogTextView(frame: .zero)
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.isEditable = false
        view.isSelectable = true
        view.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        view.textColor = .labelColor
        view.backgroundColor = .textBackgroundColor
        view.textContainerInset = NSSize(width: 12, height: 10)
        scrollView.documentView = view
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let view = scrollView.documentView as? JobLogTextView else { return }
        view.strings = strings
        view.setAccessibilityLabel(strings.text(.log))
        view.deleteSelection = deleteSelection
        view.update(log)
    }
}

private final class JobLogTextView: NSTextView {
    var strings = PanelPreferences()
    var deleteSelection: ((NSRange) -> Void)?

    func update(_ log: String) {
        let previous = string
        guard previous != log, let storage = textStorage else { return }

        let selection = selectedRange()
        let oldLength = storage.length
        let follow = previous.isEmpty || (selection.length == 0 && visibleRect.maxY >= bounds.maxY - 12)
        if log.utf8.starts(with: previous.utf8) {
            let delta = String(decoding: log.utf8.dropFirst(previous.utf8.count), as: UTF8.self)
            storage.append(NSAttributedString(string: delta, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
                .foregroundColor: NSColor.labelColor
            ]))
        } else {
            string = log
        }

        if follow {
            scrollRangeToVisible(NSRange(location: storage.length, length: 0))
        } else if storage.length >= oldLength, NSMaxRange(selection) <= storage.length {
            setSelectedRange(selection)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let actions: [(PanelText, Selector, Bool)] = [
            (.selectAll, #selector(selectAll(_:)), !string.isEmpty),
            (.delete, #selector(deleteSelectedLog), selectedRange().length > 0),
            (.copy, #selector(copy(_:)), selectedRange().length > 0)
        ]
        for (title, action, enabled) in actions {
            let item = NSMenuItem(title: strings.text(title), action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }
        return menu
    }

    @objc private func deleteSelectedLog() {
        deleteSelection?(selectedRange())
    }
}
