# SPDX-License-Identifier: CC0-1.0
import Base
import ./codec.bend as C
import ./model.bend as M
import ./sign_text.bend as ST
import ./inbox_gate.bend as IG
import ./fold.bend as F
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./native.bend as N
import ./delivery.bend as D
import ./snapshot.bend as S

# Thin inbox reader & idempotent ledger committer.
# Every event gets its timestamp from kanban's own clock at commit time; inbox timestamps are ignored.

def commit_if(ok: Bool, acc: F.FoldAcc, ln: String) -> IO(S.Snapshot):
  match ok:
    case True{}: IO.pure(S.Snapshot, S.Snap{F.fold_line(acc, ln), False{}})
    case False{}: IO.die(S.Snapshot, 1, "kanban: ledger append failed; inbox not acknowledged")

def commit_event(+dir: String, cs: S.Snapshot, ev: C.LedgerEvent) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc, +partial}:
      +ln = C.format_line(ev)
      payload = Bool.pick(String, partial, "!truncated\n" ++ ln ++ "\n", ln ++ "\n")
      do IO<S.Snapshot>:
        r : Result<&1, &1, U32 & String, File> <- N.open_sink(dir ++ "/ledger", dir ++ "/inbox")
        ok : Bool <- IS.append_opened(r, payload)
        commit_if(ok, acc, ln)

def verify_payload(keys: String, path: String, text: String, seal: Nat) -> IO(D.Check):
  do IO<D.Check>:
    ok : Bool <- IU.verify_ssh_sig(keys, path, text)
    return Bool.pick(D.Check, ok, D.Valid{seal}, D.Refused{"bad_signature"})

def check_choice(ok: Bool, keys: String, path: String, q: M.QRec, ch: String, seal: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"invalid_choice"})
    case True{}: verify_payload(keys, path, ST.sign_text_answer(q, ch), seal)

def check_answer(m: Maybe<&2, M.QRec>, keys: String, path: String, +ch: String) -> IO(D.Check):
  match m:
    case None{}: IO.pure(D.Check, D.Refused{"unknown_question"})
    case Some{+q}:
      match q:
        case M.QRec{_, _, seal, _, _, _, _, _, _, _, _, _, _, _, M.QsOpen{}}:
          check_choice(Bool.or(String.eq(ch, "yes"), String.eq(ch, "no")), keys, path, q, ch, seal)
        case _: IO.pure(D.Check, D.Refused{"question_not_open"})

def check_resume(ok: Bool, keys: String, path: String, sl: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"not_stopped_or_stale_stop"})
    case True{}: verify_payload(keys, path, ST.sign_text_resume(sl), 0n)

def check_request(req: D.Request, app: M.AppState, keys: String) -> IO(D.Check):
  match req app:
    case D.Normal{_} _: IO.pure(D.Check, D.Valid{0n})
    case D.Ack{_,_,_} _: IO.pure(D.Check, D.Valid{0n})
    case D.Card{_} _: IO.pure(D.Check, D.Valid{0n})
    case D.Signed{IG.SrAnswer{_, qid, ch, sp}} M.AppState{_, _, _, _, qs, _, _, _}:
      check_answer(M.q_find(qs, qid), keys, sp, ch)
    case D.Signed{IG.SrRenew{_, +sun, sp}} M.AppState{core, M.CMeta{_, _, seq, _}, _, _, _, _, _, _}:
      verify_payload(keys, sp, ST.sign_text_renew(seq, M.core_sunset(core), sun), 0n)
    case D.Signed{IG.SrResume{_, asked, sp}} M.AppState{core, M.CMeta{_, +sl, _, _}, _, _, _, _, _, _}:
      check_resume(Bool.and(M.core_stopped(core), Bool.and(Nat.is_lt(0n, sl), Nat.is_eq(asked, sl))), keys, sp, sl)
    case D.Signed{IG.SrClockReset{_, target, sp}} M.AppState{_, M.CMeta{la, _, _, seq}, _, _, _, _, _, _}:
      verify_payload(keys, sp, ST.sign_text_clock_reset(seq, la, target), 0n)

def process_pending(m: Maybe<&2, D.Request>, dir: String, keys: String, +cs: S.Snapshot) -> IO(S.Snapshot):
  match m cs:
    case None{} s: IO.pure(S.Snapshot, s)
    case Some{+req} S.Snap{+acc, _}:
      do IO<S.Snapshot>:
        now : Nat <- IS.wall_now_ms()
        ok : D.Check <- check_request(req, F.fold_app(acc), keys)
        commit_event(dir, cs, D.outcome(req, now, ok, F.fold_app(acc)))

def process_inbox_line(dir: String, keys: String, +cs: S.Snapshot, line: String) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc, _}: process_pending(D.pending(line, acc), dir, keys, cs)

type InboxState is Data:
  InbState{cs: S.Snapshot, done_lines: Nat, last_size: Nat}

def drain_step_skip(skip_it: Bool, f: File, dir: String, keys: String, cs: S.Snapshot, ln: String,
  cont: File -> S.Snapshot -> IO(File & (S.Snapshot & (Nat & Bool)))) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match skip_it:
    case True{}: cont(f, cs)
    case False{}:
      do IO<File & (S.Snapshot & (Nat & Bool))>:
        cs2 : S.Snapshot <- process_inbox_line(dir, keys, cs, IS.strip_nl(ln))
        cont(f, cs2)

def drain_step_nl(has_nl: Bool, f: File, dir: String, keys: String, cs: S.Snapshot, ln: String,
  skip: Nat, +idx: Nat, cont: File -> S.Snapshot -> IO(File & (S.Snapshot & (Nat & Bool)))) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match has_nl:
    case False{}: IO.pure(File & (S.Snapshot & (Nat & Bool)), (f, (cs, (idx, False{}))))
    case True{}: drain_step_skip(Nat.is_lt(idx, skip), f, dir, keys, cs, ln, cont)

def drain_step_ne(empty: Bool, f: File, dir: String, keys: String, cs: S.Snapshot, +ln: String,
  skip: Nat, +idx: Nat, cont: File -> S.Snapshot -> IO(File & (S.Snapshot & (Nat & Bool)))) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match empty:
    case True{}: IO.pure(File & (S.Snapshot & (Nat & Bool)), (f, (cs, (idx, True{}))))
    case False{}: drain_step_nl(IS.has_nl(ln), f, dir, keys, cs, ln, skip, idx, cont)

def drain_rd(rd: Result<&1, &1, U32 & String, String>, f: File, dir: String, keys: String, cs: S.Snapshot,
  skip: Nat, idx: Nat, cont: File -> S.Snapshot -> IO(File & (S.Snapshot & (Nat & Bool)))) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match rd:
    case Fail{(code, msg)}: IO.die(File & (S.Snapshot & (Nat & Bool)), code, msg)
    case Done{+ln}: drain_step_ne(String.is_empty(ln), f, dir, keys, cs, ln, skip, idx, cont)

def drain_rd_pair(pr: File & Result<&1, &1, U32 & String, String>, dir: String, keys: String, cs: S.Snapshot,
  skip: Nat, idx: Nat, cont: File -> S.Snapshot -> IO(File & (S.Snapshot & (Nat & Bool)))) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match pr:
    case (f2, rd): drain_rd(rd, f2, dir, keys, cs, skip, idx, cont)

def drain_go(fuel: Nat, f: File, +dir: String, +keys: String, cs: S.Snapshot, +skip: Nat, +idx: Nat) -> IO(File & (S.Snapshot & (Nat & Bool))):
  match fuel:
    case 0n: IO.pure(File & (S.Snapshot & (Nat & Bool)), (f, (cs, (idx, True{}))))
    case 1n+p:
      do IO<File & (S.Snapshot & (Nat & Bool))>:
        pr : File & Result<&1, &1, U32 & String, String> <- N.read_record(f)
        drain_rd_pair(pr, dir, keys, cs, skip, idx, fx => cx => drain_go(p, fx, dir, keys, cx, skip, 1n+idx))

def drain_fin(p: File & (S.Snapshot & (Nat & Bool)), sz: Nat) -> IO(InboxState):
  match p:
    case (f2, (cs2, (n2, clean))):
      do IO<InboxState>:
        File.close(f2)
        return InbState{cs2, n2, Bool.pick(Nat, clean, sz, 0n)}

def drain_opened(r: Result<&1, &1, U32 & String, File>, dir: String, keys: String, cs: S.Snapshot, done: Nat, +sz: Nat) -> IO(InboxState):
  match r:
    case Fail{_}: IO.pure(InboxState, InbState{cs, done, 0n})
    case Done{f}:
      do IO<InboxState>:
        res : File & (S.Snapshot & (Nat & Bool)) <- drain_go(1n+sz, f, dir, keys, cs, done, 0n)
        drain_fin(res, sz)

def drain_if_changed(same: Bool, +dir: String, keys: String, cs: S.Snapshot, done: Nat, +last_sz: Nat, sz: Nat) -> IO(InboxState):
  match same:
    case True{}: IO.pure(InboxState, InbState{cs, done, last_sz})
    case False{}:
      do IO<InboxState>:
        r : Result<&1, &1, U32 & String, File> <- File.open(dir ++ "/inbox", "r")
        drain_opened(r, dir, keys, cs, done, sz)

def drain_inbox(+dir: String, keys: String, st: InboxState) -> IO(InboxState):
  match st:
    case InbState{cs, done, +last_sz}:
      do IO<InboxState>:
        +sz : Nat <- IO.try(Nat, N.size_or_missing(dir ++ "/inbox"))
        drain_if_changed(Nat.is_eq(sz, last_sz), dir, keys, cs, done, last_sz, sz)
