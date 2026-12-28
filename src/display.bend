# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E

def range(+x: U32, lo: U32, hi: U32) -> Bool:
  Bool.and(U32.is_le(lo, x), U32.is_le(x, hi))

def plain(+x: U32) -> Bool:
  ascii = Bool.or(range(x, 32, 61), Bool.or(range(x, 63, 90),
    Bool.or(U32.is_eq(x, 92), Bool.or(range(x, 94, 123), U32.is_eq(x, 125)))))
  east = Bool.or(range(x, 12353, 12438), Bool.or(range(x, 12449, 12538),
    Bool.or(range(x, 13312, 19903), Bool.or(range(x, 19968, 40959), range(x, 44032, 55203)))))
  Bool.or(ascii, east)

def put(keep: Bool, x: U32, acc: String) -> String:
  match keep:
    case True{}: SCon{Chr{x}, acc}
    case False{}: String.reverse("~u" ++ E.show_nat(U32.to_nat(x)) ++ ";") ++ acc

def token(tag: String, n: Nat, acc: String) -> String:
  String.reverse(tag ++ E.show_nat(n) ++ ";") ++ acc

# A tab here is an internal soft break. It never reaches an output row.
def flush(kind: U32, n: Nat, acc: String) -> String:
  match kind n:
    case _ 0n: acc
    case 32 1n: SCon{Chr{32}, acc}
    case 32 count: token("~s", count, acc)
    case 10 1n: SCon{Chr{10}, acc}
    case 10 count: SCon{Chr{9}, token("~b", count, acc)}
    case _ count: SCon{Chr{9}, token("~n", count, acc)}

def walk(s: String, kind: U32, n: Nat, acc: String) -> String:
  match s kind:
    case SNil{} k: String.reverse(flush(k, n, acc))
    case SCon{Chr{32}, t} 32: walk(t, 32, 1n+n, acc)
    case SCon{Chr{32}, t} k: walk(t, 32, 1n, flush(k,n,acc))
    case SCon{Chr{10}, t} 10: walk(t, 10, 1n+n, acc)
    case SCon{Chr{10}, t} k: walk(t, 10, 1n, flush(k,n,acc))
    case SCon{Chr{92}, SCon{Chr{110}, t}} 110: walk(t, 110, 1n+n, acc)
    case SCon{Chr{92}, SCon{Chr{110}, t}} k: walk(t, 110, 1n, flush(k,n,acc))
    case SCon{Chr{92}, SCon{Chr{92}, t}} k:
      walk(t, 0, 0n, SCon{Chr{92}, SCon{Chr{92}, flush(k,n,acc)}})
    case SCon{Chr{+x}, t} k: walk(t, 0, 0n, put(plain(x), x, flush(k,n,acc)))

def encode(s: String, acc: String) -> String:
  walk(s, 0, 0n, acc)

def reverse_into(s: String, acc: String) -> String:
  match s:
    case SNil{}: acc
    case SCon{Chr{124}, SNil{}}: acc
    case SCon{c, t}: reverse_into(t, SCon{c, acc})

def unframe(xs: +List<String>, initial: Bool, +acc: String) -> String:
  match xs:
    case Nil{}: String.reverse(acc)
    case Con{SCon{Chr{124}, SCon{Chr{32}, s}}, t}:
      unframe(t, False{}, reverse_into(s, Bool.pick(String, initial, acc, SCon{Chr{10}, acc})))
    case Con{SCon{Chr{62}, SCon{Chr{32}, s}}, t}:
      unframe(t, False{}, reverse_into(s, acc))
    case _: ""

def repeat(n: Nat, +part: String, out: String) -> String:
  match n:
    case 0n: out
    case 1n+p: repeat(p, part, part ++ out)

def restore(tag: Char, n: Nat, out: String) -> String:
  match tag:
    case Chr{115}: repeat(n, " ", out)
    case Chr{110}: repeat(n, "n\\", out)
    case Chr{98}: repeat(n, "\n", out)
    case _: SCon{Chr{U32.from_nat(n)}, out}

def decode(s: String, tag: U32, n: Nat, acc: String) -> String:
  match s tag:
    case SNil{} _: String.reverse(acc)
    case SCon{Chr{126}, SCon{Chr{k}, t}} 0: decode(t, k, 0n, acc)
    case SCon{c, t} 0: decode(t, 0, 0n, SCon{c, acc})
    case SCon{Chr{59}, t} k: decode(t, 0, 0n, restore(Chr{k}, n, acc))
    case SCon{Chr{x}, t} k: decode(t, k, Nat.add(Nat.mul(n, 10n), U32.to_nat(U32.sub(x, 48))), acc)

def recover(rows: +List<String>) -> String:
  decode(unframe(rows, True{}, ""), 0, 0n, "")

def agrees(text: String, rows: +List<String>) -> Bool:
  String.eq(text, recover(rows))

def verified(text: String, +rows: +List<String>) -> +List<String>:
  Bool.pick(+List<String>, agrees(text, rows), rows, Nil{})
