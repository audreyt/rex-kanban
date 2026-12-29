# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ../rules/channel/kernel.bend as Ch
import ../rules/hold/kernel.bend as Hold
import ../core/kernel.bend as K
import ./words.bend as W
import ./fnv.bend as H

# Pure domain model: jobs, questions, groups, clock/auth metadata, and Rex status.

type QState is Data:
  QsOpen{}
  QsAnswered{choice: String, fence: Nat, at: Nat, signed: Bool}
  QsRefused{at: Nat, signed: Bool}
  QsReplaced{by: Nat}
  QsDismissed{}
  QsWithdrawn{reason: Nat}

type QRec is Data:
  QRec{
    qid: Nat,
    item_id: Nat,
    seal: Nat,
    eid: String,
    job_key: String,
    kind: String,
    title: String,
    body: String,
    details: String,
    rec: String,
    why: String,
    meanwhile: String,
    cost: String,
    asked_at: Nat,
    status: QState
  }

type Times is Data:
  Times{updated_at: Nat, news_at: Nat, seen_at: Nat, previous_news_high: Nat}

type JobRec is Data:
  JobRec{
    key: String,
    name: String,
    state: String,
    asked: String,
    report: String,
    next_step: String,
    times: Times,
    revision: Nat,
    seen_revision: Nat
  }

type HoldRec is Data:
  HoldRec{
    hold_eid: String,
    op: String,
    qid: Nat,
    seal: Nat,
    card_rev: Nat,
    ctx_sha: String,
    sign_text: String,
    state: Hold.HoldState
  }

type BoardPolicy is Data:
  Policy{
    board_floor: Ch.RiskLevel,
    card_floors: +Map<&2, Ch.RiskLevel>,
    holds: +List<HoldRec>,
    signers: String,
    bad_lines: Nat
  }

type ClockMeta is Data:
  CMeta{last_at: Nat, stop_line: Nat, renew_seq: Nat, clock_seq: Nat, board_id: String, policy: BoardPolicy}

type AppState is Data:
  AppState{
    core: K.State,
    clock: ClockMeta,
    jobs: +Map<&2, JobRec>,
    job_order: +List<String>,
    questions: +List<QRec>,
    seen_eids: +Map<&2, String>,
    eid_qid: +Map<&2, Nat>,
    rejections: +Map<&2, String>
  }

def empty_policy() -> BoardPolicy:
  Policy{Ch.RlLocal{}, Map.new(&2, Ch.RiskLevel), Nil{}, "", 0n}

def empty_app() -> AppState:
  s0 = K.initial(0n, K.PairCost{0n, 0n}, 3n, 3600000n, 180000n)
  AppState{s0, CMeta{0n, 0n, 0n, 0n, "", empty_policy()}, Map.new(&2, JobRec), Nil{}, Nil{}, Map.new(&2, String), Map.new(&2, Nat), Map.new(&2, String)}

def kind_risk(+kd: String) -> Ch.RiskLevel:
  Bool.pick(Ch.RiskLevel, W.kind_is_undoable(kd), Ch.RlLocal{},
    Bool.pick(Ch.RiskLevel, W.kind_is_protected(kd), Ch.RlProtected{}, Ch.RlUnknown{}))

def parse_risk(+lv: String) -> Ch.RiskLevel:
  Bool.pick(Ch.RiskLevel, String.eq(lv, "protected"), Ch.RlProtected{},
    Bool.pick(Ch.RiskLevel, String.eq(lv, "unknown"), Ch.RlUnknown{}, Ch.RlLocal{}))

def risk_to_core(r: Ch.RiskLevel) -> K.Risk:
  match r:
    case Ch.RlLocal{}: K.Local{}
    case Ch.RlProtected{}: K.Protected{}
    case Ch.RlUnknown{}: K.Unknown{}

def policy_board_floor(p: BoardPolicy) -> Ch.RiskLevel:
  match p:
    case Policy{bf, _, _, _, _}: bf

def map_get_risk_val(p: Map<&2, Ch.RiskLevel> & Ch.RiskLevel) -> Ch.RiskLevel:
  match p:
    case (_, v): v

def get_card_floor_has(m: +Map<&2, Ch.RiskLevel>, key: String, has: Bool) -> Ch.RiskLevel:
  match has:
    case False{}: Ch.RlLocal{}
    case True{}: map_get_risk_val(Map.get(Ch.RiskLevel, Ch.RlLocal{}, m, key))

def get_card_floor_p(p: Map<&2, Ch.RiskLevel> & Bool, key: String) -> Ch.RiskLevel:
  match p:
    case (m2, has): get_card_floor_has(m2, key, has)

def policy_card_floor(p: BoardPolicy, +key: String) -> Ch.RiskLevel:
  match p:
    case Policy{_, cf, _, _, _}: get_card_floor_p(Map.has(&2, Ch.RiskLevel, cf, key), key)

def policy_holds(p: BoardPolicy) -> +List<HoldRec>:
  match p:
    case Policy{_, _, hs, _, _}: hs

def policy_signers(p: BoardPolicy) -> String:
  match p:
    case Policy{_, _, _, ids, _}: ids

def policy_bad_lines(p: BoardPolicy) -> Nat:
  match p:
    case Policy{_, _, _, _, bad}: bad

def inc_bad_lines(p: BoardPolicy) -> BoardPolicy:
  match p:
    case Policy{bf, cf, hs, ids, bad}: Policy{bf, cf, hs, ids, 1n+bad}

def app_bad_lines(app: AppState) -> Nat:
  match app:
    case AppState{_, CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}: policy_bad_lines(pol)

def set_signers(p: BoardPolicy, ids: String) -> BoardPolicy:
  match p:
    case Policy{bf, cf, hs, _, bad}: Policy{bf, cf, hs, ids, bad}

def policy_raise_board(p: BoardPolicy, lv: Ch.RiskLevel) -> BoardPolicy:
  match p:
    case Policy{bf, cf, hs, ids, bad}: Policy{Ch.risk_join(bf, lv), cf, hs, ids, bad}

def policy_raise_card(p: BoardPolicy, +key: String, lv: Ch.RiskLevel) -> BoardPolicy:
  match p:
    case Policy{bf, +cf, hs, ids, bad}:
      cur = get_card_floor_p(Map.has(&2, Ch.RiskLevel, cf, key), key)
      Policy{bf, Map.set(&2, Ch.RiskLevel, cf, key, Ch.risk_join(cur, lv)), hs, ids, bad}

def policy_set_holds(p: BoardPolicy, hs: +List<HoldRec>) -> BoardPolicy:
  match p:
    case Policy{bf, cf, _, ids, bad}: Policy{bf, cf, hs, ids, bad}

def hold_find(hs: +List<HoldRec>, +hid: String) -> Maybe<&2, HoldRec>:
  match hs:
    case Nil{}: None{}
    case Con{HoldRec{+id, op, q, sl, rev, ctx, txt, st}, t}:
      Bool.pick(Maybe<&2, HoldRec>, String.eq(id, hid),
        Some{HoldRec{id, op, q, sl, rev, ctx, txt, st}},
        hold_find(t, hid))

def hold_put(hs: +List<HoldRec>, +hid: String, +h: HoldRec) -> +List<HoldRec>:
  match hs:
    case Nil{}: Con{h, Nil{}}
    case Con{HoldRec{+id, op, q, sl, rev, ctx, txt, st}, +t}:
      Bool.pick(+List<HoldRec>, String.eq(id, hid),
        Con{h, t},
        Con{HoldRec{id, op, q, sl, rev, ctx, txt, st}, hold_put(t, hid, h)})

def hold_is_pending(st: Hold.HoldState) -> Bool:
  match st:
    case Hold.HPending{_, _}: True{}
    case _: False{}

def hold_is_shown(st: Hold.HoldState) -> Bool:
  match st:
    case Hold.HShown{_, _}: True{}
    case _: False{}

def first_pending_hold(hs: +List<HoldRec>) -> Maybe<&2, HoldRec>:
  match hs:
    case Nil{}: None{}
    case Con{HoldRec{id, op, q, sl, rev, ctx, txt, +st}, t}:
      Bool.pick(Maybe<&2, HoldRec>, hold_is_pending(st),
        Some{HoldRec{id, op, q, sl, rev, ctx, txt, st}},
        first_pending_hold(t))

def first_shown_hold(hs: +List<HoldRec>) -> Maybe<&2, HoldRec>:
  match hs:
    case Nil{}: None{}
    case Con{HoldRec{id, op, q, sl, rev, ctx, txt, +st}, t}:
      Bool.pick(Maybe<&2, HoldRec>, hold_is_shown(st),
        Some{HoldRec{id, op, q, sl, rev, ctx, txt, st}},
        first_shown_hold(t))

def first_active_hold(hs: +List<HoldRec>) -> Maybe<&2, HoldRec>:
  match hs:
    case Nil{}: None{}
    case Con{HoldRec{id, op, q, sl, rev, ctx, txt, +st}, t}:
      Bool.pick(Maybe<&2, HoldRec>, Hold.is_active(st),
        Some{HoldRec{id, op, q, sl, rev, ctx, txt, st}},
        first_active_hold(t))

def active_holds_of(hs: +List<HoldRec>) -> +List<HoldRec>:
  match hs:
    case Nil{}: Nil{}
    case Con{HoldRec{id, op, q, sl, rev, ctx, txt, +st}, +t}:
      +rest = active_holds_of(t)
      Bool.pick(+List<HoldRec>, Hold.is_active(st),
        Con{HoldRec{id, op, q, sl, rev, ctx, txt, st}, rest},
        rest)

def match_view_str(+given: Nat, asked: Nat, current: Nat, shown: Nat, seal: Nat, shown_rev: Nat, live_rev: Nat, +shown_ctx: String, +live_ctx: String) -> Bool:
  Bool.and(
    Rule.matches_view(given, asked, current, shown, seal, shown_rev, live_rev, U32.to_nat(H.fnv32(shown_ctx)), U32.to_nat(H.fnv32(live_ctx))),
    String.eq(shown_ctx, live_ctx))

def core_stopped(c: K.State) -> Bool:
  match c:
    case K.St{_, K.Guard{st, _, _, _, _, _, _}, _, _, _, _, _, _, _, _, _, _, _}: st

def core_sunset(c: K.State) -> Nat:
  match c:
    case K.St{_, K.Guard{_, sun, _, _, _, _, _}, _, _, _, _, _, _, _, _, _, _, _}: sun

def count_running_items(xs: +List<K.Item>) -> Nat:
  match xs:
    case Nil{}: 0n
    case Con{K.ItemOf{_, _, _, _, _, _, _, _, _, K.ItRunning{_, _}, _}, t}: 1n+count_running_items(t)
    case Con{_, t}: count_running_items(t)

def count_spent_board(xs: +List<K.QEntry>) -> Nat:
  match xs:
    case Nil{}: 0n
    case Con{K.QAt{_, K.QSpent{_}}, t}: 1n+count_spent_board(t)
    case Con{_, t}: count_spent_board(t)

def core_running_count(c: K.State) -> Nat:
  match c:
    case K.St{_, _, _, _, _, _, items, _, _, _, _, _, _}: count_running_items(items)

def core_spent_count(c: K.State) -> Nat:
  match c:
    case K.St{_, _, _, _, _, _, _, bd, _, _, _, _, _}: count_spent_board(bd)

def q_is_open(q: QRec) -> Bool:
  match q:
    case QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, QsOpen{}}: True{}
    case _: False{}

def q_open_for_job(qs: +List<QRec>, +key: String) -> Maybe<&2, QRec>:
  match qs:
    case Nil{}: None{}
    case Con{QRec{qid, it, sl, eid, +jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st}, tail}:
      match st:
        case QsOpen{}:
          Bool.pick(Maybe<&2, QRec>, String.eq(jk, key),
            Some{QRec{qid, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, QsOpen{}}},
            q_open_for_job(tail, key))
        case _:
          q_open_for_job(tail, key)

def q_find(qs: +List<QRec>, +qid: Nat) -> Maybe<&2, QRec>:
  match qs:
    case Nil{}: None{}
    case Con{QRec{+id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st}, tail}:
      Bool.pick(Maybe<&2, QRec>, Nat.is_eq(id, qid),
        Some{QRec{id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st}},
        q_find(tail, qid))

def q_put(qs: +List<QRec>, +qid: Nat, +q: QRec) -> +List<QRec>:
  match qs:
    case Nil{}: Con{q, Nil{}}
    case Con{QRec{+id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st}, +tail}:
      Bool.pick(+List<QRec>, Nat.is_eq(id, qid),
        Con{q, tail},
        Con{QRec{id, it, sl, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs, at, st}, q_put(tail, qid, q)})

def q_needs_sig(core: K.State, q: QRec) -> Bool:
  match core q:
    case K.St{_, _, _, _, fls, _, _, _, _, _, _, _, _} QRec{_, _, seal, _, _, kind, _, _, _, _, _, _, _, _, _}:
      Bool.or(Bool.not(W.kind_is_undoable(kind)), Bool.not(K.floor_safe(fls, seal)))

type GroupKind is Data:
  GrpWaiting{}
  GrpReady{}
  GrpWorking{}
  GrpStopped{}
  GrpDone{}

def opt_is_some(m: Maybe<&2, QRec>) -> Bool:
  match m:
    case Some{_}: True{}
    case None{}: False{}

def job_has_open_q(qs: +List<QRec>, key: String) -> Bool:
  opt_is_some(q_open_for_job(qs, key))

def job_group_st(+st: String, news_at: Nat, seen_at: Nat, waiting: Bool) -> GroupKind:
  match waiting:
    case True{}: GrpWaiting{}
    case False{}:
      Bool.pick(GroupKind, String.eq(st, "done"),
        Bool.pick(GroupKind, Rule.review(news_at, seen_at), GrpReady{}, GrpDone{}),
        Bool.pick(GroupKind, String.eq(st, "running"), GrpWorking{}, GrpStopped{}))

def job_group(qs: +List<QRec>, job: JobRec) -> GroupKind:
  match job:
    case JobRec{key, _, st, _, _, _, _, rev, seen}:
      job_group_st(st, rev, seen, job_has_open_q(qs, key))

def group_eq(a: GroupKind, b: GroupKind) -> Bool:
  match a b:
    case GrpWaiting{} GrpWaiting{}: True{}
    case GrpReady{} GrpReady{}: True{}
    case GrpWorking{} GrpWorking{}: True{}
    case GrpStopped{} GrpStopped{}: True{}
    case GrpDone{} GrpDone{}: True{}
    case _ _: False{}

def map_get_val(p: Map<&2, JobRec> & JobRec) -> Maybe<&2, JobRec>:
  match p:
    case (_, j): Some{j}

def get_job_has(jobs: +Map<&2, JobRec>, key: String, has: Bool) -> Maybe<&2, JobRec>:
  match has:
    case False{}: None{}
    case True{}: map_get_val(Map.get(JobRec, JobRec{"", "", "", "", "", "", Times{0n,0n,0n,0n}, 0n, 0n}, jobs, key))

def get_job_p(p: Map<&2, JobRec> & Bool, key: String) -> Maybe<&2, JobRec>:
  match p:
    case (m2, has): get_job_has(m2, key, has)

def get_job(jobs: +Map<&2, JobRec>, +key: String) -> Maybe<&2, JobRec>:
  get_job_p(Map.has(&2, JobRec, jobs, key), key)

def group_jobs_cons(j: JobRec, rest: +List<JobRec>, match_g: Bool) -> +List<JobRec>:
  match match_g:
    case True{}: Con{j, rest}
    case False{}: rest

def group_jobs_one(mj: Maybe<&2, JobRec>, qs: +List<QRec>, g: GroupKind, rest: +List<JobRec>) -> +List<JobRec>:
  match mj:
    case None{}: rest
    case Some{+j}: group_jobs_cons(j, rest, group_eq(job_group(qs, j), g))

def group_jobs(+jobs: +Map<&2, JobRec>, order: +List<String>, +qs: +List<QRec>, +g: GroupKind) -> +List<JobRec>:
  match order:
    case Nil{}: Nil{}
    case Con{k, t}: group_jobs_one(get_job(jobs, k), qs, g, group_jobs(jobs, t, qs, g))

# Rex OSC 7501 status for the whole program.
type RexStatus is Data:
  StBlocked{job_name: String, q_title: String}
  StWorking{}
  StIdle{}

def first_open_q(qs: +List<QRec>) -> Maybe<&2, QRec>:
  match qs:
    case Nil{}: None{}
    case Con{+q, t}:
      Bool.pick(Maybe<&2, QRec>, q_is_open(q), Some{q}, first_open_q(t))

def job_name_opt(mj: Maybe<&2, JobRec>, key: String, fallback: String) -> String:
  match mj:
    case Some{JobRec{_, +nm, _, _, _, _, _, _, _}}:
      Bool.pick(String, String.is_empty(nm), key, nm)
    case None{}: fallback

def job_name_or(jobs: +Map<&2, JobRec>, +key: String, fallback: String) -> String:
  job_name_opt(get_job(jobs, key), key, fallback)

def list_non_empty(xs: +List<JobRec>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{_, _}: True{}

def compute_status_q(jobs: +Map<&2, JobRec>, order: +List<String>, qs: +List<QRec>, mq: Maybe<&2, QRec>) -> RexStatus:
  match mq:
    case Some{QRec{_, _, _, _, jk, _, +ti, _, _, _, _, _, _, _, _}}:
      StBlocked{job_name_or(jobs, jk, ti), ti}
    case None{}:
      Bool.pick(RexStatus, list_non_empty(group_jobs(jobs, order, qs, GrpWorking{})), StWorking{}, StIdle{})

def compute_status(app: AppState) -> RexStatus:
  match app:
    case AppState{_, _, jobs, order, +qs, _, _, _}:
      compute_status_q(jobs, order, qs, first_open_q(qs))

def job_needs_review_m(mj: Maybe<&2, JobRec>, qs: +List<QRec>) -> Bool:
  match mj:
    case None{}: False{}
    case Some{j}: group_eq(job_group(qs, j), GrpReady{})

def job_needs_review(app: AppState, key: String) -> Bool:
  match app:
    case AppState{_, _, jobs, _, qs, _, _, _}:
      job_needs_review_m(get_job(jobs, key), qs)
