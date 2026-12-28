# SPDX-License-Identifier: CC0-1.0
import Base
import ./osc.bend as OS
import ./io_sys.bend as IS
import ./native.bend as N

def clamp_min(+v: Nat, +lo: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_lt(v, lo), lo, v)

type TermSize is Data:
  TSize{cols: Nat, rows: Nat}

def unpack_size(+packed: U32) -> TermSize:
  c = U32.to_nat(U32.div(packed, 65536))
  r = U32.to_nat(U32.mod(packed, 65536))
  TSize{c, r}

def term_size() -> IO(TermSize):
  do IO<TermSize>:
    r : Result<&1, &1, U32 & String, U32> <- N.tty_size_packed()
    return unpack_size(IS.res_u32_or(r, 0))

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

def spawn_tty_if(is_tty: Bool, ch: Chan(U32)) -> IO(Bool):
  match is_tty:
    case False{}: IO.pure(Bool, False{})
    case True{}:
      do IO<Bool>:
        r : Result<&1, &1, U32 & String, File> <- File.open("/dev/tty", "r")
        spawn_tty_opened(r, ch)

def spawn_tty_reader(ch: Chan(U32)) -> IO(Bool):
  do IO<Bool>:
    st : Result<&1, &1, U32 & String, U32> <- N.stdout_is_tty()
    spawn_tty_if(U32.is_eq(IS.res_u32_or(st, 0), 1), ch)

def enter_tty_if(has_tty: Bool) -> IO(String):
  match has_tty:
    case False{}: IO.pure(String, "")
    case True{}:
      do IO<String>:
        Result<&1, &1, U32 & String, U32> <- N.tty_raw(1)
        IS.emit_out(OS.tui_enter())
        return "raw"

def leave_tty_if(has_tty: Bool, _saved: String) -> IO(Unit):
  match has_tty:
    case False{}: IO.pure(Unit, Unit{})
    case True{}:
      do IO<Unit>:
        IS.emit_out(OS.tui_leave())
        Result<&1, &1, U32 & String, U32> <- N.tty_raw(0)
        return Unit{}
