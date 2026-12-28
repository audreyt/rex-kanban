# SPDX-License-Identifier: CC0-1.0
import Base
import ./codec.bend as C
import ./fold.bend as F
import ./sha256.bend as SHA
import ./escape.bend as E

def position(acc: F.FoldAcc) -> Nat:
  match acc:
    case F.FoldAcc{n, _, _, _}: 1n+n

def bind_if(internal: Bool, +event: C.LedgerEvent, line: Nat) -> String:
  match internal:
    case False{}: C.ev_eid(event)
    case True{}:
      material = "ledger:" ++ E.show_nat(line) ++ "\n" ++ C.format_line(event)
      "wr_" ++ SHA.sha256_hex(material)

def bound(+event: C.LedgerEvent, line: Nat) -> String:
  bind_if(String.starts_with(C.ev_eid(event), "wr_"), event, line)

def with_receipt(event: C.LedgerEvent, id: String) -> C.LedgerEvent:
  match event:
    case C.EvSetup{ts, _, until}: C.EvSetup{ts, id, until}
    case C.EvBoardId{ts, _, bid}: C.EvBoardId{ts, id, bid}
    case C.EvPolicy{ts, _, scope, key, lv}: C.EvPolicy{ts, id, scope, key, lv}
    case C.EvStop{ts, _}: C.EvStop{ts, id}
    case C.EvSeen{ts, _, key}: C.EvSeen{ts, id, key}
    case C.EvAnswer{ts, _, q, sl, ch, sg}: C.EvAnswer{ts, id, q, sl, ch, sg}
    case C.EvDismiss{ts, _, q}: C.EvDismiss{ts, id, q}
    case C.EvReject{ts, _, reason}: C.EvReject{ts, id, reason}
    case C.EvHoldShown{ts, _, h, tty, n, y}: C.EvHoldShown{ts, id, h, tty, n, y}
    case C.EvHoldCancel{ts, _, h, why}: C.EvHoldCancel{ts, id, h, why}
    case C.EvHoldCommit{ts, _, h}: C.EvHoldCommit{ts, id, h}
    case other: other
