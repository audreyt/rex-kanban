# SPDX-License-Identifier: CC0-1.0
import Base
import ./io_cli2.bend as I2
import ./locale.bend as Locale
import ./laws.bend as Laws
import ./demo.bend as Demo
import ./io_cli.bend as IC

def dispatch(laws: Bool, demo: Bool, cmd: String, dir: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  match laws demo:
    case True{} _: Laws.show(pos)
    case False{} True{}: Demo.show(IC.nth_str(pos, 1n, "yes"))
    case False{} False{}: I2.cmd_simple(cmd, dir, args, pos)

def more(+cmd: String, dir: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  dispatch(String.eq(cmd, "laws"), String.eq(cmd, "demo"), cmd, dir, args, pos)

def usage() -> IO(Unit):
  IO.print("Usage: kanban [--dir DIR] [--keys FILE] [COMMAND [ARGS...]]\n"
    ++ "Commands:\n"
    ++ "  (none)                        Run the kanban TUI in a Rex pane\n"
    ++ "  --follow                      Watch ledger; send actions to inbox only\n"
    ++ "  job KEY [FLAGS]               Update or create a tracked job\n"
    ++ "  done KEY [--report TXT]       Mark a job done\n"
    ++ "  ask KEY [FLAGS]               Ask a question (--wait to wait for answer)\n"
    ++ "  replace QID [FLAGS]           Replace an open question\n"
    ++ "  sign-text TARGET [...]        Print exact text to sign\n"
    ++ "  answer QID yes|no [FLAGS]     Submit an answer (--signature FILE)\n"
    ++ "  dismiss QID                   Dismiss an open question\n"
    ++ "  withdraw QID [REASON]         Withdraw an open question\n"
    ++ "  stop                          Pause approvals (use q to quit)\n"
    ++ "  resume --signature FILE       Resume after stop (signed)\n"
    ++ "  renew MS --signature FILE     Renew mandate sunset (signed)\n"
    ++ "  reset-clock MS --signature F  Reset clock after RTC jump (signed)\n"
    ++ "  status                        Print folded ledger status\n"
    ++ "  laws [DIRECTORY]              Check sources and list this build's receipts\n"
    ++ "  demo [yes|no]                 Try a local answer in memory (default: yes)\n"
    ++ "  help                          Show this help\n"
    ++ "Env: KANBAN_DIR (default ~/.local/share/rex-kanban), KANBAN_KEYS (default DIR/allowed_signers), KANBAN_LANG")

def help_in(en: Bool) -> IO(Unit):
  match en:
    case True{}: usage()
    case False{}:
      IO.print("用法：kanban [--dir 目錄] [--keys 允許簽章的檔案] [指令]\n"
        ++ "不加指令開啟看板。j/k 移動，Enter 開啟，b 返回，q 離開。\n"
        ++ "job 代號 --name 名稱 --state running   建立或更新卡片\n"
        ++ "done 代號 --report 結果                 完成工作\n"
        ++ "ask 代號 --title 問題 [--wait]          提問或等待回答\n"
        ++ "replace 編號 --title 新問題             取代問題\n"
        ++ "answer 編號 yes|no [--signature 檔案]   回答問題\n"
        ++ "dismiss 編號／withdraw 編號             略過或撤回\n"
        ++ "status 查看狀態；stop 暫停核准，離開請按 q。\n"
        ++ "laws [目錄] 核對本版來源與證明收據。\n"
        ++ "demo [yes|no] 在記憶體裡試答，不會更動你的看板。\n"
        ++ "sign-text、resume、renew、reset-clock 簽章步驟見 README.md。")

def cmd_help() -> IO(Unit):
  do IO<Unit>:
    en : Bool <- Locale.read()
    help_in(en)
