# SPDX-License-Identifier: CC0-1.0
import Base
import ./io_cli2.bend as I2
import ./io_cli_auth.bend as IA
import ./locale.bend as Locale
import ./laws.bend as Laws
import ./demo.bend as Demo
import ./web.bend as Web
import ./io_cli.bend as IC

def dispatch_owner(cancel_p: Bool, prot: Bool, cmd: String, dir: String, keys: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  match cancel_p prot:
    case True{} _: IA.cmd_cancel_pending(dir, args, pos)
    case False{} True{}: IA.cmd_protect(dir, keys, args, pos)
    case False{} False{}: I2.cmd_simple(cmd, dir, args, pos)

def dispatch(laws: Bool, demo: Bool, +cmd: String, dir: String, keys: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  match laws demo:
    case True{} _: Laws.show(pos)
    case False{} True{}: Demo.show(IC.nth_str(pos, 1n, "yes"))
    case False{} False{}: dispatch_owner(String.eq(cmd, "cancel-pending"), String.eq(cmd, "protect"), cmd, dir, keys, args, pos)

def dispatch_web(web: Bool, +cmd: String, dir: String, keys: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  match web:
    case True{}: Web.run(dir, args, pos)
    case False{}: dispatch(String.eq(cmd, "laws"), String.eq(cmd, "demo"), cmd, dir, keys, args, pos)

def more(+cmd: String, dir: String, keys: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  dispatch_web(String.eq(cmd, "web"), cmd, dir, keys, args, pos)

def usage() -> IO(Unit):
  IO.print("Usage: kanban [--dir DIR] [--keys FILE] [COMMAND [ARGS...]]\n"
    ++ "Commands:\n"
    ++ "  (none)                        Run the kanban TUI in a Rex pane\n"
    ++ "  --follow                      Watch ledger; send actions to inbox only\n"
    ++ "  job KEY [FLAGS]               Update or create a tracked job\n"
    ++ "  done KEY [--report TXT]       Mark a job done\n"
    ++ "  ask KEY [FLAGS]               Ask a question (--wait to wait for answer)\n"
    ++ "  replace QID [FLAGS]           Replace an open question\n"
    ++ "  sign-text TARGET [...]        Safe terminal preview; exact bytes to file or pipe\n"
    ++ "  answer QID yes|no [FLAGS]     Submit an answer (--signature FILE)\n"
    ++ "  dismiss QID [--owner]         Dismiss an open question (owner channel)\n"
    ++ "  withdraw QID [REASON]         Withdraw an open question (owner channel)\n"
    ++ "  cancel-pending HOLD_EID       Withdraw a pending delayed web approval\n"
    ++ "  protect [KEY]                 Require signatures for the board or one card\n"
    ++ "  stop [--owner]                Pause approvals (owner channel; q quits TUI)\n"
    ++ "  resume --signature FILE       Resume after stop (signed)\n"
    ++ "  renew MS --signature FILE     Renew mandate sunset (signed)\n"
    ++ "  reset-clock MS --signature F  Reset clock after RTC jump (signed)\n"
    ++ "  status                        Print folded ledger status\n"
    ++ "  laws [DIRECTORY]              Check sources and list this build's receipts\n"
    ++ "  demo [yes|no]                 Try a local answer in memory (default: yes)\n"
    ++ "  web [enrol|pair-phone|revoke] Start web, issue setup link or revoke sessions (Bun)\n"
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
        ++ "cancel-pending 代號                     撤回尚未生效的網頁核准\n"
        ++ "protect [卡片代號]                      提高整張看板或單一卡片的簽章門檻\n"
        ++ "status 查看狀態；stop --owner 暫停核准，離開請按 q。\n"
        ++ "laws [目錄] 核對本版來源與證明收據。\n"
        ++ "demo [yes|no] 在記憶體裡試答，不會更動你的看板。\n"
        ++ "web [enrol|pair-phone|revoke] 啟動網頁、產生登記連結或撤銷工作階段（需 Bun）。\n"
        ++ "sign-text 在終端顯示預覽，導向檔案或管線才輸出簽署原文。簽章步驟見 README.md。")

def cmd_help() -> IO(Unit):
  do IO<Unit>:
    en : Bool <- Locale.read()
    help_in(en)
