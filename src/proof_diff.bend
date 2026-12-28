# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./model.bend as M
import ./fold_ops.bend as O
import ./screen_list.bend as SL
import ./osc.bend as OS
import ./law_vocab.bend as LV
import ./proof_arith.bend as A
import ./proof_ans.bend as PT

# Proofs of Law 6 completion, Law 8 (status, backwards clock), and diff silence.

def bool_and_false_r(a: Bool) -> {Bool.and(a, False{}) == False{} : Bool}:
  match a:
    case True{}: {==}
    case False{}: {==}

def ans_open_mismatch_ns(+n: Nat, +ts: Nat, +qid: Nat, +ver: Nat, +seal: Nat, +item: Nat, +qver: Nat,
  +ps: Nat, +sc: Nat, +co: K.Cost, +dl: Nat, +cl: K.Risk, +pa: K.Path, cell: K.ItemCell,
  mm: {Nat.is_eq(seal, ps) == False{} : Bool}) ->
  {PT.dec_not_start(K.answer_q_open(n, ts, qid, ver, seal, item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, cell)) == True{} : Bool}:
  match cell:
    case K.NoItem{}: {==}
    case K.HasItem{K.ItemOf{_, +area, +keeper, +cv, _, _, _, _, _, _, _}}:
      +e1 = Equal.trans(Bool, Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps)), Bool.and(Nat.is_eq(ver, cv), False{}), False{},
        Equal.cong(Bool, Bool, z => Bool.and(Nat.is_eq(ver, cv), z), Nat.is_eq(seal, ps), False{}, mm),
        bool_and_false_r(Nat.is_eq(ver, cv)))
      +e2 = Equal.trans(Bool, Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps))),
        Bool.and(Nat.is_eq(ver, qver), False{}), False{},
        Equal.cong(Bool, Bool, z => Bool.and(Nat.is_eq(ver, qver), z), Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps)), False{}, e1),
        bool_and_false_r(Nat.is_eq(ver, qver)))
      %Equal.sym(Bool, Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps))), False{}, e2) :
        {PT.dec_not_start(Bool.pick(K.Decision, _, K.Start{n, area, item, qid, keeper, K.PlanOf{ps, sc, co, dl, cl, pa}, ts},
          K.LateAnswer{qid, ver, K.LateMismatch{cv, ps}})) == True{} : Bool}
      {==}

def nat_eq_sym_t(a: Nat, b: Nat, h: {Nat.is_eq(a, b) == True{} : Bool}) -> {Nat.is_eq(b, a) == True{} : Bool}:
  match a b h:
    case 0n 0n _: {==}
    case 0n 1n+_ bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))
    case 1n+_ 0n bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))
    case 1n+x 1n+y h0: nat_eq_sym_t(x, y, h0)

def nat_eq_trans_t(a: Nat, b: Nat, c: Nat, h1: {Nat.is_eq(a, b) == True{} : Bool}, h2: {Nat.is_eq(b, c) == True{} : Bool}) -> {Nat.is_eq(a, c) == True{} : Bool}:
  match a b c h1 h2:
    case 0n 0n 0n _ _: {==}
    case 0n 0n 1n+_ _ bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))
    case 0n 1n+_ _ bad _: A.absurd({Nat.is_eq(0n, c) == True{} : Bool}, A.false_ne_true(bad))
    case 1n+x 0n _ bad _: A.absurd({Nat.is_eq(1n+x, c) == True{} : Bool}, A.false_ne_true(bad))
    case 1n+_ 1n+_ 0n _ bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))
    case 1n+x 1n+y 1n+z h10 h20: nat_eq_trans_t(x, y, z, h10, h20)

def drift_and_false(+ver: Nat, +qver: Nat, +cv: Nat, +se: Bool,
  drift: {Nat.is_eq(qver, cv) == False{} : Bool},
  vq: Bool, evq: {Nat.is_eq(ver, qver) == vq : Bool},
  vc: Bool, evc: {Nat.is_eq(ver, cv) == vc : Bool}) ->
  {Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), se)) == False{} : Bool}:
  match vq evq vc evc:
    case False{} h _ _:
      %Equal.sym(Bool, Nat.is_eq(ver, qver), False{}, h) : {Bool.and(_, Bool.and(Nat.is_eq(ver, cv), se)) == False{} : Bool}
      {==}
    case True{} h1 False{} h2:
      %Equal.sym(Bool, Nat.is_eq(ver, qver), True{}, h1) : {Bool.and(_, Bool.and(Nat.is_eq(ver, cv), se)) == False{} : Bool}
      %Equal.sym(Bool, Nat.is_eq(ver, cv), False{}, h2) : {Bool.and(_, se) == False{} : Bool}
      {==}
    case True{} h1 True{} h2:
      eq_qc = nat_eq_trans_t(qver, ver, cv, nat_eq_sym_t(ver, qver, h1), h2)
      A.absurd({Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), se)) == False{} : Bool},
        A.true_ne_false(Equal.trans(Bool, True{}, Nat.is_eq(qver, cv), False{}, Equal.sym(Bool, Nat.is_eq(qver, cv), True{}, eq_qc), drift)))

def ans_open_drift_ns(+n: Nat, +ts: Nat, +qid: Nat, +ver: Nat, +seal: Nat, +item: Nat, +qver: Nat,
  +ps: Nat, +sc: Nat, +co: K.Cost, +dl: Nat, +cl: K.Risk, +pa: K.Path,
  +area: Nat, +keeper: Nat, +cv: Nat, +dep: Nat, +eff: Nat, +lim: Nat, +reqs: +List<Nat>, +after: +List<Nat>, +ist: K.ItemStatus, +ev: Nat,
  drift: {Nat.is_eq(qver, cv) == False{} : Bool}) ->
  {PT.dec_not_start(K.answer_q_open(n, ts, qid, ver, seal, item, qver, K.PlanOf{ps, sc, co, dl, cl, pa},
    K.HasItem{K.ItemOf{item, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev}})) == True{} : Bool}:
  e = drift_and_false(ver, qver, cv, Nat.is_eq(seal, ps), drift, Nat.is_eq(ver, qver), {==}, Nat.is_eq(ver, cv), {==})
  %Equal.sym(Bool, Bool.and(Nat.is_eq(ver, qver), Bool.and(Nat.is_eq(ver, cv), Nat.is_eq(seal, ps))), False{}, e) :
    {PT.dec_not_start(Bool.pick(K.Decision, _, K.Start{n, area, item, qid, keeper, K.PlanOf{ps, sc, co, dl, cl, pa}, ts},
      K.LateAnswer{qid, ver, K.LateMismatch{cv, ps}})) == True{} : Bool}
  {==}

def prove_ans_requires_open(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  closed: {K.q_is_open(K.q_lookup(LV.board_of(app), qid)) == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app closed:
    case M.AppState{K.St{+n, +p, b, t, fls, sp, +items, +bd, ch, dp, rs, al, fl}, _, _, _, +qs, _, _, _} cl:
      match p:
        case K.Guard{gh, ge, gd, gx, gr, gz, gex}:
          +p0 : K.Policy = K.Guard{gh, ge, gd, gx, gr, gz, gex}
          +c0 : K.State = K.St{n, p0, b, t, fls, sp, items, bd, ch, dp, rs, al, fl}
          PT.try_ans_from_ns(c0, M.q_find(qs, qid), qid, seal, choice, signed, ts,
            +ver => PT.pick_not_start(Bool.and(K.member(p0, 0n), True{}),
              K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid)),
              PT.ans_q_closed_ns(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid), cl)))

def prove_ans_requires_seal(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  +item: Nat, +qver: Nat, +ps: Nat, +sc: Nat, +co: K.Cost, +dl: Nat, +cl: K.Risk, +pa: K.Path, +rep: Nat,
  is_open: {K.q_lookup(LV.board_of(app), qid)
    == K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep} : K.QStatus},
  mm: {Nat.is_eq(seal, ps) == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app is_open:
    case M.AppState{K.St{+n, +p, b, t, fls, sp, +items, +bd, ch, dp, rs, al, fl}, _, _, _, +qs, _, _, _} io:
      match p:
        case K.Guard{gh, ge, gd, gx, gr, gz, gex}:
          +p0 : K.Policy = K.Guard{gh, ge, gd, gx, gr, gz, gex}
          +c0 : K.State = K.St{n, p0, b, t, fls, sp, items, bd, ch, dp, rs, al, fl}
          PT.try_ans_from_ns(c0, M.q_find(qs, qid), qid, seal, choice, signed, ts, +ver =>
            PT.pick_not_start(Bool.and(K.member(p0, 0n), True{}), K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid)),
              Equal.trans(Bool, PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid))),
                PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep})), True{},
                Equal.cong(K.QStatus, Bool, st => PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, st)),
                  K.q_lookup(bd, qid), K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep}, io),
                ans_open_mismatch_ns(n, ts, qid, ver, seal, item, qver, ps, sc, co, dl, cl, pa, K.item_lookup(items, item), mm))))

def prove_ans_refuses_drift(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +signed: Bool, +ts: Nat,
  +item: Nat, +qver: Nat, +ps: Nat, +sc: Nat, +co: K.Cost, +dl: Nat, +cl: K.Risk, +pa: K.Path, +rep: Nat,
  +area: Nat, +keeper: Nat, +cv: Nat, +dep: Nat, +eff: Nat, +lim: Nat, +reqs: +List<Nat>, +after: +List<Nat>, +ist: K.ItemStatus, +ev: Nat,
  is_open: {K.q_lookup(LV.board_of(app), qid)
    == K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep} : K.QStatus},
  has_it: {K.item_lookup(LV.core_items(LV.core_of(app)), item)
    == K.HasItem{K.ItemOf{item, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev}} : K.ItemCell},
  drift: {Nat.is_eq(qver, cv) == False{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, signed, ts)) == False{} : Bool}:
  match app is_open has_it:
    case M.AppState{K.St{+n, +p, b, t, fls, sp, +items, +bd, ch, dp, rs, al, fl}, _, _, _, +qs, _, _, _} io hi:
      match p:
        case K.Guard{gh, ge, gd, gx, gr, gz, gex}:
          +p0 : K.Policy = K.Guard{gh, ge, gd, gx, gr, gz, gex}
          +c0 : K.State = K.St{n, p0, b, t, fls, sp, items, bd, ch, dp, rs, al, fl}
          PT.try_ans_from_ns(c0, M.q_find(qs, qid), qid, seal, choice, signed, ts, +ver =>
            PT.pick_not_start(Bool.and(K.member(p0, 0n), True{}), K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid)),
              Equal.trans(Bool, PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, K.q_lookup(bd, qid))),
                PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep})), True{},
                Equal.cong(K.QStatus, Bool, st => PT.dec_not_start(K.answer_q(n, ts, items, qid, ver, seal, st)),
                  K.q_lookup(bd, qid), K.QOpen{item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, rep}, io),
                Equal.trans(Bool,
                  PT.dec_not_start(K.answer_q_open(n, ts, qid, ver, seal, item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, K.item_lookup(items, item))),
                  PT.dec_not_start(K.answer_q_open(n, ts, qid, ver, seal, item, qver, K.PlanOf{ps, sc, co, dl, cl, pa},
                    K.HasItem{K.ItemOf{item, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev}})), True{},
                  Equal.cong(K.ItemCell, Bool, cell => PT.dec_not_start(K.answer_q_open(n, ts, qid, ver, seal, item, qver, K.PlanOf{ps, sc, co, dl, cl, pa}, cell)),
                    K.item_lookup(items, item), K.HasItem{K.ItemOf{item, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev}}, hi),
                  ans_open_drift_ns(n, ts, qid, ver, seal, item, qver, ps, sc, co, dl, cl, pa, area, keeper, cv, dep, eff, lim, reqs, after, ist, ev, drift)))))

def prot_sig_choice(is_yes: Bool, +core: K.State, +q: M.QRec, +qid: Nat, +seal: Nat, choice: String, +ts: Nat,
  hp: {M.q_needs_sig(core, q) == True{} : Bool}) ->
  {O.ans_released(O.try_answer_choice(is_yes, core, q, qid, seal, choice, False{}, ts)) == False{} : Bool}:
  match is_yes:
    case True{}:
      +v = O.core_item_ver(core, O.q_item_id(q))
      %Equal.sym(Bool, M.q_needs_sig(core, q), True{}, hp) :
        {O.ans_released(O.try_answer_sig(core, qid, v, seal, ts, Bool.and(_, True{}))) == False{} : Bool}
      {==}
    case False{}:
      PT.try_non_yes_ns(String.eq(choice, "no"), core, qid, seal, ts)

def prove_ans_requires_sig(app: M.AppState, +qid: Nat, +seal: Nat, +choice: String, +ts: Nat, +q: M.QRec,
  found: {M.q_find(LV.qs_of(app), qid) == Some{q} : Maybe<&2, M.QRec>},
  prot: {M.q_needs_sig(LV.core_of(app), q) == True{} : Bool}) ->
  {O.ans_released(O.try_answer(app, qid, seal, choice, False{}, ts)) == False{} : Bool}:
  match app found prot:
    case M.AppState{+core, _, _, _, +qs, _, _, _} hf hp:
      %Equal.sym(Maybe<&2, M.QRec>, M.q_find(qs, qid), Some{q}, hf) :
        {O.ans_released(O.try_answer_m(core, _, qid, seal, choice, False{}, ts)) == False{} : Bool}
      prot_sig_choice(String.eq(choice, "yes"), core, q, qid, seal, choice, ts, hp)

# Law 8: Rex status, backwards clock, and differential draw silence
def status_blocked_q(jobs: +Map<&2, M.JobRec>, order: +List<String>, qs: +List<M.QRec>, mq: Maybe<&2, M.QRec>,
  w: {M.opt_is_some(mq) == True{} : Bool}) ->
  {LV.status_is_blocked(M.compute_status_q(jobs, order, qs, mq)) == True{} : Bool}:
  match mq w:
    case None{} bad: A.absurd({LV.status_is_blocked(M.compute_status_q(jobs, order, qs, None{})) == True{} : Bool}, A.false_ne_true(bad))
    case Some{M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _}} _: {==}

def status_none_q(jobs: +Map<&2, M.JobRec>, order: +List<String>, qs: +List<M.QRec>, mq: Maybe<&2, M.QRec>,
  nw: {M.opt_is_some(mq) == False{} : Bool}) ->
  {M.compute_status_q(jobs, order, qs, mq) == Bool.pick(M.RexStatus, M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), M.StWorking{}, M.StIdle{}) : M.RexStatus}:
  match mq nw:
    case None{} _: {==}
    case Some{q0} bad: A.absurd({M.compute_status_q(jobs, order, qs, Some{q0}) == Bool.pick(M.RexStatus, M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{})), M.StWorking{}, M.StIdle{}) : M.RexStatus}, A.true_ne_false(bad))

def le_clamp_b(+raw: Nat, +la: Nat, b: Bool, eb: {Nat.is_le(la, raw) == b : Bool}) ->
  {Nat.is_le(la, Bool.pick(Nat, b, raw, la)) == True{} : Bool}:
  match b eb:
    case True{} h: h
    case False{} _: A.nat_le_refl(la)

def prove_clock_backwards(+raw: Nat, +la: Nat, +sun: Nat, +h: Bool, devs: +List<K.Entry>, frz: +List<K.Entry>,
  rule: K.Rule, q: Bool, exc: Nat, expired: {Nat.is_le(sun, la) == True{} : Bool}) ->
  {K.active(K.Guard{h, sun, devs, frz, rule, q, exc}, O.clamp_now(raw, la)) == False{} : Bool}:
  le1 = le_clamp_b(raw, la, Nat.is_le(la, raw), {==})
  le2 = A.nat_le_trans(sun, la, O.clamp_now(raw, la), expired, le1)
  nlt = A.nat_le_not_lt(sun, O.clamp_now(raw, la), le2)
  %Equal.sym(Bool, Nat.is_lt(O.clamp_now(raw, la), sun), False{}, nlt) :
    {Bool.and(Bool.not(h), _) == False{} : Bool}
  bool_and_false_r(Bool.not(h))

def nat_eq_refl(n: Nat) -> {Nat.is_eq(n, n) == True{} : Bool}:
  match n:
    case 0n: {==}
    case 1n+p: nat_eq_refl(p)

def bool_cmp_refl(b: Bool) -> {Bool.cmp(b, b) == EQ{} : Cmp}:
  match b:
    case False{}: {==}
    case True{}: {==}

def word_cmp_refl(n: Nat, w: Word(n)) -> {Word.cmp(n, w, w) == EQ{} : Cmp}:
  match n w:
    case 0n WNil{}: {==}
    case 1n+p WCon{+b, +t}:
      %Equal.sym(Cmp, Word.cmp(p, t, t), EQ{}, word_cmp_refl(p, t)) : {Word.cmp.fin(b, b, _) == EQ{} : Cmp}
      bool_cmp_refl(b)

def char_eq_refl(c: Char) -> {Char.is_eq(c, c) == True{} : Bool}:
  match c:
    case Chr{U32{+w}}:
      %Equal.sym(Cmp, Word.cmp(32n, w, w), EQ{}, word_cmp_refl(32n, w)) : {Cmp.is_eq(_) == True{} : Bool}
      {==}

def str_eq_refl(s: String) -> {String.eq(s, s) == True{} : Bool}:
  match s:
    case SNil{}: {==}
    case SCon{+h, +t}:
      %Equal.sym(Bool, Char.is_eq(h, h), True{}, char_eq_refl(h)) : {String.eq.go(t, t, _) == True{} : Bool}
      str_eq_refl(t)

def sty_eq_refl(s: SL.LineStyle) -> {OS.sty_eq(s, s) == True{} : Bool}:
  match s:
    case SL.StyNorm{}: {==}
    case SL.StyHead{}: {==}
    case SL.StyGroup{}: {==}
    case SL.StySel{}: {==}
    case SL.StyDim{}: {==}
    case SL.StyWarn{}: {==}
    case SL.StyBtn{}: {==}
    case SL.StyBtnSel{}: {==}

def line_eq_refl(ln: SL.ScreenLine) -> {OS.line_eq(ln, ln) == True{} : Bool}:
  match ln:
    case SL.SLine{+s, +t}:
      %Equal.sym(Bool, OS.sty_eq(s, s), True{}, sty_eq_refl(s)) : {Bool.and(_, String.eq(t, t)) == True{} : Bool}
      str_eq_refl(t)

def diff_go_same(ls: +List<SL.ScreenLine>, +row: Nat) -> {OS.diff_go(ls, ls, row, False{}, Nil{}) == "" : String}:
  match ls:
    case Nil{}: {==}
    case Con{+h, +t}:
      %Equal.sym(Bool, OS.line_eq(h, h), True{}, line_eq_refl(h)) :
        {OS.diff_go(t, t, 1n+row, False{}, Bool.pick(+List<String>, _, Nil{}, Con{OS.emit_row(row, h), Nil{}})) == "" : String}
      diff_go_same(t, 1n+row)

def prove_diff_same(f: SL.Frame) -> {OS.render_diff(f, f, False{}) == "" : String}:
  match f:
    case SL.Frame{+ls, _, +cols, +rows}:
      %Equal.sym(Bool, Nat.is_eq(cols, cols), True{}, nat_eq_refl(cols)) :
        {Bool.pick(String, String.is_empty(OS.diff_go(ls, ls, 1n, Bool.or(Bool.not(_), Bool.not(Nat.is_eq(rows, rows))), Nil{})), "",
          Bool.pick(String, Bool.or(Bool.not(_), Bool.not(Nat.is_eq(rows, rows))), OS.esc() ++ "[2J", "")
            ++ OS.diff_go(ls, ls, 1n, Bool.or(Bool.not(_), Bool.not(Nat.is_eq(rows, rows))), Nil{})) == "" : String}
      %Equal.sym(Bool, Nat.is_eq(rows, rows), True{}, nat_eq_refl(rows)) :
        {Bool.pick(String, String.is_empty(OS.diff_go(ls, ls, 1n, Bool.not(_), Nil{})), "",
          Bool.pick(String, Bool.not(_), OS.esc() ++ "[2J", "") ++ OS.diff_go(ls, ls, 1n, Bool.not(_), Nil{})) == "" : String}
      %Equal.sym(String, OS.diff_go(ls, ls, 1n, False{}, Nil{}), "", diff_go_same(ls, 1n)) :
        {Bool.pick(String, String.is_empty(_), "", _) == "" : String}
      {==}
