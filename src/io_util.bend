# SPDX-License-Identifier: CC0-1.0
import Base
import ./model.bend as M
import ./fold.bend as F
import ./io_sys.bend as IS
import ./native.bend as N

# Streaming ledger loader and ssh-keygen signature verifier.

type LoadRes is Data:
  LoadRes{acc: F.FoldAcc, partial: Bool, size: Nat}

def bump_partial(acc: F.FoldAcc) -> F.FoldAcc:
  match acc:
    case F.FoldAcc{n, bad, app, seen}:
      F.FoldAcc{1n+n, 1n+bad, app, seen}

def load_partial(f: File, acc: F.FoldAcc, quiet: Bool) -> IO(File & (F.FoldAcc & Bool)):
  match quiet:
    case True{}: IO.pure(File & (F.FoldAcc & Bool), (f, (bump_partial(acc), True{})))
    case False{}:
      do IO<File & (F.FoldAcc & Bool)>:
        IO.print_err("kanban: truncated last line in ledger (ignored)")
        return (f, (bump_partial(acc), True{}))

def load_line_nl(has_nl: Bool, f: File, acc: F.FoldAcc, ln: String, quiet: Bool,
  cont: File -> F.FoldAcc -> IO(File & (F.FoldAcc & Bool))) -> IO(File & (F.FoldAcc & Bool)):
  match has_nl:
    case True{}: cont(f, F.fold_line_48(acc, IS.strip_nl(ln)))
    case False{}: load_partial(f, acc, quiet)

def load_line_nonempty(empty: Bool, f: File, acc: F.FoldAcc, +ln: String, quiet: Bool,
  cont: File -> F.FoldAcc -> IO(File & (F.FoldAcc & Bool))) -> IO(File & (F.FoldAcc & Bool)):
  match empty:
    case True{}: IO.pure(File & (F.FoldAcc & Bool), (f, (acc, False{})))
    case False{}: load_line_nl(IS.has_nl(ln), f, acc, ln, quiet, cont)

def load_rd(rd: Result<&1, &1, U32 & String, String>, f: File, acc: F.FoldAcc, quiet: Bool,
  cont: File -> F.FoldAcc -> IO(File & (F.FoldAcc & Bool))) -> IO(File & (F.FoldAcc & Bool)):
  match rd:
    case Fail{(code, msg)}: IO.die(File & (F.FoldAcc & Bool), code, msg)
    case Done{+ln}: load_line_nonempty(String.is_empty(ln), f, acc, ln, quiet, cont)

def load_rd_pair(p: File & Result<&1, &1, U32 & String, String>, acc: F.FoldAcc, quiet: Bool,
  cont: File -> F.FoldAcc -> IO(File & (F.FoldAcc & Bool))) -> IO(File & (F.FoldAcc & Bool)):
  match p:
    case (f2, rd): load_rd(rd, f2, acc, quiet, cont)

def load_go(fuel: Nat, f: File, acc: F.FoldAcc, +quiet: Bool) -> IO(File & (F.FoldAcc & Bool)):
  match fuel:
    case 0n: IO.pure(File & (F.FoldAcc & Bool), (f, (acc, False{})))
    case 1n+p:
      do IO<File & (F.FoldAcc & Bool)>:
        pr : File & Result<&1, &1, U32 & String, String> <- N.read_record(f)
        load_rd_pair(pr, acc, quiet, fx => ax => load_go(p, fx, ax, quiet))

def load_position(p: File & Result<&1, &1, U32 & String, Nat>, acc: F.FoldAcc, part: Bool) -> IO(LoadRes):
  match p:
    case (f, result):
      do IO<LoadRes>:
        File.close(f)
        end : Nat <- IO.pass(Nat, result)
        return LoadRes{acc, part, end}

def load_fin(p: File & (F.FoldAcc & Bool)) -> IO(LoadRes):
  match p:
    case (f2, (acc, part)):
      do IO<LoadRes>:
        pos : File & Result<&1, &1, U32 & String, Nat> <- N.read_position(f2)
        load_position(pos, acc, part)

def load_opened(r: Result<&1, &1, U32 & String, File>, quiet: Bool, +sz: Nat) -> IO(LoadRes):
  match r:
    case Fail{(2, _)}: IO.pure(LoadRes, LoadRes{F.empty_fold(), False{}, 0n})
    case Fail{(code, msg)}: IO.die(LoadRes, code, msg)
    case Done{f}:
      do IO<LoadRes>:
        res : File & (F.FoldAcc & Bool) <- load_go(1n+sz, f, F.empty_fold(), quiet)
        load_fin(res)

def load_ledger(+dir: String, quiet: Bool) -> IO(LoadRes):
  do IO<LoadRes>:
    sz : Nat <- IO.try(Nat, N.size_or_missing(dir ++ "/ledger"))
    r : Result<&1, &1, U32 & String, File> <- File.open(dir ++ "/ledger", "r")
    load_opened(r, quiet, sz)

def verify_res_bool(r: Result<&1, &1, U32 & String, U32>) -> Bool:
  match r:
    case Done{v}: U32.is_eq(v, 1)
    case Fail{_}: False{}

def verify_ssh_sig_if(bad: Bool, dir: String, keys: String, sig_pem: String, payload: String) -> IO(Bool):
  match bad:
    case True{}: IO.pure(Bool, False{})
    case False{}:
      do IO<Bool>:
        r : Result<&1, &1, U32 & String, U32> <- N.verify_ssh_sig_c(dir, keys, sig_pem, payload)
        return verify_res_bool(r)

def verify_ssh_sig_pem(dir: String, +keys: String, +sig_pem: String, payload: String) -> IO(Bool):
  verify_ssh_sig_if(Bool.or(String.is_empty(keys), String.is_empty(sig_pem)), dir, keys, sig_pem, payload)
