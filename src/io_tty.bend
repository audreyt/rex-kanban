# SPDX-License-Identifier: CC0-1.0
import Base
import ./osc.bend as OS
import ./io_sys.bend as IS

# Thin /dev/tty raw-mode, terminal size, and single-byte reader thread helpers.

# stty reads its controlling device on stdin on both BSD and GNU systems.
# The shell program is constant; the saved setting is a literal argv element.
def stty(args: List<String>) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <-
      Process.run("sh", Con{"-c", Con{"exec stty \"$@\" </dev/tty", Con{"kanban-stty", args}}}, "", 1024, 2000)
    return IS.proc_stdout_or(r, "")

def stty_get() -> IO(String):
  stty(Con{"-g", Nil{}})

def stty_raw() -> IO(Unit):
  do IO<Unit>:
    String <- stty(Con{"raw", Con{"-echo", Nil{}}})
    return Unit{}

def stty_restore_if(empty: Bool, saved: String) -> IO(Unit):
  match empty:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        String <- stty(Con{saved, Nil{}})
        return Unit{}

def stty_restore(+saved: String) -> IO(Unit):
  stty_restore_if(String.is_empty(saved), saved)

def clamp_min(+v: Nat, +lo: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_lt(v, lo), lo, v)

type TermSize is Data:
  TSize{cols: Nat, rows: Nat}

def parse_size(+out: String) -> TermSize:
  r = clamp_min(IS.parse_nat_or(IS.first_tok(out), 24n), 4n)
  c = clamp_min(IS.parse_nat_or(IS.first_tok(IS.drop_tok(out)), 80n), 16n)
  TSize{c, r}

def term_size() -> IO(TermSize):
  do IO<TermSize>:
    out : String <- stty(Con{"size", Nil{}})
    return parse_size(out)

def initial_size(tty: Bool) -> IO(TermSize):
  match tty:
    case True{}: term_size()
    case False{}: IO.pure(TermSize, TSize{80n, 24n})

def send_bytes(xs: +List<U32>, +ch: Chan(U32)) -> IO(Unit):
  match xs:
    case Nil{}: IO.pure(Unit, Unit{})
    case Con{b, t}:
      do IO<Unit>:
        Result<&1, &1, U32, Unit> <- Chan.send(U32, ch, b)
        send_bytes(t, ch)

def tty_rd_list(xs: +List<U32>, f: File, ch: Chan(U32), cont: File -> IO(Unit)) -> IO(Unit):
  match xs:
    case Nil{}: File.close(f)
    case Con{b, t}:
      do IO<Unit>:
        send_bytes(Con{b, t}, ch)
        cont(f)

def tty_rd_res(rd: Result<&1, &1, U32 & String, List<&2, U32>>, f: File, ch: Chan(U32), cont: File -> IO(Unit)) -> IO(Unit):
  match rd:
    case Fail{_}: File.close(f)
    case Done{xs}: tty_rd_list(xs, f, ch, cont)

def tty_rd_pair(p: File & Result<&1, &1, U32 & String, List<&2, U32>>, ch: Chan(U32), cont: File -> IO(Unit)) -> IO(Unit):
  match p:
    case (f2, rd): tty_rd_res(rd, f2, ch, cont)

def tty_reader(fuel: Nat, f: File, +ch: Chan(U32)) -> IO(Unit):
  match fuel:
    case 0n: File.close(f)
    case 1n+p:
      do IO<Unit>:
        pr : File & Result<&1, &1, U32 & String, List<&2, U32>> <- File.read_bytes(f, 1)
        tty_rd_pair(pr, ch, fx => tty_reader(p, fx, ch))

def spawn_tty_opened(r: Result<&1, &1, U32 & String, File>, ch: Chan(U32)) -> IO(Bool):
  match r:
    case Fail{_}: IO.pure(Bool, False{})
    case Done{f}:
      do IO<Bool>:
        IO.spawn(Unit, tty_reader(100000000n, f, ch))
        return True{}

def spawn_tty_reader(ch: Chan(U32)) -> IO(Bool):
  do IO<Bool>:
    r : Result<&1, &1, U32 & String, File> <- File.open("/dev/tty", "r")
    spawn_tty_opened(r, ch)

def enter_tty_if(has_tty: Bool) -> IO(String):
  match has_tty:
    case False{}: IO.pure(String, "")
    case True{}:
      do IO<String>:
        saved : String <- stty_get()
        stty_raw()
        IS.emit_out(OS.tui_enter())
        return saved

def leave_tty_if(has_tty: Bool, saved: String) -> IO(Unit):
  match has_tty:
    case False{}: IO.pure(Unit, Unit{})
    case True{}:
      do IO<Unit>:
        IS.emit_out(OS.tui_leave())
        stty_restore(saved)
