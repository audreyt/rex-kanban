# SPDX-License-Identifier: CC0-1.0
import Base

def document(context: String, fields: String) -> String:
  context ++ fields

def count_lines(xs: +List<String>) -> Nat:
  match xs:
    case Nil{}: 0n
    case Con{_, t}: 1n+count_lines(t)

def advance(+seen: Nat, top: Nat, +bottom: Nat) -> Nat:
  Bool.pick(Nat, Bool.and(Nat.is_le(top, seen), Nat.is_lt(seen, bottom)), bottom, seen)

def complete(+total: Nat, seen: Nat, fits: Bool) -> Bool:
  Bool.and(fits, Bool.and(Nat.is_lt(0n, total), Nat.is_le(total, seen)))

def start_timer(pressed: Bool, current: Bool, total: Nat, seen: Nat, fits: Bool) -> Bool:
  Bool.and(pressed, Bool.and(current, complete(total, seen, fits)))

type Windows is Data:
  End{}
  Draw{top: Nat, bottom: Nat, rest: Windows}

def coverage(xs: Windows, seen: Nat) -> Nat:
  match xs:
    case End{}: seen
    case Draw{top, bottom, rest}: coverage(rest, advance(seen, top, bottom))

def includes(xs: Windows, +i: Nat) -> Bool:
  match xs:
    case End{}: False{}
    case Draw{top, bottom, rest}:
      Bool.or(Bool.and(Nat.is_le(top, i), Nat.is_lt(i, bottom)), includes(rest, i))

def can_confirm(windows: Windows, seen: Nat, rows: +List<String>, fits: Bool) -> Bool:
  complete(count_lines(rows), coverage(windows, seen), fits)

type Receipt is Data:
  Writer{payload: String}
  External{payload: String}

def space(id: String, reserved: Bool) -> Receipt:
  match reserved:
    case True{}: Writer{id}
    case False{}: External{id}

def allowed(id: Receipt) -> Bool:
  match id:
    case Writer{_}: False{}
    case External{_}: True{}

def same_receipt(a: Receipt, b: Receipt) -> Bool:
  match a b:
    case Writer{x} Writer{y}: String.eq(x, y)
    case External{x} External{y}: String.eq(x, y)
    case _ _: False{}

def writer_slot(+target: Receipt, external: +List<Receipt>, live: Bool) -> Bool:
  match external:
    case Nil{}: live
    case Con{+id, rest}:
      writer_slot(target, rest, Bool.or(live, Bool.and(allowed(id), same_receipt(id, target))))

def clock_ok(+prior: Nat, +now: Nat, +delta: Nat) -> Bool:
  Bool.and(Nat.is_le(prior, now), Bool.and(Nat.is_le(delta, 2000n),
    Bool.and(Nat.is_le(Nat.sub(now, prior), Nat.add(delta, 250n)), Nat.is_le(delta, Nat.add(Nat.sub(now, prior), 250n)))))

def available(active: Bool, same: Bool) -> Bool:
  Bool.not(Bool.and(active, same))

def remains(active: Bool, same: Bool) -> Bool:
  Bool.and(active, Bool.not(same))

def cancel_all(xs: +List<Bool>) -> +List<Bool>:
  match xs:
    case Nil{}: Nil{}
    case Con{live, rest}: Con{remains(live, True{}), cancel_all(rest)}

def any_live(xs: +List<Bool>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{live, rest}: Bool.or(live, any_live(rest))

def stream_slot(phone: Bool, desktop_count: Nat, phone_count: Nat, own: Nat) -> Bool:
  Bool.and(Nat.is_lt(own, 6n), Nat.is_lt(Bool.pick(Nat, phone, phone_count, desktop_count), 12n))

def trusted(owner: Bool, group_write: Bool, world_write: Bool) -> Bool:
  Bool.and(owner, Bool.not(Bool.or(group_write, world_write)))

def warn_signers(changed: Bool, present: Bool) -> Bool:
  Bool.and(changed, present)

def sync_signers(+prior: String, +live: String) -> Bool:
  warn_signers(Bool.not(String.eq(prior, live)), Bool.not(Bool.and(String.eq(prior, ""), String.eq(live, ""))))

def phone_ready(private_socket: Bool, legacy_port: Bool) -> Bool:
  Bool.and(private_socket, Bool.not(legacy_port))

def is_answer(choice: Bool, reply: Bool, legacy: Bool) -> Bool:
  Bool.or(choice, Bool.or(reply, legacy))
