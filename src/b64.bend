# SPDX-License-Identifier: CC0-1.0
import Base

# Pure UTF-8 bytes + standard Base64 encoder (for OSC 7501 and OSC 7577).

def utf8_push(+c: U32, +acc: +List<U32>) -> +List<U32>:
  Bool.pick(+List<U32>, U32.is_lt(c, 128), Con{c, acc},
    Bool.pick(+List<U32>, U32.is_lt(c, 2048),
      Con{U32.or(128, U32.and(c, 63)),
        Con{U32.or(192, U32.and(U32.shrn(c, 6n), 31)), acc}},
      Bool.pick(+List<U32>, U32.is_lt(c, 65536),
        Con{U32.or(128, U32.and(c, 63)),
          Con{U32.or(128, U32.and(U32.shrn(c, 6n), 63)),
            Con{U32.or(224, U32.and(U32.shrn(c, 12n), 15)), acc}}},
        Con{U32.or(128, U32.and(c, 63)),
          Con{U32.or(128, U32.and(U32.shrn(c, 6n), 63)),
            Con{U32.or(128, U32.and(U32.shrn(c, 12n), 63)),
              Con{U32.or(240, U32.and(U32.shrn(c, 18n), 7)), acc}}}})))

def str_to_utf8_go(s: String, acc: +List<U32>) -> +List<U32>:
  match s:
    case SNil{}:
      List.reverse(&2, U32, acc)
    case SCon{Chr{c}, t}:
      str_to_utf8_go(t, utf8_push(c, acc))

def str_to_utf8(s: String) -> +List<U32>:
  str_to_utf8_go(s, Nil{})

def b64_ch(+i: U32) -> Char:
  Bool.pick(Char, U32.is_lt(i, 26), Chr{U32.add(65, i)},
    Bool.pick(Char, U32.is_lt(i, 52), Chr{U32.add(71, i)},
      Bool.pick(Char, U32.is_lt(i, 62), Chr{U32.sub(i, 4)},
        Bool.pick(Char, U32.is_eq(i, 62), Chr{43}, Chr{47}))))

def b64_go(bs: +List<U32>, acc: String) -> String:
  match bs:
    case Nil{}:
      String.reverse(acc)
    case Con{+b0, Nil{}}:
      c0 = b64_ch(U32.shrn(b0, 2n))
      c1 = b64_ch(U32.shln(U32.and(b0, 3), 4n))
      String.reverse(SCon{Chr{61}, SCon{Chr{61}, SCon{c1, SCon{c0, acc}}}})
    case Con{+b0, Con{+b1, Nil{}}}:
      c0 = b64_ch(U32.shrn(b0, 2n))
      c1 = b64_ch(U32.or(U32.shln(U32.and(b0, 3), 4n), U32.shrn(b1, 4n)))
      c2 = b64_ch(U32.shln(U32.and(b1, 15), 2n))
      String.reverse(SCon{Chr{61}, SCon{c2, SCon{c1, SCon{c0, acc}}}})
    case Con{+b0, Con{+b1, Con{+b2, rest}}}:
      c0 = b64_ch(U32.shrn(b0, 2n))
      c1 = b64_ch(U32.or(U32.shln(U32.and(b0, 3), 4n), U32.shrn(b1, 4n)))
      c2 = b64_ch(U32.or(U32.shln(U32.and(b1, 15), 2n), U32.shrn(b2, 6n)))
      c3 = b64_ch(U32.and(b2, 63))
      b64_go(rest, SCon{c3, SCon{c2, SCon{c1, SCon{c0, acc}}}})

def encode(s: String) -> String:
  b64_go(str_to_utf8(s), SNil{})
