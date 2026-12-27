# SPDX-License-Identifier: CC0-1.0
import Base
import ./action.bend as Action
import ./codec.bend as C
import ./fold.bend as F
import ./locale.bend as Locale
import ./model.bend as M
import ./osc.bend as Os
import ./screen.bend as Screen
import ./screen_list.bend as L

# Replay the real key handler and ledger fold in memory, with no files or timer.
def add(acc: F.FoldAcc, event: C.LedgerEvent) -> F.FoldAcc:
  F.fold_line(acc, C.format_line(event))

def text(lines: +List<L.ScreenLine>) -> String:
  match lines:
    case Nil{}: ""
    case Con{L.SLine{_, s}, rest}: s ++ "\n" ++ text(rest)

def picture(frame: L.Frame) -> String:
  match frame:
    case L.Frame{lines, _, _, _}: text(lines)

def recorded(en: Bool, result: Maybe<&2, M.QRec>) -> IO(Unit):
  match result:
    case Some{M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, M.QsAnswered{choice, _, _, _}}}:
      IO.print(Bool.pick(String, en, "Agent received: ", "助手收到：") ++ choice)
    case Some{M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, M.QsRefused{_, _}}}:
      IO.print(Bool.pick(String, en, "Agent received: no", "助手收到：no"))
    case _: IO.die(Unit, 1, "Demo: no answer recorded")

def finish(en: Bool, qid: Nat, app: M.AppState) -> IO(Unit):
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: recorded(en, M.q_find(qs, qid))

def answer(en: Bool, acc: F.FoldAcc, act: Action.UiAction) -> IO(Unit):
  match act:
    case Action.ActApprove{_, +id, seal}:
      finish(en, id, F.fold_app(add(acc, C.EvAnswer{4n, "reply", id, seal, "yes", False{}})))
    case Action.ActDecline{_, +id, seal}:
      finish(en, id, F.fold_app(add(acc, C.EvAnswer{4n, "reply", id, seal, "no", False{}})))
    case _: IO.die(Unit, 1, "Demo: no question to answer")

def run(+en: Bool, key: Os.TermEvent) -> IO(Unit):
  init = add(F.empty_fold(), C.EvSetup{1n, "init", 604800001n})
  +work = add(init, C.EvJob{2n, "edit", "notes", "Release notes", "running", "", "", "Agent: checking links"})
  +pending = add(work, C.EvAsk{3n, "ask", "notes", "local", "Keep a second copy?", "", "Save a copy in this folder.", "", "", "", ""})
  +app = F.fold_app(pending)
  +card : L.UiMode = L.ModeCard{"notes", 0n, ""}
  do IO<Unit>:
    IO.print(picture(Screen.render_in(en, F.fold_app(work), L.ModeList{0n, 0n, False{}}, 38n, 6n)))
    IO.print(picture(Screen.render_in(en, app, card, 38n, 15n)))
    answer(en, pending, Action.handle_in(en, key, app, card, Nil{}, 38n, 15n))

def pick(en: Bool, yes: Bool, no: Bool) -> IO(Unit):
  match yes no:
    case True{} _: run(en, Os.TeYes{})
    case False{} True{}: run(en, Os.TeNo{})
    case _ _: IO.die(Unit, 2, "kanban demo [yes|no]")

def show(+choice: String) -> IO(Unit):
  do IO<Unit>:
    en : Bool <- Locale.read()
    pick(en, String.eq(choice, "yes"), String.eq(choice, "no"))
