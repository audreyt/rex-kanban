# SPDX-License-Identifier: CC0-1.0
import Base
import ./evidence.bend as Evidence
import ./io_sys.bend as IS
import ./io_cli.bend as IC
import ./locale.bend as Locale
import ./native.bend as N
import ./width.bend as W

def report(en: Bool, +directory: String, ok: Bool) -> IO(Unit):
  match ok:
    case True{}:
      IO.print(Bool.pick(String, en,
        "rex-kanban | source and receipts match this build: " ++ directory ++ "\nAnTT laws (general), refuted changes (mutants), finite tests. Not a binary proof.\n",
        "rex-kanban | 來源和收據與本版相符：" ++ directory ++ "\n一般定律、已駁斥的變異與有限測例。未證明機器碼。\n") ++ Evidence.catalog())
    case False{}:
      IO.die(Unit, 1, Bool.pick(String, en,
        "MISMATCH: " ++ directory ++ "\nSource or receipts changed, missing or unreadable. Check the directory and SHA-256 tool.",
        "無法核對：" ++ directory ++ "\n來源或收據已變更、缺少或無法讀取。請確認目錄與 SHA-256 工具。"))

def result(en: Bool, root: String, r: Result<&1, &1, U32 & String, String>) -> IO(Unit):
  match r:
    case Done{+path}:
      report(en, W.sanitize(Bool.pick(String, String.is_empty(path), root, IS.strip_nl(path))), True{})
    case Fail{_}: report(en, W.sanitize(root), False{})

def verify_ok(r: Result<&1, &1, U32 & String, String>) -> Bool:
  match r:
    case Done{_}: True{}
    case Fail{_}: False{}

def verify_dir(root: String) -> IO(Bool):
  do IO<Bool>:
    r : Result<&1, &1, U32 & String, String> <- N.verify_manifest_c(root, Evidence.manifest())
    return verify_ok(r)

def show(pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    en : Bool <- Locale.read()
    home : String <- IS.get_env_or("HOME", ".")
    +marker : Maybe<&2, String> <- IS.read_file_str("rex-kanban.toml", 1024)
    +root : String = IC.nth_str(pos, 1n, Bool.pick(String, String.is_empty(IS.opt_str_or(marker, "")), home ++ "/.local/share/rex-kanban/evidence", "."))
    r : Result<&1, &1, U32 & String, String> <- N.verify_manifest_c(root, Evidence.manifest())
    result(en, root, r)
