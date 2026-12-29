# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ../rules/channel/kernel.bend as Ch
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./model.bend as M
import ./fold_ops.bend as O
import ./fold.bend as F
import ./inbox_gate.bend as IG
import ./width.bend as U
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./law_vocab.bend as LV
import ./proof_arith.bend as A
import ./proof_r3b.bend as R3B

# Proofs for review fixes:
# - F1/F2: unreadable ledger line fails closed (stops board, sets stop_line, counts damage,
#   preserves questions, blocks approvals, and shows a visible damage warning banner).
# - F4: unsigned CLI commands never accept an event that the inbox gate drops.

def is_some(-A: Data, m: Maybe<&2, A>) -> Bool:
  match m:
    case None{}: False{}
    case Some{_}: True{}

def some_ne_none(-A: Data, x: A, h: {Some{x} == None{} : Maybe<&2, A>}) -> Empty:
  A.false_ne_true(Equal.sym(Bool, True{}, False{}, Equal.cong(Maybe<&2, A>, Bool, m => is_some(A, m), Some{x}, None{}, h)))

def brake_stop_eq(+n: Nat, +h: Bool, +sun: Nat, +ds: +List<K.Entry>, +xs: +List<K.Entry>, +r: K.Rule, +z: Bool, +x: Nat,
  +b: K.Budget, +t: K.Table, +fls: +List<K.FloorEntry>, +sp: K.ScreenPolicy, +its: +List<K.Item>, +bd: +List<K.QEntry>,
  +ch: +List<K.CheckRec>, +dp: +List<K.DispEntry>, +rs: +List<K.ResRow>, +al: K.Attention, +fl: K.Fleet,
  hm: {Nat.is_eq(K.get(ds, 0n), 1n) == True{} : Bool}) ->
  {O.core_step_state(K.step(K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}, K.Brake{0n, K.Stop{}}))
    == K.advance(K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}, K.StopBoth{K.Guard{True{}, sun, ds, xs, r, z, x}}) : K.State}:
  +c0 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
  +d1 : K.Decision = K.StopBoth{K.Guard{True{}, sun, ds, xs, r, z, x}}
  Equal.cong(Bool, K.State, z0 => O.core_step_state(K.commit(c0, Bool.pick(K.Decision, z0, d1, K.Deny{}))),
    Nat.is_eq(K.get(ds, 0n), 1n), True{}, hm)

def record_damage_stopped(app: M.AppState, line_no: Nat,
  owner0: {K.member(LV.policy_of(LV.core_of(app)), 0n) == True{} : Bool}) ->
  {M.core_stopped(LV.core_of(F.record_damage(app, line_no))) == True{} : Bool}:
  match app owner0:
    case M.AppState{K.St{+n, K.Guard{+h, +sun, +ds, +xs, +r, +z, +x}, +b, +t, +fls, +sp, +its, +bd, +ch, +dp, +rs, +al, +fl}, M.CMeta{_, _, _, _, _, _}, _, _, _, _, _, _} hm:
      +c0 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      +d1 : K.Decision = K.StopBoth{K.Guard{True{}, sun, ds, xs, r, z, x}}
      e1 = brake_stop_eq(n, h, sun, ds, xs, r, z, x, b, t, fls, sp, its, bd, ch, dp, rs, al, fl, hm)
      Equal.cong(K.State, Bool, s => M.core_stopped(s), O.core_step_state(K.step(c0, K.Brake{0n, K.Stop{}})), K.advance(c0, d1), e1)

def record_damage_inactive(app: M.AppState, line_no: Nat, +ts: Nat,
  owner0: {K.member(LV.policy_of(LV.core_of(app)), 0n) == True{} : Bool}) ->
  {K.active(LV.policy_of(LV.core_of(F.record_damage(app, line_no))), ts) == False{} : Bool}:
  match app owner0:
    case M.AppState{K.St{+n, K.Guard{+h, +sun, +ds, +xs, +r, +z, +x}, +b, +t, +fls, +sp, +its, +bd, +ch, +dp, +rs, +al, +fl}, M.CMeta{_, _, _, _, _, _}, _, _, _, _, _, _} hm:
      +c0 : K.State = K.St{n, K.Guard{h, sun, ds, xs, r, z, x}, b, t, fls, sp, its, bd, ch, dp, rs, al, fl}
      +d1 : K.Decision = K.StopBoth{K.Guard{True{}, sun, ds, xs, r, z, x}}
      e1 = brake_stop_eq(n, h, sun, ds, xs, r, z, x, b, t, fls, sp, its, bd, ch, dp, rs, al, fl, hm)
      Equal.cong(K.State, Bool, s => K.active(LV.policy_of(s), ts), O.core_step_state(K.step(c0, K.Brake{0n, K.Stop{}})), K.advance(c0, d1), e1)

def prove_unreadable_stops_board(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>},
  owner0: {K.member(LV.policy_of(LV.core_of(F.fold_app(acc))), 0n) == True{} : Bool}) ->
  {M.core_stopped(LV.core_of(F.fold_app(F.fold_line(acc, line)))) == True{} : Bool}:
  match acc owner0:
    case F.FoldAcc{+ln, bd, +app, seen} hm:
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {M.core_stopped(LV.core_of(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _)))) == True{} : Bool}
      record_damage_stopped(app, 1n+ln, hm)

def record_damage_bad(app: M.AppState, line_no: Nat) ->
  {M.app_bad_lines(F.record_damage(app, line_no)) == 1n+M.app_bad_lines(app) : Nat}:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, M.Policy{_, _, _, _, _}}, _, _, _, _, _, _}: {==}

def prove_unreadable_counts_damage(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {M.app_bad_lines(F.fold_app(F.fold_line(acc, line))) == 1n+M.app_bad_lines(F.fold_app(acc)) : Nat}:
  match acc:
    case F.FoldAcc{+ln, bd, +app, seen}:
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {M.app_bad_lines(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _))) == 1n+M.app_bad_lines(app) : Nat}
      record_damage_bad(app, 1n+ln)

def prove_unreadable_sets_stop_line(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>},
  clear: {LV.stop_line_of(F.fold_app(acc)) == 0n : Nat}) ->
  {LV.stop_line_of(F.fold_app(F.fold_line(acc, line))) == 1n+F.fold_line_no(acc) : Nat}:
  match acc clear:
    case F.FoldAcc{+ln, bd, M.AppState{+c, M.CMeta{+la, +sl, +rs, +cs, +bid, +pol}, +jobs, +ord, +qs, +se, +eq, +rej}, seen} cl:
      +app : M.AppState = M.AppState{c, M.CMeta{la, sl, rs, cs, bid, pol}, jobs, ord, qs, se, eq, rej}
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {LV.stop_line_of(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _))) == 1n+ln : Nat}
      %Equal.sym(Nat, sl, 0n, cl) :
        {Bool.pick(Nat, Nat.is_eq(_, 0n), 1n+ln, _) == 1n+ln : Nat}
      {==}

def prove_unreadable_preserves_stop_line(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>},
  already: {Nat.is_eq(LV.stop_line_of(F.fold_app(acc)), 0n) == False{} : Bool}) ->
  {LV.stop_line_of(F.fold_app(F.fold_line(acc, line))) == LV.stop_line_of(F.fold_app(acc)) : Nat}:
  match acc already:
    case F.FoldAcc{+ln, bd, M.AppState{+c, M.CMeta{+la, +sl, +rs, +cs, +bid, +pol}, +jobs, +ord, +qs, +se, +eq, +rej}, seen} al:
      +app : M.AppState = M.AppState{c, M.CMeta{la, sl, rs, cs, bid, pol}, jobs, ord, qs, se, eq, rej}
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {LV.stop_line_of(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _))) == sl : Nat}
      %Equal.sym(Bool, Nat.is_eq(sl, 0n), False{}, al) :
        {Bool.pick(Nat, _, 1n+ln, sl) == sl : Nat}
      {==}

def record_damage_qs(app: M.AppState, line_no: Nat) ->
  {LV.qs_of(F.record_damage(app, line_no)) == LV.qs_of(app) : +List<M.QRec>}:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, _}, _, _, _, _, _, _}: {==}

def prove_unreadable_preserves_questions(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {LV.qs_of(F.fold_app(F.fold_line(acc, line))) == LV.qs_of(F.fold_app(acc)) : +List<M.QRec>}:
  match acc:
    case F.FoldAcc{+ln, bd, +app, seen}:
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {LV.qs_of(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _))) == LV.qs_of(app) : +List<M.QRec>}
      record_damage_qs(app, 1n+ln)

def inactive_try_true(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  hr: {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == True{} : Bool},
  hi: {K.active(LV.policy_of(LV.core_of(app)), ts) == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app hr hi:
    case M.AppState{+c, _, _, _, +qs, _, _, _} h1 h2:
      act = R3B.ans_m_rel_active(c, M.q_find(qs, qid), qid, seal, choice, signed, ts, h1)
      contr = Equal.trans(Bool, False{}, K.active(LV.policy_of(c), ts), True{},
        Equal.sym(Bool, K.active(LV.policy_of(c), ts), False{}, h2), act)
      A.absurd({O.ans_released(O.try_answer_m(c, M.q_find(qs, qid), qid, seal, choice, signed, ts)) == False{} : Bool}, A.false_ne_true(contr))

def inactive_blocks_try_answer(+app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  +b: Bool, eb: {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == b : Bool},
  inact: {K.active(LV.policy_of(LV.core_of(app)), ts) == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match b eb:
    case False{} h: h
    case True{} h: inactive_try_true(app, qid, seal, choice, signed, ts, h, inact)

def prove_unreadable_blocks_approval(acc: F.FoldAcc, +line: String,
  bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>},
  owner0: {K.member(LV.policy_of(LV.core_of(F.fold_app(acc))), 0n) == True{} : Bool},
  +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat) ->
  {O.ans_released(O.try_answer(F.fold_app(F.fold_line(acc, line)), qid, seal, choice, signed, ts)) == False{} : Bool}:
  match acc owner0:
    case F.FoldAcc{+ln, bd, +app, seen} hm:
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {O.ans_released(O.try_answer(F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _)), qid, seal, choice, signed, ts)) == False{} : Bool}
      +after = F.record_damage(app, 1n+ln)
      inactive_blocks_try_answer(after, qid, seal, choice, signed, ts,
        O.ans_released(O.try_answer(after, qid, seal, choice, signed, ts)), {==},
        record_damage_inactive(app, 1n+ln, ts, hm))

def push_wrapped_y_pos(xs: +List<String>, b: SL.VBuf, +sty: SL.LineStyle, +cols: Nat,
  pos: {Nat.is_lt(0n, SL.vbuf_y(b)) == True{} : Bool}) ->
  {Nat.is_lt(0n, SL.vbuf_y(SC.push_wrapped(xs, b, sty, cols))) == True{} : Bool}:
  match xs b pos:
    case Nil{} _ p: p
    case Con{h, t} SL.VBuf{ls, hs, nav, y} _:
      push_wrapped_y_pos(t, SL.push_line(SL.VBuf{ls, hs, nav, y}, SL.SLine{sty, "  " ++ h}), sty, cols, {==})

def prove_damaged_screen_warns(+en: Bool, app: M.AppState, +cols: Nat,
  dmg: {Nat.is_lt(0n, M.app_bad_lines(app)) == True{} : Bool}) ->
  {Nat.is_lt(0n, SC.damage_banner_lines(en, app, cols)) == True{} : Bool}:
  match app dmg:
    case M.AppState{_, M.CMeta{_, _, _, _, _, M.Policy{_, _, _, _, +bad}}, _, _, _, _, _, _} hd:
      match bad hd:
        case 0n f: A.absurd({Nat.is_lt(0n, 0n) == True{} : Bool}, A.false_ne_true(f))
        case 1n+p _:
          +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
          b1 = SL.push_line(SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, SL.SLine{SL.StyWarn{}, SC.damage_heading(en, 1n+p)})
          push_wrapped_y_pos(U.wrap_text(SC.damage_detail(en), mw), b1, SL.StyWarn{}, cols, {==})

def prove_clean_screen_no_damage(+en: Bool, app: M.AppState, +cols: Nat,
  clean: {M.app_bad_lines(app) == 0n : Nat}) ->
  {SC.damage_banner_lines(en, app, cols) == 0n : Nat}:
  match app clean:
    case M.AppState{_, M.CMeta{_, _, _, _, _, M.Policy{_, _, _, _, +bad}}, _, _, _, _, _, _} hc:
      %Equal.sym(Nat, bad, 0n, hc) :
        {SL.vbuf_y(SC.push_damage_count(en, _, SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, cols)) == 0n : Nat}
      {==}

def bool_pick_none_true(+b: Bool, +ev: C.LedgerEvent,
  h: {Bool.pick(Maybe<&2, C.LedgerEvent>, Bool.not(b), None{}, Some{ev}) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {Bool.pick(IG.CliChannel, b, IG.CliAgent{}, IG.CliRefuse{}) == IG.CliRefuse{} : IG.CliChannel}:
  match b h:
    case False{} _: {==}
    case True{} bad: A.absurd({IG.CliAgent{} == IG.CliRefuse{} : IG.CliChannel}, some_ne_none(C.LedgerEvent, ev, bad))

def prove_cli_refuses_dropped_agent(+now: Nat, +ev: C.LedgerEvent,
  dropped: {IG.admit_parsed(now, Some{ev}) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {IG.route_unsigned(False{}, ev) == IG.CliRefuse{} : IG.CliChannel}:
  bool_pick_none_true(Ch.admits(Ch.ChAgent{}, IG.channel_kind(ev)), IG.stamp_ev(now, ev), dropped)

def bool_pick_owner_none_false(+b: Bool, +ev: C.LedgerEvent,
  h: {Bool.pick(Maybe<&2, C.LedgerEvent>, b, Some{ev}, None{}) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {Bool.pick(IG.CliChannel, b, IG.CliOwner{}, IG.CliRefuse{}) == IG.CliRefuse{} : IG.CliChannel}:
  match b h:
    case False{} _: {==}
    case True{} bad: A.absurd({IG.CliOwner{} == IG.CliRefuse{} : IG.CliChannel}, some_ne_none(C.LedgerEvent, ev, bad))

def prove_cli_refuses_dropped_owner(+now: Nat, +ev: C.LedgerEvent,
  dropped: {IG.admit_owner_parsed(now, Some{ev}) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {IG.route_unsigned(True{}, ev) == IG.CliRefuse{} : IG.CliChannel}:
  +k = IG.channel_kind(ev)
  bool_pick_owner_none_false(Bool.and(Ch.admits(Ch.ChOwner{}, k), IG.is_owner_unsigned_ok(k)), IG.stamp_ev(now, ev), dropped)
