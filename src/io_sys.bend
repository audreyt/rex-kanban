# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./fnv.bend as H
import ./native.bend as N

# Thin OS, process, file, and string helpers (zero domain logic).

def has_nl(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{Chr{c}, SNil{}}: U32.is_eq(c, 10)
    case SCon{_, t}: has_nl(t)

def strip_nl(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, SNil{}}:
      Bool.pick(String, Bool.or(U32.is_eq(c, 10), U32.is_eq(c, 13)), SNil{}, SCon{Chr{c}, SNil{}})
    case SCon{Chr{+c}, SCon{Chr{+c2}, SNil{}}}:
      Bool.pick(String, Bool.and(U32.is_eq(c, 13), U32.is_eq(c2, 10)), SNil{},
        SCon{Chr{c}, Bool.pick(String, U32.is_eq(c2, 10), SNil{}, SCon{Chr{c2}, SNil{}})})
    case SCon{c, t}: SCon{c, strip_nl(t)}

def is_ws(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 32), Bool.or(U32.is_eq(c, 10), Bool.or(U32.is_eq(c, 9), U32.is_eq(c, 13))))

def first_tok(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, +t}:
      Bool.pick(String, is_ws(c), SNil{}, SCon{Chr{c}, first_tok(t)})

def skip_ws(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, +t}:
      Bool.pick(String, is_ws(c), skip_ws(t), SCon{Chr{c}, t})

def drop_tok(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, +t}:
      Bool.pick(String, is_ws(c), skip_ws(t), drop_tok(t))

def starts_with(p: String, s: String) -> Bool:
  match p s:
    case SNil{} _: True{}
    case SCon{_, _} SNil{}: False{}
    case SCon{a, at} SCon{b, bt}:
      Bool.and(Char.is_eq(a, b), starts_with(at, bt))

def str_contains(s: String, +needle: String) -> Bool:
  match s:
    case SNil{}: String.is_empty(needle)
    case SCon{c, +t}:
      Bool.or(starts_with(needle, SCon{c, t}), str_contains(t, needle))

def split_nl_step(is_nl: Bool, +c: U32, +cur: String, +acc: +List<String>,
  rec: String -> +List<String> -> +List<String>) -> +List<String>:
  match is_nl:
    case True{}:
      rec(SNil{}, Bool.pick(+List<String>, String.is_empty(cur), acc, Con{String.reverse(cur), acc}))
    case False{}:
      rec(Bool.pick(String, U32.is_eq(c, 13), cur, SCon{Chr{c}, cur}), acc)

def split_nl_acc(s: String, +cur: String, +acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}:
      r = Bool.pick(+List<String>, String.is_empty(cur), acc, Con{String.reverse(cur), acc})
      List.reverse(&2, String, r)
    case SCon{Chr{+c}, t}:
      split_nl_step(U32.is_eq(c, 10), c, cur, acc, nc => na => split_nl_acc(t, nc, na))

def parse_nat_m(m: Maybe<&2, Nat>, dflt: Nat) -> Nat:
  match m:
    case Some{n}: n
    case None{}: dflt

def parse_nat_or(s: String, dflt: Nat) -> Nat:
  parse_nat_m(E.read_nat(s), dflt)

def res_str_m(r: Result<&1, &1, U32 & String, String>) -> Maybe<&2, String>:
  match r:
    case Done{s}: Some{s}
    case Fail{_}: None{}

def read_pair(p: File & Result<&1, &1, U32 & String, String>) -> IO(Maybe<&2, String>):
  match p:
    case (f2, rd):
      do IO<Maybe<&2, String>>:
        File.close(f2)
        return res_str_m(rd)

def read_opened(r: Result<&1, &1, U32 & String, File>, max: U32) -> IO(Maybe<&2, String>):
  match r:
    case Fail{_}: IO.pure(Maybe<&2, String>, None{})
    case Done{f}:
      do IO<Maybe<&2, String>>:
        p : File & Result<&1, &1, U32 & String, String> <- File.read(f, max)
        read_pair(p)

def read_file_str(path: String, max: U32) -> IO(Maybe<&2, String>):
  do IO<Maybe<&2, String>>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    read_opened(r, max)

def wall_now_ms() -> IO(Nat):
  IO.try(Nat, N.realtime_ms())

def opt_str_or(m: Maybe<&2, String>, dflt: String) -> String:
  match m:
    case Some{s}: s
    case None{}: dflt

def my_pid() -> IO(String):
  do IO<String>:
    n : U32 <- N.pid()
    return U32.show(n)

def proc_stdout_or(r: Result<&1, &1, U32 & String, U32 & (String & String)>, dflt: String) -> String:
  match r:
    case Done{(_, (out, _))}: strip_nl(out)
    case Fail{_}: dflt

def my_cwd() -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run("pwd", Nil{}, "", 4096, 2000)
    return proc_stdout_or(r, ".")

def rand_u32(r: Result<&1, &1, U32 & String, U32>) -> U32:
  match r:
    case Done{v}: v
    case Fail{_}: 0

def make_eid(_ts: Nat) -> IO(String):
  do IO<String>:
    r1 : Result<&1, &1, U32 & String, U32> <- IO.random_u32()
    r2 : Result<&1, &1, U32 & String, U32> <- IO.random_u32()
    r3 : Result<&1, &1, U32 & String, U32> <- IO.random_u32()
    r4 : Result<&1, &1, U32 & String, U32> <- IO.random_u32()
    return "e" ++ H.hex8(rand_u32(r1)) ++ H.hex8(rand_u32(r2)) ++ H.hex8(rand_u32(r3)) ++ H.hex8(rand_u32(r4))

def res_str_or(r: Result<&1, &1, U32 & String, String>, dflt: String) -> String:
  match r:
    case Done{v}: v
    case Fail{_}: dflt

def get_env_or(name: String, dflt: String) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, String> <- IO.get_env(name)
    return res_str_or(r, dflt)

def res_u32_or(r: Result<&1, &1, U32 & String, U32>, dflt: U32) -> U32:
  match r:
    case Done{v}: v
    case Fail{_}: dflt

def size_pair(p: File & Result<&1, &1, U32 & String, U32>) -> IO(U32):
  match p:
    case (f2, sr):
      do IO<U32>:
        File.close(f2)
        return res_u32_or(sr, 0)

def size_opened(r: Result<&1, &1, U32 & String, File>) -> IO(U32):
  match r:
    case Fail{_}: IO.pure(U32, 0)
    case Done{f}:
      do IO<U32>:
        p : File & Result<&1, &1, U32 & String, U32> <- File.size(f)
        size_pair(p)

def file_size_of(path: String) -> IO(U32):
  do IO<U32>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    size_opened(r)

def res_ok(r: Result<&1, &1, U32 & String, Unit>) -> Bool:
  match r:
    case Done{_}: True{}
    case Fail{_}: False{}

def append_pair(p: File & Result<&1, &1, U32 & String, Unit>) -> IO(Bool):
  match p:
    case (f2, wr):
      do IO<Bool>:
        File.close(f2)
        return res_ok(wr)

def append_opened(r: Result<&1, &1, U32 & String, File>, text: String) -> IO(Bool):
  match r:
    case Fail{_}: IO.pure(Bool, False{})
    case Done{f}:
      do IO<Bool>:
        p : File & Result<&1, &1, U32 & String, Unit> <- File.write(f, text)
        append_pair(p)

def append_raw(path: String, text: String) -> IO(Bool):
  do IO<Bool>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "a")
    append_opened(r, text)

def close_if(r: Result<&1, &1, U32 & String, File>) -> IO(Unit):
  match r:
    case Done{f}: File.close(f)
    case Fail{_}: IO.pure(Unit, Unit{})

def flush_out() -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open("/dev/null", "r")
    close_if(r)

def emit_out_if(empty: Bool, s: String) -> IO(Unit):
  match empty:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        IO.write(s)
        flush_out()

def emit_out(+s: String) -> IO(Unit):
  emit_out_if(String.is_empty(s), s)

def rm_file(path: String) -> IO(Unit):
  do IO<Unit>:
    Result<&1, &1, U32 & String, U32 & (String & String)> <-
      Process.run("rm", Con{"-f", Con{path, Nil{}}}, "", 64, 2000)
    return Unit{}
