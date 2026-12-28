# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./model.bend as M
import ./fold_ops.bend as O
import ./proof_arith.bend as A

# Shared answer-gate proof lemmas (no-release for non-Start and non-yes decisions).

def dec_not_start(d: K.Decision) -> Bool:
  match d:
    case K.Start{_, _, _, _, _, _, _}: False{}
    case _: True{}

def eval_not_start(s: K.State, d: K.Decision, h: {dec_not_start(d) == True{} : Bool}) ->
  {O.ans_released(O.eval_core_answer(K.Out{s, d})) == False{} : Bool}:
  match d h:
    case K.Start{_, _, _, _, _, _, _} bad: A.absurd({True{} == False{} : Bool}, A.false_ne_true(bad))
    case K.LateAnswer{_, _, why} _:
      match why:
        case K.LateSpent{_}: {==}
        case K.LateReplaced{_}: {==}
        case K.LateMismatch{_, _}: {==}
        case K.LateClosed{_}: {==}
    case K.Deny{} _: {==}
    case K.AskWhich{_} _: {==}
    case K.SameAttempt{_, _} _: {==}
    case K.Govern{_} _: {==}
    case K.StopBoth{_} _: {==}
    case K.ResumeActorOnly{_} _: {==}
    case K.ConfigureTo{_} _: {==}
    case K.FloorSet{_, _} _: {==}
    case K.ScreenSet{_} _: {==}
    case K.ItemNote{_, _} _: {==}
    case K.BoardNote{_, _} _: {==}
    case K.CheckAdded{_} _: {==}
    case K.DisputeNote{_, _} _: {==}
    case K.ResDone{_, _} _: {==}
    case K.JobClosed{} _: {==}
    case K.ScreenStart{_, _, _, _, _, _, _, _, _} _: {==}
    case K.Ring{_, _, _, _, _, _} _: {==}
    case K.NewReport{_, _, _} _: {==}

def pick_commit_ns(g: Bool, +s: K.State, +d: K.Decision, h: {dec_not_start(d) == True{} : Bool}) ->
  {O.ans_released(O.eval_core_answer(K.Out{K.advance(s, Bool.pick(K.Decision, g, d, K.Deny{})), Bool.pick(K.Decision, g, d, K.Deny{})})) == False{} : Bool}:
  match g:
    case True{}: eval_not_start(K.advance(s, d), d, h)
    case False{}: {==}

def pick_not_start(b: Bool, d: K.Decision, h: {dec_not_start(d) == True{} : Bool}) ->
  {dec_not_start(Bool.pick(K.Decision, b, d, K.Deny{})) == True{} : Bool}:
  match b:
    case True{}: h
    case False{}: {==}

def eval_refuse_ns(out: K.Outcome) -> {O.ans_released(O.eval_core_refuse(out)) == False{} : Bool}:
  match out:
    case K.Out{_, K.BoardNote{_, K.Dismissed{_}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Taken{_, _, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Amended{_}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Unblocked{_}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Blocked{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Held{_, _, _, _, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Withdrawn{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.TransferOffered{_, _, _, _, _, _, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Passed{_, _, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.Abandoned{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.ClosedRun{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.EffectRecorded{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.DepBumped{_, _}}}: {==}
    case K.Out{_, K.BoardNote{_, K.DoneWith{_, _, _, _}}}: {==}
    case K.Out{_, K.Deny{}}: {==}
    case K.Out{_, K.LateAnswer{_, _, _}}: {==}
    case K.Out{_, K.AskWhich{_}}: {==}
    case K.Out{_, K.SameAttempt{_, _}}: {==}
    case K.Out{_, K.Govern{_}}: {==}
    case K.Out{_, K.StopBoth{_}}: {==}
    case K.Out{_, K.ResumeActorOnly{_}}: {==}
    case K.Out{_, K.ConfigureTo{_}}: {==}
    case K.Out{_, K.FloorSet{_, _}}: {==}
    case K.Out{_, K.ScreenSet{_}}: {==}
    case K.Out{_, K.ItemNote{_, _}}: {==}
    case K.Out{_, K.CheckAdded{_}}: {==}
    case K.Out{_, K.DisputeNote{_, _}}: {==}
    case K.Out{_, K.ResDone{_, _}}: {==}
    case K.Out{_, K.JobClosed{}}: {==}
    case K.Out{_, K.Start{_, _, _, _, _, _, _}}: {==}
    case K.Out{_, K.ScreenStart{_, _, _, _, _, _, _, _, _}}: {==}
    case K.Out{_, K.Ring{_, _, _, _, _, _}}: {==}
    case K.Out{_, K.NewReport{_, _, _}}: {==}

def try_refuse_ok_ns(ok: Bool, +core: K.State, qid: Nat, ts: Nat) ->
  {O.ans_released(O.try_refuse_ok(ok, core, qid, ts)) == False{} : Bool}:
  match ok:
    case False{}: {==}
    case True{}: eval_refuse_ns(K.step(core, K.Owner{0n, O.core_next(core), ts, K.DismissQ{qid}}))

def try_non_yes_ns(is_no: Bool, core: K.State, +qid: Nat, seal: Nat, ts: Nat) ->
  {O.ans_released(O.try_non_yes(is_no, core, qid, seal, ts)) == False{} : Bool}:
  match is_no core:
    case False{} _: {==}
    case True{} K.St{n, p, b, t, fls, sp, its, +bd, ch, dp, rs, al, fl}:
      c0 : K.State = K.St{n, p, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      try_refuse_ok_ns(O.check_open_seal(K.q_lookup(bd, qid), seal), c0, qid, ts)

def try_ans_sig_ns(+core: K.State, +qid: Nat, +ver: Nat, +seal: Nat, +ts: Nat, blk: Bool,
  h: {dec_not_start(K.judge(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}})) == True{} : Bool}) ->
  {O.ans_released(O.try_answer_sig(core, qid, ver, seal, ts, blk)) == False{} : Bool}:
  match blk:
    case True{}: {==}
    case False{}:
      +cand = K.judge(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}})
      pick_commit_ns(K.gate(core, cand), core, cand, h)

def try_ans_choice_ns(is_yes: Bool, +core: K.State, +q: M.QRec, +qid: Nat, +seal: Nat, choice: String, +signed: Bool, +ts: Nat,
  h: @ver: Nat -> {dec_not_start(K.judge(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}})) == True{} : Bool}) ->
  {O.ans_released(O.try_answer_choice(is_yes, core, q, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match is_yes:
    case True{}:
      +v = O.core_item_ver(core, O.q_item_id(q))
      try_ans_sig_ns(core, qid, v, seal, ts, Bool.and(M.q_needs_sig(core, q), Bool.not(signed)), h(v))
    case False{}: try_non_yes_ns(String.eq(choice, "no"), core, qid, seal, ts)

def try_ans_from_ns(+core: K.State, mq: Maybe<&2, M.QRec>, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  h: @ver: Nat -> {dec_not_start(K.judge(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}})) == True{} : Bool}) ->
  {O.ans_released(O.try_answer_m(core, mq, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match mq:
    case None{}: {==}
    case Some{q}: try_ans_choice_ns(String.eq(choice, "yes"), core, q, qid, seal, choice, signed, ts, h)

def ans_q_closed_ns(n: Nat, ts: Nat, items: +List<K.Item>, qid: Nat, ver: Nat, seal: Nat, st: K.QStatus,
  closed: {K.q_is_open(st) == False{} : Bool}) ->
  {dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, st)) == True{} : Bool}:
  match st closed:
    case K.QOpen{it, qv, pl, rp} bad: A.absurd({dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, K.QOpen{it, qv, pl, rp})) == True{} : Bool}, A.true_ne_false(bad))
    case K.QReplaced{_} _: {==}
    case K.QSpent{_} _: {==}
    case K.QClosed{_} _: {==}
    case K.QMissing{} _: {==}
