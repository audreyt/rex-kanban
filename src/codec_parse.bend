# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./scan.bend as S

# Pure parser paired with codec.bend: parse_line(format_line(ev)) == Some{ev}.

def bind_str(p: C.Pull<&2, String>, k: String -> String -> Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match p:
    case C.PNone{}:
      None{}
    case C.POk{v, r}:
      k(v, r)

def bind_nat(p: C.Pull<&2, Nat>, k: Nat -> String -> Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match p:
    case C.PNone{}:
      None{}
    case C.POk{v, r}:
      k(v, r)

def bind_bool(p: C.Pull<&2, Bool>, k: Bool -> String -> Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match p:
    case C.PNone{}:
      None{}
    case C.POk{v, r}:
      k(v, r)

def parse_setup(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), sun => r => C.fin_ev(r, C.EvSetup{ts, eid, sun}))

def parse_board_id(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), bid => r => C.fin_ev(r, C.EvBoardId{ts, eid, bid}))

def parse_owner_note(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), k => s1 =>
  bind_str(C.pull_str(s1), ti => s2 =>
  bind_str(C.pull_str(s2), par => s3 =>
  bind_str(C.pull_str(s3), src => s4 =>
  bind_str(C.pull_str(s4), bd => r =>
    C.fin_ev(r, C.EvOwnerNote{ts, eid, k, ti, par, src, bd}))))))

def parse_job(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), k => s1 =>
  bind_str(C.pull_str(s1), nm => s2 =>
  bind_str(C.pull_str(s2), st => s3 =>
  bind_str(C.pull_str(s3), ask => s4 =>
  bind_str(C.pull_str(s4), rep => s5 =>
  bind_str(C.pull_str(s5), nxt => r =>
    C.fin_ev(r, C.EvJob{ts, eid, k, nm, st, ask, rep, nxt})))))))

def parse_ask(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), jk => s0 =>
  bind_str(C.pull_str(s0), kd => s1 =>
  bind_str(C.pull_str(s1), ti => s2 =>
  bind_str(C.pull_str(s2), bd => s3 =>
  bind_str(C.pull_str(s3), dt => s4 =>
  bind_str(C.pull_str(s4), rc => s5 =>
  bind_str(C.pull_str(s5), wh => s6 =>
  bind_str(C.pull_str(s6), mw => s7 =>
  bind_str(C.pull_str(s7), cs => r =>
    C.fin_ev(r, C.EvAsk{ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}))))))))))

def parse_replace(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), oq => s0 =>
  bind_str(C.pull_str(s0), kd => s1 =>
  bind_str(C.pull_str(s1), ti => s2 =>
  bind_str(C.pull_str(s2), bd => s3 =>
  bind_str(C.pull_str(s3), dt => s4 =>
  bind_str(C.pull_str(s4), rc => s5 =>
  bind_str(C.pull_str(s5), wh => s6 =>
  bind_str(C.pull_str(s6), mw => s7 =>
  bind_str(C.pull_str(s7), cs => r =>
    C.fin_ev(r, C.EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}))))))))))

def parse_answer(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), q => s1 =>
  bind_nat(C.pull_nat(s1), sl => s2 =>
  bind_str(C.pull_str(s2), ch => s3 =>
  bind_bool(C.pull_bool(s3), sg => r =>
    C.fin_ev(r, C.EvAnswer{ts, eid, q, sl, ch, sg})))))

def parse_dismiss(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), q => r => C.fin_ev(r, C.EvDismiss{ts, eid, q}))

def parse_withdraw(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), q => s1 =>
  bind_nat(C.pull_nat(s1), rsn => r => C.fin_ev(r, C.EvWithdraw{ts, eid, q, rsn})))

def parse_seen(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), jk => r => C.fin_ev(r, C.EvSeen{ts, eid, jk}))

def parse_renew(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), sun => r => C.fin_ev(r, C.EvRenew{ts, eid, sun}))

def parse_clock_reset(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat(s), tgt => r => C.fin_ev(r, C.EvClockReset{ts, eid, tgt}))

def parse_reject(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), rsn => r => C.fin_ev(r, C.EvReject{ts, eid, rsn}))

def parse_policy(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), sc => s1 =>
  bind_str(C.pull_str(s1), k => s2 =>
  bind_str(C.pull_str(s2), lv => r => C.fin_ev(r, C.EvPolicy{ts, eid, sc, k, lv}))))

def parse_hold_start(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), op => s0 =>
  bind_nat(C.pull_nat(s0), q => s1 =>
  bind_nat(C.pull_nat(s1), sl => s2 =>
  bind_nat(C.pull_nat(s2), rev => s3 =>
  bind_str(C.pull_str(s3), ctx => s4 =>
  bind_nat(C.pull_nat(s4), dly => s5 =>
  bind_str(C.pull_str(s5), txt => r =>
    C.fin_ev(r, C.EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt}))))))))

def parse_hold_shown(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), hid => s1 =>
  bind_bool(C.pull_bool(s1), tty => s2 =>
  bind_nat(C.pull_nat(s2), tot => s3 =>
  bind_nat(C.pull_nat(s3), bot => r =>
    C.fin_ev(r, C.EvHoldShown{ts, eid, hid, tty, tot, bot})))))

def parse_hold_cancel(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), hid => s1 =>
  bind_str(C.pull_str(s1), rsn => r => C.fin_ev(r, C.EvHoldCancel{ts, eid, hid, rsn})))

def parse_hold_commit(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), hid => r => C.fin_ev(r, C.EvHoldCommit{ts, eid, hid}))

def parse_body_ext(+tag: String, +ts: Nat, +eid: String, +s: String) -> Maybe<&2, C.LedgerEvent>:
  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "policy"), parse_policy(ts, eid, s),
    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_start"), parse_hold_start(ts, eid, s),
      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_shown"), parse_hold_shown(ts, eid, s),
        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_cancel"), parse_hold_cancel(ts, eid, s),
          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_commit"), parse_hold_commit(ts, eid, s),
            None{})))))

def parse_body(+tag: String, +ts: Nat, +eid: String, +s: String) -> Maybe<&2, C.LedgerEvent>:
  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "setup"), parse_setup(ts, eid, s),
    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "board"), parse_board_id(ts, eid, s),
      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "note"), parse_owner_note(ts, eid, s),
        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "job"), parse_job(ts, eid, s),
          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "ask"), parse_ask(ts, eid, s),
            Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "replace"), parse_replace(ts, eid, s),
              Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "answer"), parse_answer(ts, eid, s),
                Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "dismiss"), parse_dismiss(ts, eid, s),
                  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "withdraw"), parse_withdraw(ts, eid, s),
                    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "seen"), parse_seen(ts, eid, s),
                      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "stop"), C.fin_ev(s, C.EvStop{ts, eid}),
                        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "resume"), C.fin_ev(s, C.EvResume{ts, eid}),
                          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "renew"), parse_renew(ts, eid, s),
                            Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "clock_reset"), parse_clock_reset(ts, eid, s),
                              Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "reject"), parse_reject(ts, eid, s),
                                parse_body_ext(tag, ts, eid, s))))))))))))))))

def parse_head(sp: E.SplitRes) -> Maybe<&2, C.LedgerEvent>:
  match sp:
    case E.SpNone{}:
      None{}
    case E.SpOk{tag, s1}:
      bind_nat(C.pull_nat(s1), ts => s2 =>
      bind_str(C.pull_str(s2), eid => s3 =>
        parse_body(tag, ts, eid, s3)))

def parse_line(line: String) -> Maybe<&2, C.LedgerEvent>:
  parse_head(S.field(line))

def parse_setup48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), sun => r => C.fin_ev(r, C.EvSetup{ts, eid, sun}))

def parse_replace48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), oq => s0 =>
  bind_str(C.pull_str(s0), kd => s1 =>
  bind_str(C.pull_str(s1), ti => s2 =>
  bind_str(C.pull_str(s2), bd => s3 =>
  bind_str(C.pull_str(s3), dt => s4 =>
  bind_str(C.pull_str(s4), rc => s5 =>
  bind_str(C.pull_str(s5), wh => s6 =>
  bind_str(C.pull_str(s6), mw => s7 =>
  bind_str(C.pull_str(s7), cs => r =>
    C.fin_ev(r, C.EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}))))))))))

def parse_answer48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), q => s1 =>
  bind_nat(C.pull_nat_48(s1), sl => s2 =>
  bind_str(C.pull_str(s2), ch => s3 =>
  bind_bool(C.pull_bool(s3), sg => r =>
    C.fin_ev(r, C.EvAnswer{ts, eid, q, sl, ch, sg})))))

def parse_dismiss48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), q => r => C.fin_ev(r, C.EvDismiss{ts, eid, q}))

def parse_withdraw48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), q => s1 =>
  bind_nat(C.pull_nat_48(s1), rsn => r => C.fin_ev(r, C.EvWithdraw{ts, eid, q, rsn})))

def parse_renew48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), sun => r => C.fin_ev(r, C.EvRenew{ts, eid, sun}))

def parse_clock_reset48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_nat(C.pull_nat_48(s), tgt => r => C.fin_ev(r, C.EvClockReset{ts, eid, tgt}))

def parse_hold_start48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), op => s0 =>
  bind_nat(C.pull_nat_48(s0), q => s1 =>
  bind_nat(C.pull_nat_48(s1), sl => s2 =>
  bind_nat(C.pull_nat_48(s2), rev => s3 =>
  bind_str(C.pull_str(s3), ctx => s4 =>
  bind_nat(C.pull_nat_48(s4), dly => s5 =>
  bind_str(C.pull_str(s5), txt => r =>
    C.fin_ev(r, C.EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt}))))))))

def parse_hold_shown48(ts: Nat, eid: String, s: String) -> Maybe<&2, C.LedgerEvent>:
  bind_str(C.pull_str(s), hid => s1 =>
  bind_bool(C.pull_bool(s1), tty => s2 =>
  bind_nat(C.pull_nat_48(s2), tot => s3 =>
  bind_nat(C.pull_nat_48(s3), bot => r =>
    C.fin_ev(r, C.EvHoldShown{ts, eid, hid, tty, tot, bot})))))

def parse_body_ext48(+tag: String, +ts: Nat, +eid: String, +s: String) -> Maybe<&2, C.LedgerEvent>:
  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "policy"), parse_policy(ts, eid, s),
    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_start"), parse_hold_start48(ts, eid, s),
      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_shown"), parse_hold_shown48(ts, eid, s),
        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_cancel"), parse_hold_cancel(ts, eid, s),
          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "hold_commit"), parse_hold_commit(ts, eid, s),
            None{})))))

def parse_body48(+tag: String, +ts: Nat, +eid: String, +s: String) -> Maybe<&2, C.LedgerEvent>:
  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "setup"), parse_setup48(ts, eid, s),
    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "board"), parse_board_id(ts, eid, s),
      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "note"), parse_owner_note(ts, eid, s),
        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "job"), parse_job(ts, eid, s),
          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "ask"), parse_ask(ts, eid, s),
            Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "replace"), parse_replace48(ts, eid, s),
              Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "answer"), parse_answer48(ts, eid, s),
                Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "dismiss"), parse_dismiss48(ts, eid, s),
                  Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "withdraw"), parse_withdraw48(ts, eid, s),
                    Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "seen"), parse_seen(ts, eid, s),
                      Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "stop"), C.fin_ev(s, C.EvStop{ts, eid}),
                        Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "resume"), C.fin_ev(s, C.EvResume{ts, eid}),
                          Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "renew"), parse_renew48(ts, eid, s),
                            Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "clock_reset"), parse_clock_reset48(ts, eid, s),
                              Bool.pick(Maybe<&2, C.LedgerEvent>, String.eq(tag, "reject"), parse_reject(ts, eid, s),
                                parse_body_ext48(tag, ts, eid, s))))))))))))))))

def parse_head48(sp: E.SplitRes) -> Maybe<&2, C.LedgerEvent>:
  match sp:
    case E.SpNone{}: None{}
    case E.SpOk{tag, s1}:
      bind_nat(C.pull_nat_48(s1), ts => s2 =>
      bind_str(C.pull_str(s2), eid => s3 =>
        parse_body48(tag, ts, eid, s3)))

def parse_line_48(line: String) -> Maybe<&2, C.LedgerEvent>:
  parse_head48(S.field(line))
