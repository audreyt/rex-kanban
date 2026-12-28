# SPDX-License-Identifier: CC0-1.0
import Base
import ./io_sys.bend as IS
import ./io_tui.bend as IT
import ./native.bend as N
import ./role.bend as R
import ./width.bend as U
import ../rules/kernel.bend as Rule

def busy(dir: String) -> IO(Unit):
  IO.die(Unit, 1, "kanban: already running in " ++ U.sanitize(dir))

def home_owned(ok: Bool, lock: File, +dir: String, keys: String, argv: +List<String>, pid: String) -> IO(Unit):
  match ok:
    case False{}: busy(dir)
    case True{}:
      do IO<Unit>:
        IT.serve(dir, R.Home{}, keys, argv, pid)
        IS.rm_file(dir ++ "/lock")
        File.close(lock)
        IO.exit(0)

def home_lock(r: Result<&1, &1, U32 & String, File>, +dir: String, keys: String, argv: +List<String>, +pid: String) -> IO(Unit):
  match r:
    case Fail{(11, _)}: busy(dir)
    case Fail{(35, _)}: busy(dir)
    case Fail{(code, msg)}: IO.die(Unit, code, msg)
    case Done{lock}:
      do IO<Unit>:
        IS.rm_file(dir ++ "/lock")
        file : Result<&1, &1, U32 & String, File> <- File.open(dir ++ "/lock", "x")
        ok : Bool <- IS.append_opened(file, pid ++ "\n")
        home_owned(Rule.writer(ok, False{}), lock, dir, keys, argv, pid)

def run_tui(+dir: String, keys: String, argv: +List<String>, follow: Bool) -> IO(Unit):
  match follow:
    case True{}:
      do IO<Unit>:
        pid : String <- IS.my_pid()
        IT.serve(dir, R.Follow{}, keys, argv, pid)
        IO.exit(0)
    case False{}:
      do IO<Unit>:
        pid : String <- IS.my_pid()
        lock : Result<&1, &1, U32 & String, File> <- N.lock_fd(dir, 0)
        home_lock(lock, dir, keys, argv, pid)
