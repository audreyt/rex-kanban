# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/review/kernel.bend as Review
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./action.bend as AC
import ./osc.bend as OS
import ./model.bend as M
import ../rules/hold/kernel.bend as Hold

type Cursor is Data:
  Cursor{notified: String, cols: Nat, rows: Nat, lines: +List<SL.ScreenLine>, total: Nat, seen: Nat}

def start(hid: String) -> Cursor:
  Cursor{hid, 0n, 0n, Nil{}, 0n, 0n}

def notified(c: Cursor) -> String:
  match c:
    case Cursor{hid, _, _, _, _, _}: hid

def covered(c: Cursor) -> Nat:
  match c:
    case Cursor{_, _, _, _, _, seen}: seen

def ready(c: Cursor, dirty: Bool) -> Bool:
  match c:
    case Cursor{_, _, _, _, total, seen}: Review.complete(total, seen, Bool.not(dirty))

def timer_key(input: OS.InpState, byte: U32) -> Bool:
  match input:
    case OS.IsNorm{}: U32.is_eq(byte, 72)
    case _: False{}

def may_start(c: Cursor, id: String, +total: Nat, cols: Nat, rows: Nat, dirty: Bool, home: Bool, +tty: Bool, pressed: Bool) -> Bool:
  match c:
    case Cursor{hid, w, h, _, _, +seen}:
      size = Bool.and(Nat.is_eq(w, cols), Nat.is_eq(h, rows))
      current = Bool.and(String.eq(hid, id), Bool.and(home, Bool.not(dirty)))
      witness = Hold.display_complete(Hold.Disp{tty,total,seen})
      Review.start_timer(pressed, current, total, seen, Bool.and(size, witness))

def require_drawn(c: Cursor, dirty: Bool, ui: SL.UiMode, +act: AC.UiAction) -> AC.UiAction:
  match act:
    case AC.ActApprove{_, _, _}: Bool.pick(AC.UiAction, ready(c, dirty), act, AC.ActNone{ui})
    case other: other

def identical(a: +List<SL.ScreenLine>, b: +List<SL.ScreenLine>) -> Bool:
  match a b:
    case Nil{} Nil{}: True{}
    case Con{x, xs} Con{y, ys}: Bool.and(OS.line_eq(x, y), identical(xs, ys))
    case _ _: False{}

def valid_rows(rows: +List<SL.ScreenLine>) -> Bool:
  match rows:
    case Nil{}: True{}
    case Con{SL.SLine{SL.StyWarn{}, text}, t}: Bool.and(Bool.not(String.eq(text, SC.display_error())), valid_rows(t))
    case Con{_, t}: valid_rows(t)

def cap(ui: SL.UiMode, limit: Nat) -> SL.UiMode:
  match ui:
    case SL.ModeList{i, y, done}: SL.ModeList{i, Nat.min(y, limit), done}
    case SL.ModeCard{k, y, n}: SL.ModeCard{k, Nat.min(y, limit), n}

def buffer(en: Bool, app: M.AppState, ui: SL.UiMode, ctx: SC.CardCtx, cols: Nat) -> SL.VBuf:
  match ui:
    case SL.ModeList{sel, _, done}: SC.list_vbuf_with_holds(en, app, cols, sel, done)
    case SL.ModeCard{k, _, n}: SC.card_in_ctx(en, app, k, n, ctx, cols)

type Painted is Data:
  Painted{mode: SL.UiMode, progress: Cursor}

def paint(c: Cursor, +ui: SL.UiMode, buf: SL.VBuf, +cols: Nat, +rows: Nat, tty: Bool, gated: Bool) -> Painted:
  match c buf:
    case Cursor{hid, w, h, old, _, prev} SL.VBuf{+lines, _, _, +total}:
      same = Bool.and(Nat.is_eq(w, cols), Bool.and(Nat.is_eq(h, rows), identical(old, lines)))
      +seen = Bool.pick(Nat, same, prev, 0n)
      +actual = Bool.pick(SL.UiMode, gated, cap(ui, seen), ui)
      +top = SC.clamp_scroll(AC.ui_scroll(actual), total, rows)
      bottom = Nat.min(total, SC.shown_bottom_of(top, total, rows))
      fits = Bool.and(valid_rows(lines), Bool.and(tty, Bool.and(Nat.is_le(16n, cols), Nat.is_le(4n, rows))))
      next = Bool.pick(Nat, fits, Review.advance(seen, top, bottom), 0n)
      Painted{actual, Cursor{hid, cols, rows, lines, total, next}}

def gate(ui: SL.UiMode, holds: Nat) -> Bool:
  match ui:
    case SL.ModeCard{_, _, _}: True{}
    case SL.ModeList{_, _, _}: Nat.is_lt(0n, holds)

def mode(p: Painted) -> SL.UiMode:
  match p:
    case Painted{ui, _}: ui

def progress(p: Painted) -> Cursor:
  match p:
    case Painted{_, cursor}: cursor

def frame(+en: Bool, app: M.AppState, ui: SL.UiMode, vb: SL.VBuf, cols: Nat, rows: Nat, cooling: Bool) -> SL.Frame:
  match ui:
    case SL.ModeList{_, sc, _}:
      wait = Bool.pick(String, en, "List changed. Check selection; Enter pauses for 3s.", "清單已更新，請核對選取項目，3 秒後可開啟。")
      SC.slice_vbuf(Bool.pick(String, cooling, wait, SC.list_title(en, app)), vb, sc, cols, rows, False{})
    case SL.ModeCard{key, sc, _}: SC.slice_vbuf(SC.card_title(en, app, key), vb, sc, cols, rows, True{})
