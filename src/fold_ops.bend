# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./words.bend as W
import ./model.bend as M
import ../flow/attention/kernel.bend as A

# Pure state transition helpers backed by core/kernel.bend.

def clamp_now(+raw: Nat, +last_at: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_le(last_at, raw), raw, last_at)

def bump_clock(cm: M.ClockMeta, ts: Nat) -> M.ClockMeta:
  match cm:
    case M.CMeta{_, sl, rs, cs}: M.CMeta{ts, sl, rs, cs}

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
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} K.Out{s_fin, K.BoardNote{_, K.Held{+qid, it, _, _, _}}}:
      finish_ask_u(s_fin, bump_clock(cm, ts), ensure_job(jobs, order, jk, ti, ts), qs, se, eq, rej, eid, qid,
        M.QRec{qid, it, seal, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, M.QsOpen{}})
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, Map.set(&2, String, rej, eid, "ask_denied")}

def apply_ask(app: M.AppState, +ts: Nat, eid: String, +seal: Nat, jk: String, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match app:
    case M.AppState{+c0, cm, jobs, order, qs, se, eq, rej}:
      +n0 = core_next(c0)
      +c1 = core_step_state(K.step(c0, K.Owner{0n, n0, ts, K.Accept{n0, 1n, 0n, Con{1n, Nil{}}, Nil{}}}))
      +c2 = core_step_state(K.step(c1, K.Classify{seal, W.risk_of_kind(kd)}))
      out = K.step(c2, K.Propose{core_next(c2), ts, K.Ask{n0, make_plan(seal, ts)}})
      finish_ask(M.AppState{c0, cm, jobs, order, qs, se, eq, rej}, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, seal, out)

def finish_replace(app: M.AppState, +eid: String, oq: Nat, jk: String, kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String, +ts: Nat, seal: Nat, out: K.Outcome) -> M.AppState:
  match app out:
    case M.AppState{_, cm, jobs, order, qs, se, eq, rej} K.Out{s_fin, K.BoardNote{_, K.Held{+qid, it, _, _, _}}}:
      qs1 = set_q_state(qs, oq, M.QsReplaced{qid})
      M.AppState{s_fin, bump_clock(cm, ts), jobs, order,
        M.q_put(qs1, qid, M.QRec{qid, it, seal, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, ts, M.QsOpen{}}),
        Map.set(&2, String, se, eid, "ok"), Map.set(&2, Nat, eq, eid, qid), rej}
    case M.AppState{c, cm, jobs, order, qs, se, eq, rej} _:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "denied"), eq, Map.set(&2, String, rej, eid, "replace_denied")}

def replace_downgrade_ok(downgraded: Bool, app: M.AppState, +ts: Nat, +eid: String, +seal: Nat, +oq: Nat, jk: String, +kd: String, ti: String, bd: String, dt: String, rc: String, wh: String, mw: String, cs: String) -> M.AppState:
  match downgraded app:
    case True{} M.AppState{c, cm, jobs, order, qs, se, eq, rej}:
      M.AppState{c, bump_clock(cm, ts), jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, "cannot_downgrade_risk")}
    case False{} M.AppState{+c0, cm, jobs, order, qs, se, eq, rej}:
      +c1 = core_step_state(K.step(c0, K.Classify{seal, W.risk_of_kind(kd)}))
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

def try_answer_sig(core: K.State, qid: Nat, seal: Nat, ts: Nat, blocked_sig: Bool) -> AnsRes:
  match blocked_sig:
    case True{}: AnsRefused{"needs_signature"}
    case False{}: eval_core_answer(K.step(core, K.Owner{0n, 0n, ts, K.AnswerQ{qid, 0n, seal}}))

def try_answer_choice(is_yes: Bool, +core: K.State, q: M.QRec, qid: Nat, seal: Nat, choice: String, signed: Bool, ts: Nat) -> AnsRes:
  match is_yes:
    case True{}: try_answer_sig(core, qid, seal, ts, Bool.and(M.q_needs_sig(core, q), Bool.not(signed)))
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
