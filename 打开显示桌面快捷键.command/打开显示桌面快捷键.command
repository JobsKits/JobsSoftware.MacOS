#!/bin/zsh
# 双击此文件，直接打开“桌面与程序坞 → 调度中心 → 快捷键”。
show_script_intro_and_wait() {
    local jobs_intro_format='%s\n'
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
          "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
       ! env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        jobs_intro_format='\033[0;32m%s\033[0m\n'
    fi
    printf "$jobs_intro_format" '打开系统设置中的桌面快捷键页面，快捷键由你手动调整。'
    [[ -t 0 ]] || return 130
    local jobs_intro_answer=''
    while true; do
      IFS= read -r "jobs_intro_answer?按回车继续，Ctrl+C 取消：" || return 130
      [[ -z "$jobs_intro_answer" ]] && break
    done
}
show_script_intro_and_wait || exit $?
exec /usr/bin/open 'x-apple.systempreferences:com.apple.Desktop-Settings.extension?Shortcuts'
