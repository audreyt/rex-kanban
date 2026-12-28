# SPDX-License-Identifier: CC0-1.0
import Base

# Pure OpenSSH SSHSIG parser & WebAuthn UV + origin verifier for native kanban writer.
# Enforces user presence (UP=0x01), user verification (UV=0x04), no attested credential data
# (AT=0x40 == 0), exact ED/extensions agreement (0x80), and exact desktop origin before
# delegating cryptographic verification to ssh-keygen -Y verify.

def starts_with(p: String, s: String) -> Bool:
  match p s:
    case SNil{} _: True{}
    case SCon{_, _} SNil{}: False{}
    case SCon{a, at} SCon{b, bt}:
      Bool.and(Char.is_eq(a, b), starts_with(at, bt))

def str_contains(s: String, +needle: String) -> Bool:
  match s:
    case SNil{}: String.is_empty(needle)
    case SCon{c, +t}:
      Bool.or(starts_with(needle, SCon{c, t}), str_contains(t, needle))

def split_nl_step(is_nl: Bool, +c: U32, +cur: String, +acc: +List<String>,
  rec: String -> +List<String> -> +List<String>) -> +List<String>:
  match is_nl:
    case True{}:
      rec(SNil{}, Bool.pick(+List<String>, String.is_empty(cur), acc, Con{String.reverse(cur), acc}))
    case False{}:
      rec(Bool.pick(String, U32.is_eq(c, 13), cur, SCon{Chr{c}, cur}), acc)

def split_nl_acc(s: String, +cur: String, +acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}:
      r = Bool.pick(+List<String>, String.is_empty(cur), acc, Con{String.reverse(cur), acc})
      List.reverse(&2, String, r)
    case SCon{Chr{+c}, t}:
      split_nl_step(U32.is_eq(c, 10), c, cur, acc, nc => na => split_nl_acc(t, nc, na))

def drop_prefix(p: String, s: String) -> String:
  match p s:
    case SNil{} r: r
    case SCon{_, _} SNil{}: SNil{}
    case SCon{_, pt} SCon{_, st}: drop_prefix(pt, st)

def after_needle_if(hit: Bool, needle: String, whole: String, rec: Unit -> Maybe<&2, String>) -> Maybe<&2, String>:
  match hit:
    case True{}: Some{drop_prefix(needle, whole)}
    case False{}: rec(Unit{})

def after_needle(s: String, +needle: String) -> Maybe<&2, String>:
  match s:
    case SNil{}: None{}
    case SCon{c, +t}:
      +whole : String = SCon{c, t}
      after_needle_if(starts_with(needle, whole), needle, whole, _ => after_needle(t, needle))

def skip_json_ws_if(ws: Bool, c: U32, t: String, rec: Unit -> String) -> String:
  match ws:
    case True{}: rec(Unit{})
    case False{}: SCon{Chr{c}, t}

def skip_json_ws(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, +t}:
      ws = Bool.or(U32.is_eq(c, 32), Bool.or(U32.is_eq(c, 9), Bool.or(U32.is_eq(c, 10), Bool.or(U32.is_eq(c, 13), U32.is_eq(c, 58)))))
      skip_json_ws_if(ws, c, t, _ => skip_json_ws(t))

def read_json_str_if(done: Bool, c: U32, rec: Unit -> String) -> String:
  match done:
    case True{}: SNil{}
    case False{}: SCon{Chr{c}, rec(Unit{})}

def read_json_str_go(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, t}:
      read_json_str_if(U32.is_eq(c, 34), c, _ => read_json_str_go(t))

def read_json_str(s: String, dflt: String) -> String:
  match s:
    case SCon{Chr{34}, t}: read_json_str_go(t)
    case _: dflt

def read_json_digits_if(is_d: Bool, c: U32, rec: Unit -> String) -> String:
  match is_d:
    case True{}: SCon{Chr{c}, rec(Unit{})}
    case False{}: SNil{}

def read_json_digits(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, t}:
      read_json_digits_if(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), c, _ => read_json_digits(t))

def json_str_m(m: Maybe<&2, String>, dflt: String) -> String:
  match m:
    case None{}: dflt
    case Some{rest}: read_json_str(skip_json_ws(rest), dflt)

def json_str_field(raw: String, key: String, dflt: String) -> String:
  json_str_m(after_needle(raw, "\"" ++ key ++ "\""), dflt)

def json_num_m(m: Maybe<&2, String>, dflt: String) -> String:
  match m:
    case None{}: dflt
    case Some{rest}:
      +ds = read_json_digits(skip_json_ws(rest))
      Bool.pick(String, String.is_empty(ds), dflt, ds)

def json_num_field(raw: String, key: String, dflt: String) -> String:
  json_num_m(after_needle(raw, "\"" ++ key ++ "\""), dflt)

def to_lower_ascii(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{+c}, t}:
      c2 = Bool.pick(U32, Bool.and(U32.is_ge(c, 65), U32.is_le(c, 90)), U32.add(c, 32), c)
      SCon{Chr{c2}, to_lower_ascii(t)}

def has_tls_cfg(+raw: String) -> Bool:
  Bool.or(
    Bool.not(String.is_empty(json_str_field(raw, "tlsCert", ""))),
    Bool.not(String.is_empty(json_str_field(raw, "tlsKey", ""))))

def expected_origin_from_json(+raw: String) -> String:
  host = to_lower_ascii(json_str_field(raw, "host", "rex-kanban.localhost"))
  port = json_num_field(raw, "port", "7430")
  scheme = Bool.pick(String, has_tls_cfg(raw), "https:", "http:")
  scheme ++ "//" ++ host ++ ":" ++ port

def bit(flags: U32, mask: U32) -> Bool:
  Bool.not(U32.is_eq(U32.and(flags, mask), 0))

def flags_ok(+flags: U32) -> Bool:
  Bool.and(U32.is_lt(flags, 256),
    Bool.and(bit(flags, 1), Bool.and(bit(flags, 4), Bool.not(bit(flags, 64)))))

def ext_ok(flags: U32, +has_ext: Bool) -> Bool:
  Bool.pick(Bool, bit(flags, 128), has_ext, Bool.not(has_ext))

def check_webauthn_fields(+flags: U32, has_ext: Bool, origin: String, +expected_origin: String, +client_data: String) -> Bool:
  Bool.and(Bool.not(String.is_empty(expected_origin)),
    Bool.and(flags_ok(flags),
      Bool.and(ext_ok(flags, has_ext),
        Bool.and(String.eq(origin, expected_origin),
          Bool.and(String.eq(json_str_field(client_data, "origin", ""), expected_origin),
            Bool.and(String.eq(json_str_field(client_data, "type", ""), "webauthn.get"),
              Bool.not(str_contains(client_data, "\"crossOrigin\":true"))))))))

def b64_val(+c: U32) -> U32:
  Bool.pick(U32, Bool.and(U32.is_ge(c, 65), U32.is_le(c, 90)), U32.sub(c, 65),
    Bool.pick(U32, Bool.and(U32.is_ge(c, 97), U32.is_le(c, 122)), U32.add(U32.sub(c, 97), 26),
      Bool.pick(U32, Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), U32.add(U32.sub(c, 48), 52),
        Bool.pick(U32, U32.is_eq(c, 43), 62,
          Bool.pick(U32, U32.is_eq(c, 47), 63,
            Bool.pick(U32, U32.is_eq(c, 61), 64, 65))))))

def b64_strip(s: String, +acc: +List<U32>) -> +List<U32>:
  match s:
    case SNil{}: List.reverse(&2, U32, acc)
    case SCon{Chr{+c}, t}:
      +v = b64_val(c)
      acc2 = Bool.pick(+List<U32>, U32.is_le(v, 64), Con{v, acc}, acc)
      b64_strip(t, acc2)

def b64_quad(+a: U32, +b: U32, +c: U32, +d: U32, +rest: +List<U32>) -> +List<U32>:
  +b1 = U32.or(U32.shln(a, 2n), U32.shrn(b, 4n))
  +b2 = U32.and(U32.or(U32.shln(b, 4n), U32.shrn(c, 2n)), 255)
  +b3 = U32.and(U32.or(U32.shln(c, 6n), d), 255)
  Bool.pick(+List<U32>, U32.is_eq(c, 64), Con{b1, rest},
    Bool.pick(+List<U32>, U32.is_eq(d, 64), Con{b1, Con{b2, rest}},
      Con{b1, Con{b2, Con{b3, rest}}}))

def b64_decode_go(xs: +List<U32>) -> +List<U32>:
  match xs:
    case Con{a, Con{b, Con{c, Con{d, t}}}}:
      b64_quad(a, b, c, d, b64_decode_go(t))
    case _: Nil{}

def pem_head() -> String:
  "-----BEGIN " ++ "SSH SIGNATURE-----"

def pem_tail() -> String:
  "-----END " ++ "SSH SIGNATURE-----"

def find_pem_end(is_end: Bool, acc: String, ln: String, rec: String -> String) -> String:
  match is_end:
    case True{}: acc
    case False{}: rec(acc ++ ln)

def find_pem_body(lines: +List<String>, in_pem: Bool, acc: String) -> String:
  match lines in_pem:
    case Nil{} _: ""
    case Con{+ln, t} False{}:
      find_pem_body(t, String.eq(ln, pem_head()), acc)
    case Con{+ln, t} True{}:
      find_pem_end(String.eq(ln, pem_tail()), acc, ln, na => find_pem_body(t, True{}, na))

def is_b64_all(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{Chr{x}, t}: Bool.and(U32.is_le(b64_val(x), 64), is_b64_all(t))

def is_b64_line(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{Chr{x}, t}: Bool.and(U32.is_le(b64_val(x), 64), is_b64_all(t))

def strict_pem_body_go(lines: +List<String>, +acc: String) -> Maybe<&2, String>:
  match lines:
    case Nil{}: None{}
    case Con{+ln, Nil{}}:
      Bool.pick(Maybe<&2, String>, Bool.and(String.eq(ln, pem_tail()), Bool.not(String.is_empty(acc))), Some{acc}, None{})
    case Con{+ln, Con{h2, t2}}:
      Bool.pick(Maybe<&2, String>, is_b64_line(ln), strict_pem_body_go(Con{h2, t2}, acc ++ ln), None{})

def strict_pem_lines(lines: +List<String>) -> Maybe<&2, String>:
  match lines:
    case Con{ln, rest}:
      Bool.pick(Maybe<&2, String>, String.eq(ln, pem_head()), strict_pem_body_go(rest, ""), None{})
    case Nil{}: None{}

def decode_pem_m(m: Maybe<&2, String>) -> +List<U32>:
  match m:
    case None{}: Nil{}
    case Some{body}: b64_decode_go(b64_strip(body, Nil{}))

def decode_pem_strict(pem: String) -> +List<U32>:
  decode_pem_m(strict_pem_lines(split_nl_acc(pem, SNil{}, Nil{})))

def decode_pem(pem: String) -> +List<U32>:
  decode_pem_strict(pem)

type ReadBytes is Data:
  RbNone{}
  RbOk{chunk: +List<U32>, rest: +List<U32>}

type ReadU32 is Data:
  RuNone{}
  RuOk{val: U32, rest: +List<U32>}

def read_u32(xs: +List<U32>) -> ReadU32:
  match xs:
    case Con{a, Con{b, Con{c, Con{d, t}}}}:
      v = U32.or(U32.shln(a, 24n), U32.or(U32.shln(b, 16n), U32.or(U32.shln(c, 8n), d)))
      RuOk{v, t}
    case _: RuNone{}

def take_n(n: Nat, xs: +List<U32>, acc: +List<U32>) -> ReadBytes:
  match n xs:
    case 0n r: RbOk{List.reverse(&2, U32, acc), r}
    case 1n+p Con{h, t}: take_n(p, t, Con{h, acc})
    case 1n+_ Nil{}: RbNone{}

def take_n_if(ok: Bool, len: U32, rest: +List<U32>) -> ReadBytes:
  match ok:
    case True{}: take_n(U32.to_nat(len), rest, Nil{})
    case False{}: RbNone{}

def read_ssh_bytes_len(ru: ReadU32) -> ReadBytes:
  match ru:
    case RuNone{}: RbNone{}
    case RuOk{+len, rest}: take_n_if(U32.is_le(len, 65536), len, rest)

def read_ssh_bytes(xs: +List<U32>) -> ReadBytes:
  read_ssh_bytes_len(read_u32(xs))

def bytes_to_str(xs: +List<U32>) -> String:
  match xs:
    case Nil{}: SNil{}
    case Con{h, t}: SCon{Chr{h}, bytes_to_str(t)}

def list_nonempty(xs: +List<U32>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{_, _}: True{}

def list_empty(xs: +List<U32>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Con{_, _}: False{}

def bind_rb(rb: ReadBytes, k: +List<U32> -> +List<U32> -> Bool) -> Bool:
  match rb:
    case RbNone{}: False{}
    case RbOk{c, r}: k(c, r)

def bind_u32(ru: ReadU32, k: U32 -> +List<U32> -> Bool) -> Bool:
  match ru:
    case RuNone{}: False{}
    case RuOk{v, r}: k(v, r)

def webauthn_sig_type() -> String:
  "webauthn-sk-ecdsa-sha2-nistp256" ++ "@" ++ "openssh.com"

def webauthn_ed_sig_type() -> String:
  "webauthn-sk-ssh-ed25519" ++ "@" ++ "openssh.com"

def is_webauthn_sig_type(+st: String) -> Bool:
  Bool.or(String.eq(st, webauthn_sig_type()), String.eq(st, webauthn_ed_sig_type()))

def sk_ecdsa_type() -> String:
  "sk-ecdsa-sha2-nistp256" ++ "@" ++ "openssh.com"

def sk_ed25519_type() -> String:
  "sk-ssh-ed25519" ++ "@" ++ "openssh.com"

def check_webauthn_inner_b(is_wa: Bool, +flags: U32, after_cnt: +List<U32>, expected_origin: String) -> Bool:
  match is_wa:
    case False{}: Bool.and(flags_ok(flags), list_empty(after_cnt))
    case True{}:
      bind_rb(read_ssh_bytes(after_cnt), orig_b => r1 =>
      bind_rb(read_ssh_bytes(r1), cd_b => r2 =>
      bind_rb(read_ssh_bytes(r2), ext_b => r3 =>
        Bool.and(list_empty(r3),
          check_webauthn_fields(flags, list_nonempty(ext_b), bytes_to_str(orig_b), expected_origin, bytes_to_str(cd_b))))))

def check_sk_after_sig(st_b: +List<U32>, r2: +List<U32>, expected_origin: String) -> Bool:
  match r2:
    case Nil{}: False{}
    case Con{flags, r3}:
      bind_u32(read_u32(r3), _ => r4 =>
        check_webauthn_inner_b(is_webauthn_sig_type(bytes_to_str(st_b)), flags, r4, expected_origin))

def check_sk_sig_blob(sig_blob: +List<U32>, expected_origin: String) -> Bool:
  bind_rb(read_ssh_bytes(sig_blob), st_b => r1 =>
  bind_rb(read_ssh_bytes(r1), _ => r2 =>
    check_sk_after_sig(st_b, r2, expected_origin)))

def is_sk_key_type(+kt: String) -> Bool:
  Bool.or(String.eq(kt, sk_ecdsa_type()), String.eq(kt, sk_ed25519_type()))

def check_sk_or_plain(is_sk: Bool, r1: +List<U32>, expected_origin: String) -> Bool:
  match is_sk:
    case False{}: True{}
    case True{}:
      bind_rb(read_ssh_bytes(r1), ns_b => r2 =>
      Bool.and(String.eq(bytes_to_str(ns_b), "kanban"),
        bind_rb(read_ssh_bytes(r2), _ => r3 =>
        bind_rb(read_ssh_bytes(r3), _ => r4 =>
        bind_rb(read_ssh_bytes(r4), sig_b => r5 =>
          Bool.and(list_empty(r5), check_sk_sig_blob(sig_b, expected_origin)))))))

def check_after_magic(xs: +List<U32>, expected_origin: String) -> Bool:
  bind_u32(read_u32(xs), ver => r0 =>
  Bool.and(U32.is_eq(ver, 1),
    bind_rb(read_ssh_bytes(r0), pk_b => r1 =>
    bind_rb(read_ssh_bytes(pk_b), kt_b => _ =>
      check_sk_or_plain(is_sk_key_type(bytes_to_str(kt_b)), r1, expected_origin)))))

def check_magic(xs: +List<U32>, expected_origin: String) -> Bool:
  match xs:
    case Con{83, Con{83, Con{72, Con{83, Con{73, Con{71, rest}}}}}}:
      check_after_magic(rest, expected_origin)
    case _: False{}

def bind_rb_m(rb: ReadBytes, k: +List<U32> -> +List<U32> -> Maybe<&2, Bool>) -> Maybe<&2, Bool>:
  match rb:
    case RbNone{}: None{}
    case RbOk{c, r}: k(c, r)

def bind_u32_m(ru: ReadU32, k: U32 -> +List<U32> -> Maybe<&2, Bool>) -> Maybe<&2, Bool>:
  match ru:
    case RuNone{}: None{}
    case RuOk{v, r}: k(v, r)

def sig_blob_is_passkey(sig_blob: +List<U32>) -> Maybe<&2, Bool>:
  bind_rb_m(read_ssh_bytes(sig_blob), st_b => _ => Some{is_webauthn_sig_type(bytes_to_str(st_b))})

def classify_join(is_sk: Bool, m: Maybe<&2, Bool>) -> Maybe<&2, Bool>:
  match m:
    case None{}: None{}
    case Some{is_wa}: Some{Bool.or(is_sk, is_wa)}

def classify_after_kt(is_sk: Bool, r1: +List<U32>) -> Maybe<&2, Bool>:
  bind_rb_m(read_ssh_bytes(r1), ns_b => r2 =>
    Bool.pick(Maybe<&2, Bool>, String.eq(bytes_to_str(ns_b), "kanban"),
      bind_rb_m(read_ssh_bytes(r2), _ => r3 =>
      bind_rb_m(read_ssh_bytes(r3), _ => r4 =>
      bind_rb_m(read_ssh_bytes(r4), sig_b => r5 =>
        Bool.pick(Maybe<&2, Bool>, list_empty(r5), classify_join(is_sk, sig_blob_is_passkey(sig_b)), None{})))),
      None{}))

def classify_after_magic(xs: +List<U32>) -> Maybe<&2, Bool>:
  bind_u32_m(read_u32(xs), ver => r0 =>
    Bool.pick(Maybe<&2, Bool>, U32.is_eq(ver, 1),
      bind_rb_m(read_ssh_bytes(r0), pk_b => r1 =>
      bind_rb_m(read_ssh_bytes(pk_b), kt_b => _ =>
        classify_after_kt(is_sk_key_type(bytes_to_str(kt_b)), r1))),
      None{}))

def classify_magic(xs: +List<U32>) -> Maybe<&2, Bool>:
  match xs:
    case Con{83, Con{83, Con{72, Con{83, Con{73, Con{71, rest}}}}}}:
      classify_after_magic(rest)
    case _: None{}

# Returns Some{True} for passkey/FIDO (sk-* key or webauthn-* inner sig),
# Some{False} for plain SSH keys, and None for malformed or smuggled PEM.
def classify_sig_is_passkey(pem: String) -> Maybe<&2, Bool>:
  classify_magic(decode_pem_strict(pem))

def check_sig_pem(pem: String, expected_origin: String) -> Bool:
  check_magic(decode_pem(pem), expected_origin)

def drop_nl_head(s: String) -> String:
  match s:
    case SCon{Chr{10}, t}: drop_nl_head(t)
    case SCon{Chr{13}, t}: drop_nl_head(t)
    case other: other

def strip_nl_pure(s: String) -> String:
  String.reverse(drop_nl_head(String.reverse(s)))

# Active web origin MUST come from the live web/active-origin file written by
# a running `kanban web`. Never fall back to web.json or plain HTTP after a stop.
def active_origin_only(ma: Maybe<&2, String>) -> String:
  match ma:
    case Some{s}: strip_nl_pure(s)
    case None{}: ""
