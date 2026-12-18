#!/bin/zsh
# shell: zsh
# 用途：构建 Apple Silicon 和 Intel 通用的 macOS 文件拆分与合并 App。
# 影响：只替换本工具目录中的同标识 App，构建日志写入系统临时目录。

SCRIPT_PATH="${0:A}"
SCRIPT_DIR="${SCRIPT_PATH:h}"
APP_NAME='文件拆分与合并.app'
BUNDLE_ID='com.jobs.fileparts'
LOG_FILE=''
STAGE=''
BUILD_LOCK=''

show_intro_and_confirm() {
    local jobs_intro_format='%s\n'
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
          "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
       ! env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        jobs_intro_format='\033[0;32m%s\033[0m\n'
    fi
    printf "$jobs_intro_format"  '用本机 Swift 编译器构建 macOS 13+ 通用 App。自动化可传 --yes。' \
        "目标：$SCRIPT_DIR/$APP_NAME"
    if [[ $# == 1 && "$1" == '--yes' ]]; then
        return 0
    fi
    if [[ $# != 0 || ! -t 0 ]]; then
        print -u2 -r -- '用法：构建.command [--yes]'
        return 2
    fi
    local jobs_intro_answer=''
    while true; do
      IFS= read -r "jobs_intro_answer?按回车继续，Ctrl+C 取消：" || return 130
      [[ -z "$jobs_intro_answer" ]] && break
    done
}

initialize_runtime() {
    setopt NO_NOMATCH PIPE_FAIL
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
    local lock="$SCRIPT_DIR/.JobsFileParts.build.lock"
    if ! /bin/mkdir -- "$lock" 2>/dev/null; then
        print -u2 -r -- "另一构建正在使用此目录，或上次异常退出留下锁：$lock"
        return 1
    fi
    BUILD_LOCK="$lock"
    STAGE="$(/usr/bin/mktemp -d "$SCRIPT_DIR/.JobsFileParts.build.XXXXXXXX")" || return 1
    local temp_dir="${TMPDIR:-/tmp}"
    LOG_FILE="$(/usr/bin/mktemp "${temp_dir%/}/JobsFileParts.build.XXXXXXXX")" || return 1
    printf '构建日志：%s\n' "$LOG_FILE"
}

TRAPEXIT() {
    local result=$?
    (( ZSH_SUBSHELL == 0 )) || return "$result"
    if [[ -n "$STAGE" && -d "$STAGE" ]]; then
        if [[ -e "$STAGE/previous.app" && ! -e "$SCRIPT_DIR/$APP_NAME" && ! -L "$SCRIPT_DIR/$APP_NAME" ]]; then
            /bin/mv -h -- "$STAGE/previous.app" "$SCRIPT_DIR/$APP_NAME" || result=1
        fi
        if [[ -e "$STAGE/previous.app" ]]; then
            print -u2 -r -- "原 App 保留在 $STAGE/previous.app"
        else
            /bin/rm -r -- "$STAGE" || result=1
        fi
    fi
    if [[ -n "$BUILD_LOCK" ]]; then
        /bin/rmdir -- "$BUILD_LOCK" || result=1
    fi
    return "$result"
}

check_destination() {
    local destination="$SCRIPT_DIR/$APP_NAME"
    if [[ -L "$destination" ]] || [[ -e "$destination" &&
        "$( /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$destination/Contents/Info.plist" 2>/dev/null )" != "$BUNDLE_ID" ]]; then
        print -u2 -r -- "目标位置已有其他文件：$destination"
        return 1
    fi
    local running_app
    running_app="$(/usr/bin/lsappinfo find "bundleID=$BUNDLE_ID" 2>/dev/null)"
    if [[ -n "$running_app" ]] &&
        /usr/bin/lsappinfo info -only bundlepath "$running_app" 2>/dev/null |
            /usr/bin/grep -Fq -- "\"$destination\""; then
        print -u2 -r -- '请完全退出文件拆分与合并 App，再重新构建。'
        return 1
    fi
}

compile_app() {
    local app="$1" sdk arch
    local -a sources=("$SCRIPT_DIR"/Sources/*.swift(N))
    if (( ${#sources} == 0 )); then
        print -u2 -r -- '找不到 Swift 源码。'
        return 1
    fi
    sdk="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)" || return 1
    /bin/mkdir -p -- "$app/Contents/MacOS" || return 1
    /bin/cp -- "$SCRIPT_DIR/Resources/Info.plist" "$app/Contents/Info.plist" || return 1
    for arch in arm64 x86_64; do
        printf '编译 %s\n' "$arch"
        /usr/bin/xcrun swiftc -parse-as-library -swift-version 5 -O -sdk "$sdk" \
            -module-cache-path "$STAGE/ModuleCache" -target "${arch}-apple-macos13.0" \
            -module-name JobsFileParts "${sources[@]}" -o "$STAGE/$arch" || return 1
    done
    /usr/bin/lipo -create "$STAGE/arm64" "$STAGE/x86_64" -output "$app/Contents/MacOS/JobsFileParts" || return 1
    /usr/bin/plutil -lint "$app/Contents/Info.plist" || return 1
    /usr/bin/codesign --force --sign - "$app" || return 1
    /usr/bin/codesign --verify --deep --strict "$app"
}

publish_app() {
    local app="$1" destination="$SCRIPT_DIR/$APP_NAME"
    check_destination || return 1
    if [[ -e "$destination" ]]; then
        /bin/mv -h -- "$destination" "$STAGE/previous.app" || return 1
    fi
    /bin/mv -h -- "$app" "$destination" || return 1
    if [[ -e "$STAGE/previous.app" ]]; then
        /bin/rm -r -- "$STAGE/previous.app" || return 1
    fi
    printf '构建完成：%s\n' "$destination"
}

main() {
    show_intro_and_confirm "$@" || return $?
    check_destination || return $?
    initialize_runtime || return $?
    local app="$STAGE/$APP_NAME"
    compile_app "$app" 2>&1 | /usr/bin/tee -a "$LOG_FILE" || return $?
    publish_app "$app" 2>&1 | /usr/bin/tee -a "$LOG_FILE"
}

main "$@"
