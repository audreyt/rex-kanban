# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/hold/kernel.bend as Hold
import ./escape.bend as E
import ./scan.bend as Sc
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
import ./sha256.bend as S256
import ./webauthn_sig.bend as WS
import ./hold_target.bend as Target
import ./writer_receipt.bend as WR

# Thin inbox reader & idempotent ledger committer.
# Every event gets its timestamp from kanban's own clock at commit time; inbox timestamps are ignored.
# Every signed request passes through one unified admission check (`Hold.sig_disposition`).

def commit_if(ok: Bool, acc: F.FoldAcc) -> IO(S.Snapshot):
  match ok:
    case True{}: IO.pure(S.Snapshot, S.Snap{acc, False{}})
    case False{}: IO.die(S.Snapshot, 1, "kanban: ledger append failed; inbox not acknowledged")

def append_checked(ok: Bool, +dir: String, after: F.FoldAcc, payload: String) -> IO(S.Snapshot):
  match ok:
    case False{}: IO.die(S.Snapshot, 1, "kanban: ledger event made no progress; writer stopped")
    case True{}:
      do IO<S.Snapshot>:
        r : Result<&1, &1, U32 & String, File> <- N.open_sink(dir ++ "/ledger", dir ++ "/inbox")
        written : Bool <- IS.append_opened(r, payload)
        commit_if(written, after)

def commit_event(dir: String, cs: S.Snapshot, +ev: C.LedgerEvent) -> IO(S.Snapshot):
  match cs:
    case S.Snap{+acc, partial}:
      +id = WR.bound(ev, WR.position(acc))
      +ln = C.format_line(WR.with_receipt(ev, id))
      +after = F.fold_line_48(acc, ln)
      fresh = Bool.and(Bool.not(F.recorded(acc, id)), F.recorded(after, id))
      took = Bool.or(Bool.not(String.starts_with(id, "wr_")), Target.progressed(F.fold_app(after), ev))
      payload = Bool.pick(String, partial, "!truncated\n" ++ ln ++ "\n", ln ++ "\n")
      append_checked(Bool.and(fresh, took), dir, after, payload)

def key_kind_of(is_pk: Bool) -> Hold.KeyKind:
  match is_pk:
    case True{}: Hold.KeyPasskey{}
    case False{}: Hold.KeySsh{}

def is_cli_fmt(fmt: Hold.SigFormat) -> Bool:
  match fmt:
    case Hold.FmtCli{}: True{}
    case Hold.FmtWeb{}: False{}

def sig_mode_of_fmt(fmt: Hold.SigFormat) -> U32:
  match fmt:
    case Hold.FmtCli{}: 0
    case Hold.FmtWeb{}: 1

def maybe_cleanup_cli_sig(do_rm: Bool, dir: String, +path: String) -> IO(Unit):
  match do_rm:
    case False{}: IO.pure(Unit, Unit{})
    case True{}:
      Bool.pick(IO(Unit), IS.starts_with("sigs/", path), IS.rm_file(dir ++ "/" ++ path), IO.pure(Unit, Unit{}))

def sig_read_opt(r: Result<&1, &1, U32 & String, String>) -> Maybe<&2, String>:
  match r:
    case Done{pem}: Some{pem}
    case Fail{_}: None{}

def res_u32_one(r: Result<&1, &1, U32 & String, U32>) -> Bool:
  match r:
    case Done{v}: U32.is_eq(v, 1)
    case Fail{_}: False{}

def verify_after_policy(pol_ok: Bool, +fmt: Hold.SigFormat,
  +dir: String, keys: String, +path: String, pem: String,
  op: Hold.SigOp, key: Hold.KeyKind, server_nonce: Bool,
  op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat, ctx_sha: String,
  req_delay: Nat, +text: String) -> IO(D.Check):
  match pol_ok:
    case False{}:
      do IO<D.Check>:
        maybe_cleanup_cli_sig(is_cli_fmt(fmt), dir, path)
        return D.decide_signed_check(op, fmt, key, server_nonce, False{}, False{}, op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)
    case True{}:
      do IO<D.Check>:
        ok : Bool <- IU.verify_ssh_sig_pem(dir, keys, pem, text)
        maybe_cleanup_cli_sig(is_cli_fmt(fmt), dir, path)
        return D.decide_signed_check(op, fmt, key, server_nonce, True{}, ok, op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)

def verify_after_disp(disp: Hold.SigDisposition, is_pk: Bool, +fmt: Hold.SigFormat,
  +dir: String, keys: String, +path: String, +pem: String, origin: String,
  op: Hold.SigOp, +key: Hold.KeyKind, server_nonce: Bool,
  op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat, ctx_sha: String,
  req_delay: Nat, +text: String) -> IO(D.Check):
  match disp:
    case Hold.DispRefuse{}:
      do IO<D.Check>:
        maybe_cleanup_cli_sig(is_cli_fmt(fmt), dir, path)
        return D.decide_signed_check(op, fmt, key, server_nonce, False{}, False{}, op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)
    case _:
      verify_after_policy(Bool.pick(Bool, is_pk, WS.check_sig_pem(pem, origin), True{}), fmt,
        dir, keys, path, pem, op, key, server_nonce, op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)

def verify_classified(mk: Maybe<&2, Bool>, +fmt: Hold.SigFormat, owner_chan: Bool,
  +dir: String, keys: String, +path: String, pem: String, +eid: String, expires: Nat,
  +op: Hold.SigOp, op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat, ctx_sha: String, text: String) -> IO(D.Check):
  match mk:
    case None{}:
      do IO<D.Check>:
        maybe_cleanup_cli_sig(is_cli_fmt(fmt), dir, path)
        return D.Refused{"bad_signature"}
    case Some{+is_pk}:
      +key = key_kind_of(is_pk)
      do IO<D.Check>:
        ma : Maybe<&2, String> <- IS.read_file_str(dir ++ "/web/active-origin", 512)
        +origin : String = WS.active_origin_only(ma)
        wa_r : Result<&1, &1, U32 & String, U32> <- N.web_server_active(dir)
        +web_active : Bool = res_u32_one(wa_r)
        ni_r : Result<&1, &1, U32 & String, String> <- N.read_issued_nonce(dir, eid)
        +issued_ok : Bool = D.issued_nonce_matches(sig_read_opt(ni_r), origin, eid, expires)
        +server_nonce : Bool = Bool.and(owner_chan, Bool.and(Bool.not(is_cli_fmt(fmt)),
          Bool.and(web_active, Bool.and(Bool.not(String.is_empty(origin)), issued_ok))))
        h_str : String <- IS.get_env_or("KANBAN_HOLD_MS", "300000")
        req_delay : Nat = IS.parse_nat_or(h_str, 300000n)
        +disp : Hold.SigDisposition = Hold.sig_disposition(op, fmt, key, server_nonce)
        verify_after_disp(disp, is_pk, fmt, dir, keys, path, pem, origin, op, key, server_nonce,
          op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)

def verify_sig_pem_m(mp: Maybe<&2, String>, fmt: Hold.SigFormat, owner_chan: Bool,
  dir: String, keys: String, path: String, eid: String, expires: Nat,
  op: Hold.SigOp, op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat, ctx_sha: String, text: String) -> IO(D.Check):
  match mp:
    case None{}: IO.pure(D.Check, D.Refused{"bad_signature"})
    case Some{+pem}:
      verify_classified(WS.classify_sig_is_passkey(pem), fmt, owner_chan, dir, keys, path, pem, eid, expires,
        op, op_str, q_or_arg, seal, card_rev, ctx_sha, text)

def verify_signed_unified(owner_chan: Bool, +fmt: Hold.SigFormat, op: Hold.SigOp, op_str: String,
  +dir: String, keys: String, +path: String, eid: String, expires: Nat,
  q_or_arg: Nat, seal: Nat, card_rev: Nat, ctx_sha: String, text: String) -> IO(D.Check):
  do IO<D.Check>:
    rp : Result<&1, &1, U32 & String, String> <- N.read_sig_safe(dir, path, sig_mode_of_fmt(fmt))
    verify_sig_pem_m(sig_read_opt(rp), fmt, owner_chan, dir, keys, path, eid, expires,
      op, op_str, q_or_arg, seal, card_rev, ctx_sha, text)

type CtxInfo is Data:
  CtxInfo{sha: String, lines: Nat, text: String, valid: Bool}

def count_lines_go(s: String, +acc: Nat, has_part: Bool) -> Nat:
  match s:
    case SNil{}: Bool.pick(Nat, has_part, 1n+acc, acc)
    case SCon{Chr{c}, t}:
      +is_nl = U32.is_eq(c, 10)
      count_lines_go(t, Bool.pick(Nat, is_nl, 1n+acc, acc), Bool.not(is_nl))

def count_lines(s: String) -> Nat:
  count_lines_go(s, 0n, False{})

def ctx_info_m(m: Maybe<&2, String>) -> CtxInfo:
  match m:
    case None{}: CtxInfo{"", 0n, "", False{}}
    case Some{+txt}: CtxInfo{S256.sha256_hex(txt), count_lines(txt), txt, True{}}

def read_ctx_info_opened(r: Result<&1, &1, U32 & String, String>) -> IO(CtxInfo):
  match r:
    case Fail{(2, _)}: IO.pure(CtxInfo, CtxInfo{"none", 0n, "", True{}})
    case Fail{_}: IO.pure(CtxInfo, CtxInfo{"", 0n, "", False{}})
    case Done{body}: IO.pure(CtxInfo, ctx_info_m(Some{body}))

def read_context_info(dir: String, key: String) -> IO(CtxInfo):
  do IO<CtxInfo>:
    r : Result<&1, &1, U32 & String, String> <- N.open_context(dir, key)
    read_ctx_info_opened(r)

def ctx_sha_of_info(ci: CtxInfo) -> Maybe<&2, String>:
  match ci:
    case CtxInfo{sha, _, _, True{}}: Some{sha}
    case CtxInfo{_, _, _, False{}}: None{}

def read_context_sha(dir: String, key: String) -> IO(Maybe<&2, String>):
  do IO<Maybe<&2, String>>:
    ci : CtxInfo <- read_context_info(dir, key)
    return ctx_sha_of_info(ci)

def job_rev_of(mj: Maybe<&2, M.JobRec>) -> Nat:
  match mj:
    case None{}: 0n
    case Some{M.JobRec{_, _, _, _, _, _, _, rev, _}}: rev

def q_qid_of(q: M.QRec) -> Nat:
  match q:
    case M.QRec{qid, _, _, _, _, _, _, _, _, _, _, _, _, _, _}: qid

def op_of_choice(ch: String) -> Hold.SigOp:
  Bool.pick(Hold.SigOp, String.eq(ch, "yes"), Hold.OpYes{}, Hold.OpNo{})

def verify_view_ctx(mc: CtxInfo, owner_chan: Bool, fmt: Hold.SigFormat, dir: String, bid: String, keys: String, path: String, +q: M.QRec, +ch: String, +mj: Maybe<&2, M.JobRec>, +eid: String, +nonce: String, +expires: Nat, seal: Nat) -> IO(D.Check):
  match mc:
    case CtxInfo{_, _, _, False{}}: IO.pure(D.Check, D.Refused{"bad_context"})
    case CtxInfo{+ctx_sha, _, body, True{}}:
      text = ST.approval(bid, q, ch, ST.card_snap_of(mj, ctx_sha), body, nonce, expires)
      verify_signed_unified(owner_chan, fmt, op_of_choice(ch), "answer", dir, keys, path, eid, expires,
        q_qid_of(q), seal, job_rev_of(mj), ctx_sha, text)

def check_answer_cli_ch(ok: Bool, owner_chan: Bool, +dir: String, bid: String, keys: String, path: String, eid: String, q: M.QRec, ch: String, mj: Maybe<&2, M.JobRec>, jk: String, seal: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"invalid_choice"})
    case True{}:
      do IO<D.Check>:
        mc : CtxInfo <- read_context_info(dir, jk)
        verify_view_ctx(mc, owner_chan, Hold.FmtCli{}, dir, bid, keys, path, q, ch, mj, eid, "", 0n, seal)

def check_answer_cli(owner_chan: Bool, dir: String, bid: String, m: Maybe<&2, M.QRec>, jobs: +Map<&2, M.JobRec>, keys: String, path: String, eid: String, +ch: String) -> IO(D.Check):
  match m:
    case None{}: IO.pure(D.Check, D.Refused{"unknown_question"})
    case Some{+q}:
      match q:
        case M.QRec{_, _, seal, _, +jk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}:
          check_answer_cli_ch(Bool.or(String.eq(ch, "yes"), String.eq(ch, "no")),
            owner_chan, dir, bid, keys, path, eid, q, ch, M.get_job(jobs, jk), jk, seal)
        case _: IO.pure(D.Check, D.Refused{"question_not_open"})

def check_answer_bound_rev(ok: Bool, owner_chan: Bool, +dir: String, bid: String, keys: String, path: String, q: M.QRec, ch: String, mj: Maybe<&2, M.JobRec>, jk: String, +nonce: String, expires: Nat, seal: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"card_changed"})
    case True{}:
      do IO<D.Check>:
        mc : CtxInfo <- read_context_info(dir, jk)
        verify_view_ctx(mc, owner_chan, Hold.FmtWeb{}, dir, bid, keys, path, q, ch, mj, nonce, nonce, expires, seal)

def check_answer_bound_ch(ok: Bool, owner_chan: Bool, dir: String, bid: String, keys: String, path: String, q: M.QRec, ch: String, +mj: Maybe<&2, M.JobRec>, jk: String, req_rev: Nat, nonce: String, expires: Nat, seal: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"invalid_choice"})
    case True{}:
      check_answer_bound_rev(Nat.is_eq(req_rev, job_rev_of(mj)), owner_chan, dir, bid, keys, path, q, ch, mj, jk, nonce, expires, seal)

def check_answer_bound_exp(in_time: Bool, owner_chan: Bool, dir: String, bid: String, m: Maybe<&2, M.QRec>, jobs: +Map<&2, M.JobRec>, keys: String, path: String, +ch: String, req_rev: Nat, nonce: String, expires: Nat) -> IO(D.Check):
  match in_time:
    case False{}: IO.pure(D.Check, D.Refused{"expired"})
    case True{}:
      match m:
        case None{}: IO.pure(D.Check, D.Refused{"unknown_question"})
        case Some{+q}:
          match q:
            case M.QRec{_, _, seal, _, +jk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}:
              check_answer_bound_ch(Bool.or(String.eq(ch, "yes"), String.eq(ch, "no")),
                owner_chan, dir, bid, keys, path, q, ch, M.get_job(jobs, jk), jk, req_rev, nonce, expires, seal)
            case _: IO.pure(D.Check, D.Refused{"question_not_open"})

def check_resume(ok: Bool, owner_chan: Bool, fmt: Hold.SigFormat, dir: String, bid: String, keys: String, path: String, eid: String, +sl: Nat, nonce: String, +expires: Nat) -> IO(D.Check):
  match ok:
    case False{}: IO.pure(D.Check, D.Refused{"not_stopped_or_stale_stop"})
    case True{}:
      verify_signed_unified(owner_chan, fmt, Hold.OpResume{}, "resume", dir, keys, path, eid, expires,
        sl, sl, 0n, "resume", ST.sign_text_resume(bid, sl, nonce, expires))

def check_exp_or(in_time: Bool, next: Unit -> IO(D.Check)) -> IO(D.Check):
  match in_time:
    case False{}: IO.pure(D.Check, D.Refused{"expired"})
    case True{}: next(Unit{})

def check_signed_with_bid(has_bid: Bool, owner_chan: Bool, dir: String, sr: IG.SignedReq, app: M.AppState, keys: String, +now: Nat) -> IO(D.Check):
  match has_bid:
    case False{}: IO.pure(D.Check, D.Refused{"no_board_id"})
    case True{}:
      match sr app:
        case IG.SrAnswer{eid, qid, ch, sp} M.AppState{_, M.CMeta{_, _, _, _, bid, _}, jobs, _, qs, _, _, _}:
          check_answer_cli(owner_chan, dir, bid, M.q_find(qs, qid), jobs, keys, sp, eid, ch)
        case IG.SrAnswerBound{eid, qid, req_rev, +exp, ch, sp} M.AppState{_, M.CMeta{_, _, _, _, bid, _}, jobs, _, qs, _, _, _}:
          check_answer_bound_exp(Nat.is_lt(now, exp), owner_chan, dir, bid, M.q_find(qs, qid), jobs, keys, sp, ch, req_rev, eid, exp)
        case IG.SrRenew{eid, +sun, sp} M.AppState{core, M.CMeta{_, _, +seq, _, bid, _}, _, _, _, _, _, _}:
          verify_signed_unified(owner_chan, Hold.FmtCli{}, Hold.OpRenew{}, "renew", dir, keys, sp, eid, 0n,
            sun, 0n, seq, "renew", ST.sign_text_renew(bid, seq, M.core_sunset(core), sun, "", 0n))
        case IG.SrRenewBound{+eid, +sun, +exp, sp} M.AppState{core, M.CMeta{_, _, +seq, _, bid, _}, _, _, _, _, _, _}:
          check_exp_or(Nat.is_lt(now, exp), _ =>
            verify_signed_unified(owner_chan, Hold.FmtWeb{}, Hold.OpRenew{}, "renew", dir, keys, sp, eid, exp,
              sun, 0n, seq, "renew", ST.sign_text_renew(bid, seq, M.core_sunset(core), sun, eid, exp)))
        case IG.SrResume{eid, asked, sp} M.AppState{core, M.CMeta{_, +sl, _, _, bid, _}, _, _, _, _, _, _}:
          check_resume(Bool.and(M.core_stopped(core), Bool.and(Nat.is_lt(0n, sl), Nat.is_eq(asked, sl))),
            owner_chan, Hold.FmtCli{}, dir, bid, keys, sp, eid, sl, "", 0n)
        case IG.SrResumeBound{+eid, asked, +exp, sp} M.AppState{core, M.CMeta{_, +sl, _, _, bid, _}, _, _, _, _, _, _}:
          check_exp_or(Nat.is_lt(now, exp), _ =>
            check_resume(Bool.and(M.core_stopped(core), Bool.and(Nat.is_lt(0n, sl), Nat.is_eq(asked, sl))),
              owner_chan, Hold.FmtWeb{}, dir, bid, keys, sp, eid, sl, eid, exp))
        case IG.SrClockReset{eid, +target, sp} M.AppState{_, M.CMeta{la, _, _, +seq, bid, _}, _, _, _, _, _, _}:
          verify_signed_unified(owner_chan, Hold.FmtCli{}, Hold.OpClockReset{}, "reset-clock", dir, keys, sp, eid, 0n,
            target, 0n, seq, "reset-clock", ST.sign_text_clock_reset(bid, seq, la, target, "", 0n))
        case IG.SrClockResetBound{+eid, +target, +exp, sp} M.AppState{_, M.CMeta{la, _, _, +seq, bid, _}, _, _, _, _, _, _}:
          check_exp_or(Nat.is_lt(now, exp), _ =>
            verify_signed_unified(owner_chan, Hold.FmtWeb{}, Hold.OpClockReset{}, "reset-clock", dir, keys, sp, eid, exp,
              target, 0n, seq, "reset-clock", ST.sign_text_clock_reset(bid, seq, la, target, eid, exp)))

def board_id_of_app(app: M.AppState) -> String:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, bid, _}, _, _, _, _, _, _}: bid

def check_request(owner_chan: Bool, dir: String, req: D.Request, +app: M.AppState, keys: String, now: Nat) -> IO(D.Check):
  match req:
    case D.Normal{_}: IO.pure(D.Check, D.Valid{0n})
    case D.Ack{_,_,_}: IO.pure(D.Check, D.Valid{0n})
    case D.Card{_}: IO.pure(D.Check, D.Valid{0n})
    case D.Signed{sr}: check_signed_with_bid(Bool.not(String.is_empty(board_id_of_app(app))), owner_chan, dir, sr, app, keys, now)

def process_pending(owner_chan: Bool, boot_mode: Bool, m: Maybe<&2, D.Request>, +dir: String, keys: String, +cs: S.Snapshot) -> IO(S.Snapshot):
  match boot_mode m cs:
    case _ None{} s: IO.pure(S.Snapshot, s)
    case True{} Some{+req} S.Snap{+acc, _}:
      do IO<S.Snapshot>:
        now : Nat <- IS.wall_now_ms()
        commit_event(dir, cs, D.boot_outcome(req, now, F.fold_app(acc)))
    case False{} Some{+req} S.Snap{+acc, _}:
      do IO<S.Snapshot>:
        +now : Nat <- IS.wall_now_ms()
        ok : D.Check <- check_request(owner_chan, dir, req, F.fold_app(acc), keys, now)
        commit_event(dir, cs, Target.admit(F.fold_app(acc), D.outcome(req, now, ok, F.fold_app(acc))))

def process_inbox_line(owner_chan: Bool, boot_mode: Bool, dir: String, keys: String, +cs: S.Snapshot, line: String) -> IO(S.Snapshot):
  match owner_chan cs:
    case False{} S.Snap{acc, _}: process_pending(False{}, boot_mode, D.pending_48(line, acc), dir, keys, cs)
    case True{} S.Snap{acc, _}: process_pending(True{}, boot_mode, D.pending_owner_48(line, acc), dir, keys, cs)

# Byte-offset, inode, and consumed-prefix SHA-256 tracking for inbox tamper detection.
type InboxTrack is Data:
  ITrack{dev_ino: String, offset: Nat, mtime: String, prefix_sha: String, tampered: Bool}

def empty_track() -> InboxTrack:
  ITrack{"", 0n, "", "", False{}}

type InboxState is Data:
  InbState{cs: S.Snapshot, agent: InboxTrack, owner: InboxTrack}

type DrainOut is Data:
  DOut{cs: S.Snapshot, track: InboxTrack}

type InspectRes is Data:
  InspMissing{}
  InspInvalid{}
  InspOk{dev_ino: String, size: Nat, mtime: String, sha: String}

def parse_insp_3(di: String, sz_s: String, sp: E.SplitRes) -> InspectRes:
  match sp:
    case E.SpNone{}: InspInvalid{}
    case E.SpOk{mt, sha}: InspOk{di, IS.parse_nat_or(sz_s, 0n), mt, sha}

def parse_insp_2(di: String, sp: E.SplitRes) -> InspectRes:
  match sp:
    case E.SpNone{}: InspInvalid{}
    case E.SpOk{sz_s, s3}: parse_insp_3(di, sz_s, Sc.field(s3))

def parse_insp_1(sp: E.SplitRes) -> InspectRes:
  match sp:
    case E.SpNone{}: InspInvalid{}
    case E.SpOk{di, s2}: parse_insp_2(di, Sc.field(s2))

def parse_insp_head(sp: E.SplitRes) -> InspectRes:
  match sp:
    case E.SpNone{}: InspInvalid{}
    case E.SpOk{tag, rest}:
      Bool.pick(InspectRes, String.eq(tag, "ok"), parse_insp_1(Sc.field(rest)), InspInvalid{})

def parse_inspect(+raw: String) -> InspectRes:
  Bool.pick(InspectRes, String.eq(raw, "missing"), InspMissing{},
    Bool.pick(InspectRes, String.eq(raw, "invalid"), InspInvalid{}, parse_insp_head(Sc.field(raw))))

def inspect_file(path: String, prefix_len: Nat) -> IO(InspectRes):
  do IO<InspectRes>:
    r : Result<&1, &1, U32 & String, String> <- N.inbox_inspect(path, prefix_len)
    return parse_inspect(IS.res_str_or(r, "invalid"))

def record_inbox_tamper(+dir: String, cs: S.Snapshot, tr: InboxTrack) -> IO(DrainOut):
  match tr:
    case ITrack{di, off, mt, sha, _}:
      do IO<DrainOut>:
        +now : Nat <- IS.wall_now_ms()
        eid1 : String <- IS.writer_id()
        eid2 : String <- IS.writer_id()
        cs1 : S.Snapshot <- commit_event(dir, cs, C.EvReject{now, eid1, "inbox_tampered"})
        cs2 : S.Snapshot <- commit_event(dir, cs1, C.EvStop{now, eid2})
        Result<&1, &1, U32 & String, U32> <- N.notify_user("rex-kanban: SECURITY ALERT", "inbox was truncated or rewritten; board stopped.")
        return DOut{cs2, ITrack{di, off, mt, sha, True{}}}

def drain_pos_pair(pr: File & Result<&1, &1, U32 & String, Nat>, owner_chan: Bool, boot_mode: Bool, dir: String, keys: String, cs: S.Snapshot, ln: String,
  cont: File -> S.Snapshot -> Nat -> IO(File & (S.Snapshot & Nat))) -> IO(File & (S.Snapshot & Nat)):
  match pr:
    case (f2, rpos):
      do IO<File & (S.Snapshot & Nat)>:
        pos_after : Nat <- IO.pass(Nat, rpos)
        cs2 : S.Snapshot <- process_inbox_line(owner_chan, boot_mode, dir, keys, cs, IS.strip_nl(ln))
        cont(f2, cs2, pos_after)

def drain_step_nl(owner_chan: Bool, boot_mode: Bool, has_nl: Bool, f: File, dir: String, keys: String, cs: S.Snapshot, ln: String,
  pos_before: Nat, cont: File -> S.Snapshot -> Nat -> IO(File & (S.Snapshot & Nat))) -> IO(File & (S.Snapshot & Nat)):
  match has_nl:
    case False{}: IO.pure(File & (S.Snapshot & Nat), (f, (cs, pos_before)))
    case True{}:
      do IO<File & (S.Snapshot & Nat)>:
        pr : File & Result<&1, &1, U32 & String, Nat> <- N.read_position(f)
        drain_pos_pair(pr, owner_chan, boot_mode, dir, keys, cs, ln, cont)

def drain_step_ne(owner_chan: Bool, boot_mode: Bool, empty: Bool, f: File, dir: String, keys: String, cs: S.Snapshot, +ln: String,
  pos_before: Nat, cont: File -> S.Snapshot -> Nat -> IO(File & (S.Snapshot & Nat))) -> IO(File & (S.Snapshot & Nat)):
  match empty:
    case True{}: IO.pure(File & (S.Snapshot & Nat), (f, (cs, pos_before)))
    case False{}: drain_step_nl(owner_chan, boot_mode, IS.has_nl(ln), f, dir, keys, cs, ln, pos_before, cont)

def reject_once(seen: Bool, dir: String, cs: S.Snapshot, id: String) -> IO(S.Snapshot):
  match seen:
    case True{}: IO.pure(S.Snapshot,cs)
    case False{}:
      do IO<S.Snapshot>:
        now : Nat <- IS.wall_now_ms()
        commit_event(dir,cs,C.EvReject{now,id,"oversize"})

def reject_at(owner_chan: Bool, dir: String, +cs: S.Snapshot, pos: Nat) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc,_}:
      +id = Bool.pick(String,owner_chan,"hs_oversize_web_","hs_oversize_inbox_") ++ E.show_nat(pos)
      reject_once(F.recorded(acc,id),dir,cs,id)

def drain_rd(+owner_chan: Bool, +boot_mode: Bool, rd: Result<&1, &1, U32 & String, String>, f: File, +dir: String, keys: String, cs: S.Snapshot,
  pos_before: Nat, cont: File -> S.Snapshot -> Nat -> IO(File & (S.Snapshot & Nat))) -> IO(File & (S.Snapshot & Nat)):
  match rd:
    case Fail{(7001,_)}:
      do IO<File & (S.Snapshot & Nat)>:
        after : S.Snapshot <- reject_at(owner_chan,dir,cs,pos_before)
        pos : File & Result<&1, &1, U32 & String, Nat> <- N.read_position(f)
        drain_pos_pair(pos,owner_chan,boot_mode,dir,keys,after,"\n",cont)
    case Fail{(code, msg)}: IO.die(File & (S.Snapshot & Nat), code, msg)
    case Done{+ln}: drain_step_ne(owner_chan, boot_mode, String.is_empty(ln), f, dir, keys, cs, ln, pos_before, cont)

def drain_rd_pair(pr: File & Result<&1, &1, U32 & String, String>, owner_chan: Bool, boot_mode: Bool, dir: String, keys: String, cs: S.Snapshot,
  cur_pos: Nat, cont: File -> S.Snapshot -> Nat -> IO(File & (S.Snapshot & Nat))) -> IO(File & (S.Snapshot & Nat)):
  match pr:
    case (f2, rd): drain_rd(owner_chan, boot_mode, rd, f2, dir, keys, cs, cur_pos, cont)

def drain_go(+owner_chan: Bool, +boot_mode: Bool, fuel: Nat, f: File, +dir: String, +keys: String, cs: S.Snapshot, +cur_pos: Nat) -> IO(File & (S.Snapshot & Nat)):
  match fuel:
    case 0n: IO.pure(File & (S.Snapshot & Nat), (f, (cs, cur_pos)))
    case 1n+p:
      do IO<File & (S.Snapshot & Nat)>:
        pr : File & Result<&1, &1, U32 & String, String> <- N.read_incoming(f)
        drain_rd_pair(pr, owner_chan, boot_mode, dir, keys, cs, cur_pos, fx => cx => px => drain_go(owner_chan, boot_mode, p, fx, dir, keys, cx, px))

def track_from_inspect(ir: InspectRes, off: Nat, fallback: InboxTrack) -> InboxTrack:
  match ir:
    case InspOk{di, _, mt, sha}: ITrack{di, off, mt, sha, False{}}
    case _: fallback

def drain_fin_2(f2: File, rest: S.Snapshot & Nat, path: String, fallback: InboxTrack) -> IO(DrainOut):
  match rest:
    case (cs2, +new_off):
      do IO<DrainOut>:
        File.close(f2)
        ir2 : InspectRes <- inspect_file(path, new_off)
        return DOut{cs2, track_from_inspect(ir2, new_off, fallback)}

def drain_fin(p: File & (S.Snapshot & Nat), path: String, fallback: InboxTrack) -> IO(DrainOut):
  match p:
    case (f2, rest): drain_fin_2(f2, rest, path, fallback)

def drain_opened(owner_chan: Bool, boot_mode: Bool, r: Result<&1, &1, U32 & String, File>, path: String, dir: String, keys: String, cs: S.Snapshot, +off: Nat, +sz: Nat, fallback: InboxTrack) -> IO(DrainOut):
  match r:
    case Fail{_}: IO.pure(DrainOut, DOut{cs, fallback})
    case Done{f}:
      do IO<DrainOut>:
        res : File & (S.Snapshot & Nat) <- drain_go(owner_chan, boot_mode, 1n+Nat.sub(sz, off), f, dir, keys, cs, off)
        drain_fin(res, path, fallback)

def drain_read_delta(owner_chan: Bool, boot_mode: Bool, +path: String, dir: String, keys: String, cs: S.Snapshot, +off: Nat, sz: Nat, fallback: InboxTrack) -> IO(DrainOut):
  do IO<DrainOut>:
    r : Result<&1, &1, U32 & String, File> <- N.open_at_offset(path, off)
    drain_opened(owner_chan, boot_mode, r, path, dir, keys, cs, off, sz, fallback)

def drain_maybe_tamper(is_tamper: Bool, dir: String, cs: S.Snapshot, tr: InboxTrack) -> IO(DrainOut):
  match is_tamper:
    case True{}: record_inbox_tamper(dir, cs, tr)
    case False{}: IO.pure(DrainOut, DOut{cs, tr})

def drain_from_sz(shrunk: Bool, owner_chan: Bool, boot_mode: Bool, +path: String, dir: String, keys: String, cs: S.Snapshot, +off: Nat, +di: String, +sz: Nat, +mt: String, +sha: String) -> IO(DrainOut):
  match shrunk:
    case True{}: drain_read_delta(owner_chan, boot_mode, path, dir, keys, cs, 0n, sz, ITrack{di, 0n, mt, "", False{}})
    case False{}: drain_read_delta(owner_chan, boot_mode, path, dir, keys, cs, off, sz, ITrack{di, off, mt, sha, False{}})

def drain_tamper_or_read(is_tamper: Bool, owner_chan: Bool, boot_mode: Bool, +path: String, dir: String, keys: String, cs: S.Snapshot, tr: InboxTrack,
  +off: Nat, +di: String, +sz: Nat, +mt: String, +sha: String) -> IO(DrainOut):
  match is_tamper:
    case True{}: record_inbox_tamper(dir, cs, tr)
    case False{}: drain_from_sz(Nat.is_lt(sz, off), owner_chan, boot_mode, path, dir, keys, cs, off, di, sz, mt, sha)

def drain_unchanged_or(unchanged: Bool, +owner_chan: Bool, +boot_mode: Bool, +path: String, dir: String, keys: String, cs: S.Snapshot, tr: InboxTrack,
  old_di: String, +off: Nat, old_sha: String, +di: String, +sz: Nat, +mt: String, +sha: String) -> IO(DrainOut):
  match unchanged:
    case True{}: IO.pure(DrainOut, DOut{cs, tr})
    case False{}:
      +tamper_check = Bool.and(Bool.not(owner_chan), Bool.and(Bool.not(boot_mode), Nat.is_lt(0n, off)))
      +prefix_ok = Bool.and(String.eq(di, old_di), Bool.and(Nat.is_le(off, sz), String.eq(sha, old_sha)))
      drain_tamper_or_read(Bool.and(tamper_check, Bool.not(prefix_ok)), owner_chan, boot_mode, path, dir, keys, cs, tr, off, di, sz, mt, sha)

def drain_after_inspect(+owner_chan: Bool, +boot_mode: Bool, ir: InspectRes, +path: String, dir: String, keys: String, cs: S.Snapshot, +tr: InboxTrack) -> IO(DrainOut):
  match ir tr:
    case _ ITrack{_, _, _, _, True{}}: IO.pure(DrainOut, DOut{cs, tr})
    case InspMissing{} ITrack{_, +off, _, _, False{}}:
      drain_maybe_tamper(Bool.and(Bool.not(owner_chan), Bool.and(Bool.not(boot_mode), Nat.is_lt(0n, off))), dir, cs, tr)
    case InspInvalid{} ITrack{_, _, _, _, False{}}:
      drain_maybe_tamper(Bool.and(Bool.not(owner_chan), Bool.not(boot_mode)), dir, cs, tr)
    case InspOk{+di, +sz, +mt, +sha} ITrack{+old_di, +off, +old_mt, +old_sha, False{}}:
      +has_prev = Bool.not(String.is_empty(old_di))
      +unchanged = Bool.and(Bool.not(boot_mode), Bool.and(has_prev,
        Bool.and(String.eq(di, old_di), Bool.and(Nat.is_eq(sz, off), String.eq(mt, old_mt)))))
      drain_unchanged_or(unchanged, owner_chan, boot_mode, path, dir, keys, cs, tr, old_di, off, old_sha, di, sz, mt, sha)

def drain_file(owner_chan: Bool, boot_mode: Bool, +path: String, dir: String, keys: String, cs: S.Snapshot, +tr: InboxTrack) -> IO(DrainOut):
  match tr:
    case ITrack{_, _, _, _, True{}}: IO.pure(DrainOut, DOut{cs, tr})
    case ITrack{_, +off, _, _, False{}}:
      do IO<DrainOut>:
        ir : InspectRes <- inspect_file(path, off)
        drain_after_inspect(owner_chan, boot_mode, ir, path, dir, keys, cs, tr)

def pack_drain(tr1: InboxTrack, out2: DrainOut) -> IO(InboxState):
  match out2:
    case DOut{cs2, tr2}: IO.pure(InboxState, InbState{cs2, tr1, tr2})

def drain_second(boot_mode: Bool, +dir: String, keys: String, out1: DrainOut, tr2: InboxTrack) -> IO(InboxState):
  match out1:
    case DOut{cs1, tr1}:
      do IO<InboxState>:
        out2 : DrainOut <- drain_file(True{}, boot_mode, dir ++ "/web/owner-inbox", dir, keys, cs1, tr2)
        pack_drain(tr1, out2)

def drain_inbox_mode(+boot_mode: Bool, +dir: String, +keys: String, st: InboxState) -> IO(InboxState):
  match st:
    case InbState{cs, tr1, tr2}:
      do IO<InboxState>:
        out1 : DrainOut <- drain_file(False{}, boot_mode, dir ++ "/inbox", dir, keys, cs, tr1)
        drain_second(boot_mode, dir, keys, out1, tr2)

def drain_inbox(dir: String, keys: String, st: InboxState) -> IO(InboxState):
  drain_inbox_mode(False{}, dir, keys, st)

def drain_inbox_boot(dir: String, keys: String, st: InboxState) -> IO(InboxState):
  drain_inbox_mode(True{}, dir, keys, st)
