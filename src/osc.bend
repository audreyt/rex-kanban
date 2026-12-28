# SPDX-License-Identifier: CC0-1.0
import Base
import ./profile.bend as Profile
import ./model.bend as M
import ./width.bend as U
import ./screen_list.bend as SL
import ./b64.bend as B
import ./sha256.bend as S

# Pure Rex OSC 7501 & OSC 7577 encoders, ANSI diff renderer, and SGR 1006 mouse/key parser.

def esc() -> String:
  SCon{Chr{27}, SNil{}}

def st_end() -> String:
  SCon{Chr{27}, SCon{Chr{92}, SNil{}}}

def osc7501(st: M.RexStatus) -> String:
  match st:
    case M.StBlocked{jname, qtitle}:
      t64 = B.encode(U.sanitize(jname))
      m64 = B.encode(U.sanitize(qtitle))
      esc() ++ "]7501;state=blocked:kind=question:app=" ++ Profile.app() ++ ":title=" ++ t64 ++ ":msg=" ++ m64 ++ st_end()
    case M.StWorking{}:
      esc() ++ "]7501;state=working:app=" ++ Profile.app() ++ st_end()
    case M.StIdle{}:
      esc() ++ "]7501;state=idle:app=" ++ Profile.app() ++ st_end()

def status_eq(a: M.RexStatus, b: M.RexStatus) -> Bool:
  match a b:
    case M.StIdle{} M.StIdle{}:
      True{}
    case M.StWorking{} M.StWorking{}:
      True{}
    case M.StBlocked{j1, t1} M.StBlocked{j2, t2}:
      Bool.and(String.eq(j1, j2), String.eq(t1, t2))
    case _ _:
      False{}

def b64_csv(xs: +List<String>) -> String:
  match xs:
    case Nil{}:
      ""
    case Con{h, Nil{}}:
      B.encode(h)
    case Con{h, Con{h2, t}}:
      B.encode(h) ++ "," ++ b64_csv(Con{h2, t})

def osc7577_if(pid: String, now_sec: Nat, argv: +List<String>, cwd: String, token: String, empty: Bool) -> String:
  match empty:
    case True{}:
      ""
    case False{}:
      +body = "pid=" ++ pid ++ ":time=" ++ Nat.show(now_sec) ++ ":argv=" ++ b64_csv(argv) ++ ":cwd=" ++ B.encode(cwd)
      mac = S.sha256_hex(body ++ ":" ++ token)
      esc() ++ "]7577;" ++ body ++ ":mac=" ++ mac ++ st_end()

def osc7577(pid: String, now_sec: Nat, argv: +List<String>, cwd: String, +token: String) -> String:
  osc7577_if(pid, now_sec, argv, cwd, token, String.is_empty(token))

# Differential ANSI rendering (emits nothing when prev == next).
def sty_code(s: SL.LineStyle) -> String:
  match s:
    case SL.StyNorm{}:
      ""
    case SL.StyHead{}:
      esc() ++ "[1;7m"
    case SL.StyGroup{}:
      esc() ++ "[1;36m"
    case SL.StySel{}:
      esc() ++ "[7m"
    case SL.StyDim{}:
      esc() ++ "[2m"
    case SL.StyWarn{}:
      esc() ++ "[1;33m"
    case SL.StyBtn{}:
      esc() ++ "[1m"
    case SL.StyBtnSel{}:
      esc() ++ "[1;7;32m"

def sty_eq(a: SL.LineStyle, b: SL.LineStyle) -> Bool:
  match a b:
    case SL.StyNorm{} SL.StyNorm{}:
      True{}
    case SL.StyHead{} SL.StyHead{}:
      True{}
    case SL.StyGroup{} SL.StyGroup{}:
      True{}
    case SL.StySel{} SL.StySel{}:
      True{}
    case SL.StyDim{} SL.StyDim{}:
      True{}
    case SL.StyWarn{} SL.StyWarn{}:
      True{}
    case SL.StyBtn{} SL.StyBtn{}:
      True{}
    case SL.StyBtnSel{} SL.StyBtnSel{}:
      True{}
    case _ _:
      False{}

def line_eq(a: SL.ScreenLine, b: SL.ScreenLine) -> Bool:
  match a b:
    case SL.SLine{s1, t1} SL.SLine{s2, t2}:
      Bool.and(sty_eq(s1, s2), String.eq(t1, t2))

def emit_row(row: Nat, ln: SL.ScreenLine) -> String:
  match ln:
    case SL.SLine{s, txt}:
      esc() ++ "[" ++ Nat.show(row) ++ ";1H" ++ sty_code(s) ++ txt ++ esc() ++ "[0m"

def diff_go(next: +List<SL.ScreenLine>, prev: +List<SL.ScreenLine>, +row: Nat, +full: Bool, +acc: +List<String>) -> String:
  match next:
    case Nil{}:
      String.concat(List.reverse(&2, String, acc))
    case Con{+n, nt}:
      match prev:
        case Nil{}:
          diff_go(nt, Nil{}, 1n+row, full, Con{emit_row(row, n), acc})
        case Con{p, pt}:
          same = Bool.and(Bool.not(full), line_eq(p, n))
          acc2 = Bool.pick(+List<String>, same, acc, Con{emit_row(row, n), acc})
          diff_go(nt, pt, 1n+row, full, acc2)

def render_diff(prev: SL.Frame, next: SL.Frame, +force: Bool) -> String:
  match prev next:
    case SL.Frame{pl, _, pc, pr} SL.Frame{nl, _, nc, nr}:
      +full = Bool.or(force, Bool.or(Bool.not(Nat.is_eq(pc, nc)), Bool.not(Nat.is_eq(pr, nr))))
      prefix = Bool.pick(String, full, esc() ++ "[2J", "")
      +body = diff_go(nl, pl, 1n, full, Nil{})
      Bool.pick(String, String.is_empty(body), "", prefix ++ body)

def tui_enter() -> String:
  esc() ++ "]2;" ++ Profile.title(True{}) ++ st_end() ++ esc() ++ "[?1049h" ++ esc() ++ "[?25l" ++ esc() ++ "[?1000h" ++ esc() ++ "[?1006h"

def tui_leave() -> String:
  esc() ++ "[?1006l" ++ esc() ++ "[?1000l" ++ esc() ++ "[?25h" ++ esc() ++ "[?1049l"

# Pure byte-by-byte terminal input parser (keys + SGR 1006 mouse \x1b[<b;x;yM).
type TermEvent is Data:
  TeNone{}
  TeUp{}
  TeDown{}
  TeEnter{}
  TeBack{}
  TeYes{}
  TeNo{}
  TeDismiss{}
  TeCancelHold{}
  TeStop{}
  TeQuit{}
  TeTap{x: Nat, y: Nat}
  TeScrollUp{}
  TeScrollDown{}
  TePageUp{}
  TePageDown{}
  TeTop{}
  TeBottom{}

type InpState is Data:
  IsNorm{}
  IsEsc{}
  IsCsi{}
  IsCsiNum{num: Nat}
  IsSgr{part: Nat, b: Nat, x: Nat, y: Nat}

type InpOut is Data:
  InpOut{st: InpState, ev: TermEvent}

def sgr_finish(+b: Nat, x: Nat, y: Nat, is_press: Bool) -> TermEvent:
  match is_press:
    case False{}:
      TeNone{}
    case True{}:
      Bool.pick(TermEvent, Nat.is_eq(b, 0n), TeTap{x, y},
        Bool.pick(TermEvent, Nat.is_eq(b, 64n), TeScrollUp{},
          Bool.pick(TermEvent, Nat.is_eq(b, 65n), TeScrollDown{}, TeNone{})))

def sgr_digit(part: Nat, b: Nat, x: Nat, y: Nat, d: Nat) -> InpState:
  match part:
    case 0n:
      IsSgr{0n, Nat.add(Nat.mul(b, 10n), d), x, y}
    case 1n:
      IsSgr{1n, b, Nat.add(Nat.mul(x, 10n), d), y}
    case _:
      IsSgr{2n, b, x, Nat.add(Nat.mul(y, 10n), d)}

def parse_sgr(+part: Nat, +b: Nat, +x: Nat, +y: Nat, +c: U32) -> InpOut:
  +d = U32.sub(c, 48)
  Bool.pick(InpOut, U32.is_lt(d, 10), InpOut{sgr_digit(part, b, x, y, U32.to_nat(d)), TeNone{}},
    Bool.pick(InpOut, U32.is_eq(c, 59), InpOut{IsSgr{1n+part, b, x, y}, TeNone{}},
      Bool.pick(InpOut, U32.is_eq(c, 77), InpOut{IsNorm{}, sgr_finish(b, x, y, True{})},
        Bool.pick(InpOut, U32.is_eq(c, 109), InpOut{IsNorm{}, TeNone{}},
          InpOut{IsNorm{}, TeNone{}}))))

def parse_norm_more(+c: U32) -> InpOut:
  Bool.pick(InpOut, U32.is_eq(c, 32), InpOut{IsNorm{}, TePageDown{}},
    Bool.pick(InpOut, U32.is_eq(c, 71), InpOut{IsNorm{}, TeBottom{}},
      Bool.pick(InpOut, U32.is_eq(c, 103), InpOut{IsNorm{}, TeTop{}},
        InpOut{IsNorm{}, TeNone{}})))

def parse_norm(+c: U32) -> InpOut:
  Bool.pick(InpOut, U32.is_eq(c, 27), InpOut{IsEsc{}, TeNone{}},
    Bool.pick(InpOut, U32.is_eq(c, 3), InpOut{IsNorm{}, TeQuit{}},
      Bool.pick(InpOut, U32.is_eq(c, 113), InpOut{IsNorm{}, TeQuit{}},
        Bool.pick(InpOut, Bool.or(U32.is_eq(c, 13), U32.is_eq(c, 10)), InpOut{IsNorm{}, TeEnter{}},
          Bool.pick(InpOut, U32.is_eq(c, 106), InpOut{IsNorm{}, TeDown{}},
            Bool.pick(InpOut, U32.is_eq(c, 107), InpOut{IsNorm{}, TeUp{}},
              Bool.pick(InpOut, U32.is_eq(c, 121), InpOut{IsNorm{}, TeYes{}},
                Bool.pick(InpOut, U32.is_eq(c, 100), InpOut{IsNorm{}, TeDismiss{}},
                  Bool.pick(InpOut, U32.is_eq(c, 120), InpOut{IsNorm{}, TeCancelHold{}},
                    Bool.pick(InpOut, U32.is_eq(c, 83), InpOut{IsNorm{}, TeStop{}},
                      Bool.pick(InpOut, Bool.or(U32.is_eq(c, 98), U32.is_eq(c, 127)), InpOut{IsNorm{}, TeBack{}},
                        parse_norm_more(c))))))))))))

def parse_csi_num(+num: Nat, +c: U32) -> InpOut:
  +d = U32.sub(c, 48)
  Bool.pick(InpOut, U32.is_lt(d, 10),
    InpOut{IsCsiNum{Nat.add(Nat.mul(num, 10n), U32.to_nat(d))}, TeNone{}},
    Bool.pick(InpOut, U32.is_eq(c, 126),
      Bool.pick(InpOut, Nat.is_eq(num, 5n), InpOut{IsNorm{}, TePageUp{}},
        Bool.pick(InpOut, Nat.is_eq(num, 6n), InpOut{IsNorm{}, TePageDown{}},
          InpOut{IsNorm{}, TeNone{}})),
      InpOut{IsNorm{}, TeNone{}}))

def parse_csi(+c: U32) -> InpOut:
  +d = U32.sub(c, 48)
  Bool.pick(InpOut, U32.is_eq(c, 60), InpOut{IsSgr{0n, 0n, 0n, 0n}, TeNone{}},
    Bool.pick(InpOut, U32.is_eq(c, 65), InpOut{IsNorm{}, TeUp{}},
      Bool.pick(InpOut, U32.is_eq(c, 66), InpOut{IsNorm{}, TeDown{}},
        Bool.pick(InpOut, U32.is_eq(c, 72), InpOut{IsNorm{}, TeTop{}},
          Bool.pick(InpOut, U32.is_eq(c, 70), InpOut{IsNorm{}, TeBottom{}},
            Bool.pick(InpOut, U32.is_lt(d, 10), InpOut{IsCsiNum{U32.to_nat(d)}, TeNone{}},
              InpOut{IsNorm{}, TeNone{}}))))))

def parse_byte(st: InpState, +c: U32) -> InpOut:
  match st:
    case IsNorm{}:
      Bool.pick(InpOut, U32.is_eq(c, 110), InpOut{IsNorm{}, TeNo{}}, parse_norm(c))
    case IsEsc{}:
      Bool.pick(InpOut, U32.is_eq(c, 91), InpOut{IsCsi{}, TeNone{}},
        Bool.pick(InpOut, U32.is_eq(c, 27), InpOut{IsNorm{}, TeBack{}}, InpOut{IsNorm{}, TeBack{}}))
    case IsCsi{}:
      parse_csi(c)
    case IsCsiNum{num}:
      parse_csi_num(num, c)
    case IsSgr{part, b, x, y}:
      parse_sgr(part, b, x, y, c)
