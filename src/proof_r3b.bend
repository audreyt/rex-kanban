# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./codec.bend as C
import ./model.bend as M
import ./fold_ops.bend as O
import ./fold.bend as F
import ./law_vocab.bend as LV
import ./proof_arith.bend as A
import ./proof_ans.bend as PT
import ./proof_diff.bend as PD
import ./proof_r3.bend as R3

# Round-3 proofs part 2: released_answer_had_running_mandate & clock_reset_never_activates.

def start_began_or(d: K.Decision, dflt: Nat) -> Nat:
  match d:
    case K.Start{_, _, _, _, _, _, bg}: bg
    case _: dflt

def pick_began(b: Bool, d: K.Decision, ts: Nat, h: {start_began_or(d, ts) == ts : Nat}) ->
  {start_began_or(Bool.pick(K.Decision, b, d, K.Deny{}), ts) == ts : Nat}:
  match b:
    case True{}: h
    case False{}: {==}

def ans_open_began_b(ok: Bool, n: Nat, area: Nat, item: Nat, qid: Nat, ver: Nat, keeper: Nat, plan: K.Plan, ts: Nat, cv: Nat, ps: Nat) ->
  {start_began_or(Bool.pick(K.Decision, ok, K.Start{n, area, item, qid, keeper, plan, ts}, K.LateAnswer{qid, ver, K.LateMismatch{cv, ps}}), ts) == ts : Nat}:
  match ok:
    case True{}: {==}
    case False{}: {==}

def ans_open_began(n: Nat, ts: Nat, qid: Nat, +ver: Nat, seal: Nat, item: Nat, qver: Nat, plan: K.Plan, cell: K.ItemCell) ->
  {start_began_or(K.answer_q_open(n, ts, qid, ver, seal, item, qver, plan, cell), ts) == ts : Nat}:
  match plan cell:
    case K.PlanOf{+ps, sc, co, dl, cl, pa} K.HasItem{K.ItemOf{_, area, keeper, +cv, _, _, _, _, _, _, _}}:
      ans_open_began_b(Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps))),
        n, area, item, qid, ver, keeper, K.PlanOf{ps, sc, co, dl, cl, pa}, ts, cv, ps)
    case K.PlanOf{_, _, _, _, _, _} K.NoItem{}: {==}

def ans_q_began(n: Nat, ts: Nat, items: +List<K.Item>, qid: Nat, ver: Nat, seal: Nat, st: K.QStatus) ->
  {start_began_or(K.answer_q(n, ts, items, qid, ver, seal, st), ts) == ts : Nat}:
  match st:
    case K.QOpen{+item, qver, plan, _}: ans_open_began(n, ts, qid, ver, seal, item, qver, plan, K.item_lookup(items, item))
    case K.QReplaced{_}: {==}
    case K.QSpent{_}: {==}
    case K.QClosed{_}: {==}
    case K.QMissing{}: {==}

def judge_ans_began(c: K.State, +qid: Nat, +ver: Nat, +seal: Nat, +ts: Nat) ->
  {start_began_or(K.judge(c, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}}), ts) == ts : Nat}:
  match c:
    case K.St{+n, +p, _, _, _, _, +items, +bd, _, _, _, _, _}:
      match p:
        case K.Guard{gh, ge, gd, gx, gr, gz, gex}:
          p0 : K.Policy = K.Guard{gh, ge, gd, gx, gr, gz, gex}
          pick_began(Bool.and(K.member(p0, 0n), True{}),
            K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid)), ts,
            ans_q_began(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid)))

def gate_start_active(c: K.State, d: K.Decision, +ts: Nat,
  h_g: {K.gate(c, d) == True{} : Bool},
  h_r: {O.ans_released(O.eval_core_answer(K.Out{K.advance(c, d), d})) == True{} : Bool},
  h_ts: {start_began_or(d, ts) == ts : Nat}) ->
  {K.active(LV.policy_of(c), ts) == True{} : Bool}:
  match c d h_g h_r h_ts:
    case K.St{+n, +p, +b, +t, +fls, _, +items, +bd, _, +dp, _, _, _} K.Start{+fence, +area, +item, +qid, +keeper, K.PlanOf{+ps, +sc, +co, +dl, +cl, +pa}, +bg} hg _ ht:
      +pl : K.Plan = K.PlanOf{ps, sc, co, dl, cl, pa}
      +cell = K.item_lookup(items, item)
      +q_ok = Bool.or(Nat.is_eq(qid, 0n), K.q_is_open(K.q_lookup(bd, qid)))
      act_bg = R3.bool_and_l(K.active(p, bg),
        Bool.and(K.open_scope(p, sc),
          Bool.and(Nat.is_eq(fence, n),
            Bool.and(Nat.is_lt(0n, ps),
              Bool.and(K.has_floor(fls, ps),
                Bool.and(Nat.is_lt(bg, dl),
                  Bool.and(K.allowed(t, pa),
                    Bool.and(K.solvent(K.debit(b, pl)),
                      Bool.and(Bool.not(K.area_running(items, area)),
                        Bool.and(K.item_start_ok(cell, area, keeper, pl),
                          Bool.and(q_ok,
                            Bool.and(Bool.not(K.has_other_open_q(bd, item, qid)),
                              Bool.not(K.work_blocked(dp, item, K.item_after(cell)))))))))))))), hg)
      Equal.trans(Bool, K.active(p, ts), K.active(p, bg), True{},
        Equal.cong(Nat, Bool, k => K.active(p, k), ts, bg, Equal.sym(Nat, bg, ts, ht)), act_bg)
    case c0 K.Deny{} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.LateAnswer{_, _, why} _ hr _:
      match why hr:
        case K.LateSpent{_} h0: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(h0))
        case K.LateReplaced{_} h0: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(h0))
        case K.LateMismatch{_, _} h0: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(h0))
        case K.LateClosed{_} h0: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(h0))
    case c0 K.AskWhich{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.SameAttempt{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.Govern{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.StopBoth{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ResumeActorOnly{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ConfigureTo{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.FloorSet{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ScreenSet{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ItemNote{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.BoardNote{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.CheckAdded{_} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.DisputeNote{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ResDone{_, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.JobClosed{} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.ScreenStart{_, _, _, _, _, _, _, _, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.Ring{_, _, _, _, _, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))
    case c0 K.NewReport{_, _, _} _ hr _: A.absurd({K.active(LV.policy_of(c0), ts) == True{} : Bool}, A.false_ne_true(hr))

def commit_rel_active(+c: K.State, +cand: K.Decision, +ts: Nat, g: Bool,
  eg: {K.gate(c, cand) == g : Bool},
  h_ts: {start_began_or(cand, ts) == ts : Nat},
  h_r: {O.ans_released(O.eval_core_answer(K.Out{K.advance(c, Bool.pick(K.Decision, g, cand, K.Deny{})), Bool.pick(K.Decision, g, cand, K.Deny{})})) == True{} : Bool}) ->
  {K.active(LV.policy_of(c), ts) == True{} : Bool}:
  match g eg h_r:
    case False{} _ bad: A.absurd({K.active(LV.policy_of(c), ts) == True{} : Bool}, A.false_ne_true(bad))
    case True{} hg hr: gate_start_active(c, cand, ts, hg, hr, h_ts)

def sig_rel_active(+c: K.State, +qid: Nat, +ver: Nat, +seal: Nat, +ts: Nat, blk: Bool,
  h_r: {O.ans_released(O.try_answer_sig(c, qid, ver, seal, ts, blk)) == True{} : Bool}) ->
  {K.active(LV.policy_of(c), ts) == True{} : Bool}:
  match blk h_r:
    case True{} bad: A.absurd({K.active(LV.policy_of(c), ts) == True{} : Bool}, A.false_ne_true(bad))
    case False{} hr:
      +cand = K.judge(c, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}})
      commit_rel_active(c, cand, ts, K.gate(c, cand), {==}, judge_ans_began(c, qid, ver, seal, ts), hr)

def choice_rel_active(is_yes: Bool, +c: K.State, +q: M.QRec, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  h_r: {O.ans_released(O.try_answer_choice(is_yes, c, q, qid, seal, choice, signed, ts)) == True{} : Bool}) ->
  {K.active(LV.policy_of(c), ts) == True{} : Bool}:
  match is_yes h_r:
    case True{} hr: sig_rel_active(c, qid, O.core_item_ver(c, O.q_item_id(q)), seal, ts, Bool.and(M.q_needs_sig(c, q), Bool.not(signed)), hr)
    case False{} hr:
      A.absurd({K.active(LV.policy_of(c), ts) == True{} : Bool},
        A.false_ne_true(Equal.trans(Bool, False{}, O.ans_released(O.try_non_yes(String.eq(choice, "no"), c, qid, seal, ts)), True{},
          Equal.sym(Bool, O.ans_released(O.try_non_yes(String.eq(choice, "no"), c, qid, seal, ts)), False{},
            PT.try_non_yes_ns(String.eq(choice, "no"), c, qid, seal, ts)), hr)))

def ans_m_rel_active(+c: K.State, mq: Maybe<&2, M.QRec>, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  h_r: {O.ans_released(O.try_answer_m(c, mq, qid, seal, choice, signed, ts)) == True{} : Bool}) ->
  {K.active(LV.policy_of(c), ts) == True{} : Bool}:
  match mq h_r:
    case None{} bad: A.absurd({K.active(LV.policy_of(c), ts) == True{} : Bool}, A.false_ne_true(bad))
    case Some{q} hr: choice_rel_active(String.eq(choice, "yes"), c, q, qid, seal, choice, signed, ts, hr)

def prove_released_had_mandate(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +kanban_now: Nat,
  rel: {O.ans_released(O.try_answer(app, qid, seal, choice, signed, O.clamp_now(kanban_now, LV.last_at_of(app)))) == True{} : Bool}) ->
  {K.active(LV.policy_of(LV.core_of(app)), kanban_now) == True{} : Bool}:
  match app rel:
    case M.AppState{+c, M.CMeta{+la, _, _, _, _, _}, _, _, +qs, _, _, _} hr:
      +ts = O.clamp_now(kanban_now, la)
      act_ts = ans_m_rel_active(c, M.q_find(qs, qid), qid, seal, choice, signed, ts, hr)
      R3.active_down(LV.policy_of(c), kanban_now, ts, R3.le_clamp_left_b(kanban_now, la, Nat.is_le(la, kanban_now), {==}), act_ts)

# Law: EvClockReset always leaves K.active(..., now) == False (zero power extended by itself).
def brake_revoke_eq(+n: Nat, +h: Bool, +sun: Nat, +ds: +List<K.Entry>, +xs: +List<K.Entry>, +r: K.Rule, +z: Bool, +x: Nat,
  +b: K.Budget, +t: K.Table, +fls: +List<K.FloorEntry>, +sp: K.ScreenPolicy, +its: +List<K.Item>, +bd: +List<K.QEntry>,
  +ch: +List<K.CheckRec>, +dp: +List<K.DispEntry>, +rs: +List<K.ResRow>, +al: K.Attention, +fl: K.Fleet,
  hm: {Nat.is_eq(K.get(ds, 0n), 1n) == True{} : Bool}) ->
  {O.core_step_state(K.step(K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}, K.Brake{0n, K.Revoke{}}))
    == K.St{1n+n, K.Guard{h, sun, ds, xs, K.Never{}, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl} : K.State}:
  +c0 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
  +d1 : K.Decision = K.Govern{K.Guard{h, sun, ds, xs, K.Never{}, z, x}}
  Equal.cong(Bool, K.State, z0 => O.core_step_state(K.commit(c0, Bool.pick(K.Decision, z0, d1, K.Deny{}))),
    Nat.is_eq(K.get(ds, 0n), 1n), True{}, hm)

def renew0_pol_eq(+n: Nat, +h: Bool, +sun: Nat, +ds: +List<K.Entry>, +xs: +List<K.Entry>, +r: K.Rule, +z: Bool, +x: Nat,
  +b: K.Budget, +t: K.Table, +fls: +List<K.FloorEntry>, +sp: K.ScreenPolicy, +its: +List<K.Item>, +bd: +List<K.QEntry>,
  +ch: +List<K.CheckRec>, +dp: +List<K.DispEntry>, +rs: +List<K.ResRow>, +al: K.Attention, +fl: K.Fleet, +ts: Nat,
  hm: {Nat.is_eq(K.get(ds, 0n), 1n) == True{} : Bool}) ->
  {LV.policy_of(O.core_step_state(K.step(K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}, K.Owner{0n, n, ts, K.Renew{0n}})))
    == K.Guard{h, 0n, ds, xs, r, z, x} : K.Policy}:
  +c1 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
  +d2 : K.Decision = K.Govern{K.Guard{h, 0n, ds, xs, r, z, x}}
  e_cond = Equal.trans(Bool, Bool.and(Nat.is_eq(K.get(ds, 0n), 1n), Nat.is_eq(n, n)),
    Bool.and(True{}, Nat.is_eq(n, n)), True{},
    Equal.cong(Bool, Bool, u => Bool.and(u, Nat.is_eq(n, n)), Nat.is_eq(K.get(ds, 0n), 1n), True{}, hm),
    PD.nat_eq_refl(n))
  Equal.cong(Bool, K.Policy, z0 => LV.policy_of(O.core_step_state(K.commit(c1, Bool.pick(K.Decision, z0, d2, K.Deny{})))),
    Bool.and(Nat.is_eq(K.get(ds, 0n), 1n), Nat.is_eq(n, n)), True{}, e_cond)

def active_zero_false(+h: Bool, ds: +List<K.Entry>, xs: +List<K.Entry>, r: K.Rule, z: Bool, x: Nat, +now: Nat) ->
  {K.active(K.Guard{h, 0n, ds, xs, r, z, x}, now) == False{} : Bool}:
  Equal.trans(Bool, Bool.and(Bool.not(h), Nat.is_lt(now, 0n)), Bool.and(Bool.not(h), False{}), False{},
    Equal.cong(Bool, Bool, u => Bool.and(Bool.not(h), u), Nat.is_lt(now, 0n), False{}, A.nat_not_lt_zero(now)),
    PD.bool_and_false_r(Bool.not(h)))

def prove_clock_reset_never_activates(app: M.AppState, line_no: Nat, +raw_ts: Nat, eid: String, target: Nat, +now: Nat,
  +owner0: {K.member(LV.policy_of(LV.core_of(app)), 0n) == True{} : Bool}) ->
  {K.active(LV.policy_of(LV.core_of(F.apply_event(app, line_no, C.EvClockReset{raw_ts, eid, target}))), now) == False{} : Bool}:
  match app owner0:
    case M.AppState{K.St{+n, K.Guard{+h, +sun, +ds, +xs, +r, +z, +x}, +b, +t, +fls, +sp, +its, +bd, +ch, +dp, +rs, +al, +fl}, M.CMeta{+la, _, _, _, _, _}, _, _, _, _, _, _} +hm:
      +ts = O.clamp_now(raw_ts, la)
      +c0 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      +s1_mid = O.core_step_state(K.step(c0, K.Brake{0n, K.Revoke{}}))
      +s1_exp : K.State = K.St{1n+n, K.Guard{h, sun, ds, xs, K.Never{}, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      e1 = brake_revoke_eq(n, h, sun, ds, xs, r, z, x, b, t, fls, sp, its, bd, ch, dp, rs, al, fl, hm)
      e2 = Equal.cong(K.State, K.Policy, s => LV.policy_of(O.core_step_state(K.step(s, K.Owner{0n, O.core_next(s), ts, K.Renew{0n}}))), s1_mid, s1_exp, e1)
      e3 = renew0_pol_eq(1n+n, h, sun, ds, xs, K.Never{}, z, x, b, t, fls, sp, its, bd, ch, dp, rs, al, fl, ts, hm)
      e_pol = Equal.trans(K.Policy, LV.policy_of(O.apply_clock_reset(c0, ts)),
        LV.policy_of(O.core_step_state(K.step(s1_exp, K.Owner{0n, 1n+n, ts, K.Renew{0n}}))),
        K.Guard{h, 0n, ds, xs, K.Never{}, z, x}, e2, e3)
      Equal.trans(Bool, K.active(LV.policy_of(O.apply_clock_reset(c0, ts)), now),
        K.active(K.Guard{h, 0n, ds, xs, K.Never{}, z, x}, now), False{},
        Equal.cong(K.Policy, Bool, p0 => K.active(p0, now), LV.policy_of(O.apply_clock_reset(c0, ts)), K.Guard{h, 0n, ds, xs, K.Never{}, z, x}, e_pol),
        active_zero_false(h, ds, xs, K.Never{}, z, x, now))
