# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./proof_codec.bend as PC
import ./proof_nat.bend as PN
import ./scan.bend as S
import ./proof_scan.bend as PS

# Proofs of full LedgerEvent codec round-trip and single-line guarantee.

def bind_str_f(+s: String, +rest: String, k: String -> String -> Maybe<&2, C.LedgerEvent>) ->
  {CP.bind_str(C.pull_str(C.f_str(s, rest)), k) == k(s, rest) : Maybe<&2, C.LedgerEvent>}:
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(s, rest)), C.POk{s, rest}, PN.pull_f_str(s, rest)) :
    {CP.bind_str(_, k) == k(s, rest) : Maybe<&2, C.LedgerEvent>}
  {==}

def bind_nat_f(+n: Nat, +rest: String, k: Nat -> String -> Maybe<&2, C.LedgerEvent>) ->
  {CP.bind_nat(C.pull_nat(C.f_nat(n, rest)), k) == k(n, rest) : Maybe<&2, C.LedgerEvent>}:
  %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(C.f_nat(n, rest)), C.POk{n, rest}, PN.pull_f_nat(n, rest)) :
    {CP.bind_nat(_, k) == k(n, rest) : Maybe<&2, C.LedgerEvent>}
  {==}

def bind_bool_f(+b: Bool, +rest: String, k: Bool -> String -> Maybe<&2, C.LedgerEvent>) ->
  {CP.bind_bool(C.pull_bool(C.f_bool(b, rest)), k) == k(b, rest) : Maybe<&2, C.LedgerEvent>}:
  %Equal.sym(C.Pull<&2, Bool>, C.pull_bool(C.f_bool(b, rest)), C.POk{b, rest}, PN.pull_f_bool(b, rest)) :
    {CP.bind_bool(_, k) == k(b, rest) : Maybe<&2, C.LedgerEvent>}
  {==}

def parse_f_head(+tag: String, +ts: Nat, +eid: String, +body: String,
  nt: {PC.no_raw_tab(tag) == True{} : Bool}) ->
  {CP.parse_line(C.f_head(tag, ts, eid, body)) == CP.parse_body(tag, ts, eid, body) : Maybe<&2, C.LedgerEvent>}:
  +line = C.f_head(tag,ts,eid,body)
  %Equal.sym(E.SplitRes,S.field(line),E.take_field(line),PS.field(line)) :
    {CP.parse_head(_) == CP.parse_body(tag,ts,eid,body) : Maybe<&2,C.LedgerEvent>}
  %Equal.sym(E.SplitRes, E.take_field(C.f_head(tag, ts, eid, body)), E.SpOk{tag, C.f_nat(ts, C.f_str(eid, body))},
    PC.take_field_append(tag, C.f_nat(ts, C.f_str(eid, body)), nt)) :
    {CP.parse_head(_) == CP.parse_body(tag, ts, eid, body) : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(C.f_nat(ts, C.f_str(eid, body))), C.POk{ts, C.f_str(eid, body)},
    PN.pull_f_nat(ts, C.f_str(eid, body))) :
    {CP.bind_nat(_, t0 => s2 => CP.bind_str(C.pull_str(s2), e0 => s3 => CP.parse_body(tag, t0, e0, s3)))
      == CP.parse_body(tag, ts, eid, body) : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(eid, body)), C.POk{eid, body}, PN.pull_f_str(eid, body)) :
    {CP.bind_str(_, e0 => s3 => CP.parse_body(tag, ts, e0, s3)) == CP.parse_body(tag, ts, eid, body) : Maybe<&2, C.LedgerEvent>}
  {==}

def rt_job(+ts: Nat, +eid: String, +k: String, +nm: String, +st: String, +ask: String, +rep: String, +nxt: String) ->
  {CP.parse_job(ts, eid, C.f_str(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))))))
    == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}:
  %Equal.sym(Maybe<&2, C.LedgerEvent>,
    CP.parse_job(ts, eid, C.f_str(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))))),
    CP.bind_str(C.pull_str(C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))))), nm0 => s2 =>
    CP.bind_str(C.pull_str(s2), st0 => s3 => CP.bind_str(C.pull_str(s3), ask0 => s4 =>
    CP.bind_str(C.pull_str(s4), rep0 => s5 => CP.bind_str(C.pull_str(s5), nxt0 => r =>
      C.fin_ev(r, C.EvJob{ts, eid, k, nm0, st0, ask0, rep0, nxt0})))))),
    bind_str_f(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))), k0 => s1 =>
    CP.bind_str(C.pull_str(s1), nm0 => s2 => CP.bind_str(C.pull_str(s2), st0 => s3 =>
    CP.bind_str(C.pull_str(s3), ask0 => s4 => CP.bind_str(C.pull_str(s4), rep0 => s5 =>
    CP.bind_str(C.pull_str(s5), nxt0 => r => C.fin_ev(r, C.EvJob{ts, eid, k0, nm0, st0, ask0, rep0, nxt0})))))))) :
    {_ == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))))),
    C.POk{nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))},
    PN.pull_f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))))) :
    {CP.bind_str(_, nm0 => s2 => CP.bind_str(C.pull_str(s2), st0 => s3 => CP.bind_str(C.pull_str(s3), ask0 => s4 =>
      CP.bind_str(C.pull_str(s4), rep0 => s5 => CP.bind_str(C.pull_str(s5), nxt0 => r =>
        C.fin_ev(r, C.EvJob{ts, eid, k, nm0, st0, ask0, rep0, nxt0})))))) == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))),
    C.POk{st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))},
    PN.pull_f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))) :
    {CP.bind_str(_, st0 => s3 => CP.bind_str(C.pull_str(s3), ask0 => s4 => CP.bind_str(C.pull_str(s4), rep0 => s5 =>
      CP.bind_str(C.pull_str(s5), nxt0 => r => C.fin_ev(r, C.EvJob{ts, eid, k, nm, st0, ask0, rep0, nxt0}))))) == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))),
    C.POk{ask, C.f_str(rep, C.f_str(nxt, "."))},
    PN.pull_f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))) :
    {CP.bind_str(_, ask0 => s4 => CP.bind_str(C.pull_str(s4), rep0 => s5 =>
      CP.bind_str(C.pull_str(s5), nxt0 => r => C.fin_ev(r, C.EvJob{ts, eid, k, nm, st, ask0, rep0, nxt0})))) == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(rep, C.f_str(nxt, "."))), C.POk{rep, C.f_str(nxt, ".")}, PN.pull_f_str(rep, C.f_str(nxt, "."))) :
    {CP.bind_str(_, rep0 => s5 => CP.bind_str(C.pull_str(s5), nxt0 => r => C.fin_ev(r, C.EvJob{ts, eid, k, nm, st, ask, rep0, nxt0}))) == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(nxt, ".")), C.POk{nxt, "."}, PN.pull_f_str(nxt, ".")) :
    {CP.bind_str(_, nxt0 => r => C.fin_ev(r, C.EvJob{ts, eid, k, nm, st, ask, rep, nxt0})) == Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}} : Maybe<&2, C.LedgerEvent>}
  {==}

def rt_ask8(+kd: String, +ti: String, +bd: String, +dt: String, +rc: String, +wh: String, +mw: String, +cs: String,
  mk: String -> String -> String -> String -> String -> String -> String -> String -> C.LedgerEvent) ->
  {CP.bind_str(C.pull_str(C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))),
    kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 => CP.bind_str(C.pull_str(s2), bd0 => s3 =>
    CP.bind_str(C.pull_str(s3), dt0 => s4 => CP.bind_str(C.pull_str(s4), rc0 => s5 =>
    CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
    CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0))))))))))
    == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}:
  +r7 = C.f_str(cs, ".")
  +r6 = C.f_str(mw, r7)
  +r5 = C.f_str(wh, r6)
  +r4 = C.f_str(rc, r5)
  +r3 = C.f_str(dt, r4)
  +r2 = C.f_str(bd, r3)
  +r1 = C.f_str(ti, r2)
  %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(kd, r1)), C.POk{kd, r1}, PN.pull_f_str(kd, r1)) :
    {CP.bind_str(_, kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 => CP.bind_str(C.pull_str(s2), bd0 => s3 =>
      CP.bind_str(C.pull_str(s3), dt0 => s4 => CP.bind_str(C.pull_str(s4), rc0 => s5 =>
      CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0))))))))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r1), C.POk{ti, r2}, PN.pull_f_str(ti, r2)) :
    {CP.bind_str(_, ti0 => s2 => CP.bind_str(C.pull_str(s2), bd0 => s3 =>
      CP.bind_str(C.pull_str(s3), dt0 => s4 => CP.bind_str(C.pull_str(s4), rc0 => s5 =>
      CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti0, bd0, dt0, rc0, wh0, mw0, cs0)))))))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r2), C.POk{bd, r3}, PN.pull_f_str(bd, r3)) :
    {CP.bind_str(_, bd0 => s3 => CP.bind_str(C.pull_str(s3), dt0 => s4 => CP.bind_str(C.pull_str(s4), rc0 => s5 =>
      CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti, bd0, dt0, rc0, wh0, mw0, cs0))))))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r3), C.POk{dt, r4}, PN.pull_f_str(dt, r4)) :
    {CP.bind_str(_, dt0 => s4 => CP.bind_str(C.pull_str(s4), rc0 => s5 =>
      CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti, bd, dt0, rc0, wh0, mw0, cs0)))))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r4), C.POk{rc, r5}, PN.pull_f_str(rc, r5)) :
    {CP.bind_str(_, rc0 => s5 => CP.bind_str(C.pull_str(s5), wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti, bd, dt, rc0, wh0, mw0, cs0))))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r5), C.POk{wh, r6}, PN.pull_f_str(wh, r6)) :
    {CP.bind_str(_, wh0 => s6 => CP.bind_str(C.pull_str(s6), mw0 => s7 =>
      CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti, bd, dt, rc, wh0, mw0, cs0)))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r6), C.POk{mw, r7}, PN.pull_f_str(mw, r7)) :
    {CP.bind_str(_, mw0 => s7 => CP.bind_str(C.pull_str(s7), cs0 => r => C.fin_ev(r, mk(kd, ti, bd, dt, rc, wh, mw0, cs0))))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(C.Pull<&2, String>, C.pull_str(r7), C.POk{cs, "."}, PN.pull_f_str(cs, ".")) :
    {CP.bind_str(_, cs0 => r => C.fin_ev(r, mk(kd, ti, bd, dt, rc, wh, mw, cs0)))
      == Some{mk(kd, ti, bd, dt, rc, wh, mw, cs)} : Maybe<&2, C.LedgerEvent>}
  {==}

def prove_codec_roundtrip(ev: C.LedgerEvent) -> {CP.parse_line(C.format_line(ev)) == Some{ev} : Maybe<&2, C.LedgerEvent>}:
  match ev:
    case C.EvSetup{+ts, +eid, +sun}:
      e1 = parse_f_head("setup", ts, eid, C.f_nat(sun, "."), {==})
      e2 = bind_nat_f(sun, ".", s0 => r => C.fin_ev(r, C.EvSetup{ts, eid, s0}))
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvSetup{ts, eid, sun})),
        CP.parse_setup(ts, eid, C.f_nat(sun, ".")), Some{C.EvSetup{ts, eid, sun}}, e1, e2)
    case C.EvJob{+ts, +eid, +k, +nm, +st, +ask, +rep, +nxt}:
      +b = C.f_str(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))))
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvJob{ts, eid, k, nm, st, ask, rep, nxt})),
        CP.parse_job(ts, eid, b), Some{C.EvJob{ts, eid, k, nm, st, ask, rep, nxt}},
        parse_f_head("job", ts, eid, b, {==}), rt_job(ts, eid, k, nm, st, ask, rep, nxt))
    case C.EvAsk{+ts, +eid, +jk, +kd, +ti, +bd, +dt, +rc, +wh, +mw, +cs}:
      +r0 = C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))
      e1 = parse_f_head("ask", ts, eid, C.f_str(jk, r0), {==})
      e2 = bind_str_f(jk, r0, jk0 => s0 =>
        CP.bind_str(C.pull_str(s0), kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 =>
        CP.bind_str(C.pull_str(s2), bd0 => s3 => CP.bind_str(C.pull_str(s3), dt0 => s4 =>
        CP.bind_str(C.pull_str(s4), rc0 => s5 => CP.bind_str(C.pull_str(s5), wh0 => s6 =>
        CP.bind_str(C.pull_str(s6), mw0 => s7 => CP.bind_str(C.pull_str(s7), cs0 => r =>
          C.fin_ev(r, C.EvAsk{ts, eid, jk0, kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0}))))))))))
      e3 = rt_ask8(kd, ti, bd, dt, rc, wh, mw, cs, a => b => c => d => e => f => g => h => C.EvAsk{ts, eid, jk, a, b, c, d, e, f, g, h})
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvAsk{ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs})),
        CP.parse_ask(ts, eid, C.f_str(jk, r0)), Some{C.EvAsk{ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}},
        e1, Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_ask(ts, eid, C.f_str(jk, r0)),
          CP.bind_str(C.pull_str(r0), kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 =>
          CP.bind_str(C.pull_str(s2), bd0 => s3 => CP.bind_str(C.pull_str(s3), dt0 => s4 =>
          CP.bind_str(C.pull_str(s4), rc0 => s5 => CP.bind_str(C.pull_str(s5), wh0 => s6 =>
          CP.bind_str(C.pull_str(s6), mw0 => s7 => CP.bind_str(C.pull_str(s7), cs0 => r =>
            C.fin_ev(r, C.EvAsk{ts, eid, jk, kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0}))))))))),
          Some{C.EvAsk{ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}}, e2, e3))
    case C.EvReplace{+ts, +eid, +oq, +kd, +ti, +bd, +dt, +rc, +wh, +mw, +cs}:
      +r0 = C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))
      e1 = parse_f_head("replace", ts, eid, C.f_nat(oq, r0), {==})
      e2 = bind_nat_f(oq, r0, oq0 => s0 =>
        CP.bind_str(C.pull_str(s0), kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 =>
        CP.bind_str(C.pull_str(s2), bd0 => s3 => CP.bind_str(C.pull_str(s3), dt0 => s4 =>
        CP.bind_str(C.pull_str(s4), rc0 => s5 => CP.bind_str(C.pull_str(s5), wh0 => s6 =>
        CP.bind_str(C.pull_str(s6), mw0 => s7 => CP.bind_str(C.pull_str(s7), cs0 => r =>
          C.fin_ev(r, C.EvReplace{ts, eid, oq0, kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0}))))))))))
      e3 = rt_ask8(kd, ti, bd, dt, rc, wh, mw, cs, a => b => c => d => e => f => g => h => C.EvReplace{ts, eid, oq, a, b, c, d, e, f, g, h})
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs})),
        CP.parse_replace(ts, eid, C.f_nat(oq, r0)), Some{C.EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}},
        e1, Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_replace(ts, eid, C.f_nat(oq, r0)),
          CP.bind_str(C.pull_str(r0), kd0 => s1 => CP.bind_str(C.pull_str(s1), ti0 => s2 =>
          CP.bind_str(C.pull_str(s2), bd0 => s3 => CP.bind_str(C.pull_str(s3), dt0 => s4 =>
          CP.bind_str(C.pull_str(s4), rc0 => s5 => CP.bind_str(C.pull_str(s5), wh0 => s6 =>
          CP.bind_str(C.pull_str(s6), mw0 => s7 => CP.bind_str(C.pull_str(s7), cs0 => r =>
            C.fin_ev(r, C.EvReplace{ts, eid, oq, kd0, ti0, bd0, dt0, rc0, wh0, mw0, cs0}))))))))),
          Some{C.EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}}, e2, e3))
    case C.EvAnswer{+ts, +eid, +q, +sl, +ch, +sg}:
      +b = C.f_nat(q, C.f_nat(sl, C.f_str(ch, C.f_bool(sg, "."))))
      e1 = parse_f_head("answer", ts, eid, b, {==})
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvAnswer{ts, eid, q, sl, ch, sg})),
        CP.parse_answer(ts, eid, b), e1) : {_ == Some{C.EvAnswer{ts, eid, q, sl, ch, sg}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(b), C.POk{q, C.f_nat(sl, C.f_str(ch, C.f_bool(sg, ".")))},
        PN.pull_f_nat(q, C.f_nat(sl, C.f_str(ch, C.f_bool(sg, "."))))) :
        {CP.bind_nat(_, q0 => s1 => CP.bind_nat(C.pull_nat(s1), sl0 => s2 =>
          CP.bind_str(C.pull_str(s2), ch0 => s3 => CP.bind_bool(C.pull_bool(s3), sg0 => r =>
            C.fin_ev(r, C.EvAnswer{ts, eid, q0, sl0, ch0, sg0}))))) == Some{C.EvAnswer{ts, eid, q, sl, ch, sg}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(C.f_nat(sl, C.f_str(ch, C.f_bool(sg, ".")))), C.POk{sl, C.f_str(ch, C.f_bool(sg, "."))},
        PN.pull_f_nat(sl, C.f_str(ch, C.f_bool(sg, ".")))) :
        {CP.bind_nat(_, sl0 => s2 => CP.bind_str(C.pull_str(s2), ch0 => s3 =>
          CP.bind_bool(C.pull_bool(s3), sg0 => r => C.fin_ev(r, C.EvAnswer{ts, eid, q, sl0, ch0, sg0})))) == Some{C.EvAnswer{ts, eid, q, sl, ch, sg}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, String>, C.pull_str(C.f_str(ch, C.f_bool(sg, "."))), C.POk{ch, C.f_bool(sg, ".")},
        PN.pull_f_str(ch, C.f_bool(sg, "."))) :
        {CP.bind_str(_, ch0 => s3 => CP.bind_bool(C.pull_bool(s3), sg0 => r => C.fin_ev(r, C.EvAnswer{ts, eid, q, sl, ch0, sg0}))) == Some{C.EvAnswer{ts, eid, q, sl, ch, sg}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, Bool>, C.pull_bool(C.f_bool(sg, ".")), C.POk{sg, "."}, PN.pull_f_bool(sg, ".")) :
        {CP.bind_bool(_, sg0 => r => C.fin_ev(r, C.EvAnswer{ts, eid, q, sl, ch, sg0})) == Some{C.EvAnswer{ts, eid, q, sl, ch, sg}} : Maybe<&2, C.LedgerEvent>}
      {==}
    case C.EvDismiss{+ts, +eid, +q}:
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvDismiss{ts, eid, q})),
        CP.parse_dismiss(ts, eid, C.f_nat(q, ".")), Some{C.EvDismiss{ts, eid, q}},
        parse_f_head("dismiss", ts, eid, C.f_nat(q, "."), {==}),
        bind_nat_f(q, ".", q0 => r => C.fin_ev(r, C.EvDismiss{ts, eid, q0})))
    case C.EvWithdraw{+ts, +eid, +q, +r0}:
      +b = C.f_nat(q, C.f_nat(r0, "."))
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvWithdraw{ts, eid, q, r0})),
        CP.parse_withdraw(ts, eid, b), parse_f_head("withdraw", ts, eid, b, {==})) :
        {_ == Some{C.EvWithdraw{ts, eid, q, r0}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(b), C.POk{q, C.f_nat(r0, ".")}, PN.pull_f_nat(q, C.f_nat(r0, "."))) :
        {CP.bind_nat(_, q0 => s1 => CP.bind_nat(C.pull_nat(s1), r1 => r => C.fin_ev(r, C.EvWithdraw{ts, eid, q0, r1}))) == Some{C.EvWithdraw{ts, eid, q, r0}} : Maybe<&2, C.LedgerEvent>}
      %Equal.sym(C.Pull<&2, Nat>, C.pull_nat(C.f_nat(r0, ".")), C.POk{r0, "."}, PN.pull_f_nat(r0, ".")) :
        {CP.bind_nat(_, r1 => r => C.fin_ev(r, C.EvWithdraw{ts, eid, q, r1})) == Some{C.EvWithdraw{ts, eid, q, r0}} : Maybe<&2, C.LedgerEvent>}
      {==}
    case C.EvSeen{+ts, +eid, +jk}:
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvSeen{ts, eid, jk})),
        CP.parse_seen(ts, eid, C.f_str(jk, ".")), Some{C.EvSeen{ts, eid, jk}},
        parse_f_head("seen", ts, eid, C.f_str(jk, "."), {==}),
        bind_str_f(jk, ".", j0 => r => C.fin_ev(r, C.EvSeen{ts, eid, j0})))
    case C.EvStop{+ts, +eid}:
      parse_f_head("stop", ts, eid, ".", {==})
    case C.EvResume{+ts, +eid}:
      parse_f_head("resume", ts, eid, ".", {==})
    case C.EvRenew{+ts, +eid, +sun}:
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvRenew{ts, eid, sun})),
        CP.parse_renew(ts, eid, C.f_nat(sun, ".")), Some{C.EvRenew{ts, eid, sun}},
        parse_f_head("renew", ts, eid, C.f_nat(sun, "."), {==}),
        bind_nat_f(sun, ".", s0 => r => C.fin_ev(r, C.EvRenew{ts, eid, s0})))
    case C.EvClockReset{+ts, +eid, +tgt}:
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvClockReset{ts, eid, tgt})),
        CP.parse_clock_reset(ts, eid, C.f_nat(tgt, ".")), Some{C.EvClockReset{ts, eid, tgt}},
        parse_f_head("clock_reset", ts, eid, C.f_nat(tgt, "."), {==}),
        bind_nat_f(tgt, ".", t0 => r => C.fin_ev(r, C.EvClockReset{ts, eid, t0})))
    case C.EvReject{+ts, +eid, +rsn}:
      Equal.trans(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(C.EvReject{ts, eid, rsn})),
        CP.parse_reject(ts, eid, C.f_str(rsn, ".")), Some{C.EvReject{ts, eid, rsn}},
        parse_f_head("reject", ts, eid, C.f_str(rsn, "."), {==}),
        bind_str_f(rsn, ".", r0 => r => C.fin_ev(r, C.EvReject{ts, eid, r0})))
