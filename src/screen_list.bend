# SPDX-License-Identifier: CC0-1.0
import Base
import ./words.bend as W
import ./model.bend as M
import ./board.bend as B
import ./width.bend as U

# Pure screen line types, hit-map, and list-view builder (rows >= 2 lines high).

type LineStyle is Data:
  StyNorm{}
  StyHead{}
  StyGroup{}
  StySel{}
  StyDim{}
  StyWarn{}
  StyBtn{}
  StyBtnSel{}

type ScreenLine is Data:
  SLine{style: LineStyle, text: String}

type HitTarget is Data:
  HitJob{key: String}
  HitToggleDone{}
  HitBack{}
  HitApprove{qid: Nat}
  HitDecline{qid: Nat}
  HitDismiss{qid: Nat}

type HitRow is Data:
  HitAt{y_start: Nat, y_end: Nat, target: HitTarget}

type UiMode is Data:
  ModeList{sel: Nat, scroll: Nat, done_open: Bool}
  ModeCard{job_key: String, scroll: Nat, notice: String}

type Frame is Data:
  Frame{lines: +List<ScreenLine>, hits: +List<HitRow>, cols: Nat, rows: Nat}

type ListItem is Data:
  LiJob{key: String}
  LiToggleDone{}

type VBuf is Data:
  VBuf{lines: +List<ScreenLine>, hits: +List<HitRow>, nav: +List<ListItem>, y: Nat}

def clean_line(sty: LineStyle, text: String, +cols: Nat) -> ScreenLine:
  SLine{sty, U.pad_right(U.trunc_width(text, cols), cols)}

def push_line(b: VBuf, ln: ScreenLine) -> VBuf:
  match b:
    case VBuf{ls, hs, nav, y}:
      VBuf{Con{ln, ls}, hs, nav, 1n+y}

def push_hit(b: VBuf, y0: Nat, y1: Nat, t: HitTarget) -> VBuf:
  match b:
    case VBuf{ls, hs, nav, y}:
      VBuf{ls, Con{HitAt{y0, y1, t}, hs}, nav, y}

def push_nav(b: VBuf, item: ListItem) -> VBuf:
  match b:
    case VBuf{ls, hs, nav, y}:
      VBuf{ls, hs, Con{item, nav}, y}

def vbuf_y(b: VBuf) -> Nat:
  match b:
    case VBuf{_, _, _, y}:
      y

def row(+b: VBuf, +key: String, name: String, summary: String, +cols: Nat, +is_sel: Bool) -> VBuf:
  +y0 = vbuf_y(b)
  prefix = Bool.pick(String, is_sel, "▸ ", "  ")
  s1 = Bool.pick(LineStyle, is_sel, StySel{}, StyNorm{})
  s2 = Bool.pick(LineStyle, is_sel, StySel{}, StyDim{})
  l1 : ScreenLine = SLine{s1, prefix ++ name}
  l2 : ScreenLine = SLine{s2, "  " ++ summary}
  b1 = push_line(push_line(b, l1), l2)
  push_nav(push_hit(b1, y0, 1n+y0, HitJob{key}), LiJob{key})

def add_job_row(b: VBuf, qs: +List<M.QRec>, +j: M.JobRec, g: M.GroupKind, cols: Nat, is_sel: Bool) -> VBuf:
  match j:
    case M.JobRec{key, nm, _, _, _, _, _, _, _}:
      row(b, key, B.non_empty(nm, W.w_unnamed()), B.job_summary(qs, j, g), cols, is_sel)

def card_rows(cards: +List<B.CardView>, b: VBuf, +cols: Nat, +sel: Nat, +idx: Nat) -> VBuf & Nat:
  match cards:
    case Nil{}: (b, idx)
    case Con{B.CView{key, nm, _, summary, _, _}, t}:
      card_rows(t, row(b, key, nm, summary, cols, Nat.is_eq(idx, sel)), cols, sel, 1n+idx)

def count(cards: +List<B.CardView>) -> Nat:
  match cards:
    case Nil{}: 0n
    case Con{_, t}: 1n+count(t)

def lane(b: VBuf, title: String, empty: String, folded: Bool, +cards: +List<B.CardView>, +cols: Nat, +sel: Nat, +idx: Nat, +expanded: Bool) -> VBuf & Nat:
  match folded:
    case False{}:
      +head = push_line(b, SLine{StyGroup{}, title})
      note = push_line(head, SLine{StyDim{}, "  " ++ empty})
      card_rows(cards, Bool.pick(VBuf, B.cards_empty(cards), note, head), cols, sel, idx)
    case True{}:
      +base = b
      +y = vbuf_y(base)
      arrow = Bool.pick(String, expanded, "▾ ", "▸ ")
      style = Bool.pick(LineStyle, Nat.is_eq(idx, sel), StySel{}, StyGroup{})
      h = push_line(base, SLine{style, arrow ++ title})
      h2 = push_hit(push_line(h, SLine{StyDim{}, ""}), y, 1n+y, HitToggleDone{})
      card_rows(Bool.pick(+List<B.CardView>, expanded, cards, Nil{}), push_nav(h2, LiToggleDone{}), cols, sel, 1n+idx)

def groups(gs: +List<B.GroupView>, p: VBuf & Nat, +cols: Nat, +sel: Nat, +expanded: Bool) -> VBuf:
  match gs p:
    case Nil{} pair: Pair.fst(VBuf, Nat, pair)
    case Con{B.GView{_, label, empty, folded, +cards}, rest} pair:
      (b, idx) = pair
      title = label ++ " (" ++ Nat.show(count(cards)) ++ ")"
      groups(rest, lane(b, title, empty, folded, cards, cols, sel, idx, expanded), cols, sel, expanded)

def from_view(view: B.BoardView, cols: Nat, sel: Nat, expanded: Bool) -> VBuf:
  match view:
    case B.BView{_, _, _, _, _, gs}: groups(gs, (VBuf{Nil{}, Nil{}, Nil{}, 0n}, 0n), cols, sel, expanded)

def build_list_vbuf(app: M.AppState, cols: Nat, sel: Nat, done_open: Bool) -> VBuf:
  from_view(B.build_board(app), cols, sel, done_open)
