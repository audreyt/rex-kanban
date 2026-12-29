# SPDX-License-Identifier: CC0-1.0
import Base
import ./core/kernel.bend as K
import ./src/escape.bend as E
import ./src/codec.bend as C
import ./src/codec_parse.bend as CP
import ./src/model.bend as M
import ./src/fold_ops.bend as O
import ./src/fold.bend as F
import ./src/width.bend as U
import ./src/screen_list.bend as SL
import ./src/screen.bend as SC
import ./src/osc.bend as OS
import ./src/action.bend as AC
import ./src/law_vocab.bend as LV
import ./LAWS.bend as L
import ./src/proof_arith.bend as A
import ./src/proof_codec.bend as PC
import ./src/proof_events.bend as PE
import ./src/proof_single.bend as PG
import ./src/proof_screen.bend as PS
import ./src/proof_state.bend as PT
import ./src/proof_frame.bend as PF
import ./src/proof_diff.bend as PD
import ./src/proof_r2.bend as R2
import ./src/proof_r3.bend as R3
import ./src/proof_r3b.bend as R3B
import ./src/replica.bend as R
import ./src/role.bend as Role
import ./src/proof_replica.bend as RP
import ./src/proof_outbox.bend as PO
import ./src/proof_delivery.bend as DP
import ./src/delivery.bend as D
import ./src/proof_sign.bend as SP
import ./src/proof_snapshot.bend as SS
import ./src/display.bend as Display
import ./src/proof_display.bend as ProofDisplay
import ./src/proof_review_fixes.bend as PR

def L.displayed_text_unique(a,b,w,v,head,tail,first,second):
  ProofDisplay.unique(a,b,
    U.document_rows(Display.encode(a,""), Nat.max(2n,w), 0n, "| ", "", Nil{}),
    U.document_rows(Display.encode(b,""), Nat.max(2n,v), 0n, "| ", "", Nil{}),
    head,tail,first,second)



def no_nl_eq(s: String) -> {LV.no_nl(s) == PC.no_nl(s) : Bool}:
  match s:
    case SNil{}: {==}
    case SCon{Chr{x}, +t}:
      %no_nl_eq(t) : {Bool.and(Bool.not(Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13))), LV.no_nl(t))
        == Bool.and(Bool.not(Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13))), _) : Bool}
      {==}

def L.codec_roundtrip(ev):
  PE.prove_codec_roundtrip(ev)

def prove_single_l(+ev: C.LedgerEvent) -> {LV.no_nl(C.format_line(ev)) == True{} : Bool}:
  Equal.trans(Bool, LV.no_nl(C.format_line(ev)), PC.no_nl(C.format_line(ev)), True{},
    no_nl_eq(C.format_line(ev)), PG.prove_codec_single_line(ev))

def L.codec_single_line(ev):
  prove_single_l(ev)

def L.wit_codec_special_chars():
  PE.prove_codec_roundtrip(
    C.EvAsk{1766630001n, "e\t1\n", "job\\a", "send",
      "標題\t含跳格", "內文\n換行", SCon{Chr{27}, "[31m紅字\t與\r換行"},
      "同意", "理由", "停著", "沒有"})

def L.unreadable_stops_board(acc, line, bad, owner0):
  PR.prove_unreadable_stops_board(acc, line, bad, owner0)

def L.unreadable_counts_damage(acc, line, bad):
  PR.prove_unreadable_counts_damage(acc, line, bad)

def L.unreadable_sets_stop_line(acc, line, bad, clear):
  PR.prove_unreadable_sets_stop_line(acc, line, bad, clear)

def L.unreadable_preserves_stop_line(acc, line, bad, already):
  PR.prove_unreadable_preserves_stop_line(acc, line, bad, already)

def L.unreadable_preserves_questions(acc, line, bad):
  PR.prove_unreadable_preserves_questions(acc, line, bad)

def L.unreadable_blocks_approval(acc, line, bad, owner0, qid, seal, choice, signed, ts):
  PR.prove_unreadable_blocks_approval(acc, line, bad, owner0, qid, seal, choice, signed, ts)

def L.damaged_screen_warns(en, app, cols, dmg):
  PR.prove_damaged_screen_warns(en, app, cols, dmg)

def L.clean_screen_no_damage_banner(en, app, cols, clean):
  PR.prove_clean_screen_no_damage(en, app, cols, clean)

def L.fold_append(xs, ys, acc):
  PT.prove_fold_append(xs, ys, acc)

def L.sanitize_no_ctrl(s):
  PS.prove_sanitize_no_ctrl(s)

def L.wrap_no_ctrl(s, w):
  PS.prove_wrap_no_ctrl(s, w)

def L.screen_no_escape(app, ui, cols, rows):
  PF.localized(False{}, app, ui, cols, rows)

def L.tap_opens_drawn_row(ui, hits, y, key, hit):
  PT.prove_tap_opens(ui, hits, y, key, hit)

def L.tap_elsewhere_noop(ui, hits, y, miss):
  PT.prove_tap_noop(ui, hits, y, miss)

def L.hit_row_hits_self(y0, y1, target, rest, y, lo, hi):
  PT.prove_hit_self(y0, y1, target, rest, y, lo, hi)

def L.job_row_height_ge_2(b, qs, j, g, cols, is_sel):
  match b j:
    case SL.VBuf{_, _, _, y0} M.JobRec{_, _, _, _, _, _, _, _, _}:
      A.nat_le_refl(y0)

def L.answer_requires_open_q(app, qid, seal, choice, signed, ts, closed):
  PD.prove_ans_requires_open(app, qid, seal, choice, signed, ts, closed)

def L.answer_requires_present_seal(app, qid, seal, choice, signed, ts, item, qver, plan_seal, scope, cost, dl, claim, path, rep, is_open, mismatch):
  PD.prove_ans_requires_seal(app, qid, seal, choice, signed, ts, item, qver, plan_seal, scope, cost, dl, claim, path, rep, is_open, mismatch)

def L.answer_protected_requires_sig(app, qid, seal, choice, ts, q, found, prot):
  PD.prove_ans_requires_sig(app, qid, seal, choice, ts, q, found, prot)

def L.unknown_q_never_released(app, qid, seal, choice, signed, ts, missing):
  R2.prove_unknown_q(app, qid, seal, choice, signed, ts, missing)

def L.non_yes_never_releases(app, qid, seal, choice, signed, ts, not_yes):
  R2.prove_non_yes_no_release(app, qid, seal, choice, signed, ts, not_yes)

def L.non_yes_preserves_core_items(app, line_no, raw_ts, eid, qid, seal, choice, signed, not_yes):
  R2.prove_non_yes_items(app, line_no, raw_ts, eid, qid, seal, choice, signed, not_yes)

def L.released_answer_had_running_mandate(app, qid, seal, choice, signed, kanban_now, rel):
  R3B.prove_released_had_mandate(app, qid, seal, choice, signed, kanban_now, rel)

def L.inbox_never_admits_privileged(now, line):
  R2.prove_inbox_safe(now, line)

def L.inbox_admitted_has_kanban_time(now, line, ev, ok):
  R3.prove_inbox_kanban_time(now, line, ev, ok)

def L.inbox_ignores_line_time(now, ev, t1, t2):
  R3.prove_inbox_ignores_ts(now, ev, t1, t2)

def L.sign_text_yes_ne_no(q):
  R2.prove_sign_yes_ne_no(q)

def prove_esc_no_nl(+s: String) -> {LV.no_nl(E.escape(s)) == True{} : Bool}:
  Equal.trans(Bool, LV.no_nl(E.escape(s)), PC.no_nl(E.escape(s)), True{},
    no_nl_eq(E.escape(s)), PC.no_nl_escape(s))

def L.sign_text_field_no_nl(s):
  prove_esc_no_nl(s)

def L.clock_reset_never_activates(app, line_no, raw_ts, eid, target, now, owner0):
  R3B.prove_clock_reset_never_activates(app, line_no, raw_ts, eid, target, now, owner0)

def L.waiting_status_blocked(app, w):
  match app w:
    case M.AppState{_, _, jobs, order, +qs, _, _, _} hw:
      PD.status_blocked_q(jobs, order, qs, M.first_open_q(qs), hw)

def L.working_status_working(app, nw, wk):
  match app nw wk:
    case M.AppState{_, _, +jobs, +order, +qs, _, _, _} hnw hwk:
      e1 = PD.status_none_q(jobs, order, qs, M.first_open_q(qs), hnw)
      e2 = Equal.cong(Bool, M.RexStatus, z => Bool.pick(M.RexStatus, z, M.StWorking{}, M.StIdle{}),
        M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), True{}, hwk)
      Equal.trans(M.RexStatus, M.compute_status_q(jobs, order, qs, M.first_open_q(qs)),
        Bool.pick(M.RexStatus, M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), M.StWorking{}, M.StIdle{}),
        M.StWorking{}, e1, e2)

def L.idle_status_idle(app, nw, nwk):
  match app nw nwk:
    case M.AppState{_, _, +jobs, +order, +qs, _, _, _} hnw hnwk:
      e1 = PD.status_none_q(jobs, order, qs, M.first_open_q(qs), hnw)
      e2 = Equal.cong(Bool, M.RexStatus, z => Bool.pick(M.RexStatus, z, M.StWorking{}, M.StIdle{}),
        M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), False{}, hnwk)
      Equal.trans(M.RexStatus, M.compute_status_q(jobs, order, qs, M.first_open_q(qs)),
        Bool.pick(M.RexStatus, M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), M.StWorking{}, M.StIdle{}),
        M.StIdle{}, e1, e2)

def L.clock_backwards_never_extends(raw, last_at, sunset, h, devs, frz, rule, q, exc, expired):
  PD.prove_clock_backwards(raw, last_at, sunset, h, devs, frz, rule, q, exc, expired)

def L.diff_same_frame_emits_nothing(f):
  PD.prove_diff_same(f)

def clamp_le_b(+sc: Nat, +lim: Nat, b: Bool, e: {Nat.is_le(sc, lim) == b : Bool}) ->
  {Nat.is_le(Bool.pick(Nat, b, sc, lim), lim) == True{} : Bool}:
  match b e:
    case True{} h: h
    case False{} _: A.nat_le_refl(lim)

def prove_clamp_le(+sc: Nat, +total: Nat, +rows: Nat) ->
  {Nat.is_le(SC.clamp_scroll(sc, total, rows), SC.max_scroll(total, rows)) == True{} : Bool}:
  clamp_le_b(sc, SC.max_scroll(total, rows), Nat.is_le(sc, SC.max_scroll(total, rows)), {==})

def L.scroll_bounded(app, ui, cols, rows, down, wheel):
  match ui down wheel:
    case SL.ModeList{sel, sc, d} True{} _:
      prove_clamp_le(Nat.add(sc, 2n), SL.vbuf_y(SC.list_vbuf_with_holds(False{}, app, cols, sel, d)), rows)
    case SL.ModeList{sel, sc, d} False{} _:
      prove_clamp_le(Nat.sub(sc, 2n), SL.vbuf_y(SC.list_vbuf_with_holds(False{}, app, cols, sel, d)), rows)
    case SL.ModeCard{jk, sc, notice} True{} True{}:
      prove_clamp_le(Nat.add(sc, 2n), SL.vbuf_y(SC.build_card_vbuf(app, jk, notice, cols)), rows)
    case SL.ModeCard{jk, sc, notice} False{} True{}:
      prove_clamp_le(Nat.sub(sc, 2n), SL.vbuf_y(SC.build_card_vbuf(app, jk, notice, cols)), rows)
    case SL.ModeCard{jk, sc, notice} True{} False{}:
      prove_clamp_le(1n+sc, SL.vbuf_y(SC.build_card_vbuf(app, jk, notice, cols)), rows)
    case SL.ModeCard{jk, sc, notice} False{} False{}:
      prove_clamp_le(Nat.sub(sc, 1n), SL.vbuf_y(SC.build_card_vbuf(app, jk, notice, cols)), rows)

# Replication and receipt laws.
def L.chunk_accept_at_end(copy, bytes, closed):
  RP.accept_at_end(copy, bytes, closed)
def L.replica_schedule_prefix(ds, home, copy, p):
  RP.preserve(ds, home, copy, p)
def L.replica_prefix_fold(copy, home, p, decode, acc):
  RP.prefix_state(copy, home, p, decode, acc)
def L.replica_full_fold(copy, home, p, same, decode, acc):
  RP.full_state(copy, home, p, same, decode, acc)
def L.inbox_chunk_from_cursor(at, bs):
  PO.suffix_prefix(at, bs, True{})
def L.inbox_chunk_whole_lines(at, bs):
  PO.empty_or_lines(at, bs, True{})
def L.follow_never_writes_ledger(input):
  RP.follow_read_only(input)
def L.inbox_replay_noop(line, req, acc, ev, middle, parsed, same):
  DP.replay(line, req, acc, ev, middle, parsed, same)
def L.sign_text_binds_fields(q, r, a, b, eq):
  SP.injective(q, r, a, b, eq)
def L.inbox_chunk_all_lines(bs):
  PO.maximal(bs)
def L.replica_fold_remaining(home, n, acc):
  RP.complete_lines(home, n, acc)
def L.inbox_deliver_twice(line, acc, now, check, middle):
  DP.any_request(D.request(line), acc, now, check, middle)

def L.chunk_reject_mismatch_or_partial(copy, at, bytes, no):
  RP.reject(copy, at, bytes, no)
def L.inbox_chunk_selection(at, bs):
  PO.selection(at, bs, True{})
def L.older_snapshot_never_replaces_newer(current, offered, no):
  SS.keep(current, offered, no)
def L.newer_snapshot_is_adopted(current, offered, yes):
  SS.advance(current, offered, yes)

def L.read_nat_48_rejects_overflow(s, bad):
  DP.read_nat_48_rejects(s, bad)
def L.read_nat_48_accepts_fit(s, ok):
  DP.read_nat_48_accepts(s, ok)
def L.boot_rejects_signed(sr, now, app):
  DP.boot_rejects_signed(sr, now, app)
def L.boot_rejects_answer(ts, eid, q, sl, ch, sg, now, app):
  DP.boot_rejects_answer(ts, eid, q, sl, ch, sg, now, app)
def L.boot_deliver_twice(line, acc, now, middle):
  DP.any_request_boot(D.request(line), acc, now, middle)
def L.board_id_immutable(app, ln, ts, eid, new_bid, non_empty):
  DP.board_id_keep(app, ln, ts, eid, new_bid, non_empty)
def L.sign_text_view_injective(left, right, eq):
  SP.injective_fields(left, right, eq)
def L.inbox_never_admits_owner_note(now, ts, eid, k, ti, par, src, bd):
  DP.inbox_refuses_owner_note(now, ts, eid, k, ti, par, src, bd)
def L.inbox_never_admits_answer(now, ts, eid, q, sl, ch, sg):
  DP.inbox_refuses_answer(now, ts, eid, q, sl, ch, sg)
def L.inbox_never_admits_seen(now, ts, eid, jk):
  DP.inbox_refuses_seen(now, ts, eid, jk)
def L.inbox_never_admits_dismiss(now, ts, eid, q):
  DP.inbox_refuses_dismiss(now, ts, eid, q)
def L.inbox_never_admits_withdraw(now, ts, eid, q, r):
  DP.inbox_refuses_withdraw(now, ts, eid, q, r)
def L.inbox_never_admits_stop(now, ts, eid):
  DP.inbox_refuses_stop(now, ts, eid)
def L.visible_no_hidden(s):
  PS.prove_visible_no_hidden(s)
def L.sanitize_no_hidden(s):
  PS.prove_sanitize_no_hidden(s)
def L.tui_yes_requires_full_view(en, app, jk, sc, notice, drawn_hits, cols, rows, not_end):
  PF.prove_tui_yes_requires_full_view(en, app, jk, sc, notice, drawn_hits, cols, rows, not_end)
def L.answer_refuses_version_drift(app, qid, seal, choice, signed, ts, item, qver, ps, sc, co, dl, cl, pa, rep, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev, is_open, has_it, drift):
  PD.prove_ans_refuses_drift(app, qid, seal, choice, signed, ts, item, qver, ps, sc, co, dl, cl, pa, rep, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev, is_open, has_it, drift)
def L.webauthn_sig_requires_uv(flags, has_ext, origin, expected_origin, client_data, no_uv):
  PF.prove_webauthn_requires_uv(flags, has_ext, origin, expected_origin, client_data, no_uv)
def L.webauthn_sig_requires_origin(flags, has_ext, origin, expected_origin, client_data, bad_orig):
  PF.prove_webauthn_requires_origin(flags, has_ext, origin, expected_origin, client_data, bad_orig)
def L.webauthn_sig_requires_nonempty_origin(flags, has_ext, origin, client_data):
  PF.prove_webauthn_requires_nonempty_origin(flags, has_ext, origin, client_data)
def L.bound_web_yes_never_direct(sl, eid, q, rev, exp, sp, now):
  {==}
def L.bound_web_renew_never_direct(sl, eid, sun, exp, sp, now):
  {==}
def L.bound_web_resume_never_direct(sl, eid, ask, exp, sp, now):
  {==}
def L.bound_web_clock_reset_never_direct(sl, eid, tgt, exp, sp, now):
  {==}
def L.inbox_never_admits_hold_start(now, ts, eid, op, q, sl, rev, ctx, dly, txt):
  DP.inbox_refuses_hold_start(now, ts, eid, op, q, sl, rev, ctx, dly, txt)
def L.inbox_never_admits_hold_shown(now, ts, eid, hid, tty, tot, bot):
  DP.inbox_refuses_hold_shown(now, ts, eid, hid, tty, tot, bot)
def L.inbox_never_admits_hold_commit(now, ts, eid, hid):
  DP.inbox_refuses_hold_commit(now, ts, eid, hid)
def L.tui_cooling_blocks_approve(en, app, jk, sc, notice, sha, lns, txt, ok, bq, sqid, sseal, ch, drawn_hits, cols, rows):
  PF.prove_tui_cooling_blocks_approve(en, app, jk, sc, notice, sha, lns, txt, ok, bq, sqid, sseal, ch, drawn_hits, cols, rows)
def L.cli_refuses_dropped_agent_event(now, ev, dropped):
  PR.prove_cli_refuses_dropped_agent(now, ev, dropped)
def L.cli_refuses_dropped_owner_event(now, ev, dropped):
  PR.prove_cli_refuses_dropped_owner(now, ev, dropped)
def L.cli_stop_without_owner_refused(ts, eid):
  {==}
def L.cli_dismiss_without_owner_refused(ts, eid, q):
  {==}
def L.cli_withdraw_without_owner_refused(ts, eid, q, r):
  {==}
def L.cli_stop_with_owner_routes_owner(ts, eid):
  {==}
def L.cli_dismiss_with_owner_routes_owner(ts, eid, q):
  {==}
def L.cli_withdraw_with_owner_routes_owner(ts, eid, q, r):
  {==}
def L.cli_job_without_owner_routes_agent(ts, eid, k, nm, st, ask, rep, nxt):
  {==}
