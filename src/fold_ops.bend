# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ../rules/channel/kernel.bend as Ch
import ../rules/hold/kernel.bend as Hold
import ./words.bend as W
import ./model.bend as M
import ./hold_target.bend as Target
import ../flow/attention/kernel.bend as A

# Pure state transition helpers backed by core/kernel.bend.

def clamp_now(+raw: Nat, +last_at: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_le(last_at, raw), raw, last_at)

def bump_clock(cm: M.ClockMeta, ts: Nat) -> M.ClockMeta:
  match cm:
    case M.CMeta{_, sl, rs, cs, bid, pol}: M.CMeta{ts, sl, rs, cs, bid, pol}

def cm_policy(cm: M.ClockMeta) -> M.BoardPolicy:
  match cm:
    case M.CMeta{_, _, _, _, _, pol}: pol

def with_policy(cm: M.ClockMeta, ts: Nat, pol: M.BoardPolicy) -> M.ClockMeta:
  match cm:
    case M.CMeta{_, sl, rs, cs, bid, _}: M.CMeta{ts, sl, rs, cs, bid, pol}

def non_empty(+next: String, old: String) -> String:
  Bool.pick(String, String.is_empty(next), old, next)

type UpsertRes is Data:
  URes{jobs: +Map<&2, M.JobRec>, order: +List<String>}

def upsert_job_m(mj: Maybe<&2, M.JobRec>, jobs: +Map<&2, M.JobRec>, order: +List<String>, +key: String, +nm: String, +st: String, +ask: String, +rep: String, +nxt: String, +ts: Nat) -> UpsertRes:
  match mj:
    case None{}:
      URes{Map.set(&2, M.JobRec, jobs, key, M.JobRec{key, non_empty(nm, key), st, ask, rep, nxt, M.Times{ts, ts, 0n, 0n}, 1n, 0n}), Con{key, order}}
    case Some{M.JobRec{_, old_nm, +old_st, old_ask, old_rep, old_nxt, M.Times{_, +old_news, seen, +prior}, rev, read_rev}}:
      high = Bool.pick(Nat, String.eq(old_st, "done"), Nat.max(prior, old_news), prior)
      +st2 = non_empty(st, old_st)
      news2 = Bool.pick(Nat, String.eq(st2, "done"), ts, old_news)
      URes{Map.set(&2, M.JobRec, jobs, key, M.JobRec{key, non_empty(nm, old_nm), st2, non_empty(ask, old_ask), non_empty(rep, old_rep), non_empty(nxt, old_nxt), M.Times{ts, news2, seen, high}, A.advance(rev), read_rev}), order}

def upsert_job(+jobs: +Map<&2, M.JobRec>, order: +List<String>, +key: String, nm: String, st: String, ask: String, rep: String, nxt: String, ts: Nat) -> UpsertRes:
  upsert_job_m(M.get_job(jobs, key), jobs, order, key, nm, st, ask, rep, nxt, ts)

def core_step_state(o: K.Outcome) -> K.State:
  match o:
    case K.Out{s, _}: s

def core_next(s: K.State) -> Nat:
  match s:
    case K.St{n, _, _, _, _, _, _, _, _, _, _, _, _}: n

def item_ver_of_cell(cell: K.ItemCell) -> Nat:
  match cell:
    case K.HasItem{K.ItemOf{_, _, _, ver, _, _, _, _, _, _, _}}: ver
    case K.NoItem{}: 0n

def core_item_ver(s: K.State, item: Nat) -> Nat:
  match s:
    case K.St{_, _, _, _, _, _, items, _, _, _, _, _, _}: item_ver_of_cell(K.item_lookup(items, item))

def q_item_id(q: M.QRec) -> Nat:
  match q:
    case M.QRec{_, it, _, _, _, _, _, _, _, _, _, _, _, _, _}: it

def amend_open_q_step(hit: Bool, +c: K.State, it: Nat, ts: Nat) -> K.State:
  match hit:
    case False{}: c
    case True{}: core_step_state(K.step(c, K.Owner{0n, core_next(c), ts, K.AmendReplace{it, 1n, 0n, Con{1n, Nil{}}, Nil{}, 0n}}))

def amend_open_qs(qs: +List<M.QRec>, c: K.State, +jk: String, +ts: Nat) -> K.State:
  match qs:
    case Nil{}: c
    case Con{M.QRec{_, it, _, _, qjk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}, rest}:
      amend_open_qs(rest, amend_open_q_step(String.eq(qjk, jk), c, it, ts), jk, ts)
    case Con{_, rest}: amend_open_qs(rest, c, jk, ts)

def make_plan(seal: Nat, ts: Nat) -> K.Plan:
  dl = Nat.add(ts, Nat.mul(3650n, 86400000n))
  K.PlanOf{seal, 1n, K.PairCost{0n, 0n}, dl, K.Local{},
    K.Route{K.ReadOnly{}, K.From{1n, K.Private{}, True{}}, Nil{}, 2n}}

def apply_setup(+s0: K.State, +ts: Nat, sunset: Nat) -> K.State:
  +s1 = core_step_state(K.step(s0, K.Owner{0n, core_next(s0), ts, K.Renew{sunset}}))
  +s2 = core_step_state(K.step(s1, K.Owner{0n, core_next(s1), ts, K.Resume{}}))
  +s3 = core_step_state(K.step(s2, K.Owner{0n, core_next(s2), ts, K.Configure{K.SourceRight{1n, True{}}}}))
  +s4 = core_step_state(K.step(s3, K.Owner{0n, core_next(s3), ts, K.Configure{K.RouteRight{2n, 3n}}}))
  +s5 = core_step_state(K.step(s4, K.Owner{0n, core_next(s4), ts, K.Configure{K.RouteRight{0n, 1n}}}))
  core_step_state(K.step(s5, K.Owner{0n, core_next(s5), ts, K.Quiet{True{}, 1n}}))

def apply_clock_reset(+s0: K.State, ts: Nat) -> K.State:
  +s1 = core_step_state(K.step(s0, K.Brake{0n, K.Revoke{}}))
  core_step_state(K.step(s1, K.Owner{0n, core_next(s1), ts, K.Renew{0n}}))

def mark_seen_m(mj: Maybe<&2, M.JobRec>, jobs: +Map<&2, M.JobRec>, +key: String, ts: Nat) -> +Map<&2, M.JobRec>:
  match mj:
    case None{}: jobs
    case Some{M.JobRec{_, nm, st, ask, rep, nxt, M.Times{upd, news, old_seen, high}, +rev, _}}:
      Map.set(&2, M.JobRec, jobs, key, M.JobRec{key, nm, st, ask, rep, nxt, M.Times{upd, news, clamp_now(ts, old_seen), high}, rev, rev})

def mark_seen_job(+jobs: +Map<&2, M.JobRec>, +key: String, ts: Nat) -> +Map<&2, M.JobRec>:
  mark_seen_m(M.get_job(jobs, key), jobs, key, ts)

def put_q_state_m(mq: Maybe<&2, M.QRec>, qs: +List<M.QRec>, +qid: Nat, st: M.QState) -> +List<M.QRec>:
  match mq:
    case None{}: qs
    case Some{M.QRec{id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, _}}:
      M.q_put(qs, qid, M.QRec{id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st})

def set_q_state(+qs: +List<M.QRec>, +qid: Nat, st: M.QState) -> +List<M.QRec>:
  put_q_state_m(M.q_find(qs, qid), qs, qid, st)

def ensure_job_m(mj: Maybe<&2, M.JobRec>, jobs: +Map<&2, M.JobRec>, order: +List<String>, +key: String, +nm: String, +ts: Nat) -> UpsertRes:
  match mj:
    case None{}:
      URes{Map.set(&2, M.JobRec, jobs, key, M.JobRec{key, non_empty(nm, key), "", "", "", "", M.Times{ts, ts, 0n, 0n}, 1n, 0n}), Con{key, order}}
    case Some{_}: URes{jobs, order}

def ensure_job(+jobs: +Map<&2, M.JobRec>, order: +List<String>, +key: String, nm: String, ts: Nat) -> UpsertRes:
  ensure_job_m(M.get_job(jobs, key), jobs, order, key, nm, ts)

def finish_ask_u(s_fin: K.State, cm: M.ClockMeta, u: UpsertRes, qs: +List<M.QRec>, se: +Map<&2, String>, eq: +Map<&2, Nat>, rej: +Map<&2, String>, +eid: String, +qid: Nat, q: M.QRec) -> M.AppState:
  match u:
    case URes{jobs2, order2}:
      M.AppState{s_fin, cm, jobs2, order2, M.q_put(qs, qid, q),
        Map.set(&2, String, se, eid, "ok"), Map.set(&2, Nat, eq, eid, qid), rej}

def finish_ask(app: M.AppState, +eid: String, +jk: String, +kd: String, +ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String, +ts: Nat, +seal: Nat, out: K.Outcome) -> M.AppState:
  match app out:
    case M.AppState{_, +cm, jobs, order, qs, se, eq, rej} K.Out{s_fin, K.BoardNote{_, K.Held{+qid, it, _, _, _}}}:
      pol2 = M.policy_raise_card(cm_policy(cm), jk, M.kind_risk(kd))
      finish_ask_u(s_fin, with_policy(cm, ts, pol2), ensure_job(jobs, order, jk, ti, ts), qs, se, eq, rej, eid, qid,
        M.QRec{qid, it, seal, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, M.QsOpen{}})
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, Map.set(&2, String, rej, eid, "ask_denied")}

def apply_ask(app: M.AppState, +ts: Nat, eid: String, +seal: Nat, +jk: String, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match app:
    case M.AppState{+c0, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      +eff = Ch.effective_risk(M.policy_board_floor(pol), M.policy_card_floor(pol, jk), M.kind_risk(kd))
      +n0 = core_next(c0)
      +c1 = core_step_state(K.step(c0, K.Owner{0n, n0, ts, K.Accept{n0, 1n, 0n, Con{1n, Nil{}}, Nil{}}}))
      +c2 = core_step_state(K.step(c1, K.Classify{seal, M.risk_to_core(eff)}))
      out = K.step(c2, K.Propose{core_next(c2), ts, K.Ask{n0, make_plan(seal, ts)}})
      finish_ask(M.AppState{c0, cm, jobs, order, qs, se, eq, rej}, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, seal, out)

def finish_replace(app: M.AppState, +eid: String, oq: Nat, +jk: String, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String, +ts: Nat, seal: Nat, out: K.Outcome) -> M.AppState:
  match app out:
    case M.AppState{_, +cm, jobs, order, qs, se, eq, rej} K.Out{s_fin, K.BoardNote{_, K.Held{+qid, it, _, _, _}}}:
      qs1 = set_q_state(qs, oq, M.QsReplaced{qid})
      pol2 = M.policy_raise_card(cm_policy(cm), jk, M.kind_risk(kd))
      M.AppState{s_fin, with_policy(cm, ts, pol2), jobs, order,
        M.q_put(qs1, qid, M.QRec{qid, it, seal, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, M.QsOpen{}}),
        Map.set(&2, String, se, eid, "ok"), Map.set(&2, Nat, eq, eid, qid), rej}
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, Map.set(&2, String, rej, eid, "replace_denied")}

def replace_downgrade_ok(downgraded: Bool, app: M.AppState, +ts: Nat, +eid: String, +seal: Nat, +oq: Nat, +jk: String, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match downgraded app:
    case True{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "cannot_downgrade_risk")}
    case False{} M.AppState{+c0, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      +eff = Ch.effective_risk(M.policy_board_floor(pol), M.policy_card_floor(pol, jk), M.kind_risk(kd))
      +c1 = core_step_state(K.step(c0, K.Classify{seal, M.risk_to_core(eff)}))
      out = K.step(c1, K.Propose{core_next(c1), ts, K.ReplaceQ{oq, make_plan(seal, ts)}})
      finish_replace(M.AppState{c0, cm, jobs, order, qs, se, eq, rej}, eid, oq, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, seal, out)

def q_job_key(q: M.QRec) -> String:
  match q:
    case M.QRec{_, _, _, _, jk, _, _, _, _, _, _, _, _, _, _}: jk

def apply_replace_m(mq: Maybe<&2, M.QRec>, app: M.AppState, +ts: Nat, +eid: String, seal: Nat, oq: Nat, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match mq app:
    case None{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, Map.set(&2, String, rej, eid, "replace_denied")}
    case Some{+old_q} M.AppState{+c0, cm, jobs, order, qs, se, eq, rej}:
      dg = Bool.and(M.q_needs_sig(c0, old_q), W.kind_is_undoable(kd))
      replace_downgrade_ok(dg, M.AppState{c0, cm, jobs, order, qs, se, eq, rej}, ts, eid, seal, oq, q_job_key(old_q), kd, ti, bd, dt, rc, wh, mw, cs)

def apply_replace(app: M.AppState, ts: Nat, eid: String, seal: Nat, +oq: Nat, kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match app:
    case M.AppState{c0, cm, jobs, order, +qs, se, eq, rej}:
      apply_replace_m(M.q_find(qs, oq), M.AppState{c0, cm, jobs, order, qs, se, eq, rej}, ts, eid, seal, oq, kd, ti, bd, dt, rc, wh, mw, cs)

# Pure answer gate: ONLY choice == "yes" may release in core; "no" goes as DismissQ refusal.
type AnsRes is Data:
  AnsReleased{state: K.State, fence: Nat}
  AnsClosed{state: K.State}
  AnsRefused{reason: String}

def ans_released(r: AnsRes) -> Bool:
  match r:
    case AnsReleased{_, _}: True{}
    case AnsClosed{_}: False{}
    case AnsRefused{_}: False{}

def eval_core_answer(out: K.Outcome) -> AnsRes:
  match out:
    case K.Out{s2, K.Start{fence, _, _, _, _, _, _}}: AnsReleased{s2, fence}
    case K.Out{_, K.LateAnswer{_, _, K.LateSpent{_}}}: AnsRefused{"already_answered"}
    case K.Out{_, K.LateAnswer{_, _, K.LateReplaced{_}}}: AnsRefused{"question_replaced"}
    case K.Out{_, K.LateAnswer{_, _, K.LateMismatch{_, _}}}: AnsRefused{"text_mismatch"}
    case K.Out{_, K.LateAnswer{_, _, K.LateClosed{_}}}: AnsRefused{"question_closed"}
    case _: AnsRefused{"core_denied"}

def eval_core_refuse(out: K.Outcome) -> AnsRes:
  match out:
    case K.Out{s2, K.BoardNote{_, K.Dismissed{_}}}: AnsClosed{s2}
    case _: AnsRefused{"core_denied"}

def check_open_seal(st: K.QStatus, seal: Nat) -> Bool:
  match st:
    case K.QOpen{_, _, K.PlanOf{ps, _, _, _, _, _}, _}: Nat.is_eq(seal, ps)
    case _: False{}

def try_refuse_ok(ok: Bool, +core: K.State, qid: Nat, ts: Nat) -> AnsRes:
  match ok:
    case False{}: AnsRefused{"question_closed_or_mismatch"}
    case True{}: eval_core_refuse(K.step(core, K.Owner{0n, core_next(core), ts, K.DismissQ{qid}}))

def try_non_yes(is_no: Bool, core: K.State, +qid: Nat, seal: Nat, ts: Nat) -> AnsRes:
  match is_no core:
    case False{} _: AnsRefused{"invalid_choice"}
    case True{} K.St{n, p, b, t, fls, sp, its, +bd, ch, dp, rs, al, fl}:
      c0 : K.State = K.St{n, p, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      try_refuse_ok(check_open_seal(K.q_lookup(bd, qid), seal), c0, qid, ts)

def try_answer_sig(core: K.State, qid: Nat, ver: Nat, seal: Nat, ts: Nat, blocked_sig: Bool) -> AnsRes:
  match blocked_sig:
    case True{}: AnsRefused{"needs_signature"}
    case False{}: eval_core_answer(K.step(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, ver, seal}}))

def try_answer_choice(is_yes: Bool, +core: K.State, +q: M.QRec, qid: Nat, seal: Nat, choice: String, signed: Bool, ts: Nat) -> AnsRes:
  match is_yes:
    case True{}:
      try_answer_sig(core, qid, core_item_ver(core, q_item_id(q)), seal, ts, Bool.and(M.q_needs_sig(core, q), Bool.not(signed)))
    case False{}: try_non_yes(String.eq(choice, "no"), core, qid, seal, ts)

def try_answer_m(core: K.State, mq: Maybe<&2, M.QRec>, qid: Nat, seal: Nat, +choice: String, signed: Bool, ts: Nat) -> AnsRes:
  match mq:
    case None{}: AnsRefused{"unknown_question"}
    case Some{q}: try_answer_choice(String.eq(choice, "yes"), core, q, qid, seal, choice, signed, ts)

def try_answer(app: M.AppState, +qid: Nat, seal: Nat, choice: String, signed: Bool, ts: Nat) -> AnsRes:
  match app:
    case M.AppState{core, _, _, _, qs, _, _, _}:
      try_answer_m(core, M.q_find(qs, qid), qid, seal, choice, signed, ts)

def apply_answer_res(app: M.AppState, +eid: String, +qid: Nat, ch: String, sg: Bool, +ts: Nat, res: AnsRes) -> M.AppState:
  match app res:
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} AnsReleased{s2, fence}:
      M.AppState{s2, bump_clock(cm, ts), jobs, order, set_q_state(qs, qid, M.QsAnswered{ch, fence, ts, sg}), Map.set(&2, String, se, eid, "ok"), eq, rej}
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} AnsClosed{s2}:
      M.AppState{s2, bump_clock(cm, ts), jobs, order, set_q_state(qs, qid, M.QsRefused{ts, sg}), Map.set(&2, String, se, eid, "ok"), eq, rej}
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} AnsRefused{why}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, why)}

def finish_dismiss(app: M.AppState, +eid: String, +qid: Nat, +ts: Nat, out: K.Outcome) -> M.AppState:
  match app out:
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} K.Out{c2, K.BoardNote{_, K.Dismissed{_}}}:
      M.AppState{c2, bump_clock(cm, ts), jobs, order, set_q_state(qs, qid, M.QsDismissed{}), Map.set(&2, String, se, eid, "ok"), eq, rej}
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, rej}

def apply_dismiss(app: M.AppState, +ts: Nat, eid: String, +qid: Nat) -> M.AppState:
  match app:
    case M.AppState{+c, cm, jobs, order, qs, se, eq, rej}:
      finish_dismiss(M.AppState{c, cm, jobs, order, qs, se, eq, rej}, eid, qid, ts, K.step(c, K.Owner{0n, core_next(c), ts, K.DismissQ{qid}}))

def finish_withdraw(app: M.AppState, +eid: String, +qid: Nat, +r: Nat, +ts: Nat, out: K.Outcome) -> M.AppState:
  match app out:
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} K.Out{c2, K.BoardNote{_, K.Withdrawn{_, _}}}:
      M.AppState{c2, bump_clock(cm, ts), jobs, order, set_q_state(qs, qid, M.QsWithdrawn{r}), Map.set(&2, String, se, eid, "ok"), eq, rej}
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, rej}

def apply_withdraw(app: M.AppState, +ts: Nat, eid: String, +qid: Nat, +r: Nat) -> M.AppState:
  match app:
    case M.AppState{+c, cm, jobs, order, qs, se, eq, rej}:
      finish_withdraw(M.AppState{c, cm, jobs, order, qs, se, eq, rej}, eid, qid, r, ts, K.step(c, K.RecordAt{ts, K.WithdrawQ{qid, r}}))

def reclassify_open_qs(qs: +List<M.QRec>, +c: K.State, +all_cards: Bool, +key: String, +rk: K.Risk) -> K.State:
  match qs:
    case Nil{}: c
    case Con{M.QRec{_, _, seal, _, jk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}, rest}:
      hit = Bool.or(all_cards, String.eq(jk, key))
      c2 = Bool.pick(K.State, hit, core_step_state(K.step(c, K.Classify{seal, rk})), c)
      reclassify_open_qs(rest, c2, all_cards, key, rk)
    case Con{_, rest}: reclassify_open_qs(rest, c, all_cards, key, rk)

def apply_policy(app: M.AppState, +ts: Nat, eid: String, +scope: String, +key: String, +level: String) -> M.AppState:
  match app:
    case M.AppState{+c, +cm, jobs, order, +qs, se, eq, rej}:
      +lv = M.parse_risk(level)
      +signers = String.eq(scope, "signers")
      +is_board = Bool.or(signers, String.eq(scope, "board"))
      +is_card = String.eq(scope, "card")
      +pol0 = cm_policy(cm)
      +raised = Bool.pick(M.BoardPolicy, is_board, M.policy_raise_board(pol0, lv),
        Bool.pick(M.BoardPolicy, is_card, M.policy_raise_card(pol0, key, lv), pol0))
      pol2 = Bool.pick(M.BoardPolicy, signers, M.set_signers(raised, key), raised)
      c2 = Bool.pick(K.State, Bool.and(Bool.or(is_board, is_card), Ch.risk_needs_sig(lv)),
        reclassify_open_qs(qs, c, is_board, key, M.risk_to_core(lv)), c)
      M.AppState{c2, with_policy(cm, ts, pol2), jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}

def apply_hold_start(app: M.AppState, +ts: Nat, +eid: String, op: String, qid: Nat, seal: Nat, card_rev: Nat, ctx_sha: String, delay: Nat, sign_text: String) -> M.AppState:
  match app:
    case M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      st = Hold.receive(Hold.HNone{}, ts, delay)
      hs2 = M.hold_put(M.policy_holds(pol), eid, M.HoldRec{eid, op, qid, seal, card_rev, ctx_sha, sign_text, st})
      M.AppState{c, with_policy(cm, ts, M.policy_set_holds(pol, hs2)), jobs, order, qs, Map.set(&2, String, se, eid, "held"), eq, rej}

def finish_hold_shown(mh: Maybe<&2, M.HoldRec>, app: M.AppState, +ts: Nat, +eid: String, +hid: String, tty: Bool, tot: Nat, bot: Nat) -> M.AppState:
  match mh app:
    case None{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "unknown_hold")}
    case Some{M.HoldRec{id, op, q, sl, rev, ctx, txt, st}} M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      hs2 = M.hold_put(M.policy_holds(pol), hid, M.HoldRec{id, op, q, sl, rev, ctx, txt, Hold.mark_shown(st, ts, Hold.Disp{tty, tot, bot})})
      M.AppState{c, with_policy(cm, ts, M.policy_set_holds(pol, hs2)), jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}

def apply_hold_shown(app: M.AppState, ts: Nat, eid: String, +hid: String, tty: Bool, tot: Nat, bot: Nat) -> M.AppState:
  match app:
    case M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      finish_hold_shown(M.hold_find(M.policy_holds(cm_policy(cm)), hid), M.AppState{c, cm, jobs, order, qs, se, eq, rej}, ts, eid, hid, tty, tot, bot)

def finish_hold_cancel(mh: Maybe<&2, M.HoldRec>, app: M.AppState, +ts: Nat, +eid: String, +hid: String, +reason: String) -> M.AppState:
  match mh app:
    case None{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "unknown_hold")}
    case Some{M.HoldRec{id, op, q, sl, rev, ctx, txt, +st}} M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      +hs = M.policy_holds(pol)
      hs2 = Bool.pick(+List<M.HoldRec>, Hold.is_active(st), Target.cancel(hs, op, q, String.eq(reason, "writer_restarted")), hs)
      M.AppState{c, with_policy(cm, ts, M.policy_set_holds(pol, hs2)), jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}

def apply_hold_cancel(app: M.AppState, ts: Nat, eid: String, +hid: String, reason: String) -> M.AppState:
  match app:
    case M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      finish_hold_cancel(M.hold_find(M.policy_holds(cm_policy(cm)), hid), M.AppState{c, cm, jobs, order, qs, se, eq, rej}, ts, eid, hid, reason)

def commit_hold_renew_if(ok: Bool, +c: K.State, sl_cur: Nat, +rseq: Nat, cseq: Nat, bid: String, pol: M.BoardPolicy, jobs: +Map<&2, M.JobRec>, order: +List<String>, qs: +List<M.QRec>, se: +Map<&2, String>, eq: +Map<&2, Nat>, rej: +Map<&2, String>, +ts: Nat, +eid: String, sun: Nat) -> M.AppState:
  match ok:
    case True{}:
      M.AppState{core_step_state(K.step(c, K.Owner{0n, core_next(c), ts, K.Renew{sun}})),
        M.CMeta{ts, sl_cur, 1n+rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
    case False{}:
      M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "stale_renew_seq")}

def commit_hold_renew(app2: M.AppState, ts: Nat, eid: String, sun: Nat, rev: Nat) -> M.AppState:
  match app2:
    case M.AppState{c, M.CMeta{_, sl_cur, +rseq, cseq, bid, pol}, jobs, order, qs, se, eq, rej}:
      commit_hold_renew_if(Nat.is_eq(rev, rseq), c, sl_cur, rseq, cseq, bid, pol, jobs, order, qs, se, eq, rej, ts, eid, sun)

def commit_hold_resume_if(ok: Bool, +c: K.State, sl_cur: Nat, rseq: Nat, cseq: Nat, bid: String, pol: M.BoardPolicy, jobs: +Map<&2, M.JobRec>, order: +List<String>, qs: +List<M.QRec>, se: +Map<&2, String>, eq: +Map<&2, Nat>, rej: +Map<&2, String>, +ts: Nat, +eid: String) -> M.AppState:
  match ok:
    case True{}:
      M.AppState{core_step_state(K.step(c, K.Owner{0n, core_next(c), ts, K.Resume{}})),
        M.CMeta{ts, 0n, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
    case False{}:
      M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "not_stopped_or_stale_stop")}

def commit_hold_resume(app2: M.AppState, ts: Nat, eid: String, sl: Nat) -> M.AppState:
  match app2:
    case M.AppState{+c, M.CMeta{_, +sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, se, eq, rej}:
      ok = Bool.and(M.core_stopped(c), Bool.and(Nat.is_lt(0n, sl_cur), Nat.is_eq(sl, sl_cur)))
      commit_hold_resume_if(ok, c, sl_cur, rseq, cseq, bid, pol, jobs, order, qs, se, eq, rej, ts, eid)

def commit_hold_clock_if(ok: Bool, +c: K.State, sl_cur: Nat, rseq: Nat, +cseq: Nat, bid: String, pol: M.BoardPolicy, jobs: +Map<&2, M.JobRec>, order: +List<String>, qs: +List<M.QRec>, se: +Map<&2, String>, eq: +Map<&2, Nat>, rej: +Map<&2, String>, +ts: Nat, +eid: String, tgt: Nat) -> M.AppState:
  match ok:
    case True{}:
      M.AppState{apply_clock_reset(c, ts),
        M.CMeta{tgt, sl_cur, rseq, 1n+cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
    case False{}:
      M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "stale_clock_seq")}

def commit_hold_clock(app2: M.AppState, ts: Nat, eid: String, tgt: Nat, rev: Nat) -> M.AppState:
  match app2:
    case M.AppState{c, M.CMeta{_, sl_cur, rseq, +cseq, bid, pol}, jobs, order, qs, se, eq, rej}:
      commit_hold_clock_if(Nat.is_eq(rev, cseq), c, sl_cur, rseq, cseq, bid, pol, jobs, order, qs, se, eq, rej, ts, eid, tgt)

def commit_hold_op_3(is_clk: Bool, +app2: M.AppState, +ts: Nat, +eid: String, +q: Nat, +sl: Nat, rev: Nat) -> M.AppState:
  match is_clk:
    case True{}: commit_hold_clock(app2, ts, eid, q, rev)
    case False{}: apply_answer_res(app2, eid, q, "yes", True{}, ts, try_answer(app2, q, sl, "yes", True{}, ts))

def commit_hold_op_2(is_res: Bool, op: String, app2: M.AppState, ts: Nat, eid: String, q: Nat, sl: Nat, rev: Nat) -> M.AppState:
  match is_res:
    case True{}: commit_hold_resume(app2, ts, eid, sl)
    case False{}: commit_hold_op_3(String.eq(op, "reset-clock"), app2, ts, eid, q, sl, rev)

def commit_hold_op_1(is_ren: Bool, +op: String, app2: M.AppState, ts: Nat, eid: String, q: Nat, sl: Nat, rev: Nat) -> M.AppState:
  match is_ren:
    case True{}: commit_hold_renew(app2, ts, eid, q, rev)
    case False{}: commit_hold_op_2(String.eq(op, "resume"), op, app2, ts, eid, q, sl, rev)

def commit_hold_op(+op: String, app2: M.AppState, ts: Nat, eid: String, q: Nat, sl: Nat, rev: Nat) -> M.AppState:
  commit_hold_op_1(String.eq(op, "renew"), op, app2, ts, eid, q, sl, rev)

def commit_hold_eff(ok: Bool, app: M.AppState, +ts: Nat, +eid: String, +hid: String, id: String, +op: String, +q: Nat, +sl: Nat, +rev: Nat, ctx: String, txt: String, st2: Hold.HoldState) -> M.AppState:
  match ok app:
    case False{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "hold_not_ready")}
    case True{} M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      +pol = cm_policy(cm)
      hs2 = M.hold_put(M.policy_holds(pol), hid, M.HoldRec{id, op, q, sl, rev, ctx, txt, st2})
      app2 : M.AppState = M.AppState{c, with_policy(cm, ts, M.policy_set_holds(pol, hs2)), jobs, order, qs, se, eq, rej}
      commit_hold_op(op, app2, ts, eid, q, sl, rev)

def finish_hold_commit(mh: Maybe<&2, M.HoldRec>, app: M.AppState, +ts: Nat, +eid: String, +hid: String) -> M.AppState:
  match mh app:
    case None{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "unknown_hold")}
    case Some{M.HoldRec{id, op, q, sl, rev, ctx, txt, +st}} app0:
      +st2 = Hold.commit(st, ts)
      commit_hold_eff(Bool.and(Hold.is_active(st), Hold.is_effective(st2)), app0, ts, eid, hid, id, op, q, sl, rev, ctx, txt, st2)

def apply_hold_commit(app: M.AppState, ts: Nat, eid: String, +hid: String) -> M.AppState:
  match app:
    case M.AppState{c, +cm, jobs, order, qs, se, eq, rej}:
      finish_hold_commit(M.hold_find(M.policy_holds(cm_policy(cm)), hid), M.AppState{c, cm, jobs, order, qs, se, eq, rej}, ts, eid, hid)
