# SPDX-License-Identifier: CC0-1.0
import Base
import ./receipts.bend as S
import ../history/kernel.bend as History
import ./fnv.bend as H
import ./fold.bend as F
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./proof_events.bend as PE
import ./proof_diff.bend as PD
import ./delivery.bend as D
import ./card_request.bend as CR
import ./inbox_gate.bend as IG
import ./model.bend as M
import ./escape.bend as E
import ./law_vocab.bend as LV
import ../rules/channel/kernel.bend as Ch
import ../flow/attention/kernel.bend as A

def take_side(+idx: S.Index, +side: Bool, +next: S.Index) ->
  {S.child(S.replace(idx, side, next), side) == next : S.Index}:
  match side:
    case False{}: {==}
    case True{}: {==}

def put_hit(+depth: Nat, +hash: U32, +idx: S.Index, +key: String) ->
  {S.has(depth, hash, S.put(depth, hash, idx, key), key) == True{} : Bool}:
  match depth:
    case 0n:
      %Equal.sym(Bool, String.eq(key, key), True{}, PD.str_eq_refl(key)) :
        {Bool.or(_, History.contains(S.keys(idx), key)) == True{} : Bool}
      {==}
    case 1n+p:
      +next = S.put(p, U32.shr(hash), S.child(idx, S.bit(hash)), key)
      %Equal.sym(S.Index, S.child(S.replace(idx, S.bit(hash), next), S.bit(hash)), next, take_side(idx, S.bit(hash), next)) :
        {S.has(p, U32.shr(hash), _, key) == True{} : Bool}
      put_hit(p, U32.shr(hash), S.child(idx, S.bit(hash)), key)

def cons_keeps(b: Bool, v: Bool, h: {v == True{} : Bool}) -> {Bool.or(b, v) == True{} : Bool}:
  match b:
    case True{}: {==}
    case False{}: h

def branch_keeps(+p: Nat, +idx: S.Index, +new: S.Index, write: Bool, lookup: Bool, +h: U32, +key: String,
  ih: {S.has(p, h, S.child(idx, write), key) == True{} : Bool} -> {S.has(p, h, new, key) == True{} : Bool},
  old: {S.has(p, h, S.child(idx, lookup), key) == True{} : Bool}) ->
  {S.has(p, h, S.child(S.replace(idx, write, new), lookup), key) == True{} : Bool}:
  match write lookup ih old:
    case False{} False{} f a: f(a)
    case True{} True{} f a: f(a)
    case False{} True{} _ a: a
    case True{} False{} _ a: a

def put_keeps(+depth: Nat, +h1: U32, +h2: U32, +idx: S.Index, +k1: String, +k2: String,
  old: {S.has(depth, h2, idx, k2) == True{} : Bool}) ->
  {S.has(depth, h2, S.put(depth, h1, idx, k1), k2) == True{} : Bool}:
  match depth old:
    case 0n a: cons_keeps(String.eq(k1, k2), History.contains(S.keys(idx), k2), a)
    case 1n+p a:
      +sub = S.child(idx, S.bit(h1))
      branch_keeps(p, idx, S.put(p, U32.shr(h1), sub, k1), S.bit(h1), S.bit(h2), U32.shr(h2), k2,
        old2 => put_keeps(p, U32.shr(h1), U32.shr(h2), sub, k1, k2, old2), a)

def parsed_hit(acc: F.FoldAcc, +ev: C.LedgerEvent) ->
  {F.recorded(F.fold_parsed(acc, Some{ev}), C.ev_eid(ev)) == True{} : Bool}:
  match acc:
    case F.FoldAcc{_, _, _, ix}: put_hit(10n, H.fnv32(C.ev_eid(ev)), ix, C.ev_eid(ev))

def parsed_keeps(+acc: F.FoldAcc, m: Maybe<&2, C.LedgerEvent>, +key: String,
  h: {F.recorded(acc, key) == True{} : Bool}) ->
  {F.recorded(F.fold_parsed(acc, m), key) == True{} : Bool}:
  match acc m h:
    case F.FoldAcc{_, _, _, _} None{} a: a
    case F.FoldAcc{_, _, _, +ix} Some{+ev} a:
      put_keeps(10n, H.fnv32(C.ev_eid(ev)), H.fnv32(key), ix, C.ev_eid(ev), key, a)

def lines_keep(xs: +List<String>, +acc: F.FoldAcc, +key: String, h: {F.recorded(acc, key) == True{} : Bool}) ->
  {F.recorded(F.fold_lines(xs, acc), key) == True{} : Bool}:
  match xs:
    case Nil{}: h
    case Con{+line, t}: lines_keep(t, F.fold_line(acc, line), key, parsed_keeps(acc, CP.parse_line(line), key, h))

def replay(+line: String, +req: D.Request, +acc: F.FoldAcc, +ev: C.LedgerEvent, +middle: +List<String>,
  parse: {D.request(line) == Some{req} : Maybe<&2, D.Request>},
  same: {C.ev_eid(ev) == D.eid(req) : String}) ->
  {D.pending(line, F.fold_lines(middle, F.fold_line(acc, C.format_line(ev)))) == None{} : Maybe<&2, D.Request>}:
  +at = F.fold_lines(middle, F.fold_parsed(acc, Some{ev}))
  known = lines_keep(middle, F.fold_parsed(acc, Some{ev}), C.ev_eid(ev), parsed_hit(acc, ev))
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {D.pending(line, F.fold_lines(middle, F.fold_parsed(acc, _))) == None{} : Maybe<&2, D.Request>}
  %Equal.sym(Maybe<&2, D.Request>, D.request(line), Some{req}, parse) :
    {D.fresh(_, at) == None{} : Maybe<&2, D.Request>}
  %same : {Bool.pick(Maybe<&2, D.Request>, F.recorded(at, _), None{}, Some{req}) == None{} : Maybe<&2, D.Request>}
  %Equal.sym(Bool, F.recorded(at, C.ev_eid(ev)), True{}, known) :
    {Bool.pick(Maybe<&2, D.Request>, _, None{}, Some{req}) == None{} : Maybe<&2, D.Request>}
  {==}


def pick_ans_eid(b: Bool, now: Nat, +e: String, q: Nat, sl: Nat) ->
  {C.ev_eid(Bool.pick(C.LedgerEvent, b, C.EvAnswer{now, e, q, sl, "no", True{}}, C.EvReject{now, e, "web_yes_requires_hold"})) == e : String}:
  match b:
    case True{}: {==}
    case False{}: {==}

def signed_eid(check: D.Check, +sr: IG.SignedReq, now: Nat) ->
  {C.ev_eid(D.signed_event(check, sr, now)) == IG.sr_eid(sr) : String}:
  match check sr:
    case D.Refused{_} _: {==}
    case D.Valid{_} IG.SrAnswer{_, _, _, _}: {==}
    case D.Valid{sl} IG.SrAnswerBound{e, q, _, _, ch, _}: pick_ans_eid(String.eq(ch, "no"), now, e, q, sl)
    case D.Valid{_} IG.SrRenew{_, _, _}: {==}
    case D.Valid{_} IG.SrRenewBound{_, _, _, _}: {==}
    case D.Valid{_} IG.SrResume{_, _, _}: {==}
    case D.Valid{_} IG.SrResumeBound{_, _, _, _}: {==}
    case D.Valid{_} IG.SrClockReset{_, _, _}: {==}
    case D.Valid{_} IG.SrClockResetBound{_, _, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrAnswer{_, _, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrAnswerBound{_, _, _, _, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrRenew{_, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrRenewBound{_, _, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrResume{_, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrResumeBound{_, _, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrClockReset{_, _, _}: {==}
    case D.ValidHeld{_, _, _, _, _, _, _} IG.SrClockResetBound{_, _, _, _}: {==}

def stamp_eid(+ev: C.LedgerEvent, now: Nat) -> {C.ev_eid(IG.stamp_ev(now, ev)) == C.ev_eid(ev) : String}:
  match ev:
    case C.EvSetup{_, e, _}: {==}
    case C.EvBoardId{_, e, _}: {==}
    case C.EvOwnerNote{_, e, _, _, _, _, _}: {==}
    case C.EvJob{_, e, _, _, _, _, _, _}: {==}
    case C.EvAsk{_, e, _, _, _, _, _, _, _, _, _}: {==}
    case C.EvReplace{_, e, _, _, _, _, _, _, _, _, _}: {==}
    case C.EvAnswer{_, e, _, _, _, _}: {==}
    case C.EvDismiss{_, e, _}: {==}
    case C.EvWithdraw{_, e, _, _}: {==}
    case C.EvSeen{_, e, _}: {==}
    case C.EvStop{_, e}: {==}
    case C.EvResume{_, e}: {==}
    case C.EvRenew{_, e, _}: {==}
    case C.EvClockReset{_, e, _}: {==}
    case C.EvReject{_, e, _}: {==}
    case C.EvPolicy{_, e, _, _, _}: {==}
    case C.EvHoldStart{_, e, _, _, _, _, _, _, _}: {==}
    case C.EvHoldShown{_, e, _, _, _, _}: {==}
    case C.EvHoldCancel{_, e, _, _}: {==}
    case C.EvHoldCommit{_, e, _}: {==}

def ack_eid(ok: Bool, now: Nat, +id: String, k: String) ->
  {C.ev_eid(D.ack_event(ok,now,id,k)) == id : String}:
  match ok:
    case True{}: {==}
    case False{}: {==}

def card_eid(why: String, +c: CR.Card, now: Nat) -> {C.ev_eid(D.card_event(c, now, why)) == CR.eid(c) : String}:
  match why c:
    case SCon{_,_} _: {==}
    case SNil{} CR.Seen{_, _, _}: {==}
    case SNil{} CR.Note{_, _, _}: {==}

def outcome_eid(+r: D.Request, now: Nat, check: D.Check, app: M.AppState) -> {C.ev_eid(D.outcome(r, now, check, app)) == D.eid(r) : String}:
  match r:
    case D.Normal{ev}: stamp_eid(ev, now)
    case D.Signed{sr}: signed_eid(check, sr, now)
    case D.Ack{id,+k,v}: ack_eid(D.accepts(v,D.revision(app,k)),now,id,k)
    case D.Card{+c}: card_eid(CR.reason(c,app),c,now)

def committed(+acc: F.FoldAcc, +ev: C.LedgerEvent, +middle: +List<String>, +key: String, same: {C.ev_eid(ev) == key : String}) ->
  {F.recorded(F.fold_lines(middle, F.fold_line(acc, C.format_line(ev))), key) == True{} : Bool}:
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {F.recorded(F.fold_lines(middle, F.fold_parsed(acc, _)), key) == True{} : Bool}
  %same : {F.recorded(F.fold_lines(middle, F.fold_parsed(acc, Some{ev})), _) == True{} : Bool}
  lines_keep(middle, F.fold_parsed(acc, Some{ev}), C.ev_eid(ev), parsed_hit(acc, ev))

def ignore_known(+r: D.Request, +acc: F.FoldAcc, h: {F.recorded(acc, D.eid(r)) == True{} : Bool}) ->
  {D.fresh(Some{r}, acc) == None{} : Maybe<&2, D.Request>}:
  %Equal.sym(Bool, F.recorded(acc, D.eid(r)), True{}, h) : {Bool.pick(Maybe<&2, D.Request>, _, None{}, Some{r}) == None{} : Maybe<&2, D.Request>}
  {==}

def next_known(+r: D.Request, +acc: F.FoldAcc, +now: Nat, +check: D.Check, +middle: +List<String>, seen: Bool,
  h: {F.recorded(acc, D.eid(r)) == seen : Bool}) ->
  {D.fresh(Some{r}, F.fold_lines(middle, D.after(Bool.pick(Maybe<&2, D.Request>, seen, None{}, Some{r}), acc, now, check))) == None{} : Maybe<&2, D.Request>}:
  match seen h:
    case True{} old: ignore_known(r, F.fold_lines(middle, acc), lines_keep(middle, acc, D.eid(r), old))
    case False{} _:
      +ev = D.outcome(r, now, check, F.fold_app(acc))
      ignore_known(r, F.fold_lines(middle, F.fold_line(acc, C.format_line(ev))), committed(acc, ev, middle, D.eid(r), outcome_eid(r, now, check, F.fold_app(acc))))

def any_request(+m: Maybe<&2, D.Request>, +acc: F.FoldAcc, now: Nat, check: D.Check, +middle: +List<String>) ->
  {D.fresh(m, F.fold_lines(middle, D.after(D.fresh(m, acc), acc, now, check))) == None{} : Maybe<&2, D.Request>}:
  match m:
    case None{}: {==}
    case Some{+r}: next_known(r, acc, now, check, middle, F.recorded(acc, D.eid(r)), {==})

def replay_state(+acc: F.FoldAcc, +ev: C.LedgerEvent, hit: {F.recorded(acc,C.ev_eid(ev)) == True{} : Bool}) ->
  {F.fold_app(F.fold_parsed(acc,Some{ev})) == F.fold_app(acc) : M.AppState}:
  match acc hit:
    case F.FoldAcc{ln,_,+app,ix} h:
      %Equal.sym(Bool, S.recorded(ix,C.ev_eid(ev)), True{}, h) :
        {F.apply_once(A.dispatch(_),app,1n+ln,ev) == app : M.AppState}
      {==}

def replay_restored(+acc: F.FoldAcc, +original: C.LedgerEvent, +middle: +List<String>, +ev: C.LedgerEvent,
  same: {C.ev_eid(original) == C.ev_eid(ev) : String}) ->
  {F.fold_app(F.fold_parsed(F.fold_lines(middle,F.fold_line(acc,C.format_line(original))),Some{ev})) ==
     F.fold_app(F.fold_lines(middle,F.fold_line(acc,C.format_line(original)))) : M.AppState}:
  replay_state(F.fold_lines(middle,F.fold_line(acc,C.format_line(original))),ev,committed(acc,original,middle,C.ev_eid(ev),same))

def read_nat_48_rejects(+s: String, bad: {E.fits_u48_str(s) == False{} : Bool}) ->
  {E.read_nat_48(s) == None{} : Maybe<&2, Nat>}:
  %Equal.sym(Bool, E.fits_u48_str(s), False{}, bad) : {E.read_nat_48_if(_, s) == None{} : Maybe<&2, Nat>}
  {==}

def read_nat_48_accepts(+s: String, ok: {E.fits_u48_str(s) == True{} : Bool}) ->
  {E.read_nat_48(s) == E.read_nat(s) : Maybe<&2, Nat>}:
  %Equal.sym(Bool, E.fits_u48_str(s), True{}, ok) : {E.read_nat_48_if(_, s) == E.read_nat(s) : Maybe<&2, Nat>}
  {==}

def boot_rejects_signed(sr: IG.SignedReq, now: Nat, app: M.AppState) ->
  {D.boot_outcome(D.Signed{sr}, now, app) == C.EvReject{now, IG.sr_eid(sr), "expired_in_queue"} : C.LedgerEvent}:
  {==}

def boot_rejects_answer(ts: Nat, eid: String, q: Nat, sl: Nat, ch: String, sg: Bool, now: Nat, app: M.AppState) ->
  {D.boot_outcome(D.Normal{C.EvAnswer{ts, eid, q, sl, ch, sg}}, now, app) == C.EvReject{now, eid, "expired_in_queue"} : C.LedgerEvent}:
  {==}

def boot_outcome_eid_b(stale: Bool, +r: D.Request, now: Nat, app: M.AppState) ->
  {C.ev_eid(Bool.pick(C.LedgerEvent, stale, C.EvReject{now, D.eid(r), "expired_in_queue"}, D.outcome(r, now, D.Valid{0n}, app))) == D.eid(r) : String}:
  match stale:
    case True{}: {==}
    case False{}: outcome_eid(r, now, D.Valid{0n}, app)

def boot_outcome_eid(+r: D.Request, now: Nat, app: M.AppState) ->
  {C.ev_eid(D.boot_outcome(r, now, app)) == D.eid(r) : String}:
  boot_outcome_eid_b(D.is_stale_on_boot(r), r, now, app)

def next_known_boot(+r: D.Request, +acc: F.FoldAcc, +now: Nat, +middle: +List<String>, seen: Bool,
  h: {F.recorded(acc, D.eid(r)) == seen : Bool}) ->
  {D.fresh(Some{r}, F.fold_lines(middle, D.after_boot(Bool.pick(Maybe<&2, D.Request>, seen, None{}, Some{r}), acc, now))) == None{} : Maybe<&2, D.Request>}:
  match seen h:
    case True{} old: ignore_known(r, F.fold_lines(middle, acc), lines_keep(middle, acc, D.eid(r), old))
    case False{} _:
      +ev = D.boot_outcome(r, now, F.fold_app(acc))
      ignore_known(r, F.fold_lines(middle, F.fold_line(acc, C.format_line(ev))), committed(acc, ev, middle, D.eid(r), boot_outcome_eid(r, now, F.fold_app(acc))))

def any_request_boot(+m: Maybe<&2, D.Request>, +acc: F.FoldAcc, now: Nat, +middle: +List<String>) ->
  {D.fresh(m, F.fold_lines(middle, D.after_boot(D.fresh(m, acc), acc, now))) == None{} : Maybe<&2, D.Request>}:
  match m:
    case None{}: {==}
    case Some{+r}: next_known_boot(r, acc, now, middle, F.recorded(acc, D.eid(r)), {==})

def board_id_keep(app: M.AppState, ln: Nat, ts: Nat, eid: String, new_bid: String,
  non_empty: {String.is_empty(LV.board_id_of(app)) == False{} : Bool}) ->
  {LV.board_id_of(F.apply_event(app, ln, C.EvBoardId{ts, eid, new_bid})) == LV.board_id_of(app) : String}:
  match app non_empty:
    case M.AppState{_, M.CMeta{_, _, _, _, +bid, _}, _, _, _, _, _, _} h:
      %Equal.sym(Bool, String.is_empty(bid), False{}, h) :
        {Bool.pick(String, _, new_bid, bid) == bid : String}
      {==}

def inbox_refuses_owner_note(now: Nat, +ts: Nat, +eid: String, +k: String, +ti: String, +par: String, +src: String, +bd: String) ->
  {IG.admit_inbox(now, C.format_line(C.EvOwnerNote{ts, eid, k, ti, par, src, bd})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvOwnerNote{ts, eid, k, ti, par, src, bd}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def admit_ans_b(b: Bool, now: Nat, eid: String, q: Nat, sl: Nat, ch: String, sg: Bool) ->
  {Bool.pick(Maybe<&2, C.LedgerEvent>, Bool.not(Ch.admits(Ch.ChAgent{}, Bool.pick(Ch.EventKind, b, Ch.EkAnswerYes{}, Ch.EkAnswerNo{}))), None{}, Some{C.EvAnswer{now, eid, q, sl, ch, sg}}) == None{} : Maybe<&2, C.LedgerEvent>}:
  match b:
    case True{}: {==}
    case False{}: {==}

def inbox_refuses_answer(now: Nat, +ts: Nat, +eid: String, +q: Nat, +sl: Nat, +ch: String, +sg: Bool) ->
  {IG.admit_inbox(now, C.format_line(C.EvAnswer{ts, eid, q, sl, ch, sg})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvAnswer{ts, eid, q, sl, ch, sg}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  admit_ans_b(Bool.or(sg, String.eq(ch, "yes")), now, eid, q, sl, ch, sg)

def inbox_refuses_seen(now: Nat, +ts: Nat, +eid: String, +jk: String) ->
  {IG.admit_inbox(now, C.format_line(C.EvSeen{ts, eid, jk})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvSeen{ts, eid, jk}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_dismiss(now: Nat, +ts: Nat, +eid: String, +q: Nat) ->
  {IG.admit_inbox(now, C.format_line(C.EvDismiss{ts, eid, q})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvDismiss{ts, eid, q}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_withdraw(now: Nat, +ts: Nat, +eid: String, +q: Nat, +r: Nat) ->
  {IG.admit_inbox(now, C.format_line(C.EvWithdraw{ts, eid, q, r})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvWithdraw{ts, eid, q, r}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_stop(now: Nat, +ts: Nat, +eid: String) ->
  {IG.admit_inbox(now, C.format_line(C.EvStop{ts, eid})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvStop{ts, eid}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_hold_start(now: Nat, +ts: Nat, +eid: String, +op: String, +q: Nat, +sl: Nat, +rev: Nat, +ctx: String, +dly: Nat, +txt: String) ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_hold_shown(now: Nat, +ts: Nat, +eid: String, +hid: String, +tty: Bool, +tot: Nat, +bot: Nat) ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldShown{ts, eid, hid, tty, tot, bot})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvHoldShown{ts, eid, hid, tty, tot, bot}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}

def inbox_refuses_hold_commit(now: Nat, +ts: Nat, +eid: String, +hid: String) ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldCommit{ts, eid, hid})) == None{} : Maybe<&2, C.LedgerEvent>}:
  +ev : C.LedgerEvent = C.EvHoldCommit{ts, eid, hid}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(ev)), Some{ev}, PE.prove_codec_roundtrip(ev)) :
    {IG.admit_parsed(now, _) == None{} : Maybe<&2, C.LedgerEvent>}
  {==}
