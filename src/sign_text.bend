# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./model.bend as M
import ./scan.bend as S
import ../rules/review/kernel.bend as Review

# Pure unambiguous signed-text builders for answer (yes/no), renew, resume, and clock reset.
# S.encode is proved equal to E.escape, including newlines inside a field.
# Every signed text binds the board id, nonce, and expiry deadline; ApprovalView also binds
# the card fields and context digest shown to the person.

type CardSnap is Data:
  CardSnap{rev: Nat, name: String, asked: String, report: String, next_step: String, context_sha256: String}

def empty_card_snap() -> CardSnap:
  CardSnap{0n, "", "", "", "", "none"}

def card_snap_of(mj: Maybe<&2, M.JobRec>, ctx_sha: String) -> CardSnap:
  match mj:
    case None{}: CardSnap{0n, "", "", "", "", ctx_sha}
    case Some{M.JobRec{_, nm, _, ask, rep, nxt, _, rev, _}}:
      CardSnap{rev, nm, ask, rep, nxt, ctx_sha}

type AnswerFields is Data:
  Fields{
    board: String,
    qid: Nat,
    seal: Nat,
    choice: String,
    job: String,
    kind: String,
    title: String,
    body: String,
    details: String,
    recommend: String,
    why: String,
    meanwhile: String,
    cost: String,
    card_rev: Nat,
    card_name: String,
    card_asked: String,
    card_report: String,
    card_next: String,
    context_sha256: String,
    nonce: String,
    expires: Nat
  }

def fields_view(board: String, q: M.QRec, choice: String, card: CardSnap, nonce: String, expires: Nat) -> AnswerFields:
  match q card:
    case M.QRec{qid, _, seal, _, jk, kind, ti, bd, dt, rc, wh, mw, cs, _, _} CardSnap{rev, nm, ask, rep, nxt, ctx}:
      Fields{board, qid, seal, choice, jk, kind, ti, bd, dt, rc, wh, mw, cs, rev, nm, ask, rep, nxt, ctx, nonce, expires}

def fields(q: M.QRec, choice: String) -> AnswerFields:
  fields_view("", q, choice, empty_card_snap(), "", 0n)

def values(f: AnswerFields) -> +List<String>:
  match f:
    case Fields{bid, qid, seal, ch, jk, kd, ti, bd, dt, rc, wh, mw, cs, rev, nm, ask, rep, nxt, ctx, nc, exp}:
      bid <> ch <> E.show_nat(qid) <> E.show_nat(seal) <> jk <> kd <> ti <> bd <> dt <> rc <> wh <> mw <> cs <>
        E.show_nat(rev) <> nm <> ask <> rep <> nxt <> ctx <> nc <> E.show_nat(exp) <> Nil{}

def label(i: Nat) -> String:
  match i:
    case 0n: "board: "
    case 1n: "choice: "
    case 2n: "question: "
    case 3n: "seal: "
    case 4n: "job: "
    case 5n: "kind: "
    case 6n: "title: "
    case 7n: "body: "
    case 8n: "details: "
    case 9n: "recommend: "
    case 10n: "why: "
    case 11n: "meanwhile: "
    case 12n: "cost: "
    case 13n: "card_revision: "
    case 14n: "card_name: "
    case 15n: "card_asked: "
    case 16n: "card_report: "
    case 17n: "card_next: "
    case 18n: "context_sha256: "
    case 19n: "nonce: "
    case _: "expires: "

def render(xs: +List<String>, +i: Nat) -> String:
  match xs:
    case Nil{}: ""
    case Con{h, t}: label(i) ++ S.encode(h) ++ "\n" ++ render(t, 1n+i)

def encode(f: AnswerFields) -> String:
  "kanban-answer-v3\n" ++ render(values(f), 0n)

def approval(board: String, q: M.QRec, choice: String, card: CardSnap, context: String, nonce: String, expires: Nat) -> String:
  f = fields_view(board, q, choice, card, nonce, expires)
  "kanban-answer-v4\ncontext: " ++ Review.document(S.encode(context), "\n" ++ render(values(f), 0n))

def sign_text_answer_view(board: String, q: M.QRec, choice: String, card: CardSnap, nonce: String, expires: Nat) -> String:
  encode(fields_view(board, q, choice, card, nonce, expires))

def sign_text_answer(q: M.QRec, choice: String) -> String:
  encode(fields(q, choice))

def sign_text_answer_cli(board: String, q: M.QRec, choice: String, card: CardSnap) -> String:
  sign_text_answer_view(board, q, choice, card, "", 0n)

def sign_text_answer_bound(board: String, q: M.QRec, choice: String, card: CardSnap, nonce: String, expires: Nat) -> String:
  sign_text_answer_view(board, q, choice, card, nonce, expires)

def sign_text_renew(board: String, renew_seq: Nat, cur_sunset: Nat, new_sunset: Nat, nonce: String, expires: Nat) -> String:
  "kanban-renew-v3\n"
    ++ "board: " ++ S.encode(board) ++ "\n"
    ++ "seq: " ++ E.show_nat(renew_seq) ++ "\n"
    ++ "current_sunset: " ++ E.show_nat(cur_sunset) ++ "\n"
    ++ "new_sunset: " ++ E.show_nat(new_sunset) ++ "\n"
    ++ "nonce: " ++ S.encode(nonce) ++ "\n"
    ++ "expires: " ++ E.show_nat(expires) ++ "\n"

def sign_text_resume(board: String, stop_line: Nat, nonce: String, expires: Nat) -> String:
  "kanban-resume-v3\n"
    ++ "board: " ++ S.encode(board) ++ "\n"
    ++ "stop_line: " ++ E.show_nat(stop_line) ++ "\n"
    ++ "nonce: " ++ S.encode(nonce) ++ "\n"
    ++ "expires: " ++ E.show_nat(expires) ++ "\n"

def sign_text_clock_reset(board: String, clock_seq: Nat, from_last_at: Nat, to_time: Nat, nonce: String, expires: Nat) -> String:
  "kanban-clock-reset-v3\n"
    ++ "board: " ++ S.encode(board) ++ "\n"
    ++ "seq: " ++ E.show_nat(clock_seq) ++ "\n"
    ++ "from_last_at: " ++ E.show_nat(from_last_at) ++ "\n"
    ++ "to_time: " ++ E.show_nat(to_time) ++ "\n"
    ++ "nonce: " ++ S.encode(nonce) ++ "\n"
    ++ "expires: " ++ E.show_nat(expires) ++ "\n"
