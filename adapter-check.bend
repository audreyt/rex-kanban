# SPDX-License-Identifier: CC0-1.0
# Executable checks over the real Bend adapters (compiled & run by verify.py adapter).
import Base
import ./core/kernel.bend as K
import ./rules/hold/kernel.bend as Hold
import ./src/codec.bend as C
import ./src/model.bend as M
import ./src/fold.bend as F
import ./src/fold_ops.bend as O
import ./src/order.bend as Ord
import ./src/role.bend as Role
import ./src/snapshot.bend as Snap
import ./src/screen.bend as SC
import ./src/screen_list.bend as SL
import ./src/osc.bend as OS
import ./src/action.bend as AC
import ./src/inbox_gate.bend as IG
import ./src/delivery.bend as D
import ./src/webauthn_sig.bend as WS
import ./src/receipts.bend as RS
import ./src/wait_path.bend as WP
import ./web/page/board.bend as WebBoard
import ./src/hold_target.bend as Target
import ./src/review_cursor.bend as RC
import ./src/writer_receipt.bend as WR
import ./src/width.bend as U
import ./src/sign_text.bend as ST
import ./src/display.bend as Display
import ./rules/review/kernel.bend as Review

def sample_job(+k: String, st: String, rev: Nat, seen: Nat) -> M.JobRec:
  M.JobRec{k, k, st, "", "", "", M.Times{10n, 10n, 0n, 0n}, rev, seen}

def open_q_for(k: String) -> +List<M.QRec>:
  Con{M.QRec{1n, 1n, 2n, "e1", k, "send", "Approve?", "", "", "", "", "", "", 10n, M.QsOpen{}}, Nil{}}

def row_time(xs: +List<Ord.Row>) -> Nat:
  match xs:
    case Con{Ord.At{t, _}, _}: t
    case Nil{}: 0n

def row_key(xs: +List<Ord.Row>) -> String:
  match xs:
    case Con{Ord.At{_, M.JobRec{k, _, _, _, _, _, _, _, _}}, _}: k
    case Nil{}: ""

def fold_events(evs: +List<C.LedgerEvent>, acc: F.FoldAcc) -> F.FoldAcc:
  match evs:
    case Nil{}: acc
    case Con{e, t}: fold_events(t, F.fold_line(acc, C.format_line(e)))

def app_of(acc: F.FoldAcc) -> M.AppState:
  match acc:
    case F.FoldAcc{_, _, app, _}: app

def setup_with_open_q() -> F.FoldAcc:
  fold_events(
    Con{C.EvSetup{100n, "e0", 100000n},
    Con{C.EvJob{101n, "e1", "k1", "Task", "running", "", "Plan A", ""},
    Con{C.EvAsk{102n, "e2", "k1", "send", "Approve?", "", "", "", "", "", ""}, Nil{}}}},
    F.empty_fold())

def setup_with_changed_card() -> F.FoldAcc:
  fold_events(
    Con{C.EvJob{103n, "e3", "k1", "Task", "running", "", "Plan B", ""}, Nil{}},
    setup_with_open_q())

def qid_opt(mq: Maybe<&2, M.QRec>) -> Nat:
  match mq:
    case Some{M.QRec{qid, _, _, _, _, _, _, _, _, _, _, _, _, _, _}}: qid
    case None{}: 0n

def seal_opt(mq: Maybe<&2, M.QRec>) -> Nat:
  match mq:
    case Some{M.QRec{_, _, sl, _, _, _, _, _, _, _, _, _, _, _, _}}: sl
    case None{}: 0n

def qid_first(app: M.AppState) -> Nat:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: qid_opt(M.q_open_for_job(qs, "k1"))

def seal_first(app: M.AppState) -> Nat:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: seal_opt(M.q_open_for_job(qs, "k1"))

def setup_with_replaced_q() -> F.FoldAcc:
  +prev = setup_with_changed_card()
  fold_events(
    Con{C.EvReplace{104n, "e4", qid_first(app_of(prev)), "send", "Approve Plan B?", "", "", "", "", "", ""}, Nil{}},
    prev)

def snap_with(lines: Nat, partial: Bool) -> Snap.Snapshot:
  Snap.Snap{F.FoldAcc{lines, 0n, M.empty_app(), RS.EmptyIndex{}}, partial}

def is_same_partial(s: Snap.Snapshot) -> Bool:
  match s:
    case Snap.Snap{_, p}: p

def opt_hit_some(m: Maybe<&2, SL.HitTarget>) -> Bool:
  match m:
    case Some{_}: True{}
    case None{}: False{}

def sample_hits() -> +List<SL.HitRow>:
  Con{SL.HitAt{4n, 5n, SL.HitJob{"k1"}}, Nil{}}

def opt_ev_some(m: Maybe<&2, C.LedgerEvent>) -> Bool:
  match m:
    case Some{_}: True{}
    case None{}: False{}

def job_rev_m(mj: Maybe<&2, M.JobRec>) -> Nat:
  match mj:
    case Some{M.JobRec{_, _, _, _, _, _, _, rev, _}}: rev
    case None{}: 0n

def job_rev(app: M.AppState, k: String) -> Nat:
  match app:
    case M.AppState{_, _, jobs, _, _, _, _, _}: job_rev_m(M.get_job(jobs, k))

def check_one(name: String, ok: Bool, rest: String) -> String:
  Bool.pick(String, ok, rest, name)

def opt_req_some(m: Maybe<&2, D.Request>) -> Bool:
  match m:
    case Some{_}: True{}
    case None{}: False{}

def q_ans_m(mq: Maybe<&2, M.QRec>) -> Bool:
  match mq:
    case Some{M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, M.QsAnswered{_, _, _, _}}}: True{}
    case _: False{}

def q_answered_by_id(app: M.AppState, qid: Nat) -> Bool:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: q_ans_m(M.q_find(qs, qid))

def q_sig_m(core: K.State, mq: Maybe<&2, M.QRec>) -> Bool:
  match mq:
    case Some{q}: M.q_needs_sig(core, q)
    case None{}: False{}

def q_needs_sig_k1(app: M.AppState) -> Bool:
  match app:
    case M.AppState{core, _, _, _, qs, _, _, _}: q_sig_m(core, M.q_open_for_job(qs, "k1"))

def setup_local_on_protected_board() -> F.FoldAcc:
  fold_events(
    Con{C.EvSetup{100n, "e0", 100000n},
    Con{C.EvPolicy{101n, "ep", "board", "", "protected"},
    Con{C.EvJob{102n, "e1", "k1", "Task", "running", "", "Plan A", ""},
    Con{C.EvAsk{103n, "e2", "k1", "local", "Safe?", "", "", "", "", "", ""}, Nil{}}}}},
    F.empty_fold())

def setup_local_after_protected_card() -> F.FoldAcc:
  +prev = setup_with_open_q()
  +qid0 = qid_first(app_of(prev))
  fold_events(
    Con{C.EvDismiss{105n, "ed", qid0},
    Con{C.EvAsk{106n, "e5", "k1", "local", "Second ask?", "", "", "", "", "", ""}, Nil{}}},
    prev)

def is_refused_check(c: D.Check) -> Bool:
  match c:
    case D.Refused{_}: True{}
    case _: False{}

def is_valid_check(c: D.Check) -> Bool:
  match c:
    case D.Valid{_}: True{}
    case _: False{}

def is_held_check_floor(c: D.Check) -> Bool:
  match c:
    case D.ValidHeld{_, _, _, _, _, dly, _}: Nat.is_le(5000n, dly)
    case _: False{}

def is_reject_ev(ev: C.LedgerEvent) -> Bool:
  match ev:
    case C.EvReject{_, _, _}: True{}
    case _: False{}

def setup_hold_pending() -> F.FoldAcc:
  +prev = setup_with_open_q()
  +qid0 = qid_first(app_of(prev))
  +seal0 = seal_first(app_of(prev))
  fold_events(
    Con{C.EvHoldStart{110n, "h1", "answer", qid0, seal0, 1n, "ctx1", 5000n, "text"}, Nil{}},
    prev)

def setup_hold_zero_delay() -> F.FoldAcc:
  +prev = setup_with_open_q()
  +qid0 = qid_first(app_of(prev))
  +seal0 = seal_first(app_of(prev))
  fold_events(
    Con{C.EvHoldStart{110n, "h1", "answer", qid0, seal0, 1n, "ctx1", 0n, "text"}, Nil{}},
    prev)

def setup_hold_shown() -> F.FoldAcc:
  fold_events(
    Con{C.EvHoldShown{120n, "hs1", "h1", True{}, 10n, 10n}, Nil{}},
    setup_hold_pending())

def sample_doc() -> String:
  q : M.QRec = M.QRec{1n, 1n, 2n, "a", "k", "local", "Review", "", "", "", "", "", "", 1n, M.QsOpen{}}
  ST.approval("board", q, "yes", ST.empty_card_snap(), "Title\nbody", "", 0n)

def drawn(+w: Nat, +h: Nat, +y: Nat, old: RC.Cursor) -> RC.Cursor:
  +ui : SL.UiMode = SL.ModeCard{"k1", y, ""}
  buf = SC.card_in(True{}, app_of(setup_with_open_q()), "k1", "", w)
  RC.progress(RC.paint(old, ui, buf, w, h, True{}, True{}))

def check_progress() -> Bool:
  +first = drawn(40n, 5n, 0n, RC.start(""))
  +jump = drawn(40n, 5n, 300n, first)
  +all = drawn(40n, 80n, 0n, first)
  Bool.and(Nat.is_eq(RC.covered(first), 3n),
    Bool.and(Nat.is_eq(RC.covered(jump), 6n),
    Bool.and(Bool.not(RC.ready(jump, False{})),
    Bool.and(Bool.not(RC.ready(drawn(12n, 80n, 0n, all), False{})),
    Bool.and(Bool.not(RC.ready(all, True{})), RC.ready(all, False{}))))))

def holds(app: M.AppState) -> +List<M.HoldRec>:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, p}, _, _, _, _, _, _}: M.policy_holds(p)

def check_targets(+app: M.AppState, +q: Nat) -> Bool:
  +second : C.LedgerEvent = C.EvHoldStart{110n, "h2", "answer", q, 2n, 1n, "ctx1", 5000n, "text"}
  other : C.LedgerEvent = C.EvHoldStart{110n, "h3", "answer", 1n+q, 2n, 1n, "ctx1", 5000n, "text"}
  +old = fold_events([second, other], setup_hold_shown())
  +after = holds(app_of(fold_events([C.EvHoldCancel{120n, "cancel", "h1", "cancelled_from_tui"}], old)))
  Bool.and(is_reject_ev(Target.admit(app, second)),
    Bool.and(Target.free(after, "answer", q), Bool.not(Target.free(after, "answer", 1n+q))))

def check_receipts() -> Bool:
  +event : C.LedgerEvent = C.EvStop{20n, "wr_seed"}
  +id = WR.bound(event, 9n)
  +line = C.format_line(C.EvJob{0n, id, "k", "test", "running", "", "", ""})
  Bool.and(Bool.not(String.eq(id, WR.bound(event, 10n))),
    Bool.and(Bool.not(String.eq(id, WR.bound(C.EvStop{21n, "wr_seed"}, 9n))),
    Bool.and(Bool.not(opt_req_some(D.pending_48(line, F.empty_fold()))),
    Bool.and(Bool.not(opt_req_some(D.pending_owner_48(line, F.empty_fold()))),
      opt_req_some(D.pending_48(C.format_line(C.EvJob{0n, "e1", "k", "test", "running", "", "", ""}), F.empty_fold()))))))

def policy_record(app: M.AppState) -> String:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, p}, _, _, _, _, _, _}: M.policy_signers(p)

def timer_check() -> Bool:
  +c : RC.Cursor = RC.Cursor{"id", 80n, 30n, Nil{}, 22n, 22n}
  Bool.and(RC.may_start(c,"id",22n,80n,30n,False{},True{},True{},RC.timer_key(OS.IsNorm{},72)),
    Bool.and(Bool.not(RC.may_start(c,"id",22n,80n,30n,False{},True{},True{},False{})),
    Bool.and(Bool.not(RC.may_start(c,"id",23n,80n,30n,False{},True{},True{},True{})),
    Bool.and(Bool.not(RC.may_start(c,"id",22n,40n,30n,False{},True{},True{},True{})),
    Bool.and(Bool.not(RC.may_start(c,"id",22n,80n,30n,True{},True{},True{},True{})),
             Bool.not(RC.may_start(c,"other",22n,80n,30n,False{},True{},True{},True{})))))))

def checked_display(rows: +List<String>) -> Bool:
  match rows:
    case Nil{}: True{}
    case _: False{}

def is_cli_refuse(c: IG.CliChannel) -> Bool:
  match c:
    case IG.CliRefuse{}: True{}
    case _: False{}

def is_cli_owner(c: IG.CliChannel) -> Bool:
  match c:
    case IG.CliOwner{}: True{}
    case _: False{}

def is_cli_agent(c: IG.CliChannel) -> Bool:
  match c:
    case IG.CliAgent{}: True{}
    case _: False{}

def app_stopped(app: M.AppState) -> Bool:
  match app:
    case M.AppState{c, _, _, _, _, _, _, _}: M.core_stopped(c)

def check_review_fixes() -> Bool:
  +clean = setup_with_open_q()
  +clean_app = app_of(clean)
  +damaged = F.fold_line_48(clean, "corrupt\tline")
  +dmg_app = app_of(damaged)
  cli_ok = Bool.and(is_cli_refuse(IG.route_unsigned(False{}, C.EvStop{10n, "e1"})),
    Bool.and(is_cli_refuse(IG.route_unsigned(False{}, C.EvDismiss{10n, "e2", 1n})),
    Bool.and(is_cli_refuse(IG.route_unsigned(False{}, C.EvWithdraw{10n, "e3", 1n, 1n})),
    Bool.and(is_cli_owner(IG.route_unsigned(True{}, C.EvStop{10n, "e1"})),
    Bool.and(is_cli_owner(IG.route_unsigned(True{}, C.EvDismiss{10n, "e2", 1n})),
    Bool.and(is_cli_owner(IG.route_unsigned(True{}, C.EvWithdraw{10n, "e3", 1n, 1n})),
             is_cli_agent(IG.route_unsigned(False{}, C.EvJob{10n, "e4", "k1", "Task", "running", "", "", ""}))))))))
  dmg_ok = Bool.and(Nat.is_eq(M.app_bad_lines(clean_app), 0n),
    Bool.and(Nat.is_eq(SC.damage_banner_lines(True{}, clean_app, 80n), 0n),
    Bool.and(Nat.is_eq(M.app_bad_lines(dmg_app), 1n),
    Bool.and(app_stopped(dmg_app),
    Bool.and(Nat.is_lt(0n, SC.damage_banner_lines(True{}, dmg_app, 80n)),
    Bool.and(Nat.is_lt(0n, SC.damage_banner_lines(False{}, dmg_app, 80n)),
             Bool.not(O.ans_released(O.try_answer(dmg_app, qid_first(dmg_app), seal_first(dmg_app), "yes", True{}, 110n)))))))))
  Bool.and(cli_ok, dmg_ok)

def check_round5() -> String:
  +app = app_of(setup_hold_shown())
  check_one("review_fixes", check_review_fixes(),
  check_one("due_while_waiting", Bool.and(Hold.due_on_tick(True{},20n,5000n,5020n),Bool.not(Hold.due_on_tick(True{},20n,5000n,5019n))),
  check_one("timer_input", timer_check(),
  check_one("checked_display", checked_display(Display.verified("one", ["| two|"])),
  check_one("signer_snapshot", Bool.and(Review.sync_signers("r1",""), Bool.and(Review.sync_signers("r1","r2"),
    String.eq(policy_record(O.apply_policy(app, 400n, "wr_1", "signers", "r1\nr2\n", "protected")), "r1\nr2\n"))),
  check_one("review_document", String.starts_with(sample_doc(), "kanban-answer-v4\ncontext: Title\\nbody\nboard: board\n"),
  check_one("wrap_document", String.eq(String.join(U.wrap_document("ab漢cdef", 4n), "\n"), "| ab漢|\n> cdef|"),
  check_one("drawn_windows", check_progress(),
  check_one("receipt_space", check_receipts(),
  check_one("one_target", check_targets(app, qid_first(app)),
  check_one("clock_gap",
    Bool.and(Target.interrupted(100n, 10n, 90n, 20n),
    Bool.and(Target.interrupted(100n, 10n, 5100n, 20n),
    Bool.and(Target.interrupted(100n, 10n, 5100n, 5010n),
             Bool.not(Target.interrupted(100n, 10n, 110n, 20n))))), "OK")))))))))))

def check_all() -> String:
  +open_app = app_of(setup_with_open_q())
  +changed_app = app_of(setup_with_changed_card())
  +replaced_app = app_of(setup_with_replaced_q())
  +qid0 = qid_first(open_app)
  +seal0 = seal_first(open_app)
  +hold_pend = setup_hold_pending()
  +hold_sh = setup_hold_shown()
  +hold_commit_unshown = fold_events(Con{C.EvHoldCommit{9000n, "hc0", "h1"}, Nil{}}, hold_pend)
  +hold_commit_early = fold_events(Con{C.EvHoldCommit{5000n, "hc1", "h1"}, Nil{}}, hold_sh)
  +hold_commit_due = fold_events(Con{C.EvHoldCommit{5120n, "hc2", "h1"}, Nil{}}, hold_sh)
  +hold_cancel_commit = fold_events(Con{C.EvHoldCancel{200n, "hx1", "h1", "cancelled_from_web"}, Con{C.EvHoldCommit{9000n, "hc3", "h1"}, Nil{}}}, hold_sh)
  +hold_restart_commit = fold_events(Con{C.EvHoldCancel{200n, "hx2", "h1", "writer_restarted"}, Con{C.EvHoldCommit{9000n, "hc4", "h1"}, Nil{}}}, hold_sh)
  +hold_no_tty = fold_events(Con{C.EvHoldShown{120n, "hsn", "h1", False{}, 10n, 10n}, Con{C.EvHoldCommit{9000n, "hcn", "h1"}, Nil{}}}, hold_pend)
  +hold_clipped = fold_events(Con{C.EvHoldShown{120n, "hsc", "h1", True{}, 25n, 20n}, Con{C.EvHoldCommit{9000n, "hcc", "h1"}, Nil{}}}, hold_pend)
  +hold_zero_early = fold_events(Con{C.EvHoldShown{120n, "hsz", "h1", True{}, 10n, 10n}, Con{C.EvHoldCommit{120n, "hcz", "h1"}, Nil{}}}, setup_hold_zero_delay())
  check_one("order_waiting",
    M.group_eq(Ord.display_group(open_q_for("k1"), sample_job("k1", "done", 1n, 1n)), M.GrpWaiting{}),
  check_one("model_review",
    Bool.and(
      M.group_eq(M.job_group_st("done", 3n, 2n, False{}), M.GrpReady{}),
      M.group_eq(M.job_group_st("done", 2n, 2n, False{}), M.GrpDone{})),
  check_one("order_newer_and_tie",
    Bool.and(
      Nat.is_eq(row_time(Ord.insert(Con{Ord.At{5n, sample_job("a", "running", 1n, 0n)}, Nil{}}, 8n, Ord.At{8n, sample_job("b", "running", 1n, 0n)})), 8n),
      String.eq(row_key(Ord.insert(Con{Ord.At{5n, sample_job("old", "running", 1n, 0n)}, Nil{}}, 5n, Ord.At{5n, sample_job("new", "running", 1n, 0n)})), "new")),
  check_one("answer_accepts_unchanged",
    O.ans_released(O.try_answer(open_app, qid_first(open_app), seal_first(open_app), "yes", True{}, 110n)),
  check_one("answer_accepts_replaced_after_update",
    O.ans_released(O.try_answer(replaced_app, qid_first(replaced_app), seal_first(replaced_app), "yes", True{}, 110n)),
  check_one("answer_refuses_wrong_seal",
    Bool.not(O.ans_released(O.try_answer(open_app, qid_first(open_app), 999n, "yes", True{}, 110n))),
  check_one("answer_refuses_changed_card",
    Bool.not(O.ans_released(O.try_answer(changed_app, qid_first(changed_app), seal_first(changed_app), "yes", True{}, 110n))),
  check_one("matches_view_checks_rev_and_ctx",
    Bool.and(M.match_view_str(1n, 1n, 1n, 2n, 2n, 3n, 3n, "shaA", "shaA"),
    Bool.and(Bool.not(M.match_view_str(1n, 1n, 1n, 2n, 2n, 3n, 4n, "shaA", "shaA")),
             Bool.not(M.match_view_str(1n, 1n, 1n, 2n, 2n, 3n, 3n, "shaA", "shaB")))),
  check_one("change_cooldown_enforced",
    Bool.and(Bool.not(SC.view_settled_ok(True{}, 2000n, 1000n)),
    Bool.and(SC.view_settled_ok(True{}, 4000n, 1000n),
             Bool.not(AC.is_approve_act(AC.handle_in_ctx(True{}, OS.TeYes{}, open_app, SL.ModeCard{"k1", 0n, ""},
               SC.CardCtx{"none", 0n, "", True{}, True{}, qid0, seal0, True{}, True{}}, Nil{}, 80n, 40n))))),
  check_one("role_one_writer",
    Bool.and(Bool.not(Role.writes_ledger(Role.key_target(True{}))), Role.writes_ledger(Role.key_target(False{}))),
  check_one("snapshot_partial_and_tie",
    Bool.and(
      Nat.is_eq(Snap.revision(snap_with(5n, True{})), 4n),
      Bool.not(is_same_partial(Snap.select(snap_with(5n, False{}), snap_with(6n, True{}))))),
  check_one("screen_hit_bounds",
    Bool.and(opt_hit_some(SC.hit_lookup(sample_hits(), 5n)), Bool.not(opt_hit_some(SC.hit_lookup(sample_hits(), 6n)))),
  check_one("channel_agent_refuses_owner_events",
    Bool.and(Bool.not(opt_ev_some(IG.admit_inbox_48(10n, C.format_line(C.EvOwnerNote{0n, "e1", "k1", "Choice", "p1", "web", "Choice: A"})))),
    Bool.and(Bool.not(opt_ev_some(IG.admit_inbox_48(10n, C.format_line(C.EvAnswer{0n, "e2", 1n, 2n, "yes", False{}})))),
    Bool.and(Bool.not(opt_ev_some(IG.admit_inbox_48(10n, C.format_line(C.EvSeen{0n, "e3", "k1"})))),
    Bool.and(Bool.not(opt_ev_some(IG.admit_inbox_48(10n, C.format_line(C.EvDismiss{0n, "e4", 1n})))),
    Bool.and(Bool.not(opt_ev_some(IG.admit_inbox_48(10n, C.format_line(C.EvStop{0n, "e5"})))),
             Bool.not(opt_req_some(D.pending_48(D.seen_if("e6", "k1", 1n), F.empty_fold())))))))),
  check_one("channel_owner_admits_owner_events",
    Bool.and(opt_ev_some(IG.admit_owner_inbox_48(10n, C.format_line(C.EvOwnerNote{0n, "e3", "k1", "Choice", "p1", "web", "Choice: A"}))),
    Bool.and(opt_ev_some(IG.admit_owner_inbox_48(10n, C.format_line(C.EvDismiss{0n, "e4", 1n}))),
    Bool.and(opt_ev_some(IG.admit_owner_inbox_48(10n, C.format_line(C.EvStop{0n, "e5"}))),
             opt_req_some(D.pending_owner_48(D.seen_if("e6", "k1", 1n), F.empty_fold()))))),
  check_one("risk_floor_monotonic",
    Bool.and(q_needs_sig_k1(app_of(setup_local_on_protected_board())),
             q_needs_sig_k1(app_of(setup_local_after_protected_card()))),
  check_one("hold_lifecycle_enforced",
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_pend), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_commit_unshown), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_commit_early), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_cancel_commit), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_restart_commit), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_no_tty), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_clipped), qid0)),
    Bool.and(Bool.not(q_answered_by_id(app_of(hold_zero_early), qid0)),
             q_answered_by_id(app_of(hold_commit_due), qid0))))))))),
  check_one("single_door_disposition",
    Bool.and(is_refused_check(D.decide_signed_check(Hold.OpYes{}, Hold.FmtCli{}, Hold.KeyPasskey{}, True{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
    Bool.and(is_refused_check(D.decide_signed_check(Hold.OpRenew{}, Hold.FmtCli{}, Hold.KeyPasskey{}, True{}, True{}, True{}, "renew", 1n, 0n, 0n, "renew", 5000n, "t")),
    Bool.and(is_held_check_floor(D.decide_signed_check(Hold.OpYes{}, Hold.FmtWeb{}, Hold.KeyPasskey{}, True{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 0n, "t")),
    Bool.and(is_held_check_floor(D.decide_signed_check(Hold.OpRenew{}, Hold.FmtWeb{}, Hold.KeyPasskey{}, True{}, True{}, True{}, "renew", 1n, 0n, 0n, "renew", 0n, "t")),
    Bool.and(is_refused_check(D.decide_signed_check(Hold.OpYes{}, Hold.FmtWeb{}, Hold.KeyPasskey{}, False{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
    Bool.and(is_valid_check(D.decide_signed_check(Hold.OpYes{}, Hold.FmtCli{}, Hold.KeySsh{}, False{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
    Bool.and(is_refused_check(D.decide_signed_check(Hold.OpYes{}, Hold.FmtWeb{}, Hold.KeySsh{}, False{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
    Bool.and(is_held_check_floor(D.decide_signed_check(Hold.OpYes{}, Hold.FmtWeb{}, Hold.KeySsh{}, True{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
    Bool.and(is_valid_check(D.decide_signed_check(Hold.OpNo{}, Hold.FmtWeb{}, Hold.KeyPasskey{}, True{}, True{}, True{}, "answer", qid0, seal0, 1n, "ctx", 5000n, "t")),
             is_reject_ev(D.signed_event(D.Valid{seal0}, IG.SrAnswerBound{"e9", qid0, 1n, 9999n, "yes", "web/signed/x.sig"}, 120n))))))))))),
  check_one("active_origin_and_tls",
    Bool.and(String.eq(WS.active_origin_only(None{}), ""),
    Bool.and(String.eq(WS.active_origin_only(Some{"https:" ++ "//rex-kanban.localhost:7430\n"}), "https:" ++ "//rex-kanban.localhost:7430"),
    Bool.and(Bool.not(WS.check_webauthn_fields(5, False{}, "http:" ++ "//rex-kanban.localhost:7430", WS.active_origin_only(None{}), "{\"type\":\"webauthn.get\",\"origin\":\"" ++ "http:" ++ "//rex-kanban.localhost:7430\"}")),
             String.eq(WS.expected_origin_from_json("{\"port\":7430,\"tlsCert\":\"/tmp/c.pem\",\"tlsKey\":\"/tmp/k.pem\"}"), "https:" ++ "//rex-kanban.localhost:7430")))),
  check_one("history_receipts",
    Bool.and(Bool.not(RS.recorded(RS.EmptyIndex{}, "e1")),
    Bool.and(RS.recorded(RS.record(RS.record(RS.EmptyIndex{}, "e1"), "e2"), "e1"),
             Bool.not(RS.recorded(RS.record(RS.EmptyIndex{}, "e1"), "e2")))),
  check_one("attention_advance",
    Nat.is_eq(job_rev(changed_app, "k1"), 2n),
  check_one("attention_replay_delta",
    Bool.and(
      String.eq(WebBoard.history_delta(setup_with_open_q(), C.format_line(C.EvJob{101n, "e1", "k1", "Task", "running", "", "Plan A", ""}) ++ "\n"), "[]"),
      Bool.not(String.eq(WebBoard.history_delta(setup_with_open_q(), C.format_line(C.EvJob{104n, "e9", "k1", "Task", "running", "", "New", ""}) ++ "\n"), "[]"))),
    check_round5())))))))))))))))))))))
