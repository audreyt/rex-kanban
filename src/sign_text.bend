# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./model.bend as M
import ./scan.bend as S

# Pure unambiguous signed-text builders for answer (yes/no), renew, resume, and clock reset.
# S.encode is proved equal to E.escape, including newlines inside a field.

type AnswerFields is Data:
  Fields{qid: Nat, seal: Nat, choice: String, job: String, kind: String, title: String, body: String,
    details: String, recommend: String, why: String, meanwhile: String, cost: String}

def fields(q: M.QRec, choice: String) -> AnswerFields:
  match q:
    case M.QRec{qid, _, seal, _, jk, kind, ti, bd, dt, rc, wh, mw, cs, _, _}:
      Fields{qid, seal, choice, jk, kind, ti, bd, dt, rc, wh, mw, cs}

def values(f: AnswerFields) -> +List<String>:
  match f:
    case Fields{qid, seal, ch, jk, kd, ti, bd, dt, rc, wh, mw, cs}:
      ch <> E.show_nat(qid) <> E.show_nat(seal) <> jk <> kd <> ti <> bd <> dt <> rc <> wh <> mw <> cs <> Nil{}

def label(i: Nat) -> String:
  match i:
    case 0n: "choice: "
    case 1n: "question: "
    case 2n: "seal: "
    case 3n: "job: "
    case 4n: "kind: "
    case 5n: "title: "
    case 6n: "body: "
    case 7n: "details: "
    case 8n: "recommend: "
    case 9n: "why: "
    case 10n: "meanwhile: "
    case _: "cost: "

def render(xs: +List<String>, +i: Nat) -> String:
  match xs:
    case Nil{}: ""
    case Con{h, t}: label(i) ++ S.encode(h) ++ "\n" ++ render(t, 1n+i)

def encode(f: AnswerFields) -> String:
  "kanban-answer-v2\n" ++ render(values(f), 0n)

def sign_text_answer(q: M.QRec, choice: String) -> String:
  encode(fields(q, choice))

def sign_text_renew(renew_seq: Nat, cur_sunset: Nat, new_sunset: Nat) -> String:
  "kanban-renew-v2\n"
    ++ "seq: " ++ Nat.show(renew_seq) ++ "\n"
    ++ "current_sunset: " ++ Nat.show(cur_sunset) ++ "\n"
    ++ "new_sunset: " ++ Nat.show(new_sunset) ++ "\n"

def sign_text_resume(stop_line: Nat) -> String:
  "kanban-resume-v2\n"
    ++ "stop_line: " ++ Nat.show(stop_line) ++ "\n"

def sign_text_clock_reset(clock_seq: Nat, from_last_at: Nat, to_time: Nat) -> String:
  "kanban-clock-reset-v2\n"
    ++ "seq: " ++ Nat.show(clock_seq) ++ "\n"
    ++ "from_last_at: " ++ Nat.show(from_last_at) ++ "\n"
    ++ "to_time: " ++ Nat.show(to_time) ++ "\n"
