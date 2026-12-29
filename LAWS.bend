# SPDX-License-Identifier: CC0-1.0
import Base
import ./core/kernel.bend as K
import ./src/escape.bend as E
import ./src/codec.bend as C
import ./src/codec_parse.bend as CP
import ./src/model.bend as M
import ./src/sign_text.bend as ST
import ./src/inbox_gate.bend as IG
import ./src/fold_ops.bend as O
import ./src/fold.bend as F
import ./src/width.bend as U
import ./src/screen_list.bend as SL
import ./src/screen.bend as SC
import ./src/osc.bend as OS
import ./src/action.bend as AC
import ./src/law_vocab.bend as LV
import ./src/replica.bend as R
import ./src/role.bend as Role
import ./src/delivery.bend as D
import ./src/snapshot.bend as S
import ./src/webauthn_sig.bend as WS

law displayed_text_unique:
  for +a: String
  for +b: String
  for +w: Nat
  for +v: Nat
  for +head: String
  for +tail: +List<String>
  for first: {U.wrap_document(a,w) == Con{head,tail} : +List<String>}
  for second: {U.wrap_document(b,v) == Con{head,tail} : +List<String>}
  {a == b : String}

# 1. Ledger codec round-trip (including \n, \t, \r, ESC, \\, CJK)
law codec_roundtrip:
  for ev: C.LedgerEvent
  {CP.parse_line(C.format_line(ev)) == Some{ev} : Maybe<&2, C.LedgerEvent>}
law codec_single_line:
  for ev: C.LedgerEvent
  {LV.no_nl(C.format_line(ev)) == True{} : Bool}
law wit_codec_special_chars:
  {CP.parse_line(C.format_line(
    C.EvAsk{1766630001n, "e\t1\n", "job\\a", "send",
      "標題\t含跳格", "內文\n換行", SCon{Chr{27}, "[31m紅字\t與\r換行"},
      "同意", "理由", "停著", "沒有"}))
    == Some{C.EvAsk{1766630001n, "e\t1\n", "job\\a", "send",
      "標題\t含跳格", "內文\n換行", SCon{Chr{27}, "[31m紅字\t與\r換行"},
      "同意", "理由", "停著", "沒有"}}
    : Maybe<&2, C.LedgerEvent>}

# 2-3. Unreadable line fails closed (stops board, records damage, preserves questions) and ledger fold associativity
law unreadable_stops_board:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  for owner0: {K.member(LV.policy_of(LV.core_of(F.fold_app(acc))), 0n) == True{} : Bool}
  {M.core_stopped(LV.core_of(F.fold_app(F.fold_line(acc, line)))) == True{} : Bool}
law unreadable_counts_damage:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  {M.app_bad_lines(F.fold_app(F.fold_line(acc, line))) == 1n+M.app_bad_lines(F.fold_app(acc)) : Nat}
law unreadable_sets_stop_line:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  for clear: {LV.stop_line_of(F.fold_app(acc)) == 0n : Nat}
  {LV.stop_line_of(F.fold_app(F.fold_line(acc, line))) == 1n+F.fold_line_no(acc) : Nat}
law unreadable_preserves_stop_line:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  for already: {Nat.is_eq(LV.stop_line_of(F.fold_app(acc)), 0n) == False{} : Bool}
  {LV.stop_line_of(F.fold_app(F.fold_line(acc, line))) == LV.stop_line_of(F.fold_app(acc)) : Nat}
law unreadable_preserves_questions:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  {LV.qs_of(F.fold_app(F.fold_line(acc, line))) == LV.qs_of(F.fold_app(acc)) : +List<M.QRec>}
law unreadable_blocks_approval:
  for acc: F.FoldAcc
  for line: String
  for bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}
  for owner0: {K.member(LV.policy_of(LV.core_of(F.fold_app(acc))), 0n) == True{} : Bool}
  for qid: Nat
  for seal: Nat
  for choice: String
  for signed: Bool
  for ts: Nat
  {O.ans_released(O.try_answer(F.fold_app(F.fold_line(acc, line)), qid, seal, choice, signed, ts)) == False{} : Bool}
law damaged_screen_warns:
  for en: Bool
  for app: M.AppState
  for cols: Nat
  for dmg: {Nat.is_lt(0n, M.app_bad_lines(app)) == True{} : Bool}
  {Nat.is_lt(0n, SC.damage_banner_lines(en, app, cols)) == True{} : Bool}
law clean_screen_no_damage_banner:
  for en: Bool
  for app: M.AppState
  for cols: Nat
  for clean: {M.app_bad_lines(app) == 0n : Nat}
  {SC.damage_banner_lines(en, app, cols) == 0n : Nat}
law fold_append:
  @xs: +List<String> -> @ys: +List<String> -> @acc: F.FoldAcc ->
  {F.fold_lines(List.append(&2, String, xs, ys), acc) == F.fold_lines(ys, F.fold_lines(xs, acc)) : F.FoldAcc}

# 4. No external text can bring an escape sequence onto the screen
law sanitize_no_ctrl:
  for s: String
  {U.has_ctrl(U.sanitize(s)) == False{} : Bool}
law wrap_no_ctrl:
  for s: String
  for w: Nat
  {U.lines_clean(U.wrap_text(s, w)) == True{} : Bool}
law screen_no_escape:
  for app: M.AppState
  for ui: SL.UiMode
  for cols: Nat
  for rows: Nat
  {SC.frame_lines_clean(SC.render_frame(app, ui, cols, rows)) == True{} : Bool}

# 5. Tap hits the drawn row and nowhere else; job rows >= 2 lines high
law tap_opens_drawn_row:
  for ui: SL.UiMode
  for hits: +List<SL.HitRow>
  for y: Nat
  for key: String
  for hit: {SC.hit_lookup(hits, y) == Some{SL.HitJob{key}} : Maybe<&2, SL.HitTarget>}
  {SC.open_job_of(SC.apply_tap(ui, hits, y)) == Some{key} : Maybe<&2, String>}
law tap_elsewhere_noop:
  for ui: SL.UiMode
  for hits: +List<SL.HitRow>
  for y: Nat
  for miss: {SC.hit_lookup(hits, y) == None{} : Maybe<&2, SL.HitTarget>}
  {SC.apply_tap(ui, hits, y) == ui : SL.UiMode}
law hit_row_hits_self:
  for y0: Nat
  for y1: Nat
  for target: SL.HitTarget
  for rest: +List<SL.HitRow>
  for y: Nat
  for lo: {Nat.is_le(y0, y) == True{} : Bool}
  for hi: {Nat.is_le(y, y1) == True{} : Bool}
  {SC.hit_lookup(Con{SL.HitAt{y0, y1, target}, rest}, y) == Some{target} : Maybe<&2, SL.HitTarget>}
law job_row_height_ge_2:
  for b: SL.VBuf
  for qs: +List<M.QRec>
  for j: M.JobRec
  for g: M.GroupKind
  for cols: Nat
  for is_sel: Bool
  {LV.vbuf_top_hit_height_ge2(SL.add_job_row(b, qs, j, g, cols, is_sel)) == True{} : Bool}

# 6. Answer, signature, and mandate gates
law answer_requires_open_q:
  @app: M.AppState -> @qid: Nat -> @seal: Nat -> @choice: String -> @signed: Bool -> @ts: Nat ->
  @closed: {K.q_is_open(K.q_lookup(LV.board_of(app), qid)) == False{} : Bool} ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}
law answer_requires_present_seal:
  @app: M.AppState -> @qid: Nat -> @seal: Nat -> @choice: String -> @signed: Bool -> @ts: Nat -> @item: Nat ->
  @qver: Nat -> @plan_seal: Nat -> @scope: Nat -> @cost: K.Cost -> @dl: Nat -> @claim: K.Risk ->
  @path: K.Path -> @rep: Nat ->
  @is_open: {K.q_lookup(LV.board_of(app), qid) == K.QOpen{item, qver, K.PlanOf{plan_seal, scope, cost, dl, claim, path}, rep} : K.QStatus} ->
  @mismatch: {Nat.is_eq(seal, plan_seal) == False{} : Bool} ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}
law answer_protected_requires_sig:
  @app: M.AppState -> @qid: Nat -> @seal: Nat -> @choice: String -> @ts: Nat -> @q: M.QRec ->
  @found: {M.q_find(LV.qs_of(app), qid) == Some{q} : Maybe<&2, M.QRec>} ->
  @prot: {M.q_needs_sig(LV.core_of(app), q) == True{} : Bool} ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, False{}, ts)) == False{} : Bool}
law unknown_q_never_released:
  for app: M.AppState
  for qid: Nat
  for seal: Nat
  for choice: String
  for signed: Bool
  for ts: Nat
  for missing: {M.q_find(LV.qs_of(app), qid) == None{} : Maybe<&2, M.QRec>}
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}
law non_yes_never_releases:
  for app: M.AppState
  for qid: Nat
  for seal: Nat
  for choice: String
  for signed: Bool
  for ts: Nat
  for not_yes: {String.eq(choice, "yes") == False{} : Bool}
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}
law non_yes_preserves_core_items:
  @app: M.AppState -> @line_no: Nat -> @raw_ts: Nat -> @eid: String -> @qid: Nat -> @seal: Nat ->
  @choice: String -> @signed: Bool -> @not_yes: {String.eq(choice, "yes") == False{} : Bool} ->
  {LV.core_items(LV.core_of(F.apply_event(app, line_no, C.EvAnswer{raw_ts, eid, qid, seal, choice, signed}))) == LV.core_items(LV.core_of(app)) : +List<K.Item>}
law released_answer_had_running_mandate:
  @app: M.AppState -> @qid: Nat -> @seal: Nat -> @choice: String -> @signed: Bool -> @kanban_now: Nat ->
  @rel: {O.ans_released(O.try_answer(app, qid, seal, choice, signed, O.clamp_now(kanban_now, LV.last_at_of(app)))) == True{} : Bool} ->
  {K.active(LV.policy_of(LV.core_of(app)), kanban_now) == True{} : Bool}

# 7. Untrusted inbox door, clock ownership, clock reset, and signed texts
law inbox_never_admits_privileged:
  for now: Nat
  for line: String
  {LV.ev_is_inbox_safe(IG.admit_inbox(now, line)) == True{} : Bool}
law inbox_admitted_has_kanban_time:
  for now: Nat
  for line: String
  for ev: C.LedgerEvent
  for ok: {IG.admit_inbox(now, line) == Some{ev} : Maybe<&2, C.LedgerEvent>}
  {IG.ev_ts(ev) == now : Nat}
law inbox_ignores_line_time:
  for now: Nat
  for ev: C.LedgerEvent
  for t1: Nat
  for t2: Nat
  {IG.admit_inbox(now, C.format_line(IG.stamp_ev(t1, ev))) == IG.admit_inbox(now, C.format_line(IG.stamp_ev(t2, ev))) : Maybe<&2, C.LedgerEvent>}
law sign_text_yes_ne_no:
  for q: M.QRec
  {String.eq(ST.sign_text_answer(q, "yes"), ST.sign_text_answer(q, "no")) == False{} : Bool}
law sign_text_field_no_nl:
  for s: String
  {LV.no_nl(E.escape(s)) == True{} : Bool}
law clock_reset_never_activates:
  @app: M.AppState -> @line_no: Nat -> @raw_ts: Nat -> @eid: String -> @target: Nat -> @now: Nat ->
  @owner0: {K.member(LV.policy_of(LV.core_of(app)), 0n) == True{} : Bool} ->
  {K.active(LV.policy_of(LV.core_of(F.apply_event(app, line_no, C.EvClockReset{raw_ts, eid, target}))), now) == False{} : Bool}

# 8. Rex status, backwards clock, and differential draw silence
law waiting_status_blocked:
  for app: M.AppState
  for w: {LV.has_open_q(app) == True{} : Bool}
  {LV.status_is_blocked(M.compute_status(app)) == True{} : Bool}
law working_status_working:
  for app: M.AppState
  for nw: {LV.has_open_q(app) == False{} : Bool}
  for wk: {LV.has_working_job(app) == True{} : Bool}
  {M.compute_status(app) == M.StWorking{} : M.RexStatus}
law idle_status_idle:
  for app: M.AppState
  for nw: {LV.has_open_q(app) == False{} : Bool}
  for nwk: {LV.has_working_job(app) == False{} : Bool}
  {M.compute_status(app) == M.StIdle{} : M.RexStatus}
law clock_backwards_never_extends:
  @raw: Nat -> @last_at: Nat -> @sunset: Nat -> @h: Bool -> @devs: +List<K.Entry> -> @frz: +List<K.Entry> ->
  @rule: K.Rule -> @q: Bool -> @exc: Nat -> @expired: {Nat.is_le(sunset, last_at) == True{} : Bool} ->
  {K.active(K.Guard{h, sunset, devs, frz, rule, q, exc}, O.clamp_now(raw, last_at)) == False{} : Bool}
law diff_same_frame_emits_nothing:
  for f: SL.Frame
  {OS.render_diff(f, f, False{}) == "" : String}

# 9. Scrolling never passes the end of the list or card
law scroll_bounded:
  @app: M.AppState -> @ui: SL.UiMode -> @cols: Nat -> @rows: Nat -> @down: Bool -> @wheel: Bool ->
  {Nat.is_le(AC.action_scroll(AC.handle_event(LV.scroll_step_ev(ui, down, wheel), app, ui, Nil{}, cols, rows)), SC.max_scroll(LV.ui_total_lines(app, ui, cols), rows)) == True{} : Bool}

# 10. Replication: authentic source coordinates, arbitrary delivery schedule.
law chunk_accept_at_end:
  @copy: +List<U32> -> @bytes: +List<U32> -> @closed: {R.ends(bytes, False{}) == True{} : Bool} ->
  {R.deliver(copy, R.length(copy), bytes) == R.append(copy, bytes) : +List<U32>}
law replica_schedule_prefix:
  @ds: +List<R.Slice> -> @home: +List<U32> -> @copy: +List<U32> -> @p: R.Prefix(copy, home) ->
  R.Prefix(R.deliveries(ds, home, copy), home)
law replica_prefix_fold:
  @copy: +List<U32> -> @home: +List<U32> -> @p: R.Prefix(copy, home) ->
  @decode: (+List<U32> -> +List<String>) -> @acc: F.FoldAcc ->
  {F.fold_lines(decode(copy), acc) == F.fold_lines(decode(R.prefix_n(home, R.length(copy))), acc) : F.FoldAcc}
law replica_full_fold:
  @copy: +List<U32> -> @home: +List<U32> -> @p: R.Prefix(copy, home) -> @same: {R.length(copy) == R.length(home) : Nat} ->
  @decode: (+List<U32> -> +List<String>) -> @acc: F.FoldAcc ->
  {F.fold_lines(decode(copy), acc) == F.fold_lines(decode(home), acc) : F.FoldAcc}
law inbox_chunk_from_cursor:
  @at: Nat -> @bs: +List<U32> -> R.Prefix(R.inbox_chunk(at, bs), List.drop(&2, U32, bs, at))
law inbox_chunk_whole_lines:
  @at: Nat -> @bs: +List<U32> -> {R.ends(R.inbox_chunk(at, bs), True{}) == True{} : Bool}
law follow_never_writes_ledger:
  for input: Role.Input
  {Role.writes_ledger(Role.effect(Role.Follow{}, input)) == False{} : Bool}
law inbox_replay_noop:
  @line: String -> @req: D.Request -> @acc: F.FoldAcc -> @ev: C.LedgerEvent -> @middle: +List<String> ->
  @parsed: {D.request(line) == Some{req} : Maybe<&2, D.Request>} -> @same: {C.ev_eid(ev) == D.eid(req) : String} ->
  {D.pending(line, F.fold_lines(middle, F.fold_line(acc, C.format_line(ev)))) == None{} : Maybe<&2, D.Request>}
law sign_text_binds_fields:
  @q: M.QRec -> @r: M.QRec -> @a: String -> @b: String ->
  @eq: {ST.sign_text_answer(q, a) == ST.sign_text_answer(r, b) : String} ->
  {ST.fields(q, a) == ST.fields(r, b) : ST.AnswerFields}
law inbox_chunk_all_lines:
  for bs: +List<U32>
  {R.no_lf(List.drop(&2, U32, bs, R.length(R.whole(bs)))) == True{} : Bool}
law replica_fold_remaining:
  @home: +List<String> -> @n: Nat -> @acc: F.FoldAcc ->
  {F.fold_lines(List.drop(&2, String, home, n), F.fold_lines(List.take(&2, String, home, n), acc)) == F.fold_lines(home, acc) : F.FoldAcc}
law inbox_deliver_twice:
  @line: String -> @acc: F.FoldAcc -> @now: Nat -> @check: D.Check -> @middle: +List<String> ->
  {D.pending(line, F.fold_lines(middle, D.deliver(line, acc, now, check))) == None{} : Maybe<&2, D.Request>}
law chunk_reject_mismatch_or_partial:
  @copy: +List<U32> -> @at: Nat -> @bytes: +List<U32> ->
  @no: {Bool.and(Nat.is_eq(R.length(copy), at), R.ends(bytes, False{})) == False{} : Bool} ->
  {R.deliver(copy, at, bytes) == copy : +List<U32>}
law inbox_chunk_selection:
  @at: Nat -> @bs: +List<U32> ->
  {R.inbox_chunk(at, bs) == Bool.pick(+List<U32>, R.boundary(at, bs, True{}), R.whole(List.drop(&2, U32, bs, at)), Nil{}) : +List<U32>}
law older_snapshot_never_replaces_newer:
  @current: S.Snapshot -> @offered: S.Snapshot -> @no: {Nat.is_le(S.revision(offered), S.revision(current)) == True{} : Bool} ->
  {S.select(current, offered) == current : S.Snapshot}
law newer_snapshot_is_adopted:
  @current: S.Snapshot -> @offered: S.Snapshot -> @yes: {Nat.is_lt(S.revision(current), S.revision(offered)) == True{} : Bool} ->
  {S.select(current, offered) == offered : S.Snapshot}

# 11. Class B: total 48-bit Nat parsing, immutable board identity, boot queue expiry, and full ApprovalView injectivity
law read_nat_48_rejects_overflow:
  @s: String -> @bad: {E.fits_u48_str(s) == False{} : Bool} ->
  {E.read_nat_48(s) == None{} : Maybe<&2, Nat>}
law read_nat_48_accepts_fit:
  @s: String -> @ok: {E.fits_u48_str(s) == True{} : Bool} ->
  {E.read_nat_48(s) == E.read_nat(s) : Maybe<&2, Nat>}
law boot_rejects_signed:
  @sr: IG.SignedReq -> @now: Nat -> @app: M.AppState ->
  {D.boot_outcome(D.Signed{sr}, now, app) == C.EvReject{now, IG.sr_eid(sr), "expired_in_queue"} : C.LedgerEvent}
law boot_rejects_answer:
  @ts: Nat -> @eid: String -> @q: Nat -> @sl: Nat -> @ch: String -> @sg: Bool -> @now: Nat -> @app: M.AppState ->
  {D.boot_outcome(D.Normal{C.EvAnswer{ts, eid, q, sl, ch, sg}}, now, app) == C.EvReject{now, eid, "expired_in_queue"} : C.LedgerEvent}
law boot_deliver_twice:
  @line: String -> @acc: F.FoldAcc -> @now: Nat -> @middle: +List<String> ->
  {D.pending(line, F.fold_lines(middle, D.deliver_boot(line, acc, now))) == None{} : Maybe<&2, D.Request>}
law board_id_immutable:
  @app: M.AppState -> @ln: Nat -> @ts: Nat -> @eid: String -> @new_bid: String ->
  @non_empty: {String.is_empty(LV.board_id_of(app)) == False{} : Bool} ->
  {LV.board_id_of(F.apply_event(app, ln, C.EvBoardId{ts, eid, new_bid})) == LV.board_id_of(app) : String}
law sign_text_view_injective:
  @left: ST.AnswerFields -> @right: ST.AnswerFields ->
  @eq: {ST.encode(left) == ST.encode(right) : String} ->
  {left == right : ST.AnswerFields}

# 12. Class C: agent channel never admits owner notes, answers, seen, dismiss, withdraw, or stop
law inbox_never_admits_owner_note:
  @now: Nat -> @ts: Nat -> @eid: String -> @k: String -> @ti: String -> @par: String -> @src: String -> @bd: String ->
  {IG.admit_inbox(now, C.format_line(C.EvOwnerNote{ts, eid, k, ti, par, src, bd})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_answer:
  @now: Nat -> @ts: Nat -> @eid: String -> @q: Nat -> @sl: Nat -> @ch: String -> @sg: Bool ->
  {IG.admit_inbox(now, C.format_line(C.EvAnswer{ts, eid, q, sl, ch, sg})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_seen:
  @now: Nat -> @ts: Nat -> @eid: String -> @jk: String ->
  {IG.admit_inbox(now, C.format_line(C.EvSeen{ts, eid, jk})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_dismiss:
  @now: Nat -> @ts: Nat -> @eid: String -> @q: Nat ->
  {IG.admit_inbox(now, C.format_line(C.EvDismiss{ts, eid, q})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_withdraw:
  @now: Nat -> @ts: Nat -> @eid: String -> @q: Nat -> @r: Nat ->
  {IG.admit_inbox(now, C.format_line(C.EvWithdraw{ts, eid, q, r})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_stop:
  @now: Nat -> @ts: Nat -> @eid: String ->
  {IG.admit_inbox(now, C.format_line(C.EvStop{ts, eid})) == None{} : Maybe<&2, C.LedgerEvent>}

# 13. Class A: what is signed is what was shown (visibility, scroll-before-yes, live version drift, WebAuthn UV + origin)
law visible_no_hidden:
  @s: String -> {U.has_hidden(U.visible_text(s)) == False{} : Bool}
law sanitize_no_hidden:
  @s: String -> {U.has_hidden_inline(U.sanitize(s)) == False{} : Bool}
law tui_yes_requires_full_view:
  @en: Bool -> @app: M.AppState -> @jk: String -> @sc: Nat -> @notice: String ->
  @drawn_hits: +List<SL.HitRow> -> @cols: Nat -> @rows: Nat ->
  @not_end: {Nat.is_le(SC.max_scroll(SL.vbuf_y(SC.card_in(en, app, jk, notice, cols)), rows), sc) == False{} : Bool} ->
  {AC.is_approve_act(AC.handle_in(en, OS.TeYes{}, app, SL.ModeCard{jk, sc, notice}, drawn_hits, cols, rows)) == False{} : Bool}
law answer_refuses_version_drift:
  @app: M.AppState -> @qid: Nat -> @seal: Nat -> @choice: String -> @signed: Bool -> @ts: Nat ->
  @item: Nat -> @qver: Nat -> @ps: Nat -> @sc: Nat -> @co: K.Cost -> @dl: Nat -> @cl: K.Risk -> @pa: K.Path -> @rep: Nat ->
  @area: Nat -> @keeper: Nat -> @cv: Nat -> @dep: Nat -> @eff: Nat -> @lim: Nat -> @reqs: +List<Nat> -> @after: +List<Nat> -> @ist: K.ItemStatus -> @ev: Nat ->
  @is_open: {K.q_lookup(LV.board_of(app), qid)
    == K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep} : K.QStatus} ->
  @has_it: {K.item_lookup(LV.core_items(LV.core_of(app)), item)
    == K.HasItem{K.ItemOf{item, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev}} : K.ItemCell} ->
  @drift: {Nat.is_eq(qver, cv) == False{} : Bool} ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}
law webauthn_sig_requires_uv:
  @flags: U32 -> @has_ext: Bool -> @origin: String -> @expected_origin: String -> @client_data: String ->
  @no_uv: {WS.bit(flags, 4) == False{} : Bool} ->
  {WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data) == False{} : Bool}
law webauthn_sig_requires_origin:
  @flags: U32 -> @has_ext: Bool -> @origin: String -> @expected_origin: String -> @client_data: String ->
  @bad_orig: {String.eq(origin, expected_origin) == False{} : Bool} ->
  {WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data) == False{} : Bool}

# 14. Class 1 & 2 (Round 4): single passkey hold door, nonempty origin, inbox refuses hold events, TUI change cooldown
law webauthn_sig_requires_nonempty_origin:
  @flags: U32 -> @has_ext: Bool -> @origin: String -> @client_data: String ->
  {WS.check_webauthn_fields(flags, has_ext, origin, "", client_data) == False{} : Bool}
law bound_web_yes_never_direct:
  @sl: Nat -> @eid: String -> @q: Nat -> @rev: Nat -> @exp: Nat -> @sp: String -> @now: Nat ->
  {D.signed_event(D.Valid{sl}, IG.SrAnswerBound{eid, q, rev, exp, "yes", sp}, now)
    == C.EvReject{now, eid, "web_yes_requires_hold"} : C.LedgerEvent}
law bound_web_renew_never_direct:
  @sl: Nat -> @eid: String -> @sun: Nat -> @exp: Nat -> @sp: String -> @now: Nat ->
  {D.signed_event(D.Valid{sl}, IG.SrRenewBound{eid, sun, exp, sp}, now)
    == C.EvReject{now, eid, "web_op_requires_hold"} : C.LedgerEvent}
law bound_web_resume_never_direct:
  @sl: Nat -> @eid: String -> @ask: Nat -> @exp: Nat -> @sp: String -> @now: Nat ->
  {D.signed_event(D.Valid{sl}, IG.SrResumeBound{eid, ask, exp, sp}, now)
    == C.EvReject{now, eid, "web_op_requires_hold"} : C.LedgerEvent}
law bound_web_clock_reset_never_direct:
  @sl: Nat -> @eid: String -> @tgt: Nat -> @exp: Nat -> @sp: String -> @now: Nat ->
  {D.signed_event(D.Valid{sl}, IG.SrClockResetBound{eid, tgt, exp, sp}, now)
    == C.EvReject{now, eid, "web_op_requires_hold"} : C.LedgerEvent}
law inbox_never_admits_hold_start:
  @now: Nat -> @ts: Nat -> @eid: String -> @op: String -> @q: Nat -> @sl: Nat -> @rev: Nat -> @ctx: String -> @dly: Nat -> @txt: String ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_hold_shown:
  @now: Nat -> @ts: Nat -> @eid: String -> @hid: String -> @tty: Bool -> @tot: Nat -> @bot: Nat ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldShown{ts, eid, hid, tty, tot, bot})) == None{} : Maybe<&2, C.LedgerEvent>}
law inbox_never_admits_hold_commit:
  @now: Nat -> @ts: Nat -> @eid: String -> @hid: String ->
  {IG.admit_inbox(now, C.format_line(C.EvHoldCommit{ts, eid, hid})) == None{} : Maybe<&2, C.LedgerEvent>}
law tui_cooling_blocks_approve:
  @en: Bool -> @app: M.AppState -> @jk: String -> @sc: Nat -> @notice: String ->
  @sha: String -> @lns: Nat -> @txt: String -> @ok: Bool -> @bq: Bool -> @sqid: Nat -> @sseal: Nat -> @ch: Bool ->
  @drawn_hits: +List<SL.HitRow> -> @cols: Nat -> @rows: Nat ->
  {AC.is_approve_act(AC.handle_in_ctx(en, OS.TeYes{}, app, SL.ModeCard{jk, sc, notice},
    SC.CardCtx{sha, lns, txt, ok, bq, sqid, sseal, ch, True{}}, drawn_hits, cols, rows)) == False{} : Bool}

# 15. Review fixes: CLI refuses any unsigned command that the gate always drops (F4)
law cli_refuses_dropped_agent_event:
  for now: Nat
  for ev: C.LedgerEvent
  for dropped: {IG.admit_parsed(now, Some{ev}) == None{} : Maybe<&2, C.LedgerEvent>}
  {IG.route_unsigned(False{}, ev) == IG.CliRefuse{} : IG.CliChannel}
law cli_refuses_dropped_owner_event:
  for now: Nat
  for ev: C.LedgerEvent
  for dropped: {IG.admit_owner_parsed(now, Some{ev}) == None{} : Maybe<&2, C.LedgerEvent>}
  {IG.route_unsigned(True{}, ev) == IG.CliRefuse{} : IG.CliChannel}
law cli_stop_without_owner_refused:
  for ts: Nat
  for eid: String
  {IG.route_unsigned(False{}, C.EvStop{ts, eid}) == IG.CliRefuse{} : IG.CliChannel}
law cli_dismiss_without_owner_refused:
  for ts: Nat
  for eid: String
  for q: Nat
  {IG.route_unsigned(False{}, C.EvDismiss{ts, eid, q}) == IG.CliRefuse{} : IG.CliChannel}
law cli_withdraw_without_owner_refused:
  for ts: Nat
  for eid: String
  for q: Nat
  for r: Nat
  {IG.route_unsigned(False{}, C.EvWithdraw{ts, eid, q, r}) == IG.CliRefuse{} : IG.CliChannel}
law cli_stop_with_owner_routes_owner:
  for ts: Nat
  for eid: String
  {IG.route_unsigned(True{}, C.EvStop{ts, eid}) == IG.CliOwner{} : IG.CliChannel}
law cli_dismiss_with_owner_routes_owner:
  for ts: Nat
  for eid: String
  for q: Nat
  {IG.route_unsigned(True{}, C.EvDismiss{ts, eid, q}) == IG.CliOwner{} : IG.CliChannel}
law cli_withdraw_with_owner_routes_owner:
  for ts: Nat
  for eid: String
  for q: Nat
  for r: Nat
  {IG.route_unsigned(True{}, C.EvWithdraw{ts, eid, q, r}) == IG.CliOwner{} : IG.CliChannel}
law cli_job_without_owner_routes_agent:
  for ts: Nat
  for eid: String
  for k: String
  for nm: String
  for st: String
  for ask: String
  for rep: String
  for nxt: String
  {IG.route_unsigned(False{}, C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}) == IG.CliAgent{} : IG.CliChannel}
