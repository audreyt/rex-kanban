# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ../rules/channel/kernel.bend as Ch
import ./escape.bend as E
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./model.bend as M
import ./sign_text.bend as ST
import ./inbox_gate.bend as IG
import ./fold_ops.bend as O
import ./fold.bend as F
import ./law_vocab.bend as LV
import ./proof_arith.bend as A
import ./proof_codec.bend as PC
import ./proof_ans.bend as PT

# Proofs of all Round-2 laws: untrusted inbox door, unknown-q denial,
# non-yes no-release + core-items preservation, and unambiguous signed texts.

def admit_ans_none(b: Bool, now: Nat, eid: String, q: Nat, sl: Nat, ch: String, sg: Bool) ->
  {LV.ev_is_inbox_safe(Bool.pick(Maybe<&2, C.LedgerEvent>, Bool.not(Ch.admits(Ch.ChAgent{}, Bool.pick(Ch.EventKind, b, Ch.EkAnswerYes{}, Ch.EkAnswerNo{}))), None{}, Some{C.EvAnswer{now, eid, q, sl, ch, sg}})) == True{} : Bool}:
  match b:
    case True{}: {==}
    case False{}: {==}

def admit_parsed_safe(now: Nat, mev: Maybe<&2, C.LedgerEvent>) -> {LV.ev_is_inbox_safe(IG.admit_parsed(now, mev)) == True{} : Bool}:
  match mev:
    case None{}: {==}
    case Some{ev}:
      match ev:
        case C.EvSetup{_, _, _}: {==}
        case C.EvBoardId{_, _, _}: {==}
        case C.EvOwnerNote{_, _, _, _, _, _, _}: {==}
        case C.EvJob{_, _, _, _, _, _, _, _}: {==}
        case C.EvAsk{_, _, _, _, _, _, _, _, _, _, _}: {==}
        case C.EvReplace{_, _, _, _, _, _, _, _, _, _, _}: {==}
        case C.EvAnswer{_, eid, q, sl, +ch, +sg}:
          admit_ans_none(Bool.or(sg, String.eq(ch, "yes")), now, eid, q, sl, ch, sg)
        case C.EvDismiss{_, _, _}: {==}
        case C.EvWithdraw{_, _, _, _}: {==}
        case C.EvSeen{_, _, _}: {==}
        case C.EvStop{_, _}: {==}
        case C.EvResume{_, _}: {==}
        case C.EvRenew{_, _, _}: {==}
        case C.EvClockReset{_, _, _}: {==}
        case C.EvReject{_, _, _}: {==}
        case C.EvPolicy{_, _, _, _, _}: {==}
        case C.EvHoldStart{_, _, _, _, _, _, _, _, _}: {==}
        case C.EvHoldShown{_, _, _, _, _, _}: {==}
        case C.EvHoldCancel{_, _, _, _}: {==}
        case C.EvHoldCommit{_, _, _}: {==}

def prove_inbox_safe(now: Nat, line: String) -> {LV.ev_is_inbox_safe(IG.admit_inbox(now, line)) == True{} : Bool}:
  admit_parsed_safe(now, CP.parse_line(line))

def prove_unknown_q(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  missing: {M.q_find(LV.qs_of(app), qid) == None{} : Maybe<&2, M.QRec>}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app missing:
    case M.AppState{core, _, _, _, +qs, _, _, _} hm:
      %Equal.sym(Maybe<&2, M.QRec>, M.q_find(qs, qid), None{}, hm) :
        {O.ans_released(O.try_answer_m(core, _, qid, seal, choice, signed, ts)) == False{} : Bool}
      {==}

def non_yes_m(core: K.State, mq: Maybe<&2, M.QRec>, qid: Nat, seal: Nat, +choice: String, signed: Bool, ts: Nat,
  not_yes: {String.eq(choice, "yes") == False{} : Bool}) ->
  {O.ans_released(O.try_answer_m(core, mq, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match mq:
    case None{}: {==}
    case Some{q}:
      %Equal.sym(Bool, String.eq(choice, "yes"), False{}, not_yes) :
        {O.ans_released(O.try_answer_choice(_, core, q, qid, seal, choice, signed, ts)) == False{} : Bool}
      PT.try_non_yes_ns(String.eq(choice, "no"), core, qid, seal, ts)

def prove_non_yes_no_release(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  not_yes: {String.eq(choice, "yes") == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app:
    case M.AppState{core, _, _, _, qs, _, _, _}:
      non_yes_m(core, M.q_find(qs, qid), qid, seal, choice, signed, ts, not_yes)

# Proof that any non-yes EvAnswer leaves core.items strictly identical (no item started, no fence issued).
def dismiss_dec_ok(d: K.Decision) -> Bool:
  match d:
    case K.BoardNote{_, _}: True{}
    case K.Deny{}: True{}
    case _: False{}

def dismiss_on_ok(bd: +List<K.QEntry>, qid: Nat, st: K.QStatus) -> {dismiss_dec_ok(K.dismiss_q_on(bd, qid, st)) == True{} : Bool}:
  match st:
    case K.QOpen{_, _, _, _}: {==}
    case K.QReplaced{_}: {==}
    case K.QSpent{_}: {==}
    case K.QClosed{_}: {==}
    case K.QMissing{}: {==}

def pick_dok(b: Bool, d: K.Decision, h: {dismiss_dec_ok(d) == True{} : Bool}) ->
  {dismiss_dec_ok(Bool.pick(K.Decision, b, d, K.Deny{})) == True{} : Bool}:
  match b:
    case True{}: h
    case False{}: {==}

def apply_res_core_items(app: M.AppState, eid: String, qid: Nat, ch: String, sg: Bool, ts: Nat,
  c_out: K.State, d: K.Decision, +its: +List<K.Item>,
  h_app: {LV.core_items(LV.core_of(app)) == its : +List<K.Item>},
  h_out: {LV.core_items(c_out) == its : +List<K.Item>}) ->
  {LV.core_items(LV.core_of(O.apply_answer_res(app, eid, qid, ch, sg, ts, O.eval_core_refuse(K.Out{c_out, d})))) == its : +List<K.Item>}:
  match app d h_app:
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Dismissed{_}} _: h_out
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Taken{_, _, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Amended{_}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Unblocked{_}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Blocked{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Held{_, _, _, _, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Withdrawn{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.TransferOffered{_, _, _, _, _, _, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Passed{_, _, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.Abandoned{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.ClosedRun{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.EffectRecorded{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.DepBumped{_, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.BoardNote{_, K.DoneWith{_, _, _, _}} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.Deny{} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.LateAnswer{_, _, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.AskWhich{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.SameAttempt{_, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.Govern{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.StopBoth{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ResumeActorOnly{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ConfigureTo{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.FloorSet{_, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ScreenSet{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ItemNote{_, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.CheckAdded{_} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.DisputeNote{_, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ResDone{_, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.JobClosed{} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.Start{_, _, _, _, _, _, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.ScreenStart{_, _, _, _, _, _, _, _, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.Ring{_, _, _, _, _, _} ha: ha
    case M.AppState{_, _, _, _, _, _, _, _} K.NewReport{_, _, _} ha: ha

def adv_dok_items(c: K.State, d: K.Decision, hd: {dismiss_dec_ok(d) == True{} : Bool}) ->
  {LV.core_items(K.advance(c, d)) == LV.core_items(c) : +List<K.Item>}:
  match c d hd:
    case K.St{_, _, _, _, _, _, _, _, _, _, _, _, _} K.BoardNote{_, _} _: {==}
    case K.St{_, _, _, _, _, _, _, _, _, _, _, _, _} K.Deny{} _: {==}
    case c0 K.LateAnswer{a, b, r} bad: A.absurd({LV.core_items(K.advance(c0, K.LateAnswer{a, b, r})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.AskWhich{a} bad: A.absurd({LV.core_items(K.advance(c0, K.AskWhich{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.SameAttempt{a, b} bad: A.absurd({LV.core_items(K.advance(c0, K.SameAttempt{a, b})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.Govern{a} bad: A.absurd({LV.core_items(K.advance(c0, K.Govern{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.StopBoth{a} bad: A.absurd({LV.core_items(K.advance(c0, K.StopBoth{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ResumeActorOnly{a} bad: A.absurd({LV.core_items(K.advance(c0, K.ResumeActorOnly{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ConfigureTo{a} bad: A.absurd({LV.core_items(K.advance(c0, K.ConfigureTo{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.FloorSet{a, b} bad: A.absurd({LV.core_items(K.advance(c0, K.FloorSet{a, b})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ScreenSet{a} bad: A.absurd({LV.core_items(K.advance(c0, K.ScreenSet{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ItemNote{a, b} bad: A.absurd({LV.core_items(K.advance(c0, K.ItemNote{a, b})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.CheckAdded{a} bad: A.absurd({LV.core_items(K.advance(c0, K.CheckAdded{a})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.DisputeNote{a, b} bad: A.absurd({LV.core_items(K.advance(c0, K.DisputeNote{a, b})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ResDone{a, b} bad: A.absurd({LV.core_items(K.advance(c0, K.ResDone{a, b})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.JobClosed{} bad: A.absurd({LV.core_items(K.advance(c0, K.JobClosed{})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.Start{a, b, i, q, k, p, t} bad: A.absurd({LV.core_items(K.advance(c0, K.Start{a, b, i, q, k, p, t})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.ScreenStart{a, b, i, q, k, p, t, u, v} bad: A.absurd({LV.core_items(K.advance(c0, K.ScreenStart{a, b, i, q, k, p, t, u, v})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.Ring{a, b, i, q, k, p} bad: A.absurd({LV.core_items(K.advance(c0, K.Ring{a, b, i, q, k, p})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))
    case c0 K.NewReport{a, b, i} bad: A.absurd({LV.core_items(K.advance(c0, K.NewReport{a, b, i})) == LV.core_items(c0) : +List<K.Item>}, A.false_ne_true(bad))

def step_dismiss_items(app: M.AppState, eid: String, qid: Nat, ch: String, sg: Bool, ts: Nat, +c: K.State,
  +cand: K.Decision, hd: {dismiss_dec_ok(cand) == True{} : Bool},
  h_app: {LV.core_items(LV.core_of(app)) == LV.core_items(c) : +List<K.Item>}) ->
  {LV.core_items(LV.core_of(O.apply_answer_res(app, eid, qid, ch, sg, ts, O.eval_core_refuse(K.commit(c, cand))))) == LV.core_items(c) : +List<K.Item>}:
  +g = K.gate(c, cand)
  +d = Bool.pick(K.Decision, g, cand, K.Deny{})
  apply_res_core_items(app, eid, qid, ch, sg, ts, K.advance(c, d), d, LV.core_items(c), h_app, adv_dok_items(c, d, pick_dok(g, cand, hd)))

def non_yes_ok_items(ok: Bool, app: M.AppState, eid: String, +qid: Nat, ch: String, sg: Bool, +ts: Nat, +c: K.State,
  h_app: {LV.core_items(LV.core_of(app)) == LV.core_items(c) : +List<K.Item>}) ->
  {LV.core_items(LV.core_of(O.apply_answer_res(app, eid, qid, ch, sg, ts, O.try_refuse_ok(ok, c, qid, ts)))) == LV.core_items(c) : +List<K.Item>}:
  match ok app h_app:
    case False{} M.AppState{_, _, _, _, _, _, _, _} ha: ha
    case True{} a0 ha:
      match c ha:
        case K.St{+n, +p, b, t, fls, sp, its, +bd, ch0, dp, rs, al, fl} ha2:
          match p:
            case K.Guard{gh, ge, gd, gx, gr, gz, gex}:
              +p0 : K.Policy = K.Guard{gh, ge, gd, gx, gr, gz, gex}
              +c0 : K.State = K.St{n, p0, b, t, fls, sp, its, bd, ch0, dp, rs, al, fl}
              hd = pick_dok(Bool.and(K.member(p0, 0n), Bool.or(False{}, Nat.is_eq(n, n))),
                K.dismiss_q_on(bd, qid, K.q_lookup(bd, qid)), dismiss_on_ok(bd, qid, K.q_lookup(bd, qid)))
              step_dismiss_items(a0, eid, qid, ch, sg, ts, c0, K.judge(c0, K.Owner{0n, n, ts, K.DismissQ{qid}}), hd, ha2)

def non_yes_isno_items(is_no: Bool, app: M.AppState, eid: String, +qid: Nat, seal: Nat, ch: String, sg: Bool, ts: Nat, +c: K.State,
  h_app: {LV.core_items(LV.core_of(app)) == LV.core_items(c) : +List<K.Item>}) ->
  {LV.core_items(LV.core_of(O.apply_answer_res(app, eid, qid, ch, sg, ts, O.try_non_yes(is_no, c, qid, seal, ts)))) == LV.core_items(c) : +List<K.Item>}:
  match is_no app h_app:
    case False{} M.AppState{_, _, _, _, _, _, _, _} ha: ha
    case True{} a0 ha:
      match c ha:
        case K.St{n, p, b, t, fls, sp, its, +bd, ch0, dp, rs, al, fl} ha2:
          +c0 : K.State = K.St{n, p, b, t, fls, sp, its, bd, ch0, dp, rs, al, fl}
          non_yes_ok_items(O.check_open_seal(K.q_lookup(bd, qid), seal), a0, eid, qid, ch, sg, ts, c0, ha2)

def non_yes_mq_items(mq: Maybe<&2, M.QRec>, app: M.AppState, eid: String, qid: Nat, seal: Nat, +ch: String, sg: Bool, ts: Nat, +c: K.State,
  not_yes: {String.eq(ch, "yes") == False{} : Bool},
  h_app: {LV.core_items(LV.core_of(app)) == LV.core_items(c) : +List<K.Item>}) ->
  {LV.core_items(LV.core_of(O.apply_answer_res(app, eid, qid, ch, sg, ts, O.try_answer_m(c, mq, qid, seal, ch, sg, ts)))) == LV.core_items(c) : +List<K.Item>}:
  match mq app h_app:
    case None{} M.AppState{_, _, _, _, _, _, _, _} ha: ha
    case Some{q} a0 ha:
      %Equal.sym(Bool, String.eq(ch, "yes"), False{}, not_yes) :
        {LV.core_items(LV.core_of(O.apply_answer_res(a0, eid, qid, ch, sg, ts, O.try_answer_choice(_, c, q, qid, seal, ch, sg, ts)))) == LV.core_items(c) : +List<K.Item>}
      non_yes_isno_items(String.eq(ch, "no"), a0, eid, qid, seal, ch, sg, ts, c, ha)

def prove_non_yes_items(app: M.AppState, line_no: Nat, raw_ts: Nat, eid: String, +qid: Nat, seal: Nat, +ch: String, sg: Bool,
  not_yes: {String.eq(ch, "yes") == False{} : Bool}) ->
  {LV.core_items(LV.core_of(F.apply_event(app, line_no, C.EvAnswer{raw_ts, eid, qid, seal, ch, sg}))) == LV.core_items(LV.core_of(app)) : +List<K.Item>}:
  match app:
    case M.AppState{+c, M.CMeta{+la, sl_cur, rseq, cseq, bid, pol}, jobs, order, +qs, se, eq, rej}:
      a0 : M.AppState = M.AppState{c, M.CMeta{la, sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, se, eq, rej}
      non_yes_mq_items(M.q_find(qs, qid), a0, eid, qid, seal, ch, sg, O.clamp_now(raw_ts, la), c, not_yes, {==})

def prove_sign_yes_ne_no(q: M.QRec) ->
  {String.eq(ST.sign_text_answer(q, "yes"), ST.sign_text_answer(q, "no")) == False{} : Bool}:
  match q:
    case M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _}: {==}
