# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./proof_codec.bend as PC
import ./proof_nat.bend as PN
import ./scan.bend as S
import ./proof_scan.bend as PS

# Proof that every formatted LedgerEvent fits on a single line (no CR/LF).

def nnl_f_str(+s: String, +r: String, hr: {PC.no_nl(r) == True{} : Bool}) -> {PC.no_nl(C.f_str(s, r)) == True{} : Bool}:
  %Equal.sym(String,S.encode(s),E.escape(s),PS.encode(s)) : {PC.no_nl(_ ++ "\t" ++ r) == True{} : Bool}
  PC.no_nl_append(E.escape(s), SCon{Chr{9}, r}, PC.no_nl_escape(s), hr)

def nnl_f_nat(+n: Nat, +r: String, hr: {PC.no_nl(r) == True{} : Bool}) -> {PC.no_nl(C.f_nat(n, r)) == True{} : Bool}:
  PC.no_nl_append(E.show_nat(n), SCon{Chr{9}, r}, PN.show_nat_nnl(n), hr)

def nnl_f_bool(b: Bool, +r: String, hr: {PC.no_nl(r) == True{} : Bool}) -> {PC.no_nl(C.f_bool(b, r)) == True{} : Bool}:
  match b:
    case True{}:
      hr
    case False{}:
      hr

def nnl_head(+tag: String, +ts: Nat, +eid: String, +body: String,
  ht: {PC.no_nl(tag) == True{} : Bool}, hb: {PC.no_nl(body) == True{} : Bool}) ->
  {PC.no_nl(C.f_head(tag, ts, eid, body)) == True{} : Bool}:
  PC.no_nl_append(tag, SCon{Chr{9}, C.f_nat(ts, C.f_str(eid, body))}, ht,
    nnl_f_nat(ts, C.f_str(eid, body), nnl_f_str(eid, body, hb)))

def nnl_ask8(+kd: String, +ti: String, +bd: String, +dt: String, +rc: String, +wh: String, +mw: String, +cs: String) ->
  {PC.no_nl(C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))) == True{} : Bool}:
  nnl_f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))),
    nnl_f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, ".")))))),
      nnl_f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))),
        nnl_f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, ".")))),
          nnl_f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))),
            nnl_f_str(wh, C.f_str(mw, C.f_str(cs, ".")),
              nnl_f_str(mw, C.f_str(cs, "."), nnl_f_str(cs, ".", {==}))))))))

def prove_codec_single_line(ev: C.LedgerEvent) -> {PC.no_nl(C.format_line(ev)) == True{} : Bool}:
  match ev:
    case C.EvSetup{ts, eid, +sun}:
      nnl_head("setup", ts, eid, C.f_nat(sun, "."), {==}, nnl_f_nat(sun, ".", {==}))
    case C.EvJob{ts, eid, +k, +nm, +st, +ask, +rep, +nxt}:
      nnl_head("job", ts, eid, C.f_str(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))))), {==},
        nnl_f_str(k, C.f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))))),
          nnl_f_str(nm, C.f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, ".")))),
            nnl_f_str(st, C.f_str(ask, C.f_str(rep, C.f_str(nxt, "."))),
              nnl_f_str(ask, C.f_str(rep, C.f_str(nxt, ".")),
                nnl_f_str(rep, C.f_str(nxt, "."), nnl_f_str(nxt, ".", {==})))))))
    case C.EvAsk{ts, eid, +jk, +kd, +ti, +bd, +dt, +rc, +wh, +mw, +cs}:
      +r0 = C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))
      nnl_head("ask", ts, eid, C.f_str(jk, r0), {==}, nnl_f_str(jk, r0, nnl_ask8(kd, ti, bd, dt, rc, wh, mw, cs)))
    case C.EvReplace{ts, eid, +oq, +kd, +ti, +bd, +dt, +rc, +wh, +mw, +cs}:
      +r0 = C.f_str(kd, C.f_str(ti, C.f_str(bd, C.f_str(dt, C.f_str(rc, C.f_str(wh, C.f_str(mw, C.f_str(cs, "."))))))))
      nnl_head("replace", ts, eid, C.f_nat(oq, r0), {==}, nnl_f_nat(oq, r0, nnl_ask8(kd, ti, bd, dt, rc, wh, mw, cs)))
    case C.EvAnswer{ts, eid, +q, +sl, +ch, +sg}:
      nnl_head("answer", ts, eid, C.f_nat(q, C.f_nat(sl, C.f_str(ch, C.f_bool(sg, ".")))), {==},
        nnl_f_nat(q, C.f_nat(sl, C.f_str(ch, C.f_bool(sg, "."))),
          nnl_f_nat(sl, C.f_str(ch, C.f_bool(sg, ".")),
            nnl_f_str(ch, C.f_bool(sg, "."), nnl_f_bool(sg, ".", {==})))))
    case C.EvDismiss{ts, eid, +q}:
      nnl_head("dismiss", ts, eid, C.f_nat(q, "."), {==}, nnl_f_nat(q, ".", {==}))
    case C.EvWithdraw{ts, eid, +q, +r0}:
      nnl_head("withdraw", ts, eid, C.f_nat(q, C.f_nat(r0, ".")), {==}, nnl_f_nat(q, C.f_nat(r0, "."), nnl_f_nat(r0, ".", {==})))
    case C.EvSeen{ts, eid, +jk}:
      nnl_head("seen", ts, eid, C.f_str(jk, "."), {==}, nnl_f_str(jk, ".", {==}))
    case C.EvStop{ts, eid}:
      nnl_head("stop", ts, eid, ".", {==}, {==})
    case C.EvResume{ts, eid}:
      nnl_head("resume", ts, eid, ".", {==}, {==})
    case C.EvRenew{ts, eid, +sun}:
      nnl_head("renew", ts, eid, C.f_nat(sun, "."), {==}, nnl_f_nat(sun, ".", {==}))
    case C.EvClockReset{ts, eid, +tgt}:
      nnl_head("clock_reset", ts, eid, C.f_nat(tgt, "."), {==}, nnl_f_nat(tgt, ".", {==}))
    case C.EvReject{ts, eid, +rsn}:
      nnl_head("reject", ts, eid, C.f_str(rsn, "."), {==}, nnl_f_str(rsn, ".", {==}))
