// SPDX-License-Identifier: CC0-1.0 AND Apache-2.0
function word_to_u32(w) {
  let x = 0;
  for (let i = 0; w.$ === "WCon"; i++) {
    x |= Number(w.head) << i;
    w = w.tail;
  }
  return x >>> 0;
}

function u32_to_word(x) {
  let w = {$: "WNil"};
  for (let i = 31; i >= 0; i--) {
    w = {$: "WCon", head: ((x >>> i) & 1) === 1, tail: w};
  }
  return w;
}

function cmp_new(a, b) {
  return {$: a < b ? "LT" : a === b ? "EQ" : "GT"};
}

function tup_new(a, b) {
  return {$: "Tuple", fst: a, snd: b};
}

function nat_divmod(a, b) {
  return tup_new(b && Math.trunc(a / b), b ? a % b : a);
}

function nat_chk(n) {
  if (n > 281474976710655) {
    throw "bend: a Nat past the largest immediate 2^48-1";
  }
  return n;
}

function nat_in(n) {
  if (!Number.isInteger(n) || n < 0 || n > 2 ** 53) {
    throw "bend: expected a Nat host number: an integer from 0 to 2^53";
  }
  return n;
}

function f32_show(x) {
  let s = "nan";
  for (let p = 1; x === x && p <= 9 && f32_round(s) !== x; p += 1) {
    s = String(Number(x.toExponential(p - 1)));
  }
  return (Object.is(x, -0) ? "-0" : s).replace("Infinity", "inf");
}

function f32_bits(x) {
  return new Uint32Array(new Float32Array([x]).buffer)[0];
}

function f32_from_bits(u) {
  return new Float32Array(new Uint32Array([u]).buffer)[0];
}

function f32_read(s) {
  const re = /^[\t\n\v\f\r ]*[+-]?((\d+(?:\.\d*)?|\.\d+)(e[+-]?\d+)?|inf(inity)?|nan)$/i;
  return re.test(s) ? {$: "Some", value: f32_round(
    s.replace(/inf\w*/i, "Infinity"))} : {$: "None"};
}

const f32_round = function f32_round(s) {
  const d = Number(s);
  const a = Math.abs(d);
  const f = Math.fround(a);
  const g = 2 * a - Math.min(f, 2 ** 128);
  if (g === f || Math.fround(g) !== g || g === Infinity) {
    return Math.sign(d) * f;
  }
  let k = 0;
  while (a * 2 ** k % 1 !== 0) {
    k += 1;
  }
  const [, i, r, e] = /(\d*)\.?(\d*)(?:e([+-]?\d+))?$/i.exec(s);
  const n = Number(e ?? 0) - r.length;
  const x = BigInt(i + r) * 2n ** BigInt(k) * 10n ** BigInt(Math.max(n, 0));
  const y = BigInt(a * 2 ** k) * 10n ** BigInt(Math.max(-n, 0));
  return Math.sign(d) * (x === y || x > y !== g > f ? f : g);
};

const char_new = function char_new(c) {
  return c < 55296 ? String.fromCharCode(c) : c >= 57344 && c <= 1114111 ? String.fromCodePoint(c) : String.fromCharCode(56320, c >>> 22, c >>> 11 & 2047, c & 2047);
};

function char_len(s, at = 0) {
  const c = s.codePointAt(at);
  return c === 0xDC00 ? 4 : c > 0xFFFF ? 2 : 1;
}

function char_code(s) {
  return s.length < 4 ? s.codePointAt(0)
    : (s.charCodeAt(1) << 22 | s.charCodeAt(2) << 11 | s.charCodeAt(3)) >>> 0;
}

function string_contains(s, p) {
  // A match starts at a Char, not inside a packed U32 code.
  for (let at = 0; at <= s.length; at += char_len(s, at)) {
    if (s.startsWith(p, at)) {
      return true;
    }
  }
  return false;
}

function str_out(s) {
  return s.replace(/\uDC00[^]{3}/gu, "\uFFFD");
}

function str_in(s) {
  return s.replace(/\p{Cs}/gu, "\uFFFD");
}

// Array
// =====

function array_new(d, v, lgs) {
  if (d > 31 - lgs) {
    throw "bend: an array past the deepest block class 31 (depth + log2 words per cell)";
  }
  return Array(2 ** d).fill(v);
}

function array_node(a, b) {
  if (a.length !== b.length) {
    throw "bend: runtime fail-stop";
  }
  return a.concat(b);
}

function array_swap(a, i, v) {
  const old = a[i &= a.length - 1];
  a[i] = v;
  return tup_new(a, old);
}

// Run
// ===

function run_tail(f, x) {
  return {$: "$JMP", f: f.j?.f === f ? f.j : f, x};
}

function run_clo(j) {
  const f = (x) => run_loop(j(x));
  f.j = j;
  j.f = f;
  return f;
}

function run_loop(r) {
  while (r !== null && typeof r === "object" && r.$ === "$JMP") {
    r = r.f(r.x);
  }
  return r;
}

function run_lib(f, n) {
  return (...a) => a.length < n ? run_lib((...b) => f(...a, ...b), n - a.length)
    : run_loop(f(...a));
}

// Effect
// ======

const $0eff = Object.create(null);
const io_file_append = new Set();

function io_eff(k, run) {
  if (arguments.length > 2) {
    throw new Error("bend: " + k + " takes no need: an effect that waits parks itself");
  }
  if (k in $0eff) {
    throw new Error("bend: two effects register " + k);
  }
  $0eff[k] = run;
}
// Program
// =======

function $visible_text(_s_0) {
  return $______src_width_visible_text(_s_0);
}

function $approval_lines(_s_0) {
  return $______src_width_approval_lines(_s_0);
}

function $review_rows(_s_0, _cells_0) {
  return $______src_width_wrap_document(_s_0, _cells_0);
}

function $expand_escaped_nl(_s_0) {
  return $______src_width_expand_escaped_nl(_s_0);
}

function $scan_hidden($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _found_0 = $1;
      if (_s_0 === "") {
        return _found_0;
      } else {
        const _c_0 = _s_0.slice(0, char_len(_s_0));
        const _tail_0 = _s_0.slice(char_len(_s_0));
        const _x_0 = $$______src_width_is_hidden_char(_c_0);
        $0 = _tail_0;
        $1 = (_found_0 || _x_0);
        continue;
      }
    }
  }
}

function $has_hidden(_s_0) {
  return $scan_hidden(_s_0, false);
}

function $start() {
  return $______src_fold_empty_fold();
}

function $feed(_acc_0, _text_0) {
  return $______src_fold_fold_lines_48($$______src_board_split_lines_go(_text_0, "", {$: "Nil"}), _acc_0);
}

function $enc_question(_mq_0) {
  if (_mq_0.$ === "None") {
    return "null";
  } else {
    const _t_0 = _mq_0["value"];
    const _qid_0 = _t_0["qid"];
    const _seal_0 = _t_0["seal"];
    const _kind_0 = _t_0["kind"];
    const _kl_0 = _t_0["kind_label"];
    const _ti_0 = _t_0["title"];
    const _bd_0 = _t_0["body"];
    const _dt_0 = _t_0["details"];
    const _rc_0 = _t_0["recommend"];
    const _wh_0 = _t_0["why"];
    const _mw_0 = _t_0["meanwhile"];
    const _cs_0 = _t_0["cost"];
    const _ns_0 = _t_0["needs_sig"];
    return $______src_json_jobj({$: "Con", "head": $$______src_json_jkv("qid", $$______src_json_jnat(_qid_0)), "tail": {$: "Con", "head": $$______src_json_jkv("seal", $$______src_json_jnat(_seal_0)), "tail": {$: "Con", "head": $$______src_json_jkv("kind", $$______src_json_jstr(_kind_0)), "tail": {$: "Con", "head": $$______src_json_jkv("kindLabel", $$______src_json_jstr(_kl_0)), "tail": {$: "Con", "head": $$______src_json_jkv("title", $$______src_json_jstr(_ti_0)), "tail": {$: "Con", "head": $$______src_json_jkv("body", $$______src_json_jstr(_bd_0)), "tail": {$: "Con", "head": $$______src_json_jkv("details", $$______src_json_jstr(_dt_0)), "tail": {$: "Con", "head": $$______src_json_jkv("recommend", $$______src_json_jstr(_rc_0)), "tail": {$: "Con", "head": $$______src_json_jkv("why", $$______src_json_jstr(_wh_0)), "tail": {$: "Con", "head": $$______src_json_jkv("meanwhile", $$______src_json_jstr(_mw_0)), "tail": {$: "Con", "head": $$______src_json_jkv("cost", $$______src_json_jstr(_cs_0)), "tail": {$: "Con", "head": $$______src_json_jkv("needsSig", $$______src_json_jbool(_ns_0)), "tail": {$: "Nil"}}}}}}}}}}}}});
  }
}

function $fields(_j_0, _qs_0) {
  const _key_0 = _j_0["key"];
  const _st_0 = _j_0["state"];
  const _ask_0 = _j_0["asked"];
  const _rep_0 = _j_0["report"];
  const _nxt_0 = _j_0["next_step"];
  const _t_0 = _j_0["times"];
  const _upd_0 = _t_0["updated_at"];
  const _news_0 = _t_0["news_at"];
  const _seen_0 = _t_0["seen_at"];
  const _prior_0 = _t_0["previous_news_high"];
  const _rev_0 = _j_0["revision"];
  const _read_rev_0 = _j_0["seen_revision"];
  const _mq_0 = $$______src_model_q_open_for_job(_qs_0, _key_0);
  return {$: "Con", "head": $$______src_json_jkv("revision", $$______src_json_jnat(_rev_0)), "tail": {$: "Con", "head": $$______src_json_jkv("seenRevision", $$______src_json_jnat(_read_rev_0)), "tail": {$: "Con", "head": $$______src_json_jkv("uniqueNews", $$______src_json_jbool((_prior_0 < _news_0))), "tail": {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr(_st_0)), "tail": {$: "Con", "head": $$______src_json_jkv("asked", $$______src_json_jstr(_ask_0)), "tail": {$: "Con", "head": $$______src_json_jkv("report", $$______src_json_jstr(_rep_0)), "tail": {$: "Con", "head": $$______src_json_jkv("next", $$______src_json_jstr(_nxt_0)), "tail": {$: "Con", "head": $$______src_json_jkv("updatedAt", $$______src_json_jnat(_upd_0)), "tail": {$: "Con", "head": $$______src_json_jkv("newsAt", $$______src_json_jnat(_news_0)), "tail": {$: "Con", "head": $$______src_json_jkv("seenAt", $$______src_json_jnat(_seen_0)), "tail": {$: "Con", "head": $$______src_json_jkv("since", $$______src_json_jnat($$______src_order_since(_mq_0, _upd_0))), "tail": {$: "Con", "head": $$______src_json_jkv("waiting", $$______src_json_jbool($$______src_model_opt_is_some(_mq_0))), "tail": {$: "Nil"}}}}}}}}}}}}};
}

function $enc_card(_c_0, _mj_0, _qs_0, _rest_0) {
  const _key_0 = _c_0["key"];
  const _nm_0 = _c_0["name"];
  const _g_0 = _c_0["group"];
  const _summary_0 = _c_0["summary"];
  const _mq_0 = _c_0["question"];
  if (_mj_0.$ === "Some") {
    const _j_0 = _mj_0["value"];
    const _text_0 = $$______src_json_jobj({$: "Con", "head": $$______src_json_jkv("key", $$______src_json_jstr(_key_0)), "tail": {$: "Con", "head": $$______src_json_jkv("name", $$______src_json_jstr(_nm_0)), "tail": {$: "Con", "head": $$______src_json_jkv("lane", $$______src_json_jstr($$______src_order_name(_g_0))), "tail": {$: "Con", "head": $$______src_json_jkv("summary", $$______src_json_jstr(_summary_0)), "tail": {$: "Con", "head": $$______src_json_jkv("question", $$enc_question(_mq_0)), "tail": $$fields(_j_0, _qs_0)}}}}});
    return {$: "Con", "head": _text_0, "tail": _rest_0};
  } else {
    return _rest_0;
  }
}

function $enc_cards(_cs_0, _jobs_0, _qs_0, _rest_0) {
  if (_cs_0.$ === "Nil") {
    return _rest_0;
  } else {
    const _t_0 = _cs_0["head"];
    const _k_0 = _t_0["key"];
    const __0 = _t_0["name"];
    const __1 = _t_0["group"];
    const __2 = _t_0["summary"];
    const __3 = _t_0["sections"];
    const __4 = _t_0["question"];
    const _t_1 = _cs_0["tail"];
    return $enc_card({$: "CView", "key": _k_0, "name": __0, "group": __1, "summary": __2, "sections": __3, "question": __4}, $$______src_model_get_job(_jobs_0, _k_0), _qs_0, $$enc_cards(_t_1, _jobs_0, _qs_0, _rest_0));
  }
}

function $enc_groups(_gs_0, _jobs_0, _qs_0) {
  if (_gs_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _t_0 = _gs_0["head"];
    const _cs_0 = _t_0["cards"];
    const _t_1 = _gs_0["tail"];
    return $enc_cards(_cs_0, _jobs_0, _qs_0, $$enc_groups(_t_1, _jobs_0, _qs_0));
  }
}

function $groups_of(_view_0) {
  const _groups_0 = _view_0["groups"];
  return _groups_0;
}

function $risk_name(_r_0) {
  if (_r_0.$ === "RlLocal") {
    return "local";
  } else if (_r_0.$ === "RlProtected") {
    return "protected";
  } else {
    return "unknown";
  }
}

function $enc_hold_state(_st_0) {
  if (_st_0.$ === "HNone") {
    return {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr("none")), "tail": {$: "Nil"}};
  } else if (_st_0.$ === "HPending") {
    const _r_at_0 = _st_0["received_at"];
    const _dly_0 = _st_0["delay"];
    return {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr("pending")), "tail": {$: "Con", "head": $$______src_json_jkv("receivedAt", $$______src_json_jnat(_r_at_0)), "tail": {$: "Con", "head": $$______src_json_jkv("delay", $$______src_json_jnat(_dly_0)), "tail": {$: "Nil"}}}};
  } else if (_st_0.$ === "HShown") {
    const _s_at_0 = _st_0["shown_at"];
    const _dly_1 = _st_0["delay"];
    return {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr("shown")), "tail": {$: "Con", "head": $$______src_json_jkv("shownAt", $$______src_json_jnat(_s_at_0)), "tail": {$: "Con", "head": $$______src_json_jkv("delay", $$______src_json_jnat(_dly_1)), "tail": {$: "Nil"}}}};
  } else if (_st_0.$ === "HWithdrawn") {
    return {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr("withdrawn")), "tail": {$: "Nil"}};
  } else {
    const _s_at_1 = _st_0["shown_at"];
    const _dly_2 = _st_0["delay"];
    const _at_0 = _st_0["at"];
    return {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr("effective")), "tail": {$: "Con", "head": $$______src_json_jkv("shownAt", $$______src_json_jnat(_s_at_1)), "tail": {$: "Con", "head": $$______src_json_jkv("delay", $$______src_json_jnat(_dly_2)), "tail": {$: "Con", "head": $$______src_json_jkv("at", $$______src_json_jnat(_at_0)), "tail": {$: "Nil"}}}}};
  }
}

function $enc_holds(_hs_0) {
  if (_hs_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _t_0 = _hs_0["head"];
    const _hid_0 = _t_0["hold_eid"];
    const _op_0 = _t_0["op"];
    const _qid_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _t_1 = _hs_0["tail"];
    const _item_0 = $$______src_json_jobj({$: "Con", "head": $$______src_json_jkv("holdEid", $$______src_json_jstr(_hid_0)), "tail": {$: "Con", "head": $$______src_json_jkv("op", $$______src_json_jstr(_op_0)), "tail": {$: "Con", "head": $$______src_json_jkv("qid", $$______src_json_jnat(_qid_0)), "tail": {$: "Con", "head": $$______src_json_jkv("seal", $$______src_json_jnat(_sl_0)), "tail": {$: "Con", "head": $$______src_json_jkv("cardRev", $$______src_json_jnat(_rev_0)), "tail": {$: "Con", "head": $$______src_json_jkv("contextSha256", $$______src_json_jstr(_ctx_0)), "tail": {$: "Con", "head": $$______src_json_jkv("signText", $$______src_json_jstr(_txt_0)), "tail": $$enc_hold_state(_st_0)}}}}}}});
    return {$: "Con", "head": _item_0, "tail": $$enc_holds(_t_1)};
  }
}

function $board_json(_acc_0) {
  const _ln_0 = _acc_0["line_no"];
  const _bad_0 = _acc_0["bad_lines"];
  const _t_0 = _acc_0["app"];
  const _core_0 = _t_0["core"];
  const _t_1 = _t_0["clock"];
  const _la_0 = _t_1["last_at"];
  const _sl_0 = _t_1["stop_line"];
  const __0 = _t_1["renew_seq"];
  const __1 = _t_1["clock_seq"];
  const _bid_0 = _t_1["board_id"];
  const _pol_0 = _t_1["policy"];
  const _jobs_0 = _t_0["jobs"];
  const _order_0 = _t_0["job_order"];
  const _qs_0 = _t_0["questions"];
  const __2 = _t_0["seen_eids"];
  const __3 = _t_0["eid_qid"];
  const __4 = _t_0["rejections"];
  const _groups_0 = $$groups_of($$______src_board_build_board({$: "AppState", "core": _core_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_0, "renew_seq": __0, "clock_seq": __1, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": __2, "eid_qid": __3, "rejections": __4}));
  return $______src_json_jobj({$: "Con", "head": $$______src_json_jkv("lines", $$______src_json_jnat(_ln_0)), "tail": {$: "Con", "head": $$______src_json_jkv("unreadable", $$______src_json_jnat(_bad_0)), "tail": {$: "Con", "head": $$______src_json_jkv("boardId", $$______src_json_jstr(_bid_0)), "tail": {$: "Con", "head": $$______src_json_jkv("lastAt", $$______src_json_jnat(_la_0)), "tail": {$: "Con", "head": $$______src_json_jkv("stopLine", $$______src_json_jnat(_sl_0)), "tail": {$: "Con", "head": $$______src_json_jkv("sunset", $$______src_json_jnat($$______src_model_core_sunset(_core_0))), "tail": {$: "Con", "head": $$______src_json_jkv("stopped", $$______src_json_jbool($$______src_model_core_stopped(_core_0))), "tail": {$: "Con", "head": $$______src_json_jkv("boardFloor", $$______src_json_jstr($$risk_name($$______src_model_policy_board_floor(_pol_0)))), "tail": {$: "Con", "head": $$______src_json_jkv("holds", $$______src_json_jarr($$enc_holds($$______src_model_policy_holds(_pol_0)))), "tail": {$: "Con", "head": $$______src_json_jkv("signers", $$______src_json_jstr($$______src_model_policy_signers(_pol_0))), "tail": {$: "Con", "head": $$______src_json_jkv("keys", $$______src_json_jstr_list(_order_0)), "tail": {$: "Con", "head": $$______src_json_jkv("jobs", $$______src_json_jarr($$enc_groups(_groups_0, _jobs_0, _qs_0))), "tail": {$: "Nil"}}}}}}}}}}}}});
}

function $cons_event(_mev_0, _rest_0) {
  if (_mev_0.$ === "Some") {
    const _t_0 = _mev_0["value"];
    if (_t_0.$ === "EvJob") {
      const _ts_0 = _t_0["ts"];
      const _k_0 = _t_0["key"];
      const _st_0 = _t_0["state"];
      const _rep_0 = _t_0["report"];
      return {$: "Con", "head": $$______src_json_jobj({$: "Con", "head": $$______src_json_jkv("at", $$______src_json_jnat(_ts_0)), "tail": {$: "Con", "head": $$______src_json_jkv("key", $$______src_json_jstr(_k_0)), "tail": {$: "Con", "head": $$______src_json_jkv("state", $$______src_json_jstr(_st_0)), "tail": {$: "Con", "head": $$______src_json_jkv("report", $$______src_json_jstr(_rep_0)), "tail": {$: "Nil"}}}}}), "tail": _rest_0};
    } else {
      return _rest_0;
    }
  } else {
    return _rest_0;
  }
}

function $enc_events(_lines_0) {
  if (_lines_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _h_0 = _lines_0["head"];
    const _t_0 = _lines_0["tail"];
    return $cons_event($$______src_codec_parse_parse_line_48(_h_0), $$enc_events(_t_0));
  }
}

function $history_json(_text_0) {
  return $______src_json_jarr($$enc_events($$______src_board_split_lines_go(_text_0, "", {$: "Nil"})));
}

function $history_item(_d_0, _ev_0, _rest_0) {
  if (_d_0.$ === "Skip") {
    if (_ev_0.$ === "EvSetup") {
      return _rest_0;
    } else if (_ev_0.$ === "EvClockReset") {
      return _rest_0;
    } else {
      return _rest_0;
    }
  } else {
    if (_ev_0.$ === "EvSetup") {
      const _t_2 = _ev_0["ts"];
      return {$: "Con", "head": $$______src_json_jobj({$: "Con", "head": $$______src_json_jkv("setup", $$______src_json_jnat(_t_2)), "tail": {$: "Nil"}}), "tail": _rest_0};
    } else if (_ev_0.$ === "EvClockReset") {
      const _t_3 = _ev_0["target"];
      return {$: "Con", "head": $$______src_json_jobj({$: "Con", "head": $$______src_json_jkv("reset", $$______src_json_jnat(_t_3)), "tail": {$: "Nil"}}), "tail": _rest_0};
    } else {
      return $cons_event({$: "Some", "value": _ev_0}, _rest_0);
    }
  }
}

function $delta_item(_ev_0, _ix_0, _tail_0) {
  if (_ev_0.$ === "None") {
    return run_tail(_tail_0, _ix_0);
  } else {
    const _event_0 = _ev_0["value"];
    const _id_0 = $$______src_codec_ev_eid(_event_0);
    return $history_item($$______flow_attention_kernel_dispatch($$______src_receipts_recorded(_ix_0, _id_0)), _event_0, _tail_0($$______src_receipts_record(_ix_0, _id_0)));
  }
}

function $delta(_lines_0, _ix_0) {
  if (_lines_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _h_0 = _lines_0["head"];
    const _t_0 = _lines_0["tail"];
    return $delta_item($$______src_codec_parse_parse_line_48(_h_0), _ix_0, run_clo($delta_c0(_t_0)));
  }
}

function $delta_c0(_t_0) {
  return (_x_0) => {
    return $delta(_t_0, _x_0);
  }
}
function $history_delta(_acc_0, _text_0) {
  const _ix_0 = _acc_0["receipts"];
  return $______src_json_jarr($$delta($$______src_board_split_lines_go(_text_0, "", {$: "Nil"}), _ix_0));
}

function $job_line(_eid_0, _key_0, _name_0, _state_0, _asked_0, _report_0, _next_0) {
  return $______src_codec_format_line({$: "EvJob", "ts": 0, "eid": _eid_0, "key": _key_0, "name": _name_0, "state": _state_0, "asked": _asked_0, "report": _report_0, "next_step": _next_0});
}

function $note_line(_eid_0, _key_0, _title_0, _parent_0, _source_0, _body_0) {
  return $______src_codec_format_line({$: "EvOwnerNote", "ts": 0, "eid": _eid_0, "key": _key_0, "title": _title_0, "parent": _parent_0, "source": _source_0, "body": _body_0});
}

function $enc_note(_mev_0) {
  if (_mev_0.$ === "Some") {
    const _t_0 = _mev_0["value"];
    if (_t_0.$ === "EvOwnerNote") {
      const _ts_0 = _t_0["ts"];
      const _eid_0 = _t_0["eid"];
      const _k_0 = _t_0["key"];
      const _ti_0 = _t_0["title"];
      const _par_0 = _t_0["parent"];
      const _src_0 = _t_0["source"];
      const _bd_0 = _t_0["body"];
      return $______src_json_jobj({$: "Con", "head": $$______src_json_jkv("at", $$______src_json_jnat(_ts_0)), "tail": {$: "Con", "head": $$______src_json_jkv("eid", $$______src_json_jstr(_eid_0)), "tail": {$: "Con", "head": $$______src_json_jkv("key", $$______src_json_jstr(_k_0)), "tail": {$: "Con", "head": $$______src_json_jkv("title", $$______src_json_jstr(_ti_0)), "tail": {$: "Con", "head": $$______src_json_jkv("parent", $$______src_json_jstr(_par_0)), "tail": {$: "Con", "head": $$______src_json_jkv("source", $$______src_json_jstr(_src_0)), "tail": {$: "Con", "head": $$______src_json_jkv("body", $$______src_json_jstr(_bd_0)), "tail": {$: "Nil"}}}}}}}});
    } else {
      return "";
    }
  } else {
    return "";
  }
}

function $parse_note_json(_line_0) {
  return $enc_note($$______src_codec_parse_parse_line_48(_line_0));
}

function $seen_line(_eid_0, _key_0, _revision_0) {
  return $______src_delivery_seen_if(_eid_0, _key_0, _revision_0);
}

function $dismiss_line(_eid_0, _qid_0) {
  return $______src_codec_format_line({$: "EvDismiss", "ts": 0, "eid": _eid_0, "qid": _qid_0});
}

function $hold_cancel_line(_eid_0, _hold_eid_0, _reason_0) {
  return $______src_codec_format_line({$: "EvHoldCancel", "ts": 0, "eid": _eid_0, "hold_eid": _hold_eid_0, "reason": _reason_0});
}

function $stop_line(_eid_0) {
  return $______src_codec_format_line({$: "EvStop", "ts": 0, "eid": _eid_0});
}

function $matches_view_str(_given_0, _live_0, _shown_0, _seal_0, _shown_rev_0, _live_rev_0, _shown_ctx_0, _live_ctx_0) {
  return $______src_model_match_view_str(_given_0, _live_0, _live_0, _shown_0, _seal_0, _shown_rev_0, _live_rev_0, _shown_ctx_0, _live_ctx_0);
}

function $answer_line(_eid_0, _qid_0, _seal_0, _choice_0) {
  return $______src_codec_format_line({$: "EvAnswer", "ts": 0, "eid": _eid_0, "qid": _qid_0, "seal": _seal_0, "choice": _choice_0, "signed": false});
}

function $signed_answer_line(_eid_0, _qid_0, _choice_0, _file_0) {
  return $______src_inbox_gate_format_sig_answer(0, _eid_0, _qid_0, _choice_0, _file_0);
}

function $signed_answer_bound_line(_eid_0, _qid_0, _card_rev_0, _expires_0, _choice_0, _file_0) {
  return $______src_inbox_gate_format_sig_answer_bound(0, _eid_0, _qid_0, _card_rev_0, _expires_0, _choice_0, _file_0);
}

function $signed_renew_line(_eid_0, _sunset_0, _file_0) {
  return $______src_inbox_gate_format_sig_renew(0, _eid_0, _sunset_0, _file_0);
}

function $signed_renew_bound_line(_eid_0, _sunset_0, _expires_0, _file_0) {
  return $______src_inbox_gate_format_sig_renew_bound(0, _eid_0, _sunset_0, _expires_0, _file_0);
}

function $signed_resume_bound_line(_eid_0, _stop_line_0, _expires_0, _file_0) {
  return $______src_inbox_gate_format_sig_resume_bound(0, _eid_0, _stop_line_0, _expires_0, _file_0);
}

function $signed_clock_reset_bound_line(_eid_0, _target_0, _expires_0, _file_0) {
  return $______src_inbox_gate_format_sig_clock_reset_bound(0, _eid_0, _target_0, _expires_0, _file_0);
}

function $open_text_view(_bid_0, _mq_0, _jobs_0, _choice_0, _ctx_sha_0, _context_0, _nonce_0, _expires_0) {
  if (_mq_0.$ === "Some") {
    const _t_0 = _mq_0["value"];
    const __0 = _t_0["qid"];
    const __1 = _t_0["item_id"];
    const __2 = _t_0["seal"];
    const __3 = _t_0["eid"];
    const _jk_0 = _t_0["job_key"];
    const __4 = _t_0["kind"];
    const __5 = _t_0["title"];
    const __6 = _t_0["body"];
    const __7 = _t_0["details"];
    const __8 = _t_0["rec"];
    const __9 = _t_0["why"];
    const __10 = _t_0["meanwhile"];
    const __11 = _t_0["cost"];
    const __12 = _t_0["asked_at"];
    const __13 = _t_0["status"];
    return $Bool_pick($$Bool_and($$Bool_not($$String_is_empty(_bid_0)), $$______src_model_q_is_open({$: "QRec", "qid": __0, "item_id": __1, "seal": __2, "eid": __3, "job_key": _jk_0, "kind": __4, "title": __5, "body": __6, "details": __7, "rec": __8, "why": __9, "meanwhile": __10, "cost": __11, "asked_at": __12, "status": __13})), $$______src_sign_text_approval(_bid_0, {$: "QRec", "qid": __0, "item_id": __1, "seal": __2, "eid": __3, "job_key": _jk_0, "kind": __4, "title": __5, "body": __6, "details": __7, "rec": __8, "why": __9, "meanwhile": __10, "cost": __11, "asked_at": __12, "status": __13}, _choice_0, $$______src_sign_text_card_snap_of($$______src_model_get_job(_jobs_0, _jk_0), _ctx_sha_0), _context_0, _nonce_0, _expires_0), "");
  } else {
    return "";
  }
}

function $answer_text(_acc_0, _qid_0, _choice_0) {
  const _t_0 = _acc_0["app"];
  const _t_1 = _t_0["clock"];
  const _bid_0 = _t_1["board_id"];
  const _jobs_0 = _t_0["jobs"];
  const _qs_0 = _t_0["questions"];
  return $open_text_view(_bid_0, $$______src_model_q_find(_qs_0, _qid_0), _jobs_0, _choice_0, "none", "", "", 0);
}

function $answer_text_bound(_acc_0, _qid_0, _choice_0, _ctx_sha_0, _context_0, _nonce_0, _expires_0) {
  const _t_0 = _acc_0["app"];
  const _t_1 = _t_0["clock"];
  const _bid_0 = _t_1["board_id"];
  const _jobs_0 = _t_0["jobs"];
  const _qs_0 = _t_0["questions"];
  return $open_text_view(_bid_0, $$______src_model_q_find(_qs_0, _qid_0), _jobs_0, _choice_0, _ctx_sha_0, _context_0, _nonce_0, _expires_0);
}

function $advance(_seen_0, _top_0, _bottom_0) {
  return $______rules_review_kernel_advance(_seen_0, _top_0, _bottom_0);
}

function $complete(_total_0, _seen_0, _fits_0) {
  return $______rules_review_kernel_complete(_total_0, _seen_0, _fits_0);
}

function $stream_slot(_phone_0, _desktop_0, _mobile_0, _own_0) {
  return $______rules_review_kernel_stream_slot(_phone_0, _desktop_0, _mobile_0, _own_0);
}

function $phone_ready(_socket_0, _port_0) {
  return $______rules_review_kernel_phone_ready(_socket_0, _port_0);
}

function $is_answer(_choice_0, _reply_0, _legacy_0) {
  return $______rules_review_kernel_is_answer(_choice_0, _reply_0, _legacy_0);
}

function $renew_text(_acc_0, _sunset_0) {
  const _t_0 = _acc_0["app"];
  const _core_0 = _t_0["core"];
  const _t_1 = _t_0["clock"];
  const _rseq_0 = _t_1["renew_seq"];
  const _bid_0 = _t_1["board_id"];
  return $Bool_pick($$String_is_empty(_bid_0), "", $$______src_sign_text_sign_text_renew(_bid_0, _rseq_0, $$______src_model_core_sunset(_core_0), _sunset_0, "", 0));
}

function $renew_text_bound(_acc_0, _sunset_0, _nonce_0, _expires_0) {
  const _t_0 = _acc_0["app"];
  const _core_0 = _t_0["core"];
  const _t_1 = _t_0["clock"];
  const _rseq_0 = _t_1["renew_seq"];
  const _bid_0 = _t_1["board_id"];
  return $Bool_pick($$String_is_empty(_bid_0), "", $$______src_sign_text_sign_text_renew(_bid_0, _rseq_0, $$______src_model_core_sunset(_core_0), _sunset_0, _nonce_0, _expires_0));
}

function $resume_text_bound(_acc_0, _nonce_0, _expires_0) {
  const _t_0 = _acc_0["app"];
  const _core_0 = _t_0["core"];
  const _t_1 = _t_0["clock"];
  const _sl_0 = _t_1["stop_line"];
  const _bid_0 = _t_1["board_id"];
  const _ok_0 = $$Bool_and($$Bool_not($$String_is_empty(_bid_0)), $$Bool_and($$______src_model_core_stopped(_core_0), (0 < _sl_0)));
  return $Bool_pick(_ok_0, $$______src_sign_text_sign_text_resume(_bid_0, _sl_0, _nonce_0, _expires_0), "");
}

function $clock_reset_text_bound(_acc_0, _target_0, _nonce_0, _expires_0) {
  const _t_0 = _acc_0["app"];
  const _t_1 = _t_0["clock"];
  const _la_0 = _t_1["last_at"];
  const _cseq_0 = _t_1["clock_seq"];
  const _bid_0 = _t_1["board_id"];
  return $Bool_pick($$String_is_empty(_bid_0), "", $$______src_sign_text_sign_text_clock_reset(_bid_0, _cseq_0, _la_0, _target_0, _nonce_0, _expires_0));
}

function $map_str(_p_0) {
  const _v_0 = _p_0["snd"];
  return _v_0;
}

function $outcome(_acc_0, _eid_0) {
  const _t_0 = _acc_0["app"];
  const _se_0 = _t_0["seen_eids"];
  const _rej_0 = _t_0["rejections"];
  const _x_0 = $$map_str($$Map_get("", _rej_0, _eid_0));
  const _x_1 = $$map_str($$Map_get("", _se_0, _eid_0));
  const _x_2 = ("\t" + _x_0);
  return (_x_1 + _x_2);
}

function $______src_width_visible_text(_s_0) {
  return $______src_width_visible_rev($$String_reverse(_s_0), "");
}

function $______src_width_approval_lines(_s_0) {
  return $______src_width_wrap_document(_s_0, (10485760 ));
}

function $______src_width_wrap_document(_s_0, _width_0) {
  return $______src_display_verified(_s_0, $$______src_width_document_rows($$______src_display_encode(_s_0, ""), (2 > _width_0 ? 2 : _width_0), 0, "| ", "", {$: "Nil"}));
}

function $______src_width_expand_escaped_nl(_s_0) {
  return $______src_width_expand_go(_s_0, "");
}

function $______src_width_is_hidden_char(_c_0) {
  const _x_0 = char_code(_c_0);
  const _x_1 = $$______src_width_is_ctrl(_c_0);
  const _x_2 = $$______src_width_is_invisible_u32(_x_0);
  return $Bool_and($$Bool_not((_x_0 === 10)), $$Bool_and($$Bool_not((_x_0 === 9)), (_x_1 || _x_2)));
}

function $______src_fold_empty_fold() {
  return {$: "FoldAcc", "line_no": 0, "bad_lines": 0, "app": $$______src_model_empty_app(), "receipts": {$: "EmptyIndex"}};
}

function $______src_fold_fold_lines_48($0, $1) {
  for (;;) {
    {
      const _lines_0 = $0;
      const _acc_0 = $1;
      if (_lines_0.$ === "Nil") {
        return _acc_0;
      } else {
        const _h_0 = _lines_0["head"];
        const _t_0 = _lines_0["tail"];
        $0 = _t_0;
        $1 = $$______src_fold_fold_line_48(_acc_0, _h_0);
        continue;
      }
    }
  }
}

function $______src_board_split_lines_go(_s_0, _cur_0, _acc_0) {
  if (_s_0 === "") {
    return $List_reverse(_acc_0);
  } else {
    const _t_0 = _s_0.slice(0, char_len(_s_0));
    const _c_0 = char_code(_t_0);
    const _t_1 = _s_0.slice(char_len(_s_0));
    return $______src_board_split_lines_nl((_c_0 === 10), _c_0, _cur_0, _acc_0, run_clo($______src_board_split_lines_go_c0(_t_1)));
  }
}

function $______src_board_split_lines_go_c0(_t_1) {
  return (_x_0) => {
    return run_clo($______src_board_split_lines_go_c1(_x_0,_t_1));
  }
}
function $______src_board_split_lines_go_c1(_x_0,_t_1) {
  return (_x_1) => {
    return $______src_board_split_lines_go(_t_1, _x_0, _x_1);
  }
}
function $______src_json_jobj(_xs_0) {
  const _x_0 = $$______src_json_join_comma(_xs_0);
  const _x_1 = (_x_0 + "}");
  return ("{" + _x_1);
}

function $______src_json_jkv(_k_0, _v_0) {
  const _x_0 = $$______src_json_jstr(_k_0);
  const _x_1 = (":" + _v_0);
  return (_x_0 + _x_1);
}

function $______src_json_jnat(_n_0) {
  return $______src_escape_show_nat(_n_0);
}

function $______src_json_jstr(_s_0) {
  return ("\"" + $$______src_json_jesc_rev($$String_reverse(_s_0), "\""));
}

function $______src_json_jbool(_b_0) {
  if (_b_0) {
    return "true";
  } else {
    return "false";
  }
}

function $______src_model_q_open_for_job($0, $1) {
  for (;;) {
    {
      const _qs_0 = $0;
      const _key_0 = $1;
      if (_qs_0.$ === "Nil") {
        return {$: "None"};
      } else {
        const _t_0 = _qs_0["head"];
        const _qid_0 = _t_0["qid"];
        const _it_0 = _t_0["item_id"];
        const _sl_0 = _t_0["seal"];
        const _eid_0 = _t_0["eid"];
        const _jk_0 = _t_0["job_key"];
        const _kd_0 = _t_0["kind"];
        const _ti_0 = _t_0["title"];
        const _bd_0 = _t_0["body"];
        const _dt_0 = _t_0["details"];
        const _rc_0 = _t_0["rec"];
        const _wh_0 = _t_0["why"];
        const _mw_0 = _t_0["meanwhile"];
        const _cs_0 = _t_0["cost"];
        const _at_0 = _t_0["asked_at"];
        const _t_1 = _t_0["status"];
        if (_t_1.$ === "QsOpen") {
          const _tail_0 = _qs_0["tail"];
          return $Bool_pick((_jk_0 === _key_0), {$: "Some", "value": {$: "QRec", "qid": _qid_0, "item_id": _it_0, "seal": _sl_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _at_0, "status": {$: "QsOpen"}}}, $$______src_model_q_open_for_job(_tail_0, _key_0));
        } else {
          const _tail_1 = _qs_0["tail"];
          $0 = _tail_1;
          $1 = _key_0;
          continue;
        }
      }
    }
  }
}

function $______src_order_since(_mq_0, _updated_0) {
  if (_mq_0.$ === "Some") {
    const _t_0 = _mq_0["value"];
    const _asked_0 = _t_0["asked_at"];
    return _asked_0;
  } else {
    return _updated_0;
  }
}

function $______src_model_opt_is_some(_m_0) {
  if (_m_0.$ === "Some") {
    return true;
  } else {
    return false;
  }
}

function $______src_order_name(_g_0) {
  if (_g_0.$ === "GrpWaiting") {
    return "waiting";
  } else if (_g_0.$ === "GrpReady") {
    return "ready";
  } else if (_g_0.$ === "GrpWorking") {
    return "working";
  } else if (_g_0.$ === "GrpStopped") {
    return "stopped";
  } else {
    return "done";
  }
}

function $______src_model_get_job(_jobs_0, _key_0) {
  return $______src_model_get_job_p($$Map_has(_jobs_0, _key_0), _key_0);
}

function $______src_board_build_board(_app_0) {
  return $______src_board_view(false, _app_0);
}

function $______src_model_core_sunset(_c_0) {
  const _t_0 = _c_0["policy"];
  const _sun_0 = _t_0["sunset"];
  return _sun_0;
}

function $______src_model_core_stopped(_c_0) {
  const _t_0 = _c_0["policy"];
  const _st_0 = _t_0["stopped"];
  return _st_0;
}

function $______src_model_policy_board_floor(_p_0) {
  const _bf_0 = _p_0["board_floor"];
  return _bf_0;
}

function $______src_json_jarr(_xs_0) {
  const _x_0 = $$______src_json_join_comma(_xs_0);
  const _x_1 = (_x_0 + "]");
  return ("[" + _x_1);
}

function $______src_model_policy_holds(_p_0) {
  const _hs_0 = _p_0["holds"];
  return _hs_0;
}

function $______src_model_policy_signers(_p_0) {
  const _ids_0 = _p_0["signers"];
  return _ids_0;
}

function $______src_json_jstr_list(_xs_0) {
  return $______src_json_jarr($$______src_json_map_jstr(_xs_0));
}

function $______src_codec_parse_parse_line_48(_line_0) {
  return $______src_codec_parse_parse_head48($$______src_scan_field(_line_0));
}

function $______src_codec_ev_eid(_ev_0) {
  if (_ev_0.$ === "EvSetup") {
    const _e_0 = _ev_0["eid"];
    return _e_0;
  } else if (_ev_0.$ === "EvBoardId") {
    const _e_1 = _ev_0["eid"];
    return _e_1;
  } else if (_ev_0.$ === "EvOwnerNote") {
    const _e_2 = _ev_0["eid"];
    return _e_2;
  } else if (_ev_0.$ === "EvJob") {
    const _e_3 = _ev_0["eid"];
    return _e_3;
  } else if (_ev_0.$ === "EvAsk") {
    const _e_4 = _ev_0["eid"];
    return _e_4;
  } else if (_ev_0.$ === "EvReplace") {
    const _e_5 = _ev_0["eid"];
    return _e_5;
  } else if (_ev_0.$ === "EvAnswer") {
    const _e_6 = _ev_0["eid"];
    return _e_6;
  } else if (_ev_0.$ === "EvDismiss") {
    const _e_7 = _ev_0["eid"];
    return _e_7;
  } else if (_ev_0.$ === "EvWithdraw") {
    const _e_8 = _ev_0["eid"];
    return _e_8;
  } else if (_ev_0.$ === "EvSeen") {
    const _e_9 = _ev_0["eid"];
    return _e_9;
  } else if (_ev_0.$ === "EvStop") {
    const _e_10 = _ev_0["eid"];
    return _e_10;
  } else if (_ev_0.$ === "EvResume") {
    const _e_11 = _ev_0["eid"];
    return _e_11;
  } else if (_ev_0.$ === "EvRenew") {
    const _e_12 = _ev_0["eid"];
    return _e_12;
  } else if (_ev_0.$ === "EvClockReset") {
    const _e_13 = _ev_0["eid"];
    return _e_13;
  } else if (_ev_0.$ === "EvReject") {
    const _e_14 = _ev_0["eid"];
    return _e_14;
  } else if (_ev_0.$ === "EvPolicy") {
    const _e_15 = _ev_0["eid"];
    return _e_15;
  } else if (_ev_0.$ === "EvHoldStart") {
    const _e_16 = _ev_0["eid"];
    return _e_16;
  } else if (_ev_0.$ === "EvHoldShown") {
    const _e_17 = _ev_0["eid"];
    return _e_17;
  } else if (_ev_0.$ === "EvHoldCancel") {
    const _e_18 = _ev_0["eid"];
    return _e_18;
  } else {
    const _e_19 = _ev_0["eid"];
    return _e_19;
  }
}

function $______flow_attention_kernel_dispatch(_recorded_0) {
  if (_recorded_0) {
    return {$: "Skip"};
  } else {
    return {$: "Apply"};
  }
}

function $______src_receipts_recorded(_idx_0, _eid_0) {
  return $______src_receipts_has(10, $$______src_fnv_fnv32(_eid_0), _idx_0, _eid_0);
}

function $______src_receipts_record(_idx_0, _eid_0) {
  return $______src_receipts_put(10, $$______src_fnv_fnv32(_eid_0), _idx_0, _eid_0);
}

function $______src_codec_format_line(_ev_0) {
  if (_ev_0.$ === "EvSetup") {
    const _ts_0 = _ev_0["ts"];
    const _eid_0 = _ev_0["eid"];
    const _sun_0 = _ev_0["sunset"];
    return $______src_codec_f_head("setup", _ts_0, _eid_0, $$______src_codec_f_nat(_sun_0, "."));
  } else if (_ev_0.$ === "EvBoardId") {
    const _ts_1 = _ev_0["ts"];
    const _eid_1 = _ev_0["eid"];
    const _bid_0 = _ev_0["board_id"];
    return $______src_codec_f_head("board", _ts_1, _eid_1, $$______src_codec_f_str(_bid_0, "."));
  } else if (_ev_0.$ === "EvOwnerNote") {
    const _ts_2 = _ev_0["ts"];
    const _eid_2 = _ev_0["eid"];
    const _k_0 = _ev_0["key"];
    const _ti_0 = _ev_0["title"];
    const _par_0 = _ev_0["parent"];
    const _src_0 = _ev_0["source"];
    const _bd_0 = _ev_0["body"];
    return $______src_codec_f_head("note", _ts_2, _eid_2, $$______src_codec_f_str(_k_0, $$______src_codec_f_str(_ti_0, $$______src_codec_f_str(_par_0, $$______src_codec_f_str(_src_0, $$______src_codec_f_str(_bd_0, "."))))));
  } else if (_ev_0.$ === "EvJob") {
    const _ts_3 = _ev_0["ts"];
    const _eid_3 = _ev_0["eid"];
    const _k_1 = _ev_0["key"];
    const _nm_0 = _ev_0["name"];
    const _st_0 = _ev_0["state"];
    const _ask_0 = _ev_0["asked"];
    const _rep_0 = _ev_0["report"];
    const _nxt_0 = _ev_0["next_step"];
    return $______src_codec_f_head("job", _ts_3, _eid_3, $$______src_codec_f_str(_k_1, $$______src_codec_f_str(_nm_0, $$______src_codec_f_str(_st_0, $$______src_codec_f_str(_ask_0, $$______src_codec_f_str(_rep_0, $$______src_codec_f_str(_nxt_0, ".")))))));
  } else if (_ev_0.$ === "EvAsk") {
    const _ts_4 = _ev_0["ts"];
    const _eid_4 = _ev_0["eid"];
    const _jk_0 = _ev_0["job_key"];
    const _kd_0 = _ev_0["kind"];
    const _ti_1 = _ev_0["title"];
    const _bd_1 = _ev_0["body"];
    const _dt_0 = _ev_0["details"];
    const _rc_0 = _ev_0["rec"];
    const _wh_0 = _ev_0["why"];
    const _mw_0 = _ev_0["meanwhile"];
    const _cs_0 = _ev_0["cost"];
    return $______src_codec_f_head("ask", _ts_4, _eid_4, $$______src_codec_f_str(_jk_0, $$______src_codec_f_str(_kd_0, $$______src_codec_f_str(_ti_1, $$______src_codec_f_str(_bd_1, $$______src_codec_f_str(_dt_0, $$______src_codec_f_str(_rc_0, $$______src_codec_f_str(_wh_0, $$______src_codec_f_str(_mw_0, $$______src_codec_f_str(_cs_0, "."))))))))));
  } else if (_ev_0.$ === "EvReplace") {
    const _ts_5 = _ev_0["ts"];
    const _eid_5 = _ev_0["eid"];
    const _oq_0 = _ev_0["old_qid"];
    const _kd_1 = _ev_0["kind"];
    const _ti_2 = _ev_0["title"];
    const _bd_2 = _ev_0["body"];
    const _dt_1 = _ev_0["details"];
    const _rc_1 = _ev_0["rec"];
    const _wh_1 = _ev_0["why"];
    const _mw_1 = _ev_0["meanwhile"];
    const _cs_1 = _ev_0["cost"];
    return $______src_codec_f_head("replace", _ts_5, _eid_5, $$______src_codec_f_nat(_oq_0, $$______src_codec_f_str(_kd_1, $$______src_codec_f_str(_ti_2, $$______src_codec_f_str(_bd_2, $$______src_codec_f_str(_dt_1, $$______src_codec_f_str(_rc_1, $$______src_codec_f_str(_wh_1, $$______src_codec_f_str(_mw_1, $$______src_codec_f_str(_cs_1, "."))))))))));
  } else if (_ev_0.$ === "EvAnswer") {
    const _ts_6 = _ev_0["ts"];
    const _eid_6 = _ev_0["eid"];
    const _q_0 = _ev_0["qid"];
    const _sl_0 = _ev_0["seal"];
    const _ch_0 = _ev_0["choice"];
    const _sg_0 = _ev_0["signed"];
    return $______src_codec_f_head("answer", _ts_6, _eid_6, $$______src_codec_f_nat(_q_0, $$______src_codec_f_nat(_sl_0, $$______src_codec_f_str(_ch_0, $$______src_codec_f_bool(_sg_0, ".")))));
  } else if (_ev_0.$ === "EvDismiss") {
    const _ts_7 = _ev_0["ts"];
    const _eid_7 = _ev_0["eid"];
    const _q_1 = _ev_0["qid"];
    return $______src_codec_f_head("dismiss", _ts_7, _eid_7, $$______src_codec_f_nat(_q_1, "."));
  } else if (_ev_0.$ === "EvWithdraw") {
    const _ts_8 = _ev_0["ts"];
    const _eid_8 = _ev_0["eid"];
    const _q_2 = _ev_0["qid"];
    const _r_0 = _ev_0["reason"];
    return $______src_codec_f_head("withdraw", _ts_8, _eid_8, $$______src_codec_f_nat(_q_2, $$______src_codec_f_nat(_r_0, ".")));
  } else if (_ev_0.$ === "EvSeen") {
    const _ts_9 = _ev_0["ts"];
    const _eid_9 = _ev_0["eid"];
    const _jk_1 = _ev_0["job_key"];
    return $______src_codec_f_head("seen", _ts_9, _eid_9, $$______src_codec_f_str(_jk_1, "."));
  } else if (_ev_0.$ === "EvStop") {
    const _ts_10 = _ev_0["ts"];
    const _eid_10 = _ev_0["eid"];
    return $______src_codec_f_head("stop", _ts_10, _eid_10, ".");
  } else if (_ev_0.$ === "EvResume") {
    const _ts_11 = _ev_0["ts"];
    const _eid_11 = _ev_0["eid"];
    return $______src_codec_f_head("resume", _ts_11, _eid_11, ".");
  } else if (_ev_0.$ === "EvRenew") {
    const _ts_12 = _ev_0["ts"];
    const _eid_12 = _ev_0["eid"];
    const _sun_1 = _ev_0["sunset"];
    return $______src_codec_f_head("renew", _ts_12, _eid_12, $$______src_codec_f_nat(_sun_1, "."));
  } else if (_ev_0.$ === "EvClockReset") {
    const _ts_13 = _ev_0["ts"];
    const _eid_13 = _ev_0["eid"];
    const _tgt_0 = _ev_0["target"];
    return $______src_codec_f_head("clock_reset", _ts_13, _eid_13, $$______src_codec_f_nat(_tgt_0, "."));
  } else if (_ev_0.$ === "EvReject") {
    const _ts_14 = _ev_0["ts"];
    const _eid_14 = _ev_0["eid"];
    const _r_1 = _ev_0["reason"];
    return $______src_codec_f_head("reject", _ts_14, _eid_14, $$______src_codec_f_str(_r_1, "."));
  } else if (_ev_0.$ === "EvPolicy") {
    const _ts_15 = _ev_0["ts"];
    const _eid_15 = _ev_0["eid"];
    const _sc_0 = _ev_0["scope"];
    const _k_2 = _ev_0["key"];
    const _lv_0 = _ev_0["level"];
    return $______src_codec_f_head("policy", _ts_15, _eid_15, $$______src_codec_f_str(_sc_0, $$______src_codec_f_str(_k_2, $$______src_codec_f_str(_lv_0, "."))));
  } else if (_ev_0.$ === "EvHoldStart") {
    const _ts_16 = _ev_0["ts"];
    const _eid_16 = _ev_0["eid"];
    const _op_0 = _ev_0["op"];
    const _q_3 = _ev_0["qid"];
    const _sl_1 = _ev_0["seal"];
    const _rev_0 = _ev_0["card_rev"];
    const _ctx_0 = _ev_0["ctx_sha"];
    const _dly_0 = _ev_0["delay"];
    const _txt_0 = _ev_0["sign_text"];
    return $______src_codec_f_head("hold_start", _ts_16, _eid_16, $$______src_codec_f_str(_op_0, $$______src_codec_f_nat(_q_3, $$______src_codec_f_nat(_sl_1, $$______src_codec_f_nat(_rev_0, $$______src_codec_f_str(_ctx_0, $$______src_codec_f_nat(_dly_0, $$______src_codec_f_str(_txt_0, "."))))))));
  } else if (_ev_0.$ === "EvHoldShown") {
    const _ts_17 = _ev_0["ts"];
    const _eid_17 = _ev_0["eid"];
    const _hid_0 = _ev_0["hold_eid"];
    const _tty_0 = _ev_0["has_tty"];
    const _tot_0 = _ev_0["total_lines"];
    const _bot_0 = _ev_0["bottom_shown"];
    return $______src_codec_f_head("hold_shown", _ts_17, _eid_17, $$______src_codec_f_str(_hid_0, $$______src_codec_f_bool(_tty_0, $$______src_codec_f_nat(_tot_0, $$______src_codec_f_nat(_bot_0, ".")))));
  } else if (_ev_0.$ === "EvHoldCancel") {
    const _ts_18 = _ev_0["ts"];
    const _eid_18 = _ev_0["eid"];
    const _hid_1 = _ev_0["hold_eid"];
    const _r_2 = _ev_0["reason"];
    return $______src_codec_f_head("hold_cancel", _ts_18, _eid_18, $$______src_codec_f_str(_hid_1, $$______src_codec_f_str(_r_2, ".")));
  } else {
    const _ts_19 = _ev_0["ts"];
    const _eid_19 = _ev_0["eid"];
    const _hid_2 = _ev_0["hold_eid"];
    return $______src_codec_f_head("hold_commit", _ts_19, _eid_19, $$______src_codec_f_str(_hid_2, "."));
  }
}

function $______src_delivery_seen_if(_eid_0, _key_0, _rev_0) {
  return $______src_codec_f_head("seen_if", _rev_0, _eid_0, $$______src_codec_f_str(_key_0, "."));
}

function $______src_model_match_view_str(_given_0, _asked_0, _current_0, _shown_0, _seal_0, _shown_rev_0, _live_rev_0, _shown_ctx_0, _live_ctx_0) {
  const _x_0 = $$______src_fnv_fnv32(_shown_ctx_0);
  const _x_1 = $$______src_fnv_fnv32(_live_ctx_0);
  return $Bool_and($$______rules_kernel_matches_view(_given_0, _asked_0, _current_0, _shown_0, _seal_0, _shown_rev_0, _live_rev_0, (_x_0 ), (_x_1 )), (_shown_ctx_0 === _live_ctx_0));
}

function $______src_inbox_gate_format_sig_answer(_ts_0, _eid_0, _qid_0, _choice_0, _sig_path_0) {
  return $______src_codec_f_head("sig_answer", _ts_0, _eid_0, $$______src_codec_f_nat(_qid_0, $$______src_codec_f_str(_choice_0, $$______src_codec_f_str(_sig_path_0, "."))));
}

function $______src_inbox_gate_format_sig_answer_bound(_ts_0, _eid_0, _qid_0, _card_rev_0, _expires_0, _choice_0, _sig_path_0) {
  return $______src_codec_f_head("sig_answer_n", _ts_0, _eid_0, $$______src_codec_f_nat(_qid_0, $$______src_codec_f_nat(_card_rev_0, $$______src_codec_f_nat(_expires_0, $$______src_codec_f_str(_choice_0, $$______src_codec_f_str(_sig_path_0, "."))))));
}

function $______src_inbox_gate_format_sig_renew(_ts_0, _eid_0, _sunset_0, _sig_path_0) {
  return $______src_codec_f_head("sig_renew", _ts_0, _eid_0, $$______src_codec_f_nat(_sunset_0, $$______src_codec_f_str(_sig_path_0, ".")));
}

function $______src_inbox_gate_format_sig_renew_bound(_ts_0, _eid_0, _sunset_0, _expires_0, _sig_path_0) {
  return $______src_codec_f_head("sig_renew_n", _ts_0, _eid_0, $$______src_codec_f_nat(_sunset_0, $$______src_codec_f_nat(_expires_0, $$______src_codec_f_str(_sig_path_0, "."))));
}

function $______src_inbox_gate_format_sig_resume_bound(_ts_0, _eid_0, _stop_line_0, _expires_0, _sig_path_0) {
  return $______src_codec_f_head("sig_resume_n", _ts_0, _eid_0, $$______src_codec_f_nat(_stop_line_0, $$______src_codec_f_nat(_expires_0, $$______src_codec_f_str(_sig_path_0, "."))));
}

function $______src_inbox_gate_format_sig_clock_reset_bound(_ts_0, _eid_0, _target_0, _expires_0, _sig_path_0) {
  return $______src_codec_f_head("sig_clock_reset_n", _ts_0, _eid_0, $$______src_codec_f_nat(_target_0, $$______src_codec_f_nat(_expires_0, $$______src_codec_f_str(_sig_path_0, "."))));
}

function $Bool_pick(_c_0, _a_0, _b_0) {
  if (!_c_0) {
    return _b_0;
  } else {
    return _a_0;
  }
}

function $Bool_and(_a_0, _b_0) {
  if (!_a_0) {
    return false;
  } else {
    return _b_0;
  }
}

function $Bool_not(_b_0) {
  if (!_b_0) {
    return true;
  } else {
    return false;
  }
}

function $String_is_empty(_s_0) {
  if (_s_0 === "") {
    return true;
  } else {
    return false;
  }
}

function $______src_model_q_is_open(_q_0) {
  const _t_0 = _q_0["status"];
  if (_t_0.$ === "QsOpen") {
    return true;
  } else {
    return false;
  }
}

function $______src_sign_text_approval(_board_0, _q_0, _choice_0, _card_0, _context_0, _nonce_0, _expires_0) {
  const _f_0 = $$______src_sign_text_fields_view(_board_0, _q_0, _choice_0, _card_0, _nonce_0, _expires_0);
  const _x_0 = $$______src_sign_text_render($$______src_sign_text_values(_f_0), 0);
  const _x_1 = $$______rules_review_kernel_document($$______src_scan_encode(_context_0), ("\n" + _x_0));
  return ("kanban-answer-v4\ncontext: " + _x_1);
}

function $______src_sign_text_card_snap_of(_mj_0, _ctx_sha_0) {
  if (_mj_0.$ === "None") {
    return {$: "CardSnap", "rev": 0, "name": "", "asked": "", "report": "", "next_step": "", "context_sha256": _ctx_sha_0};
  } else {
    const _t_0 = _mj_0["value"];
    const _nm_0 = _t_0["name"];
    const _ask_0 = _t_0["asked"];
    const _rep_0 = _t_0["report"];
    const _nxt_0 = _t_0["next_step"];
    const _rev_0 = _t_0["revision"];
    return {$: "CardSnap", "rev": _rev_0, "name": _nm_0, "asked": _ask_0, "report": _rep_0, "next_step": _nxt_0, "context_sha256": _ctx_sha_0};
  }
}

function $______src_model_q_find(_qs_0, _qid_0) {
  if (_qs_0.$ === "Nil") {
    return {$: "None"};
  } else {
    const _t_0 = _qs_0["head"];
    const _id_0 = _t_0["qid"];
    const _it_0 = _t_0["item_id"];
    const _sl_0 = _t_0["seal"];
    const _eid_0 = _t_0["eid"];
    const _jk_0 = _t_0["job_key"];
    const _kd_0 = _t_0["kind"];
    const _ti_0 = _t_0["title"];
    const _bd_0 = _t_0["body"];
    const _dt_0 = _t_0["details"];
    const _rc_0 = _t_0["rec"];
    const _wh_0 = _t_0["why"];
    const _mw_0 = _t_0["meanwhile"];
    const _cs_0 = _t_0["cost"];
    const _at_0 = _t_0["asked_at"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _qs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_id_0, _qid_0), {$: "Some", "value": {$: "QRec", "qid": _id_0, "item_id": _it_0, "seal": _sl_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _at_0, "status": _st_0}}, $$______src_model_q_find(_tail_0, _qid_0));
  }
}

function $______rules_review_kernel_advance(_seen_0, _top_0, _bottom_0) {
  return $Bool_pick($$Bool_and($$Nat_is_le(_top_0, _seen_0), (_seen_0 < _bottom_0)), _bottom_0, _seen_0);
}

function $______rules_review_kernel_complete(_total_0, _seen_0, _fits_0) {
  return $Bool_and(_fits_0, $$Bool_and((0 < _total_0), $$Nat_is_le(_total_0, _seen_0)));
}

function $______rules_review_kernel_stream_slot(_phone_0, _desktop_count_0, _phone_count_0, _own_0) {
  const _x_0 = $$Bool_pick(_phone_0, _phone_count_0, _desktop_count_0);
  return $Bool_and((_own_0 < 6), (_x_0 < 12));
}

function $______rules_review_kernel_phone_ready(_private_socket_0, _legacy_port_0) {
  return $Bool_and(_private_socket_0, $$Bool_not(_legacy_port_0));
}

function $______rules_review_kernel_is_answer(_choice_0, _reply_0, _legacy_0) {
  const _x_0 = (_reply_0 || _legacy_0);
  return (_choice_0 || _x_0);
}

function $______src_sign_text_sign_text_renew(_board_0, _renew_seq_0, _cur_sunset_0, _new_sunset_0, _nonce_0, _expires_0) {
  const _x_0 = $$______src_escape_show_nat(_expires_0);
  const _x_1 = (_x_0 + "\n");
  const _x_2 = ("expires: " + _x_1);
  const _x_3 = $$______src_scan_encode(_nonce_0);
  const _x_4 = ("\n" + _x_2);
  const _x_5 = (_x_3 + _x_4);
  const _x_6 = ("nonce: " + _x_5);
  const _x_7 = $$______src_escape_show_nat(_new_sunset_0);
  const _x_8 = ("\n" + _x_6);
  const _x_9 = (_x_7 + _x_8);
  const _x_10 = ("new_sunset: " + _x_9);
  const _x_11 = $$______src_escape_show_nat(_cur_sunset_0);
  const _x_12 = ("\n" + _x_10);
  const _x_13 = (_x_11 + _x_12);
  const _x_14 = ("current_sunset: " + _x_13);
  const _x_15 = $$______src_escape_show_nat(_renew_seq_0);
  const _x_16 = ("\n" + _x_14);
  const _x_17 = (_x_15 + _x_16);
  const _x_18 = ("seq: " + _x_17);
  const _x_19 = $$______src_scan_encode(_board_0);
  const _x_20 = ("\n" + _x_18);
  const _x_21 = (_x_19 + _x_20);
  const _x_22 = ("board: " + _x_21);
  return ("kanban-renew-v3\n" + _x_22);
}

function $______src_sign_text_sign_text_resume(_board_0, _stop_line_0, _nonce_0, _expires_0) {
  const _x_0 = $$______src_escape_show_nat(_expires_0);
  const _x_1 = (_x_0 + "\n");
  const _x_2 = ("expires: " + _x_1);
  const _x_3 = $$______src_scan_encode(_nonce_0);
  const _x_4 = ("\n" + _x_2);
  const _x_5 = (_x_3 + _x_4);
  const _x_6 = ("nonce: " + _x_5);
  const _x_7 = $$______src_escape_show_nat(_stop_line_0);
  const _x_8 = ("\n" + _x_6);
  const _x_9 = (_x_7 + _x_8);
  const _x_10 = ("stop_line: " + _x_9);
  const _x_11 = $$______src_scan_encode(_board_0);
  const _x_12 = ("\n" + _x_10);
  const _x_13 = (_x_11 + _x_12);
  const _x_14 = ("board: " + _x_13);
  return ("kanban-resume-v3\n" + _x_14);
}

function $______src_sign_text_sign_text_clock_reset(_board_0, _clock_seq_0, _from_last_at_0, _to_time_0, _nonce_0, _expires_0) {
  const _x_0 = $$______src_escape_show_nat(_expires_0);
  const _x_1 = (_x_0 + "\n");
  const _x_2 = ("expires: " + _x_1);
  const _x_3 = $$______src_scan_encode(_nonce_0);
  const _x_4 = ("\n" + _x_2);
  const _x_5 = (_x_3 + _x_4);
  const _x_6 = ("nonce: " + _x_5);
  const _x_7 = $$______src_escape_show_nat(_to_time_0);
  const _x_8 = ("\n" + _x_6);
  const _x_9 = (_x_7 + _x_8);
  const _x_10 = ("to_time: " + _x_9);
  const _x_11 = $$______src_escape_show_nat(_from_last_at_0);
  const _x_12 = ("\n" + _x_10);
  const _x_13 = (_x_11 + _x_12);
  const _x_14 = ("from_last_at: " + _x_13);
  const _x_15 = $$______src_escape_show_nat(_clock_seq_0);
  const _x_16 = ("\n" + _x_14);
  const _x_17 = (_x_15 + _x_16);
  const _x_18 = ("seq: " + _x_17);
  const _x_19 = $$______src_scan_encode(_board_0);
  const _x_20 = ("\n" + _x_18);
  const _x_21 = (_x_19 + _x_20);
  const _x_22 = ("board: " + _x_21);
  return ("kanban-clock-reset-v3\n" + _x_22);
}

function $Map_get(_d_0, _m_0, _key_0) {
  if (_m_0.$ === "MTip") {
    return {$: "Tuple", "fst": {$: "MTip"}, "snd": _d_0};
  } else if (_m_0.$ === "MLeaf") {
    const _k_0 = _m_0["key"];
    const _v_0 = _m_0["val"];
    return $Map_get_leaf(_d_0, _v_0, _key_0, _k_0);
  } else {
    const _pos_0 = _m_0["pos"];
    const _lo_0 = _m_0["lo"];
    const _hi_0 = _m_0["hi"];
    const _k_1 = _key_0;
    const _cq_0 = $$Nat_div(_pos_0, 33);
    const _rest_0 = $$String_drop(_k_1, _cq_0);
    return $Map_get_go({$: "MNode", "pos": _pos_0, "lo": _lo_0, "hi": _hi_0}, _d_0, _k_1, _rest_0, _cq_0, $$Map_get_bit(_rest_0, $$Nat_mod(_pos_0, 33)));
  }
}

function $______src_width_visible_rev($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return _acc_0;
      } else {
        const _c_0 = _s_0.slice(0, char_len(_s_0));
        const _t_0 = _s_0.slice(char_len(_s_0));
        $0 = _t_0;
        $1 = $$______src_width_visible_step(_c_0, _acc_0, $$______src_width_is_hidden_char(_c_0));
        continue;
      }
    }
  }
}

function $String_reverse(_s_0) {
  return $String_reverse_go(_s_0, "");
}

function $______src_display_verified(_text_0, _rows_0) {
  return $Bool_pick($$______src_display_agrees(_text_0, _rows_0), _rows_0, {$: "Nil"});
}

function $______src_width_document_rows($0, $1, $2, $3, $4, $5) {
  for (;;) {
    {
      const _s_0 = $0;
      const _width_0 = $1;
      const _used_0 = $2;
      const _prefix_0 = $3;
      const _line_0 = $4;
      const _rows_0 = $5;
      if (_s_0 === "") {
        return $List_reverse({$: "Con", "head": $$______src_width_framed(_prefix_0, _line_0), "tail": _rows_0});
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 10) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          $0 = _t_2;
          $1 = _width_0;
          $2 = 0;
          $3 = "| ";
          $4 = "";
          $5 = {$: "Con", "head": $$______src_width_framed(_prefix_0, _line_0), "tail": _rows_0};
          continue;
        } else if ((_t_1 & 1) == 0) {
          const _t_3 = _s_0.slice(char_len(_s_0));
          const _cells_0 = $$Bool_pick((_t_1 < 128), 1, 2);
          const _x_0 = nat_chk(_used_0 + _cells_0);
          const _wrap_0 = (_width_0 < _x_0);
          $0 = _t_3;
          $1 = _width_0;
          $2 = $$Bool_pick(_wrap_0, _cells_0, nat_chk(_used_0 + _cells_0));
          $3 = $$Bool_pick(_wrap_0, "> ", _prefix_0);
          $4 = (char_new(_t_1) + $$Bool_pick(_wrap_0, "", _line_0));
          $5 = $$______src_width_finish_row(_wrap_0, _prefix_0, _line_0, _rows_0);
          continue;
        } else if (_t_1 == 9) {
          const _t_4 = _s_0.slice(char_len(_s_0));
          $0 = _t_4;
          $1 = _width_0;
          $2 = 0;
          $3 = "> ";
          $4 = "";
          $5 = {$: "Con", "head": $$______src_width_framed(_prefix_0, _line_0), "tail": _rows_0};
          continue;
        } else {
          const _t_5 = _s_0.slice(char_len(_s_0));
          const _cells_1 = $$Bool_pick((_t_1 < 128), 1, 2);
          const _x_1 = nat_chk(_used_0 + _cells_1);
          const _wrap_1 = (_width_0 < _x_1);
          $0 = _t_5;
          $1 = _width_0;
          $2 = $$Bool_pick(_wrap_1, _cells_1, nat_chk(_used_0 + _cells_1));
          $3 = $$Bool_pick(_wrap_1, "> ", _prefix_0);
          $4 = (char_new(_t_1) + $$Bool_pick(_wrap_1, "", _line_0));
          $5 = $$______src_width_finish_row(_wrap_1, _prefix_0, _line_0, _rows_0);
          continue;
        }
      }
    }
  }
}

function $______src_display_encode(_s_0, _acc_0) {
  return $______src_display_walk(_s_0, 0, 0, _acc_0);
}

function $______src_width_expand_go($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return $String_reverse(_acc_0);
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 92) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_t_2 !== "") {
            const _t_3 = _t_2.slice(0, char_len(_t_2));
            const _t_4 = char_code(_t_3);
            if (_t_4 == 110) {
              const _t_5 = _t_2.slice(char_len(_t_2));
              $0 = _t_5;
              $1 = ("  \n↵" + _acc_0);
              continue;
            } else if (_t_4 == 92) {
              const _t_6 = _t_2.slice(char_len(_t_2));
              $0 = _t_6;
              $1 = ("\\" + ("\\" + _acc_0));
              continue;
            } else {
              const _t_7 = _t_2.slice(char_len(_t_2));
              $0 = (char_new(_t_4) + _t_7);
              $1 = ("\\" + _acc_0);
              continue;
            }
          } else {
            $0 = _t_2;
            $1 = ("\\" + _acc_0);
            continue;
          }
        } else {
          const _17_0 = _s_0.slice(char_len(_s_0));
          $0 = _17_0;
          $1 = (char_new(_t_1) + _acc_0);
          continue;
        }
      }
    }
  }
}

function $______src_width_is_ctrl(_c_0) {
  const _x_0 = char_code(_c_0);
  const _x_1 = (_x_0 === 127);
  const _x_2 = $$______src_width_in_range(_x_0, 128, 159);
  const _x_3 = (_x_0 < 32);
  const _x_4 = (_x_1 || _x_2);
  return (_x_3 || _x_4);
}

function $______src_width_is_invisible_u32(_x_0) {
  const _x_1 = $$______src_width_extra_format(_x_0);
  const _x_2 = $$______src_width_hidden_spacing(_x_0);
  return (_x_1 || _x_2);
}

function $______src_model_empty_app() {
  const _s0_0 = $$______core_kernel_initial(0, {$: "PairCost", "cash": 0, "model": 0}, 3, (3600000 ), (180000 ));
  return {$: "AppState", "core": _s0_0, "clock": {$: "CMeta", "last_at": 0, "stop_line": 0, "renew_seq": 0, "clock_seq": 0, "board_id": "", "policy": $$______src_model_empty_policy()}, "jobs": $$Map_new(), "job_order": {$: "Nil"}, "questions": {$: "Nil"}, "seen_eids": $$Map_new(), "eid_qid": $$Map_new(), "rejections": $$Map_new()};
}

function $______src_fold_fold_line_48(_acc_0, _line_0) {
  return $______src_fold_fold_parsed(_acc_0, $$______src_codec_parse_parse_line_48(_line_0));
}

function $List_reverse(_xs_0) {
  return $List_reverse_go(_xs_0, {$: "Nil"});
}

function $______src_board_split_lines_nl(_is_nl_0, _c_0, _cur_0, _acc_0, _cont_0) {
  if (_is_nl_0) {
    return run_tail(_cont_0(""), {$: "Con", "head": $$______src_board_finish_line(_cur_0), "tail": _acc_0});
  } else {
    return run_tail(_cont_0((char_new(_c_0) + _cur_0)), _acc_0);
  }
}

function $______src_json_join_comma(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return "";
  } else {
    const _h_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    if (_t_0.$ === "Nil") {
      return _h_0;
    } else {
      const _h2_0 = _t_0["head"];
      const _t_1 = _t_0["tail"];
      const _x_0 = $$______src_json_join_comma({$: "Con", "head": _h2_0, "tail": _t_1});
      const _x_1 = ("," + _x_0);
      return (_h_0 + _x_1);
    }
  }
}

function $______src_escape_show_nat(_n_0) {
  return $______src_escape_show_nat_go(nat_chk(_n_0 + 1), _n_0, "");
}

function $______src_json_jesc_rev($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _out_0 = $1;
      if (_s_0 === "") {
        return _out_0;
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _x_0 = char_code(_t_0);
        const _t_1 = _s_0.slice(char_len(_s_0));
        $0 = _t_1;
        $1 = $$______src_json_jesc_char(_x_0, _out_0);
        continue;
      }
    }
  }
}

function $______src_model_get_job_p(_p_0, _key_0) {
  const _m2_0 = _p_0["fst"];
  const _has_0 = _p_0["snd"];
  return $______src_model_get_job_has(_m2_0, _key_0, _has_0);
}

function $Map_has(_m_0, _key_0) {
  if (_m_0.$ === "MTip") {
    return {$: "Tuple", "fst": {$: "MTip"}, "snd": false};
  } else if (_m_0.$ === "MLeaf") {
    const _k_0 = _m_0["key"];
    const _v_0 = _m_0["val"];
    return $Map_has_leaf(_v_0, _key_0, _k_0);
  } else {
    const _pos_0 = _m_0["pos"];
    const _lo_0 = _m_0["lo"];
    const _hi_0 = _m_0["hi"];
    return $Map_has_go({$: "MNode", "pos": _pos_0, "lo": _lo_0, "hi": _hi_0}, $$Map_bit(_key_0, _pos_0));
  }
}

function $______src_board_view(_en_0, _app_0) {
  const _core_0 = _app_0["core"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _cw_0 = $$______src_board_build_cards(_en_0, _core_0, _qs_0, $$______src_order_lane(_order_0, _jobs_0, _qs_0, {$: "GrpWaiting"}), {$: "GrpWaiting"});
  const _cr_0 = $$______src_board_build_cards(_en_0, _core_0, _qs_0, $$______src_order_lane(_order_0, _jobs_0, _qs_0, {$: "GrpReady"}), {$: "GrpReady"});
  const _cg_0 = $$______src_board_build_cards(_en_0, _core_0, _qs_0, $$______src_order_lane(_order_0, _jobs_0, _qs_0, {$: "GrpWorking"}), {$: "GrpWorking"});
  const _cs_0 = $$______src_board_build_cards(_en_0, _core_0, _qs_0, $$______src_order_lane(_order_0, _jobs_0, _qs_0, {$: "GrpStopped"}), {$: "GrpStopped"});
  const _cd_0 = $$______src_board_build_cards(_en_0, _core_0, _qs_0, $$______src_order_lane(_order_0, _jobs_0, _qs_0, {$: "GrpDone"}), {$: "GrpDone"});
  const _g4_0 = $$______src_board_cons_group_if($$______src_board_cards_empty(_cd_0), {$: "GView", "kind": {$: "GrpDone"}, "label": $$Bool_pick(_en_0, "Done", $$______src_words_w_done()), "empty_note": "", "collapsed": true, "cards": _cd_0}, {$: "Nil"});
  const _g3_0 = $$______src_board_cons_group_if($$______src_board_cards_empty(_cs_0), {$: "GView", "kind": {$: "GrpStopped"}, "label": $$Bool_pick(_en_0, "On hold", $$______src_words_w_stopped()), "empty_note": "", "collapsed": false, "cards": _cs_0}, _g4_0);
  const _g2_0 = $$______src_board_cons_group_if($$______src_board_cards_empty(_cg_0), {$: "GView", "kind": {$: "GrpWorking"}, "label": $$Bool_pick(_en_0, "In progress", $$______src_words_w_working()), "empty_note": "", "collapsed": false, "cards": _cg_0}, _g3_0);
  const _g1_0 = $$______src_board_cons_group_if($$______src_board_cards_empty(_cr_0), {$: "GView", "kind": {$: "GrpReady"}, "label": $$Bool_pick(_en_0, "Ready to review", $$______src_words_w_ready()), "empty_note": "", "collapsed": false, "cards": _cr_0}, _g2_0);
  return {$: "BView", "title": $$______src_profile_title(_en_0), "stopped": $$______src_model_core_stopped(_core_0), "stopped_banner": $$Bool_pick(_en_0, "Stopped. Questions and answers are paused.", $$______src_words_w_stopped_banner()), "nothing_waiting": $$______src_board_cards_empty(_cw_0), "none_waiting_text": $$Bool_pick(_en_0, "No questions right now.", $$______src_words_w_none_waiting()), "groups": {$: "Con", "head": {$: "GView", "kind": {$: "GrpWaiting"}, "label": $$Bool_pick(_en_0, "Needs you", $$______src_words_w_waiting()), "empty_note": $$Bool_pick(_en_0, "No questions right now.", $$______src_words_w_none_waiting()), "collapsed": false, "cards": _cw_0}, "tail": _g1_0}};
}

function $______src_json_map_jstr(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _h_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    return {$: "Con", "head": $$______src_json_jstr(_h_0), "tail": $$______src_json_map_jstr(_t_0)};
  }
}

function $______src_codec_parse_parse_head48(_sp_0) {
  if (_sp_0.$ === "SpNone") {
    return {$: "None"};
  } else {
    const _tag_0 = _sp_0["head"];
    const _s1_0 = _sp_0["rest"];
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s1_0), run_clo($______src_codec_parse_parse_head48_c0(_tag_0)));
  }
}

function $______src_codec_parse_parse_head48_c0(_tag_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_head48_c1(_tag_0,_x_0));
  }
}
function $______src_codec_parse_parse_head48_c1(_tag_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_head48_c2(_tag_0,_x_0)));
  }
}
function $______src_codec_parse_parse_head48_c2(_tag_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_head48_c3(_tag_0,_x_2,_x_0));
  }
}
function $______src_codec_parse_parse_head48_c3(_tag_0,_x_2,_x_0) {
  return (_x_3) => {
    return $______src_codec_parse_parse_body48(_tag_0, _x_0, _x_2, _x_3);
  }
}
function $______src_scan_field(_s_0) {
  return $______src_scan_collect(_s_0, "");
}

function $______src_receipts_has($0, $1, $2, $3) {
  for (;;) {
    {
      const _depth_0 = $0;
      const _h_0 = $1;
      const _idx_0 = $2;
      const _key_0 = $3;
      if (_depth_0 == 0) {
        return $______history_kernel_contains($$______src_receipts_keys(_idx_0), _key_0);
      } else {
        const _p_0 = (_depth_0 - 1);
        $0 = _p_0;
        $1 = ((_h_0 >>> 1) >>> 0);
        $2 = $$______src_receipts_child(_idx_0, $$______src_receipts_bit(_h_0));
        $3 = _key_0;
        continue;
      }
    }
  }
}

function $______src_fnv_fnv32(_s_0) {
  return $______src_fnv_fnv_go(_s_0, 2166136261);
}

function $______src_receipts_put(_depth_0, _h_0, _idx_0, _key_0) {
  if (_depth_0 == 0) {
    return {$: "Bucket", "keys": {$: "Con", "head": _key_0, "tail": $$______src_receipts_keys(_idx_0)}};
  } else {
    const _p_0 = (_depth_0 - 1);
    return $______src_receipts_replace(_idx_0, $$______src_receipts_bit(_h_0), $$______src_receipts_put(_p_0, ((_h_0 >>> 1) >>> 0), $$______src_receipts_child(_idx_0, $$______src_receipts_bit(_h_0)), _key_0));
  }
}

function $______src_codec_f_head(_tag_0, _ts_0, _eid_0, _body_0) {
  const _x_0 = $$______src_codec_tab();
  const _x_1 = $$______src_codec_f_nat(_ts_0, $$______src_codec_f_str(_eid_0, _body_0));
  const _x_2 = (_x_0 + _x_1);
  return (_tag_0 + _x_2);
}

function $______src_codec_f_nat(_n_0, _rest_0) {
  const _x_0 = $$______src_codec_tab();
  const _x_1 = $$______src_escape_show_nat(_n_0);
  const _x_2 = (_x_0 + _rest_0);
  return (_x_1 + _x_2);
}

function $______src_codec_f_str(_s_0, _rest_0) {
  const _x_0 = $$______src_codec_tab();
  const _x_1 = $$______src_scan_encode(_s_0);
  const _x_2 = (_x_0 + _rest_0);
  return (_x_1 + _x_2);
}

function $______src_codec_f_bool(_b_0, _rest_0) {
  const _x_0 = $$______src_codec_tab();
  const _x_1 = $$______src_escape_show_bool(_b_0);
  const _x_2 = (_x_0 + _rest_0);
  return (_x_1 + _x_2);
}

function $______rules_kernel_matches_view(_given_0, _asked_0, _current_0, _shown_0, _seal_0, _shown_rev_0, _live_rev_0, _shown_ctx_0, _live_ctx_0) {
  return $Bool_and($$______rules_kernel_matches(_given_0, _asked_0, _current_0, _shown_0, _seal_0), $$Bool_and($$Nat_is_eq(_shown_rev_0, _live_rev_0), $$Nat_is_eq(_shown_ctx_0, _live_ctx_0)));
}

function $______src_sign_text_fields_view(_board_0, _q_0, _choice_0, _card_0, _nonce_0, _expires_0) {
  const _qid_0 = _q_0["qid"];
  const _seal_0 = _q_0["seal"];
  const _jk_0 = _q_0["job_key"];
  const _kind_0 = _q_0["kind"];
  const _ti_0 = _q_0["title"];
  const _bd_0 = _q_0["body"];
  const _dt_0 = _q_0["details"];
  const _rc_0 = _q_0["rec"];
  const _wh_0 = _q_0["why"];
  const _mw_0 = _q_0["meanwhile"];
  const _cs_0 = _q_0["cost"];
  const _rev_0 = _card_0["rev"];
  const _nm_0 = _card_0["name"];
  const _ask_0 = _card_0["asked"];
  const _rep_0 = _card_0["report"];
  const _nxt_0 = _card_0["next_step"];
  const _ctx_0 = _card_0["context_sha256"];
  return {$: "Fields", "board": _board_0, "qid": _qid_0, "seal": _seal_0, "choice": _choice_0, "job": _jk_0, "kind": _kind_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "recommend": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "card_rev": _rev_0, "card_name": _nm_0, "card_asked": _ask_0, "card_report": _rep_0, "card_next": _nxt_0, "context_sha256": _ctx_0, "nonce": _nonce_0, "expires": _expires_0};
}

function $______rules_review_kernel_document(_context_0, _fields_0) {
  return (_context_0 + _fields_0);
}

function $______src_scan_encode(_s_0) {
  return $______src_scan_encode_rev($$String_reverse(_s_0), "");
}

function $______src_sign_text_render(_xs_0, _i_0) {
  if (_xs_0.$ === "Nil") {
    return "";
  } else {
    const _h_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    const _x_0 = $$______src_sign_text_render(_t_0, nat_chk(_i_0 + 1));
    const _x_1 = $$______src_scan_encode(_h_0);
    const _x_2 = ("\n" + _x_0);
    const _x_3 = $$______src_sign_text_label(_i_0);
    const _x_4 = (_x_1 + _x_2);
    return (_x_3 + _x_4);
  }
}

function $______src_sign_text_values(_f_0) {
  const _bid_0 = _f_0["board"];
  const _qid_0 = _f_0["qid"];
  const _seal_0 = _f_0["seal"];
  const _ch_0 = _f_0["choice"];
  const _jk_0 = _f_0["job"];
  const _kd_0 = _f_0["kind"];
  const _ti_0 = _f_0["title"];
  const _bd_0 = _f_0["body"];
  const _dt_0 = _f_0["details"];
  const _rc_0 = _f_0["recommend"];
  const _wh_0 = _f_0["why"];
  const _mw_0 = _f_0["meanwhile"];
  const _cs_0 = _f_0["cost"];
  const _rev_0 = _f_0["card_rev"];
  const _nm_0 = _f_0["card_name"];
  const _ask_0 = _f_0["card_asked"];
  const _rep_0 = _f_0["card_report"];
  const _nxt_0 = _f_0["card_next"];
  const _ctx_0 = _f_0["context_sha256"];
  const _nc_0 = _f_0["nonce"];
  const _exp_0 = _f_0["expires"];
  return {$: "Con", "head": _bid_0, "tail": {$: "Con", "head": _ch_0, "tail": {$: "Con", "head": $$______src_escape_show_nat(_qid_0), "tail": {$: "Con", "head": $$______src_escape_show_nat(_seal_0), "tail": {$: "Con", "head": _jk_0, "tail": {$: "Con", "head": _kd_0, "tail": {$: "Con", "head": _ti_0, "tail": {$: "Con", "head": _bd_0, "tail": {$: "Con", "head": _dt_0, "tail": {$: "Con", "head": _rc_0, "tail": {$: "Con", "head": _wh_0, "tail": {$: "Con", "head": _mw_0, "tail": {$: "Con", "head": _cs_0, "tail": {$: "Con", "head": $$______src_escape_show_nat(_rev_0), "tail": {$: "Con", "head": _nm_0, "tail": {$: "Con", "head": _ask_0, "tail": {$: "Con", "head": _rep_0, "tail": {$: "Con", "head": _nxt_0, "tail": {$: "Con", "head": _ctx_0, "tail": {$: "Con", "head": _nc_0, "tail": {$: "Con", "head": $$______src_escape_show_nat(_exp_0), "tail": {$: "Nil"}}}}}}}}}}}}}}}}}}}}}};
}

function $Nat_is_eq(_a_0, _b_0) {
  return $Cmp_is_eq(cmp_new(_a_0, _b_0));
}

function $Nat_is_le(_a_0, _b_0) {
  return $Cmp_is_le(cmp_new(_a_0, _b_0));
}

function $Map_get_leaf(_d_0, _v_0, _key_0, _k_0) {
  return $Map_get_leaf_eq(_d_0, _v_0, _k_0, (_key_0 === _k_0));
}

function $Nat_div(_a_0, _b_0) {
  return $Nat_div_go(nat_divmod(_a_0, _b_0));
}

function $String_drop($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _n_0 = $1;
      if (_s_0 === "") {
        return "";
      } else {
        const _h_0 = _s_0.slice(0, char_len(_s_0));
        const _t_0 = _s_0.slice(char_len(_s_0));
        if (_n_0 == 0) {
          return (_h_0 + _t_0);
        } else {
          const _p_0 = (_n_0 - 1);
          $0 = _t_0;
          $1 = _p_0;
          continue;
        }
      }
    }
  }
}

function $Map_get_go(_node_0, _d_0, _key_0, _rest_0, _ci_0, _b_0) {
  if (_node_0.$ === "MNode") {
    const _p_0 = _node_0["pos"];
    const _t_0 = _node_0["lo"];
    if (_t_0.$ === "MTip") {
      const _t_1 = _node_0["hi"];
      if (_t_1.$ === "MTip") {
        if (!_b_0) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}}, "snd": _d_0};
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}}, "snd": _d_0};
        }
      } else if (_t_1.$ === "MLeaf") {
        const _k_0 = _t_1["key"];
        const _v_0 = _t_1["val"];
        if (!_b_0) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MLeaf", "key": _k_0, "val": _v_0}}, "snd": _d_0};
        } else {
          return $Map_hi(_p_0, {$: "MTip"}, $$Map_get_leaf(_d_0, _v_0, _key_0, _k_0));
        }
      } else {
        const _q_0 = _t_1["pos"];
        const _a_0 = _t_1["lo"];
        const _b2_0 = _t_1["hi"];
        if (!_b_0) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MNode", "pos": _q_0, "lo": _a_0, "hi": _b2_0}}, "snd": _d_0};
        } else {
          const _cq_0 = $$Nat_div(_q_0, 33);
          const _r2_0 = $$Map_get_skip((_cq_0 < _ci_0 ? 0 : _cq_0 - _ci_0), _rest_0);
          return $Map_hi(_p_0, {$: "MTip"}, $$Map_get_go({$: "MNode", "pos": _q_0, "lo": _a_0, "hi": _b2_0}, _d_0, _key_0, _r2_0, _cq_0, $$Map_get_bit(_r2_0, $$Nat_mod(_q_0, 33))));
        }
      }
    } else if (_t_0.$ === "MLeaf") {
      const _k_1 = _t_0["key"];
      const _v_1 = _t_0["val"];
      const _t_2 = _node_0["hi"];
      if (_t_2.$ === "MTip") {
        if (!_b_0) {
          return $Map_lo(_p_0, {$: "MTip"}, $$Map_get_leaf(_d_0, _v_1, _key_0, _k_1));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MTip"}}, "snd": _d_0};
        }
      } else if (_t_2.$ === "MLeaf") {
        const _k_2 = _t_2["key"];
        const _v_2 = _t_2["val"];
        if (!_b_0) {
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_2, "val": _v_2}, $$Map_get_leaf(_d_0, _v_1, _key_0, _k_1));
        } else {
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_1, "val": _v_1}, $$Map_get_leaf(_d_0, _v_2, _key_0, _k_2));
        }
      } else {
        const _q_1 = _t_2["pos"];
        const _a_1 = _t_2["lo"];
        const _b2_1 = _t_2["hi"];
        if (!_b_0) {
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_1, "lo": _a_1, "hi": _b2_1}, $$Map_get_leaf(_d_0, _v_1, _key_0, _k_1));
        } else {
          const _cq_1 = $$Nat_div(_q_1, 33);
          const _r2_1 = $$Map_get_skip((_cq_1 < _ci_0 ? 0 : _cq_1 - _ci_0), _rest_0);
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_1, "val": _v_1}, $$Map_get_go({$: "MNode", "pos": _q_1, "lo": _a_1, "hi": _b2_1}, _d_0, _key_0, _r2_1, _cq_1, $$Map_get_bit(_r2_1, $$Nat_mod(_q_1, 33))));
        }
      }
    } else {
      const _q_2 = _t_0["pos"];
      const _a_2 = _t_0["lo"];
      const _b2_2 = _t_0["hi"];
      const _t_3 = _node_0["hi"];
      if (_t_3.$ === "MTip") {
        if (!_b_0) {
          const _cq_2 = $$Nat_div(_q_2, 33);
          const _r2_2 = $$Map_get_skip((_cq_2 < _ci_0 ? 0 : _cq_2 - _ci_0), _rest_0);
          return $Map_lo(_p_0, {$: "MTip"}, $$Map_get_go({$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, _d_0, _key_0, _r2_2, _cq_2, $$Map_get_bit(_r2_2, $$Nat_mod(_q_2, 33))));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, "hi": {$: "MTip"}}, "snd": _d_0};
        }
      } else if (_t_3.$ === "MLeaf") {
        const _k_3 = _t_3["key"];
        const _v_3 = _t_3["val"];
        if (!_b_0) {
          const _cq_3 = $$Nat_div(_q_2, 33);
          const _r2_3 = $$Map_get_skip((_cq_3 < _ci_0 ? 0 : _cq_3 - _ci_0), _rest_0);
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_3, "val": _v_3}, $$Map_get_go({$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, _d_0, _key_0, _r2_3, _cq_3, $$Map_get_bit(_r2_3, $$Nat_mod(_q_2, 33))));
        } else {
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, $$Map_get_leaf(_d_0, _v_3, _key_0, _k_3));
        }
      } else {
        const _q_3 = _t_3["pos"];
        const _a_3 = _t_3["lo"];
        const _b2_3 = _t_3["hi"];
        if (!_b_0) {
          const _cq_4 = $$Nat_div(_q_2, 33);
          const _r2_4 = $$Map_get_skip((_cq_4 < _ci_0 ? 0 : _cq_4 - _ci_0), _rest_0);
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_3, "lo": _a_3, "hi": _b2_3}, $$Map_get_go({$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, _d_0, _key_0, _r2_4, _cq_4, $$Map_get_bit(_r2_4, $$Nat_mod(_q_2, 33))));
        } else {
          const _cq_5 = $$Nat_div(_q_3, 33);
          const _r2_5 = $$Map_get_skip((_cq_5 < _ci_0 ? 0 : _cq_5 - _ci_0), _rest_0);
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_2, "lo": _a_2, "hi": _b2_2}, $$Map_get_go({$: "MNode", "pos": _q_3, "lo": _a_3, "hi": _b2_3}, _d_0, _key_0, _r2_5, _cq_5, $$Map_get_bit(_r2_5, $$Nat_mod(_q_3, 33))));
        }
      }
    }
  } else {
    return {$: "Tuple", "fst": _node_0, "snd": _d_0};
  }
}

function $Map_get_bit(_rest_0, _off_0) {
  if (_rest_0 === "") {
    return false;
  } else {
    const _c_0 = _rest_0.slice(0, char_len(_rest_0));
    return $Pair_snd($$Map_bit_chr(_c_0, _off_0));
  }
}

function $Nat_mod(_a_0, _b_0) {
  return $Nat_mod_go(nat_divmod(_a_0, _b_0));
}

function $______src_width_visible_step(_c_0, _rest_0, _hid_0) {
  if (!_hid_0) {
    return (_c_0 + _rest_0);
  } else {
    return $______src_width_fmt_uplus_char(_c_0, _rest_0);
  }
}

function $String_reverse_go($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return _acc_0;
      } else {
        const _h_0 = _s_0.slice(0, char_len(_s_0));
        const _t_0 = _s_0.slice(char_len(_s_0));
        $0 = _t_0;
        $1 = (_h_0 + _acc_0);
        continue;
      }
    }
  }
}

function $______src_display_agrees(_text_0, _rows_0) {
  const _x_0 = $$______src_display_recover(_rows_0);
  return (_text_0 === _x_0);
}

function $______src_width_framed(_prefix_0, _line_0) {
  const _x_0 = $$String_reverse(("|" + _line_0));
  return (_prefix_0 + _x_0);
}

function $______src_width_finish_row(_wrap_0, _prefix_0, _line_0, _rows_0) {
  if (_wrap_0) {
    return {$: "Con", "head": $$______src_width_framed(_prefix_0, _line_0), "tail": _rows_0};
  } else {
    return _rows_0;
  }
}

function $______src_display_walk($0, $1, $2, $3) {
  for (;;) {
    {
      const _s_0 = $0;
      const _kind_0 = $1;
      const _n_0 = $2;
      const _acc_0 = $3;
      if (_s_0 === "") {
        return $String_reverse($$______src_display_flush(_kind_0, _n_0, _acc_0));
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 32) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_kind_0 == 32) {
            $0 = _t_2;
            $1 = 32;
            $2 = nat_chk(_n_0 + 1);
            $3 = _acc_0;
            continue;
          } else {
            $0 = _t_2;
            $1 = 32;
            $2 = 1;
            $3 = $$______src_display_flush(_kind_0, _n_0, _acc_0);
            continue;
          }
        } else if (_t_1 == 92) {
          const _t_3 = _s_0.slice(char_len(_s_0));
          if (_t_3 !== "") {
            const _t_4 = _t_3.slice(0, char_len(_t_3));
            const _t_5 = char_code(_t_4);
            if (_t_5 == 110) {
              const _t_6 = _t_3.slice(char_len(_t_3));
              if (_kind_0 == 110) {
                $0 = _t_6;
                $1 = 110;
                $2 = nat_chk(_n_0 + 1);
                $3 = _acc_0;
                continue;
              } else {
                $0 = _t_6;
                $1 = 110;
                $2 = 1;
                $3 = $$______src_display_flush(_kind_0, _n_0, _acc_0);
                continue;
              }
            } else if (_t_5 == 92) {
              const _t_7 = _t_3.slice(char_len(_t_3));
              $0 = _t_7;
              $1 = 0;
              $2 = 0;
              $3 = ("\\" + ("\\" + $$______src_display_flush(_kind_0, _n_0, _acc_0)));
              continue;
            } else {
              const _t_8 = _t_3.slice(char_len(_t_3));
              $0 = (char_new(_t_5) + _t_8);
              $1 = 0;
              $2 = 0;
              $3 = $$______src_display_put($$______src_display_plain(92), 92, $$______src_display_flush(_kind_0, _n_0, _acc_0));
              continue;
            }
          } else {
            $0 = _t_3;
            $1 = 0;
            $2 = 0;
            $3 = $$______src_display_put($$______src_display_plain(92), 92, $$______src_display_flush(_kind_0, _n_0, _acc_0));
            continue;
          }
        } else if (_t_1 == 10) {
          const _t_9 = _s_0.slice(char_len(_s_0));
          if (_kind_0 == 10) {
            $0 = _t_9;
            $1 = 10;
            $2 = nat_chk(_n_0 + 1);
            $3 = _acc_0;
            continue;
          } else {
            $0 = _t_9;
            $1 = 10;
            $2 = 1;
            $3 = $$______src_display_flush(_kind_0, _n_0, _acc_0);
            continue;
          }
        } else {
          const _t_10 = _s_0.slice(char_len(_s_0));
          $0 = _t_10;
          $1 = 0;
          $2 = 0;
          $3 = $$______src_display_put($$______src_display_plain(_t_1), _t_1, $$______src_display_flush(_kind_0, _n_0, _acc_0));
          continue;
        }
      }
    }
  }
}

function $______src_width_in_range(_x_0, _lo_0, _hi_0) {
  return $Bool_and((_x_0 >= _lo_0), (_x_0 <= _hi_0));
}

function $______src_width_extra_format(_x_0) {
  const _x_1 = (_x_0 === 1757);
  const _x_2 = (_x_0 === 1807);
  const _x_3 = $$______src_width_in_range(_x_0, 1536, 1541);
  const _x_4 = (_x_1 || _x_2);
  const _a_0 = (_x_3 || _x_4);
  const _x_5 = (_x_0 === 2274);
  const _x_6 = $$______src_width_in_range(_x_0, 65529, 65531);
  const _x_7 = $$______src_width_in_range(_x_0, 2192, 2193);
  const _x_8 = (_x_5 || _x_6);
  const _b_0 = (_x_7 || _x_8);
  const _x_9 = (_x_0 === 69837);
  const _x_10 = $$______src_width_in_range(_x_0, 78896, 78911);
  const _x_11 = (_x_0 === 69821);
  const _x_12 = (_x_9 || _x_10);
  const _c_0 = (_x_11 || _x_12);
  const _x_13 = $$______src_width_in_range(_x_0, 113824, 113827);
  const _x_14 = $$______src_width_in_range(_x_0, 119155, 119162);
  const _d_0 = (_x_13 || _x_14);
  const _x_15 = (_a_0 || _b_0);
  const _x_16 = (_c_0 || _d_0);
  return (_x_15 || _x_16);
}

function $______src_width_hidden_spacing(_x_0) {
  const _x_1 = $$______src_width_in_range(_x_0, 917504, 917631);
  const _x_2 = $$______src_width_in_range(_x_0, 917760, 917999);
  const _x_3 = (_x_0 === 65440);
  const _x_4 = (_x_1 || _x_2);
  const _x_5 = (_x_0 === 65279);
  const _x_6 = (_x_3 || _x_4);
  const _x_7 = $$______src_width_in_range(_x_0, 65024, 65039);
  const _x_8 = (_x_5 || _x_6);
  const _x_9 = (_x_0 === 12644);
  const _x_10 = (_x_7 || _x_8);
  const _x_11 = (_x_0 === 10240);
  const _x_12 = (_x_9 || _x_10);
  const _x_13 = $$______src_width_in_range(_x_0, 8400, 8447);
  const _x_14 = (_x_11 || _x_12);
  const _x_15 = $$______src_width_in_range(_x_0, 8287, 8303);
  const _x_16 = (_x_13 || _x_14);
  const _x_17 = $$______src_width_in_range(_x_0, 8232, 8239);
  const _x_18 = (_x_15 || _x_16);
  const _x_19 = $$______src_width_in_range(_x_0, 8192, 8207);
  const _x_20 = (_x_17 || _x_18);
  const _x_21 = (_x_0 === 6158);
  const _x_22 = (_x_19 || _x_20);
  const _x_23 = $$______src_width_in_range(_x_0, 6068, 6069);
  const _x_24 = (_x_21 || _x_22);
  const _x_25 = (_x_0 === 5760);
  const _x_26 = (_x_23 || _x_24);
  const _x_27 = $$______src_width_in_range(_x_0, 4447, 4448);
  const _x_28 = (_x_25 || _x_26);
  const _x_29 = (_x_0 === 1564);
  const _x_30 = (_x_27 || _x_28);
  const _x_31 = (_x_0 === 847);
  const _x_32 = (_x_29 || _x_30);
  const _x_33 = $$______src_width_in_range(_x_0, 820, 824);
  const _x_34 = (_x_31 || _x_32);
  const _x_35 = (_x_0 === 173);
  const _x_36 = (_x_33 || _x_34);
  const _x_37 = (_x_0 === 160);
  const _x_38 = (_x_35 || _x_36);
  return (_x_37 || _x_38);
}

function $______core_kernel_initial(_sunset_0, _cap_0, _limit_0, _span_0, _ttl_0) {
  return {$: "St", "next": 1, "policy": {$: "Guard", "stopped": true, "sunset": _sunset_0, "devices": {$: "Con", "head": {$: "At", "key": 0, "value": 1}, "tail": {$: "Nil"}}, "frozen": {$: "Nil"}, "rule": {$: "Never"}, "quiet": true, "exception": 0}, "budget": {$: "Account", "cap": _cap_0, "charged": {$: "PairCost", "cash": 0, "model": 0}}, "table": $$______core_kernel_locked(), "floors": {$: "Nil"}, "screen": $$______core_kernel_initial_screen(), "items": {$: "Nil"}, "board": {$: "Nil"}, "checks": {$: "Nil"}, "disputes": {$: "Nil"}, "res": {$: "Nil"}, "alerts": {$: "Window", "limit": _limit_0, "span": _span_0, "edge": 0, "count": 0, "told": {$: "Nil"}}, "fleet": {$: "Watches", "ttl": _ttl_0, "sequences": {$: "Nil"}, "samples": {$: "Nil"}}};
}

function $______src_model_empty_policy() {
  return {$: "Policy", "board_floor": {$: "RlLocal"}, "card_floors": $$Map_new(), "holds": {$: "Nil"}, "signers": "", "bad_lines": 0};
}

function $Map_new() {
  return {$: "MTip"};
}

function $______src_fold_fold_parsed(_acc_0, _parsed_0) {
  const _ln_0 = _acc_0["line_no"];
  const _bad_0 = _acc_0["bad_lines"];
  const _app_0 = _acc_0["app"];
  const _seen_0 = _acc_0["receipts"];
  if (_parsed_0.$ === "None") {
    return {$: "FoldAcc", "line_no": nat_chk(_ln_0 + 1), "bad_lines": nat_chk(_bad_0 + 1), "app": $$______src_fold_record_damage(_app_0, nat_chk(_ln_0 + 1)), "receipts": _seen_0};
  } else {
    const _ev_0 = _parsed_0["value"];
    const _eid_0 = $$______src_codec_ev_eid(_ev_0);
    const _d_0 = $$______flow_attention_kernel_dispatch($$______src_receipts_recorded(_seen_0, _eid_0));
    return {$: "FoldAcc", "line_no": nat_chk(_ln_0 + 1), "bad_lines": _bad_0, "app": $$______src_fold_apply_once(_d_0, _app_0, nat_chk(_ln_0 + 1), _ev_0), "receipts": $$______src_receipts_record(_seen_0, _eid_0)};
  }
}

function $List_reverse_go($0, $1) {
  for (;;) {
    {
      const _xs_0 = $0;
      const _acc_0 = $1;
      if (_xs_0.$ === "Nil") {
        return _acc_0;
      } else {
        const _h_0 = _xs_0["head"];
        const _t_0 = _xs_0["tail"];
        $0 = _t_0;
        $1 = {$: "Con", "head": _h_0, "tail": _acc_0};
        continue;
      }
    }
  }
}

function $______src_board_finish_line(_cur_0) {
  if (_cur_0 !== "") {
    const _t_0 = _cur_0.slice(0, char_len(_cur_0));
    const _t_1 = char_code(_t_0);
    if (_t_1 == 13) {
      const _t_2 = _cur_0.slice(char_len(_cur_0));
      return $String_reverse(_t_2);
    } else {
      const _t_3 = _cur_0.slice(char_len(_cur_0));
      return $String_reverse((char_new(_t_1) + _t_3));
    }
  } else {
    return $String_reverse(_cur_0);
  }
}

function $______src_escape_show_nat_go(_fuel_0, _n_0, _acc_0) {
  if (_fuel_0 == 0) {
    return _acc_0;
  } else {
    const _f_0 = (_fuel_0 - 1);
    return $______src_escape_show_nat_step(nat_divmod(_n_0, 10), _acc_0, run_clo($______src_escape_show_nat_go_c0(_f_0)));
  }
}

function $______src_escape_show_nat_go_c0(_f_0) {
  return (_x_0) => {
    return run_clo($______src_escape_show_nat_go_c1(_x_0,_f_0));
  }
}
function $______src_escape_show_nat_go_c1(_x_0,_f_0) {
  return (_x_1) => {
    return $______src_escape_show_nat_go(_f_0, _x_0, _x_1);
  }
}
function $______src_json_jesc_char(_x_0, _rest_0) {
  return $Bool_pick((_x_0 === 34), ("\\" + ("\"" + _rest_0)), $$Bool_pick((_x_0 === 92), ("\\" + ("\\" + _rest_0)), $$Bool_pick((_x_0 === 10), ("\\" + ("n" + _rest_0)), $$Bool_pick((_x_0 === 13), ("\\" + ("r" + _rest_0)), $$Bool_pick((_x_0 === 9), ("\\" + ("t" + _rest_0)), $$Bool_pick((_x_0 < 32), ("\\" + ("u" + $$______src_json_enc_hex4(_x_0, _rest_0))), (char_new(_x_0) + _rest_0)))))));
}

function $______src_model_get_job_has(_jobs_0, _key_0, _has_0) {
  if (!_has_0) {
    return {$: "None"};
  } else {
    return $______src_model_map_get_val($$Map_get({$: "JobRec", "key": "", "name": "", "state": "", "asked": "", "report": "", "next_step": "", "times": {$: "Times", "updated_at": 0, "news_at": 0, "seen_at": 0, "previous_news_high": 0}, "revision": 0, "seen_revision": 0}, _jobs_0, _key_0));
  }
}

function $Map_has_leaf(_v_0, _key_0, _k_0) {
  return {$: "Tuple", "fst": {$: "MLeaf", "key": _k_0, "val": _v_0}, "snd": (_key_0 === _k_0)};
}

function $Map_has_go(_node_0, _kb_0) {
  if (_node_0.$ === "MNode") {
    const _p_0 = _node_0["pos"];
    const _t_0 = _node_0["lo"];
    if (_t_0.$ === "MTip") {
      const _t_1 = _node_0["hi"];
      if (_t_1.$ === "MTip") {
        const _t_2 = _kb_0["snd"];
        if (!_t_2) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}}, "snd": false};
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}}, "snd": false};
        }
      } else if (_t_1.$ === "MLeaf") {
        const _k_0 = _t_1["key"];
        const _v_0 = _t_1["val"];
        const _key_1 = _kb_0["fst"];
        const _t_3 = _kb_0["snd"];
        if (!_t_3) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MLeaf", "key": _k_0, "val": _v_0}}, "snd": false};
        } else {
          return $Map_hi(_p_0, {$: "MTip"}, $$Map_has_leaf(_v_0, _key_1, _k_0));
        }
      } else {
        const _q_0 = _t_1["pos"];
        const _c_0 = _t_1["lo"];
        const _d_0 = _t_1["hi"];
        const _key_2 = _kb_0["fst"];
        const _t_4 = _kb_0["snd"];
        if (!_t_4) {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MTip"}, "hi": {$: "MNode", "pos": _q_0, "lo": _c_0, "hi": _d_0}}, "snd": false};
        } else {
          return $Map_hi(_p_0, {$: "MTip"}, $$Map_has_go({$: "MNode", "pos": _q_0, "lo": _c_0, "hi": _d_0}, $$Map_bit(_key_2, _q_0)));
        }
      }
    } else if (_t_0.$ === "MLeaf") {
      const _k_1 = _t_0["key"];
      const _v_1 = _t_0["val"];
      const _t_5 = _node_0["hi"];
      if (_t_5.$ === "MTip") {
        const _key_3 = _kb_0["fst"];
        const _t_6 = _kb_0["snd"];
        if (!_t_6) {
          return $Map_lo(_p_0, {$: "MTip"}, $$Map_has_leaf(_v_1, _key_3, _k_1));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MTip"}}, "snd": false};
        }
      } else if (_t_5.$ === "MLeaf") {
        const _k_2 = _t_5["key"];
        const _v_2 = _t_5["val"];
        const _key_4 = _kb_0["fst"];
        const _t_7 = _kb_0["snd"];
        if (!_t_7) {
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_2, "val": _v_2}, $$Map_has_leaf(_v_1, _key_4, _k_1));
        } else {
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_1, "val": _v_1}, $$Map_has_leaf(_v_2, _key_4, _k_2));
        }
      } else {
        const _q_1 = _t_5["pos"];
        const _c_1 = _t_5["lo"];
        const _d_1 = _t_5["hi"];
        const _key_5 = _kb_0["fst"];
        const _t_8 = _kb_0["snd"];
        if (!_t_8) {
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, $$Map_has_leaf(_v_1, _key_5, _k_1));
        } else {
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_1, "val": _v_1}, $$Map_has_go({$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, $$Map_bit(_key_5, _q_1)));
        }
      }
    } else {
      const _q_2 = _t_0["pos"];
      const _c_2 = _t_0["lo"];
      const _d_2 = _t_0["hi"];
      const _t_9 = _node_0["hi"];
      if (_t_9.$ === "MTip") {
        const _key_6 = _kb_0["fst"];
        const _t_10 = _kb_0["snd"];
        if (!_t_10) {
          return $Map_lo(_p_0, {$: "MTip"}, $$Map_has_go({$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_bit(_key_6, _q_2)));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MTip"}}, "snd": false};
        }
      } else if (_t_9.$ === "MLeaf") {
        const _k_3 = _t_9["key"];
        const _v_3 = _t_9["val"];
        const _key_7 = _kb_0["fst"];
        const _t_11 = _kb_0["snd"];
        if (!_t_11) {
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_3, "val": _v_3}, $$Map_has_go({$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_bit(_key_7, _q_2)));
        } else {
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_has_leaf(_v_3, _key_7, _k_3));
        }
      } else {
        const _q_3 = _t_9["pos"];
        const _c_3 = _t_9["lo"];
        const _d_3 = _t_9["hi"];
        const _key_8 = _kb_0["fst"];
        const _t_12 = _kb_0["snd"];
        if (!_t_12) {
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_3, "lo": _c_3, "hi": _d_3}, $$Map_has_go({$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_bit(_key_8, _q_2)));
        } else {
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_has_go({$: "MNode", "pos": _q_3, "lo": _c_3, "hi": _d_3}, $$Map_bit(_key_8, _q_3)));
        }
      }
    }
  } else {
    return {$: "Tuple", "fst": _node_0, "snd": false};
  }
}

function $Map_bit(_key_0, _pos_0) {
  return $Map_bit_at(_key_0, nat_divmod(_pos_0, 33));
}

function $______src_board_build_cards(_en_0, _core_0, _qs_0, _js_0, _g_0) {
  if (_js_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _t_0 = _js_0["head"];
    const _j_0 = _t_0["job"];
    const _t_1 = _js_0["tail"];
    return {$: "Con", "head": $$______src_board_card(_en_0, _core_0, _qs_0, _j_0, _g_0), "tail": $$______src_board_build_cards(_en_0, _core_0, _qs_0, _t_1, _g_0)};
  }
}

function $______src_order_lane(_keys_0, _jobs_0, _qs_0, _group_0) {
  if (_keys_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _k_0 = _keys_0["head"];
    const _t_0 = _keys_0["tail"];
    return $______src_order_consider($$______src_model_get_job(_jobs_0, _k_0), _qs_0, _group_0, $$______src_order_lane(_t_0, _jobs_0, _qs_0, _group_0));
  }
}

function $______src_board_cons_group_if(_empty_0, _g_0, _rest_0) {
  return $Bool_pick(_empty_0, _rest_0, {$: "Con", "head": _g_0, "tail": _rest_0});
}

function $______src_board_cards_empty(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return true;
  } else {
    return false;
  }
}

function $______src_words_w_done() {
  return "做完了";
}

function $______src_words_w_stopped() {
  return "等別人";
}

function $______src_words_w_working() {
  return "在做";
}

function $______src_words_w_ready() {
  return "可以看了";
}

function $______src_profile_title(_en_0) {
  return $______src_profile_app();
}

function $______src_words_w_stopped_banner() {
  return "kanban 停了。新的問題進不來，你的回答也送不出去。";
}

function $______src_words_w_none_waiting() {
  return "現在沒有事情等你。";
}

function $______src_words_w_waiting() {
  return "等你";
}

function $______src_codec_parse_bind_nat(_p_0, _k_0) {
  if (_p_0.$ === "PNone") {
    return {$: "None"};
  } else {
    const _v_0 = _p_0["val"];
    const _r_0 = _p_0["rest"];
    return run_tail(_k_0(_v_0), _r_0);
  }
}

function $______src_codec_pull_nat_48(_s_0) {
  return $______src_codec_pull_nat_sp48($$______src_scan_field(_s_0));
}

function $______src_codec_parse_bind_str(_p_0, _k_0) {
  if (_p_0.$ === "PNone") {
    return {$: "None"};
  } else {
    const _v_0 = _p_0["val"];
    const _r_0 = _p_0["rest"];
    return run_tail(_k_0(_v_0), _r_0);
  }
}

function $______src_codec_pull_str(_s_0) {
  return $______src_codec_pull_str_sp($$______src_scan_field(_s_0));
}

function $______src_codec_parse_parse_body48(_tag_0, _ts_0, _eid_0, _s_0) {
  return $Bool_pick((_tag_0 === "setup"), $$______src_codec_parse_parse_setup48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "board"), $$______src_codec_parse_parse_board_id(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "note"), $$______src_codec_parse_parse_owner_note(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "job"), $$______src_codec_parse_parse_job(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "ask"), $$______src_codec_parse_parse_ask(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "replace"), $$______src_codec_parse_parse_replace48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "answer"), $$______src_codec_parse_parse_answer48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "dismiss"), $$______src_codec_parse_parse_dismiss48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "withdraw"), $$______src_codec_parse_parse_withdraw48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "seen"), $$______src_codec_parse_parse_seen(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "stop"), $$______src_codec_fin_ev(_s_0, {$: "EvStop", "ts": _ts_0, "eid": _eid_0}), $$Bool_pick((_tag_0 === "resume"), $$______src_codec_fin_ev(_s_0, {$: "EvResume", "ts": _ts_0, "eid": _eid_0}), $$Bool_pick((_tag_0 === "renew"), $$______src_codec_parse_parse_renew48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "clock_reset"), $$______src_codec_parse_parse_clock_reset48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "reject"), $$______src_codec_parse_parse_reject(_ts_0, _eid_0, _s_0), $$______src_codec_parse_parse_body_ext48(_tag_0, _ts_0, _eid_0, _s_0))))))))))))))));
}

function $______src_scan_collect(_s_0, _k_0) {
  if (_s_0 === "") {
    return $______src_scan_prepend(_k_0, {$: "SpNone"});
  } else {
    const _t_0 = _s_0.slice(0, char_len(_s_0));
    const _x_0 = char_code(_t_0);
    const _t_1 = _s_0.slice(char_len(_s_0));
    return $______src_scan_split((_x_0 === 9), _k_0, _t_1, run_clo($______src_scan_collect_c0(_t_1,_t_0,_k_0)));
  }
}

function $______src_scan_collect_c0(_t_1,_t_0,_k_0) {
  return (_x_1) => {
    return $______src_scan_collect(_t_1, (_t_0 + _k_0));
  }
}
function $______history_kernel_contains(_xs_0, _key_0) {
  if (_xs_0.$ === "Nil") {
    return false;
  } else {
    const _h_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    const _x_0 = (_h_0 === _key_0);
    const _x_1 = $$______history_kernel_contains(_t_0, _key_0);
    return (_x_0 || _x_1);
  }
}

function $______src_receipts_keys(_idx_0) {
  if (_idx_0.$ === "Bucket") {
    const _xs_0 = _idx_0["keys"];
    return _xs_0;
  } else {
    return {$: "Nil"};
  }
}

function $______src_receipts_child(_idx_0, _side_0) {
  if (_idx_0.$ === "Branch") {
    const _l_0 = _idx_0["left"];
    const __0 = _idx_0["right"];
    if (!_side_0) {
      return _l_0;
    } else {
      return __0;
    }
  } else {
    return {$: "EmptyIndex"};
  }
}

function $______src_receipts_bit(_h_0) {
  const _x_0 = ((_h_0 & 1) >>> 0);
  return (_x_0 !== 0);
}

function $______src_fnv_fnv_go($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _h_0 = $1;
      if (_s_0 === "") {
        return _h_0;
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _c_0 = char_code(_t_0);
        const _t_1 = _s_0.slice(char_len(_s_0));
        $0 = _t_1;
        $1 = $$______src_fnv_fnv_char(_h_0, _c_0, (_c_0 < 128));
        continue;
      }
    }
  }
}

function $______src_receipts_replace(_idx_0, _side_0, _added_0) {
  if (!_side_0) {
    return {$: "Branch", "left": _added_0, "right": $$______src_receipts_child(_idx_0, true)};
  } else {
    return {$: "Branch", "left": $$______src_receipts_child(_idx_0, false), "right": _added_0};
  }
}

function $______src_codec_tab() {
  return "\t";
}

function $______src_escape_show_bool(_b_0) {
  if (_b_0) {
    return "1";
  } else {
    return "0";
  }
}

function $______rules_kernel_matches(_given_0, _asked_0, _current_0, _shown_0, _seal_0) {
  return $Bool_and($$Nat_is_eq(_given_0, _asked_0), $$Bool_and($$Nat_is_eq(_given_0, _current_0), $$Nat_is_eq(_shown_0, _seal_0)));
}

function $______src_scan_encode_rev($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _out_0 = $1;
      if (_s_0 === "") {
        return _out_0;
      } else {
        const _c_0 = _s_0.slice(0, char_len(_s_0));
        const _t_0 = _s_0.slice(char_len(_s_0));
        $0 = _t_0;
        $1 = $$______src_escape_escape_kind($$______src_escape_esc_kind(_c_0), _out_0);
        continue;
      }
    }
  }
}

function $______src_sign_text_label(_i_0) {
  if (_i_0 == 0) {
    return "board: ";
  } else if (_i_0 == 1) {
    return "choice: ";
  } else if (_i_0 == 2) {
    return "question: ";
  } else if (_i_0 == 3) {
    return "seal: ";
  } else if (_i_0 == 4) {
    return "job: ";
  } else if (_i_0 == 5) {
    return "kind: ";
  } else if (_i_0 == 6) {
    return "title: ";
  } else if (_i_0 == 7) {
    return "body: ";
  } else if (_i_0 == 8) {
    return "details: ";
  } else if (_i_0 == 9) {
    return "recommend: ";
  } else if (_i_0 == 10) {
    return "why: ";
  } else if (_i_0 == 11) {
    return "meanwhile: ";
  } else if (_i_0 == 12) {
    return "cost: ";
  } else if (_i_0 == 13) {
    return "card_revision: ";
  } else if (_i_0 == 14) {
    return "card_name: ";
  } else if (_i_0 == 15) {
    return "card_asked: ";
  } else if (_i_0 == 16) {
    return "card_report: ";
  } else if (_i_0 == 17) {
    return "card_next: ";
  } else if (_i_0 == 18) {
    return "context_sha256: ";
  } else if (_i_0 == 19) {
    return "nonce: ";
  } else {
    return "expires: ";
  }
}

function $Cmp_is_eq(_c_0) {
  if (_c_0.$ === "EQ") {
    return true;
  } else {
    return false;
  }
}

function $Cmp_is_le(_c_0) {
  if (_c_0.$ === "GT") {
    return false;
  } else {
    return true;
  }
}

function $Map_get_leaf_eq(_d_0, _v_0, _k_0, _found_0) {
  if (_found_0) {
    return {$: "Tuple", "fst": {$: "MLeaf", "key": _k_0, "val": _v_0}, "snd": _v_0};
  } else {
    return {$: "Tuple", "fst": {$: "MLeaf", "key": _k_0, "val": _v_0}, "snd": _d_0};
  }
}

function $Nat_div_go(_p_0) {
  const _q_0 = _p_0["fst"];
  return _q_0;
}

function $Map_hi(_p2_0, _lo_0, _r0_0) {
  const _hi2_0 = _r0_0["fst"];
  const _r_0 = _r0_0["snd"];
  return {$: "Tuple", "fst": {$: "MNode", "pos": _p2_0, "lo": _lo_0, "hi": _hi2_0}, "snd": _r_0};
}

function $Map_get_skip(_n_0, _s_0) {
  if (_n_0 == 0) {
    return _s_0;
  } else if (_n_0 == 1) {
    if (_s_0 !== "") {
      const _t_0 = _s_0.slice(char_len(_s_0));
      return _t_0;
    } else {
      return $String_drop(_s_0, 1);
    }
  } else {
    return $String_drop(_s_0, _n_0);
  }
}

function $Map_lo(_p2_0, _hi_0, _r0_0) {
  const _lo2_0 = _r0_0["fst"];
  const _r_0 = _r0_0["snd"];
  return {$: "Tuple", "fst": {$: "MNode", "pos": _p2_0, "lo": _lo2_0, "hi": _hi_0}, "snd": _r_0};
}

function $Pair_snd(_p_0) {
  const _b_0 = _p_0["snd"];
  return _b_0;
}

function $Map_bit_chr(_c_0, _off_0) {
  const _x_0 = char_code(_c_0);
  if (_off_0 == 0) {
    return {$: "Tuple", "fst": _c_0, "snd": true};
  } else {
    const _b_0 = (_off_0 - 1);
    return {$: "Tuple", "fst": _c_0, "snd": $$Map_bit_u(_x_0, (31 < _b_0 ? 0 : 31 - _b_0))};
  }
}

function $Nat_mod_go(_p_0) {
  const _r_0 = _p_0["snd"];
  return _r_0;
}

function $______src_width_fmt_uplus_char(_c_0, _rest_0) {
  const _x_0 = char_code(_c_0);
  const _x_1 = (20 >= 32 ? 0 : (_x_0 >>> 20) >>> 0);
  const _d5_0 = $$______src_width_hex_nib(((_x_1 & 15) >>> 0));
  const _x_2 = (16 >= 32 ? 0 : (_x_0 >>> 16) >>> 0);
  const _d4_0 = $$______src_width_hex_nib(((_x_2 & 15) >>> 0));
  const _x_3 = (12 >= 32 ? 0 : (_x_0 >>> 12) >>> 0);
  const _d3_0 = $$______src_width_hex_nib(((_x_3 & 15) >>> 0));
  const _x_4 = (8 >= 32 ? 0 : (_x_0 >>> 8) >>> 0);
  const _d2_0 = $$______src_width_hex_nib(((_x_4 & 15) >>> 0));
  const _x_5 = (4 >= 32 ? 0 : (_x_0 >>> 4) >>> 0);
  const _d1_0 = $$______src_width_hex_nib(((_x_5 & 15) >>> 0));
  const _d0_0 = $$______src_width_hex_nib(((_x_0 & 15) >>> 0));
  const _tail_0 = (_d3_0 + (_d2_0 + (_d1_0 + (_d0_0 + ("]" + _rest_0)))));
  const _hi_0 = $$Bool_pick((65535 < _x_0), $$Bool_pick((1048575 < _x_0), (_d5_0 + (_d4_0 + _tail_0)), (_d4_0 + _tail_0)), _tail_0);
  return ("[" + ("U" + ("+" + _hi_0)));
}

function $______src_display_recover(_rows_0) {
  return $______src_display_decode($$______src_display_unframe(_rows_0, true, ""), 0, 0, "");
}

function $______src_display_flush(_kind_0, _n_0, _acc_0) {
  if (_kind_0 == 32) {
    if (_n_0 == 0) {
      return _acc_0;
    } else if (_n_0 == 1) {
      return (" " + _acc_0);
    } else {
      return $______src_display_token("~s", _n_0, _acc_0);
    }
  } else if (_kind_0 == 10) {
    if (_n_0 == 0) {
      return _acc_0;
    } else if (_n_0 == 1) {
      return ("\n" + _acc_0);
    } else {
      return ("\t" + $$______src_display_token("~b", _n_0, _acc_0));
    }
  } else {
    if (_n_0 == 0) {
      return _acc_0;
    } else {
      const _n_1 = (_n_0 - 0);
      return ("\t" + $$______src_display_token("~n", _n_1, _acc_0));
    }
  }
}

function $______src_display_put(_keep_0, _x_0, _acc_0) {
  if (_keep_0) {
    return (char_new(_x_0) + _acc_0);
  } else {
    const _x_1 = $$______src_escape_show_nat((_x_0 ));
    const _x_2 = (_x_1 + ";");
    const _x_3 = $$String_reverse(("~u" + _x_2));
    return (_x_3 + _acc_0);
  }
}

function $______src_display_plain(_x_0) {
  const _x_1 = $$______src_display_range(_x_0, 94, 123);
  const _x_2 = (_x_0 === 125);
  const _x_3 = (_x_0 === 92);
  const _x_4 = (_x_1 || _x_2);
  const _x_5 = $$______src_display_range(_x_0, 63, 90);
  const _x_6 = (_x_3 || _x_4);
  const _x_7 = $$______src_display_range(_x_0, 32, 61);
  const _x_8 = (_x_5 || _x_6);
  const _ascii_0 = (_x_7 || _x_8);
  const _x_9 = $$______src_display_range(_x_0, 19968, 40959);
  const _x_10 = $$______src_display_range(_x_0, 44032, 55203);
  const _x_11 = $$______src_display_range(_x_0, 13312, 19903);
  const _x_12 = (_x_9 || _x_10);
  const _x_13 = $$______src_display_range(_x_0, 12449, 12538);
  const _x_14 = (_x_11 || _x_12);
  const _x_15 = $$______src_display_range(_x_0, 12353, 12438);
  const _x_16 = (_x_13 || _x_14);
  const _east_0 = (_x_15 || _x_16);
  return (_ascii_0 || _east_0);
}

function $______core_kernel_locked() {
  return {$: "Limits", "sources": {$: "Nil"}, "clearance": {$: "Nil"}, "mail": 0};
}

function $______core_kernel_initial_screen() {
  return {$: "ScreenPol", "owner_sw": {$: "Sw", "pictures": false, "pointer": false, "commands": false, "notifications": false}, "actor_caps": {$: "Caps", "pictures_end": 0, "pointer_end": 0, "commands_end": 0, "notifications_end": 0}, "presence": {$: "OwnerPresenceUnknown"}, "preapproved": {$: "Nil"}, "latches": {$: "Paused", "actor": true, "screen": true}, "vault": {$: "Nil"}};
}

function $______src_fold_record_damage(_app_0, _line_no_0) {
  const _c_0 = _app_0["core"];
  const _t_0 = _app_0["clock"];
  const _la_0 = _t_0["last_at"];
  const _sl_cur_0 = _t_0["stop_line"];
  const _rseq_0 = _t_0["renew_seq"];
  const _cseq_0 = _t_0["clock_seq"];
  const _bid_0 = _t_0["board_id"];
  const _pol_0 = _t_0["policy"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _c2_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Brake", "device": 0, "cut": {$: "Stop"}}));
  const _sl2_0 = $$Bool_pick($$Nat_is_eq(_sl_cur_0, 0), _line_no_0, _sl_cur_0);
  return {$: "AppState", "core": _c2_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl2_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": $$______src_model_inc_bad_lines(_pol_0)}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0};
}

function $______src_fold_apply_once(_d_0, _app_0, _line_0, _ev_0) {
  if (_d_0.$ === "Skip") {
    return _app_0;
  } else {
    return $______src_fold_apply_event(_app_0, _line_0, _ev_0);
  }
}

function $______src_escape_show_nat_step(_qr_0, _acc_0, _rec_0) {
  const _t_0 = _qr_0["fst"];
  if (_t_0 == 0) {
    const _r_0 = _qr_0["snd"];
    return ($$______src_escape_digit_char(_r_0) + _acc_0);
  } else {
    const _r_1 = _qr_0["snd"];
    return run_tail(_rec_0(_t_0), ($$______src_escape_digit_char(_r_1) + _acc_0));
  }
}

function $______src_json_enc_hex4(_x_0, _rest_0) {
  const _x_1 = (12 >= 32 ? 0 : (_x_0 >>> 12) >>> 0);
  const _d3_0 = ((_x_1 & 15) >>> 0);
  const _x_2 = (8 >= 32 ? 0 : (_x_0 >>> 8) >>> 0);
  const _d2_0 = ((_x_2 & 15) >>> 0);
  const _x_3 = (4 >= 32 ? 0 : (_x_0 >>> 4) >>> 0);
  const _d1_0 = ((_x_3 & 15) >>> 0);
  const _d0_0 = ((_x_0 & 15) >>> 0);
  return ($$______src_json_hex_dig(_d3_0) + ($$______src_json_hex_dig(_d2_0) + ($$______src_json_hex_dig(_d1_0) + ($$______src_json_hex_dig(_d0_0) + _rest_0))));
}

function $______src_model_map_get_val(_p_0) {
  const _j_0 = _p_0["snd"];
  return {$: "Some", "value": _j_0};
}

function $Map_bit_at(_key_0, _co_0) {
  const _ci_0 = _co_0["fst"];
  const _off_0 = _co_0["snd"];
  return $Map_bit_go(_key_0, _ci_0, _off_0);
}

function $______src_board_card(_en_0, _core_0, _qs_0, _j_0, _g_0) {
  const _key_0 = _j_0["key"];
  const _nm_0 = _j_0["name"];
  const __0 = _j_0["state"];
  const __1 = _j_0["asked"];
  const __2 = _j_0["report"];
  const __3 = _j_0["next_step"];
  const __4 = _j_0["times"];
  const __5 = _j_0["revision"];
  const __6 = _j_0["seen_revision"];
  return {$: "CView", "key": _key_0, "name": $$______src_board_non_empty(_nm_0, $$Bool_pick(_en_0, "Untitled", $$______src_words_w_unnamed())), "group": _g_0, "summary": $$______src_board_summary(_en_0, _qs_0, {$: "JobRec", "key": _key_0, "name": _nm_0, "state": __0, "asked": __1, "report": __2, "next_step": __3, "times": __4, "revision": __5, "seen_revision": __6}, _g_0), "sections": $$______src_board_sections(_en_0, {$: "JobRec", "key": _key_0, "name": _nm_0, "state": __0, "asked": __1, "report": __2, "next_step": __3, "times": __4, "revision": __5, "seen_revision": __6}), "question": $$______src_board_question(_en_0, _core_0, $$______src_model_q_open_for_job(_qs_0, _key_0))};
}

function $______src_order_consider(_mj_0, _qs_0, _group_0, _rest_0) {
  if (_mj_0.$ === "None") {
    return _rest_0;
  } else {
    const _t_0 = _mj_0["value"];
    const _key_0 = _t_0["key"];
    const __0 = _t_0["name"];
    const __1 = _t_0["state"];
    const __2 = _t_0["asked"];
    const __3 = _t_0["report"];
    const __4 = _t_0["next_step"];
    const _t_1 = _t_0["times"];
    const _updated_0 = _t_1["updated_at"];
    const __5 = _t_1["news_at"];
    const __6 = _t_1["seen_at"];
    const __7 = _t_1["previous_news_high"];
    const __8 = _t_0["revision"];
    const __9 = _t_0["seen_revision"];
    const _asked_0 = $$______src_order_since($$______src_model_q_open_for_job(_qs_0, _key_0), _updated_0);
    const _time_0 = $$Bool_pick($$Nat_is_le(_updated_0, _asked_0), _asked_0, _updated_0);
    return $Bool_pick($$______src_model_group_eq($$______src_order_display_group(_qs_0, {$: "JobRec", "key": _key_0, "name": __0, "state": __1, "asked": __2, "report": __3, "next_step": __4, "times": {$: "Times", "updated_at": _updated_0, "news_at": __5, "seen_at": __6, "previous_news_high": __7}, "revision": __8, "seen_revision": __9}), _group_0), $$______src_order_insert(_rest_0, _time_0, {$: "At", "time": _time_0, "job": {$: "JobRec", "key": _key_0, "name": __0, "state": __1, "asked": __2, "report": __3, "next_step": __4, "times": {$: "Times", "updated_at": _updated_0, "news_at": __5, "seen_at": __6, "previous_news_high": __7}, "revision": __8, "seen_revision": __9}}), _rest_0);
  }
}

function $______src_profile_app() {
  return "rex-kanban";
}

function $______src_codec_pull_nat_sp48(_sp_0) {
  if (_sp_0.$ === "SpNone") {
    return {$: "PNone"};
  } else {
    const _raw_0 = _sp_0["head"];
    const _rest_0 = _sp_0["rest"];
    return $______src_codec_pull_nat_r($$______src_escape_read_nat_48(_raw_0), _rest_0);
  }
}

function $______src_codec_pull_str_sp(_sp_0) {
  if (_sp_0.$ === "SpNone") {
    return {$: "PNone"};
  } else {
    const _raw_0 = _sp_0["head"];
    const _rest_0 = _sp_0["rest"];
    return $______src_codec_pull_str_u($$______src_scan_decode(_raw_0), _rest_0);
  }
}

function $______src_codec_parse_parse_setup48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_setup48_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_setup48_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_setup48_c1(_ts_0,_eid_0,_x_0));
  }
}
function $______src_codec_parse_parse_setup48_c1(_ts_0,_eid_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvSetup", "ts": _ts_0, "eid": _eid_0, "sunset": _x_0});
  }
}
function $______src_codec_parse_parse_board_id(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_board_id_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_board_id_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_board_id_c1(_eid_0,_x_0,_ts_0));
  }
}
function $______src_codec_parse_parse_board_id_c1(_eid_0,_x_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvBoardId", "ts": _ts_0, "eid": _eid_0, "board_id": _x_0});
  }
}
function $______src_codec_parse_parse_owner_note(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_owner_note_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_owner_note_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_owner_note_c1(_ts_0,_eid_0,_x_0));
  }
}
function $______src_codec_parse_parse_owner_note_c1(_ts_0,_eid_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_owner_note_c2(_ts_0,_eid_0,_x_0)));
  }
}
function $______src_codec_parse_parse_owner_note_c2(_ts_0,_eid_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_owner_note_c3(_ts_0,_eid_0,_x_2,_x_0));
  }
}
function $______src_codec_parse_parse_owner_note_c3(_ts_0,_eid_0,_x_2,_x_0) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_owner_note_c4(_ts_0,_eid_0,_x_2,_x_0)));
  }
}
function $______src_codec_parse_parse_owner_note_c4(_ts_0,_eid_0,_x_2,_x_0) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_owner_note_c5(_ts_0,_eid_0,_x_2,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_owner_note_c5(_ts_0,_eid_0,_x_2,_x_0,_x_4) {
  return (_x_5) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_5), run_clo($______src_codec_parse_parse_owner_note_c6(_ts_0,_eid_0,_x_2,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_owner_note_c6(_ts_0,_eid_0,_x_2,_x_0,_x_4) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_owner_note_c7(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_owner_note_c7(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_4) {
  return (_x_7) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_7), run_clo($______src_codec_parse_parse_owner_note_c8(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_owner_note_c8(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_4) {
  return (_x_8) => {
    return run_clo($______src_codec_parse_parse_owner_note_c9(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_8,_x_4));
  }
}
function $______src_codec_parse_parse_owner_note_c9(_ts_0,_x_6,_eid_0,_x_2,_x_0,_x_8,_x_4) {
  return (_x_9) => {
    return $______src_codec_fin_ev(_x_9, {$: "EvOwnerNote", "ts": _ts_0, "eid": _eid_0, "key": _x_0, "title": _x_2, "parent": _x_4, "source": _x_6, "body": _x_8});
  }
}
function $______src_codec_parse_parse_job(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_job_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_job_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_job_c1(_eid_0,_x_0,_ts_0));
  }
}
function $______src_codec_parse_parse_job_c1(_eid_0,_x_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_job_c2(_eid_0,_x_0,_ts_0)));
  }
}
function $______src_codec_parse_parse_job_c2(_eid_0,_x_0,_ts_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_job_c3(_eid_0,_x_0,_ts_0,_x_2));
  }
}
function $______src_codec_parse_parse_job_c3(_eid_0,_x_0,_ts_0,_x_2) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_job_c4(_eid_0,_x_0,_ts_0,_x_2)));
  }
}
function $______src_codec_parse_parse_job_c4(_eid_0,_x_0,_ts_0,_x_2) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_job_c5(_eid_0,_x_4,_x_0,_ts_0,_x_2));
  }
}
function $______src_codec_parse_parse_job_c5(_eid_0,_x_4,_x_0,_ts_0,_x_2) {
  return (_x_5) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_5), run_clo($______src_codec_parse_parse_job_c6(_eid_0,_x_4,_x_0,_ts_0,_x_2)));
  }
}
function $______src_codec_parse_parse_job_c6(_eid_0,_x_4,_x_0,_ts_0,_x_2) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_job_c7(_eid_0,_x_4,_x_0,_x_6,_ts_0,_x_2));
  }
}
function $______src_codec_parse_parse_job_c7(_eid_0,_x_4,_x_0,_x_6,_ts_0,_x_2) {
  return (_x_7) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_7), run_clo($______src_codec_parse_parse_job_c8(_eid_0,_x_4,_x_0,_x_6,_ts_0,_x_2)));
  }
}
function $______src_codec_parse_parse_job_c8(_eid_0,_x_4,_x_0,_x_6,_ts_0,_x_2) {
  return (_x_8) => {
    return run_clo($______src_codec_parse_parse_job_c9(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_2));
  }
}
function $______src_codec_parse_parse_job_c9(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_2) {
  return (_x_9) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_9), run_clo($______src_codec_parse_parse_job_c10(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_2)));
  }
}
function $______src_codec_parse_parse_job_c10(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_2) {
  return (_x_10) => {
    return run_clo($______src_codec_parse_parse_job_c11(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_10,_x_2));
  }
}
function $______src_codec_parse_parse_job_c11(_eid_0,_x_4,_x_8,_x_0,_x_6,_ts_0,_x_10,_x_2) {
  return (_x_11) => {
    return $______src_codec_fin_ev(_x_11, {$: "EvJob", "ts": _ts_0, "eid": _eid_0, "key": _x_0, "name": _x_2, "state": _x_4, "asked": _x_6, "report": _x_8, "next_step": _x_10});
  }
}
function $______src_codec_parse_parse_ask(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_ask_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_ask_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_ask_c1(_ts_0,_x_0,_eid_0));
  }
}
function $______src_codec_parse_parse_ask_c1(_ts_0,_x_0,_eid_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_ask_c2(_ts_0,_x_0,_eid_0)));
  }
}
function $______src_codec_parse_parse_ask_c2(_ts_0,_x_0,_eid_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_ask_c3(_ts_0,_x_0,_x_2,_eid_0));
  }
}
function $______src_codec_parse_parse_ask_c3(_ts_0,_x_0,_x_2,_eid_0) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_ask_c4(_ts_0,_x_0,_x_2,_eid_0)));
  }
}
function $______src_codec_parse_parse_ask_c4(_ts_0,_x_0,_x_2,_eid_0) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_ask_c5(_ts_0,_x_0,_x_4,_x_2,_eid_0));
  }
}
function $______src_codec_parse_parse_ask_c5(_ts_0,_x_0,_x_4,_x_2,_eid_0) {
  return (_x_5) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_5), run_clo($______src_codec_parse_parse_ask_c6(_ts_0,_x_0,_x_4,_x_2,_eid_0)));
  }
}
function $______src_codec_parse_parse_ask_c6(_ts_0,_x_0,_x_4,_x_2,_eid_0) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_ask_c7(_ts_0,_x_0,_x_4,_x_2,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c7(_ts_0,_x_0,_x_4,_x_2,_eid_0,_x_6) {
  return (_x_7) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_7), run_clo($______src_codec_parse_parse_ask_c8(_ts_0,_x_0,_x_4,_x_2,_eid_0,_x_6)));
  }
}
function $______src_codec_parse_parse_ask_c8(_ts_0,_x_0,_x_4,_x_2,_eid_0,_x_6) {
  return (_x_8) => {
    return run_clo($______src_codec_parse_parse_ask_c9(_ts_0,_x_8,_x_0,_x_4,_x_2,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c9(_ts_0,_x_8,_x_0,_x_4,_x_2,_eid_0,_x_6) {
  return (_x_9) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_9), run_clo($______src_codec_parse_parse_ask_c10(_ts_0,_x_8,_x_0,_x_4,_x_2,_eid_0,_x_6)));
  }
}
function $______src_codec_parse_parse_ask_c10(_ts_0,_x_8,_x_0,_x_4,_x_2,_eid_0,_x_6) {
  return (_x_10) => {
    return run_clo($______src_codec_parse_parse_ask_c11(_ts_0,_x_8,_x_0,_x_4,_x_10,_x_2,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c11(_ts_0,_x_8,_x_0,_x_4,_x_10,_x_2,_eid_0,_x_6) {
  return (_x_11) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_11), run_clo($______src_codec_parse_parse_ask_c12(_ts_0,_x_8,_x_0,_x_4,_x_10,_x_2,_eid_0,_x_6)));
  }
}
function $______src_codec_parse_parse_ask_c12(_ts_0,_x_8,_x_0,_x_4,_x_10,_x_2,_eid_0,_x_6) {
  return (_x_12) => {
    return run_clo($______src_codec_parse_parse_ask_c13(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c13(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_eid_0,_x_6) {
  return (_x_13) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_13), run_clo($______src_codec_parse_parse_ask_c14(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_eid_0,_x_6)));
  }
}
function $______src_codec_parse_parse_ask_c14(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_eid_0,_x_6) {
  return (_x_14) => {
    return run_clo($______src_codec_parse_parse_ask_c15(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c15(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6) {
  return (_x_15) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_15), run_clo($______src_codec_parse_parse_ask_c16(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6)));
  }
}
function $______src_codec_parse_parse_ask_c16(_ts_0,_x_8,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6) {
  return (_x_16) => {
    return run_clo($______src_codec_parse_parse_ask_c17(_ts_0,_x_8,_x_16,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6));
  }
}
function $______src_codec_parse_parse_ask_c17(_ts_0,_x_8,_x_16,_x_0,_x_12,_x_4,_x_10,_x_2,_x_14,_eid_0,_x_6) {
  return (_x_17) => {
    return $______src_codec_fin_ev(_x_17, {$: "EvAsk", "ts": _ts_0, "eid": _eid_0, "job_key": _x_0, "kind": _x_2, "title": _x_4, "body": _x_6, "details": _x_8, "rec": _x_10, "why": _x_12, "meanwhile": _x_14, "cost": _x_16});
  }
}
function $______src_codec_parse_parse_replace48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_replace48_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_replace48_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_replace48_c1(_eid_0,_ts_0,_x_0));
  }
}
function $______src_codec_parse_parse_replace48_c1(_eid_0,_ts_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_replace48_c2(_eid_0,_ts_0,_x_0)));
  }
}
function $______src_codec_parse_parse_replace48_c2(_eid_0,_ts_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_replace48_c3(_eid_0,_ts_0,_x_2,_x_0));
  }
}
function $______src_codec_parse_parse_replace48_c3(_eid_0,_ts_0,_x_2,_x_0) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_replace48_c4(_eid_0,_ts_0,_x_2,_x_0)));
  }
}
function $______src_codec_parse_parse_replace48_c4(_eid_0,_ts_0,_x_2,_x_0) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_replace48_c5(_eid_0,_ts_0,_x_2,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c5(_eid_0,_ts_0,_x_2,_x_0,_x_4) {
  return (_x_5) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_5), run_clo($______src_codec_parse_parse_replace48_c6(_eid_0,_ts_0,_x_2,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c6(_eid_0,_ts_0,_x_2,_x_0,_x_4) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_replace48_c7(_eid_0,_ts_0,_x_6,_x_2,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c7(_eid_0,_ts_0,_x_6,_x_2,_x_0,_x_4) {
  return (_x_7) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_7), run_clo($______src_codec_parse_parse_replace48_c8(_eid_0,_ts_0,_x_6,_x_2,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c8(_eid_0,_ts_0,_x_6,_x_2,_x_0,_x_4) {
  return (_x_8) => {
    return run_clo($______src_codec_parse_parse_replace48_c9(_eid_0,_ts_0,_x_6,_x_2,_x_8,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c9(_eid_0,_ts_0,_x_6,_x_2,_x_8,_x_0,_x_4) {
  return (_x_9) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_9), run_clo($______src_codec_parse_parse_replace48_c10(_eid_0,_ts_0,_x_6,_x_2,_x_8,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c10(_eid_0,_ts_0,_x_6,_x_2,_x_8,_x_0,_x_4) {
  return (_x_10) => {
    return run_clo($______src_codec_parse_parse_replace48_c11(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c11(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_4) {
  return (_x_11) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_11), run_clo($______src_codec_parse_parse_replace48_c12(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c12(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_4) {
  return (_x_12) => {
    return run_clo($______src_codec_parse_parse_replace48_c13(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c13(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4) {
  return (_x_13) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_13), run_clo($______src_codec_parse_parse_replace48_c14(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c14(_eid_0,_ts_0,_x_6,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4) {
  return (_x_14) => {
    return run_clo($______src_codec_parse_parse_replace48_c15(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c15(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4) {
  return (_x_15) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_15), run_clo($______src_codec_parse_parse_replace48_c16(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4)));
  }
}
function $______src_codec_parse_parse_replace48_c16(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_12,_x_4) {
  return (_x_16) => {
    return run_clo($______src_codec_parse_parse_replace48_c17(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_16,_x_12,_x_4));
  }
}
function $______src_codec_parse_parse_replace48_c17(_eid_0,_ts_0,_x_6,_x_14,_x_10,_x_2,_x_8,_x_0,_x_16,_x_12,_x_4) {
  return (_x_17) => {
    return $______src_codec_fin_ev(_x_17, {$: "EvReplace", "ts": _ts_0, "eid": _eid_0, "old_qid": _x_0, "kind": _x_2, "title": _x_4, "body": _x_6, "details": _x_8, "rec": _x_10, "why": _x_12, "meanwhile": _x_14, "cost": _x_16});
  }
}
function $______src_codec_parse_parse_answer48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_answer48_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_answer48_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_answer48_c1(_ts_0,_eid_0,_x_0));
  }
}
function $______src_codec_parse_parse_answer48_c1(_ts_0,_eid_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_1), run_clo($______src_codec_parse_parse_answer48_c2(_ts_0,_eid_0,_x_0)));
  }
}
function $______src_codec_parse_parse_answer48_c2(_ts_0,_eid_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_answer48_c3(_ts_0,_eid_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_answer48_c3(_ts_0,_eid_0,_x_0,_x_2) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_answer48_c4(_ts_0,_eid_0,_x_0,_x_2)));
  }
}
function $______src_codec_parse_parse_answer48_c4(_ts_0,_eid_0,_x_0,_x_2) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_answer48_c5(_ts_0,_x_4,_eid_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_answer48_c5(_ts_0,_x_4,_eid_0,_x_0,_x_2) {
  return (_x_5) => {
    return $______src_codec_parse_bind_bool($$______src_codec_pull_bool(_x_5), run_clo($______src_codec_parse_parse_answer48_c6(_ts_0,_x_4,_eid_0,_x_0,_x_2)));
  }
}
function $______src_codec_parse_parse_answer48_c6(_ts_0,_x_4,_eid_0,_x_0,_x_2) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_answer48_c7(_x_6,_ts_0,_x_4,_eid_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_answer48_c7(_x_6,_ts_0,_x_4,_eid_0,_x_0,_x_2) {
  return (_x_7) => {
    return $______src_codec_fin_ev(_x_7, {$: "EvAnswer", "ts": _ts_0, "eid": _eid_0, "qid": _x_0, "seal": _x_2, "choice": _x_4, "signed": _x_6});
  }
}
function $______src_codec_parse_parse_dismiss48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_dismiss48_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_dismiss48_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_dismiss48_c1(_eid_0,_x_0,_ts_0));
  }
}
function $______src_codec_parse_parse_dismiss48_c1(_eid_0,_x_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvDismiss", "ts": _ts_0, "eid": _eid_0, "qid": _x_0});
  }
}
function $______src_codec_parse_parse_withdraw48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_withdraw48_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_withdraw48_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_withdraw48_c1(_x_0,_ts_0,_eid_0));
  }
}
function $______src_codec_parse_parse_withdraw48_c1(_x_0,_ts_0,_eid_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_1), run_clo($______src_codec_parse_parse_withdraw48_c2(_x_0,_ts_0,_eid_0)));
  }
}
function $______src_codec_parse_parse_withdraw48_c2(_x_0,_ts_0,_eid_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_withdraw48_c3(_x_0,_ts_0,_x_2,_eid_0));
  }
}
function $______src_codec_parse_parse_withdraw48_c3(_x_0,_ts_0,_x_2,_eid_0) {
  return (_x_3) => {
    return $______src_codec_fin_ev(_x_3, {$: "EvWithdraw", "ts": _ts_0, "eid": _eid_0, "qid": _x_0, "reason": _x_2});
  }
}
function $______src_codec_parse_parse_seen(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_seen_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_seen_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_seen_c1(_x_0,_eid_0,_ts_0));
  }
}
function $______src_codec_parse_parse_seen_c1(_x_0,_eid_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvSeen", "ts": _ts_0, "eid": _eid_0, "job_key": _x_0});
  }
}
function $______src_codec_fin_ev(_rest_0, _ev_0) {
  return $Bool_pick((_rest_0 === "."), {$: "Some", "value": _ev_0}, {$: "None"});
}

function $______src_codec_parse_parse_renew48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_renew48_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_renew48_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_renew48_c1(_ts_0,_x_0,_eid_0));
  }
}
function $______src_codec_parse_parse_renew48_c1(_ts_0,_x_0,_eid_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvRenew", "ts": _ts_0, "eid": _eid_0, "sunset": _x_0});
  }
}
function $______src_codec_parse_parse_clock_reset48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_s_0), run_clo($______src_codec_parse_parse_clock_reset48_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_clock_reset48_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_clock_reset48_c1(_x_0,_eid_0,_ts_0));
  }
}
function $______src_codec_parse_parse_clock_reset48_c1(_x_0,_eid_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvClockReset", "ts": _ts_0, "eid": _eid_0, "target": _x_0});
  }
}
function $______src_codec_parse_parse_reject(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_reject_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_reject_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_reject_c1(_ts_0,_x_0,_eid_0));
  }
}
function $______src_codec_parse_parse_reject_c1(_ts_0,_x_0,_eid_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvReject", "ts": _ts_0, "eid": _eid_0, "reason": _x_0});
  }
}
function $______src_codec_parse_parse_body_ext48(_tag_0, _ts_0, _eid_0, _s_0) {
  return $Bool_pick((_tag_0 === "policy"), $$______src_codec_parse_parse_policy(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "hold_start"), $$______src_codec_parse_parse_hold_start48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "hold_shown"), $$______src_codec_parse_parse_hold_shown48(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "hold_cancel"), $$______src_codec_parse_parse_hold_cancel(_ts_0, _eid_0, _s_0), $$Bool_pick((_tag_0 === "hold_commit"), $$______src_codec_parse_parse_hold_commit(_ts_0, _eid_0, _s_0), {$: "None"})))));
}

function $______src_scan_prepend($0, $1) {
  for (;;) {
    {
      const _k_0 = $0;
      const _out_0 = $1;
      if (_k_0 === "") {
        return _out_0;
      } else {
        const _c_0 = _k_0.slice(0, char_len(_k_0));
        const _t_0 = _k_0.slice(char_len(_k_0));
        $0 = _t_0;
        $1 = $$______src_escape_sp_cons(_c_0, _out_0);
        continue;
      }
    }
  }
}

function $______src_scan_split(_tab_0, _k_0, _t_0, _rest_0) {
  if (_tab_0) {
    return $______src_scan_prepend(_k_0, {$: "SpOk", "head": "", "rest": _t_0});
  } else {
    return run_tail(_rest_0, {$: "Unit"});
  }
}

function $______src_fnv_fnv_char(_h_0, _c_0, _lt1_0) {
  if (_lt1_0) {
    return $______src_fnv_fnv_byte(_h_0, _c_0);
  } else {
    return $______src_fnv_fnv_char_mid(_h_0, _c_0, (_c_0 < 2048));
  }
}

function $______src_escape_escape_kind(_k_0, _rest_0) {
  if (_k_0.$ === "EkBs") {
    return ("\\" + ("\\" + _rest_0));
  } else if (_k_0.$ === "EkNl") {
    return ("\\" + ("n" + _rest_0));
  } else if (_k_0.$ === "EkCr") {
    return ("\\" + ("r" + _rest_0));
  } else if (_k_0.$ === "EkTab") {
    return ("\\" + ("t" + _rest_0));
  } else if (_k_0.$ === "EkEsc") {
    return ("\\" + ("e" + _rest_0));
  } else {
    const _ch_0 = _k_0["c"];
    return (_ch_0 + _rest_0);
  }
}

function $______src_escape_esc_kind(_c_0) {
  const _x_0 = char_code(_c_0);
  return $Bool_pick((_x_0 === 92), {$: "EkBs"}, $$Bool_pick((_x_0 === 10), {$: "EkNl"}, $$Bool_pick((_x_0 === 13), {$: "EkCr"}, $$Bool_pick((_x_0 === 9), {$: "EkTab"}, $$Bool_pick((_x_0 === 27), {$: "EkEsc"}, {$: "EkPlain", "c": _c_0})))));
}

function $Map_bit_u(_x_0, _k_0) {
  const _x_1 = (_k_0 >= 32 ? 0 : (_x_0 >>> _k_0) >>> 0);
  const _x_2 = ((_x_1 & 1) >>> 0);
  return (_x_2 !== 0);
}

function $______src_width_hex_nib(_n_0) {
  return $Bool_pick((_n_0 === 0), "0", $$Bool_pick((_n_0 === 1), "1", $$Bool_pick((_n_0 === 2), "2", $$Bool_pick((_n_0 === 3), "3", $$Bool_pick((_n_0 === 4), "4", $$Bool_pick((_n_0 === 5), "5", $$Bool_pick((_n_0 === 6), "6", $$Bool_pick((_n_0 === 7), "7", $$Bool_pick((_n_0 === 8), "8", $$Bool_pick((_n_0 === 9), "9", $$Bool_pick((_n_0 === 10), "A", $$Bool_pick((_n_0 === 11), "B", $$Bool_pick((_n_0 === 12), "C", $$Bool_pick((_n_0 === 13), "D", $$Bool_pick((_n_0 === 14), "E", "F")))))))))))))));
}

function $______src_display_decode($0, $1, $2, $3) {
  for (;;) {
    {
      const _s_0 = $0;
      const _tag_0 = $1;
      const _n_0 = $2;
      const _acc_0 = $3;
      if (_s_0 === "") {
        return $String_reverse(_acc_0);
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 126) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_t_2 !== "") {
            const _t_3 = _t_2.slice(0, char_len(_t_2));
            const _k_0 = char_code(_t_3);
            const _t_4 = _t_2.slice(char_len(_t_2));
            if (_tag_0 == 0) {
              $0 = _t_4;
              $1 = _k_0;
              $2 = 0;
              $3 = _acc_0;
              continue;
            } else {
              const _x_0 = ((126 - 48) >>> 0);
              const _x_1 = nat_chk(_n_0 * 10);
              const _x_2 = (_x_0 );
              $0 = (_t_3 + _t_4);
              $1 = _tag_0;
              $2 = nat_chk(_x_1 + _x_2);
              $3 = _acc_0;
              continue;
            }
          } else {
            if (_tag_0 == 0) {
              $0 = _t_2;
              $1 = 0;
              $2 = 0;
              $3 = ("~" + _acc_0);
              continue;
            } else {
              const _x_3 = ((126 - 48) >>> 0);
              const _x_4 = nat_chk(_n_0 * 10);
              const _x_5 = (_x_3 );
              $0 = _t_2;
              $1 = _tag_0;
              $2 = nat_chk(_x_4 + _x_5);
              $3 = _acc_0;
              continue;
            }
          }
        } else if ((_t_1 & 2147483647) == 126) {
          const _35_0 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_0;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_6 = ((_t_1 - 48) >>> 0);
            const _x_7 = nat_chk(_n_0 * 10);
            const _x_8 = (_x_6 );
            $0 = _35_0;
            $1 = _tag_0;
            $2 = nat_chk(_x_7 + _x_8);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1073741823) == 126) {
          const _35_1 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_1;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_9 = ((_t_1 - 48) >>> 0);
            const _x_10 = nat_chk(_n_0 * 10);
            const _x_11 = (_x_9 );
            $0 = _35_1;
            $1 = _tag_0;
            $2 = nat_chk(_x_10 + _x_11);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 536870911) == 126) {
          const _35_2 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_2;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_12 = ((_t_1 - 48) >>> 0);
            const _x_13 = nat_chk(_n_0 * 10);
            const _x_14 = (_x_12 );
            $0 = _35_2;
            $1 = _tag_0;
            $2 = nat_chk(_x_13 + _x_14);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 268435455) == 126) {
          const _35_3 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_3;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_15 = ((_t_1 - 48) >>> 0);
            const _x_16 = nat_chk(_n_0 * 10);
            const _x_17 = (_x_15 );
            $0 = _35_3;
            $1 = _tag_0;
            $2 = nat_chk(_x_16 + _x_17);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 134217727) == 126) {
          const _35_4 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_4;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_18 = ((_t_1 - 48) >>> 0);
            const _x_19 = nat_chk(_n_0 * 10);
            const _x_20 = (_x_18 );
            $0 = _35_4;
            $1 = _tag_0;
            $2 = nat_chk(_x_19 + _x_20);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 67108863) == 126) {
          const _35_5 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_5;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_21 = ((_t_1 - 48) >>> 0);
            const _x_22 = nat_chk(_n_0 * 10);
            const _x_23 = (_x_21 );
            $0 = _35_5;
            $1 = _tag_0;
            $2 = nat_chk(_x_22 + _x_23);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 33554431) == 126) {
          const _35_6 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_6;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_24 = ((_t_1 - 48) >>> 0);
            const _x_25 = nat_chk(_n_0 * 10);
            const _x_26 = (_x_24 );
            $0 = _35_6;
            $1 = _tag_0;
            $2 = nat_chk(_x_25 + _x_26);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 16777215) == 126) {
          const _35_7 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_7;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_27 = ((_t_1 - 48) >>> 0);
            const _x_28 = nat_chk(_n_0 * 10);
            const _x_29 = (_x_27 );
            $0 = _35_7;
            $1 = _tag_0;
            $2 = nat_chk(_x_28 + _x_29);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 8388607) == 126) {
          const _35_8 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_8;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_30 = ((_t_1 - 48) >>> 0);
            const _x_31 = nat_chk(_n_0 * 10);
            const _x_32 = (_x_30 );
            $0 = _35_8;
            $1 = _tag_0;
            $2 = nat_chk(_x_31 + _x_32);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 4194303) == 126) {
          const _35_9 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_9;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_33 = ((_t_1 - 48) >>> 0);
            const _x_34 = nat_chk(_n_0 * 10);
            const _x_35 = (_x_33 );
            $0 = _35_9;
            $1 = _tag_0;
            $2 = nat_chk(_x_34 + _x_35);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 2097151) == 126) {
          const _35_10 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_10;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_36 = ((_t_1 - 48) >>> 0);
            const _x_37 = nat_chk(_n_0 * 10);
            const _x_38 = (_x_36 );
            $0 = _35_10;
            $1 = _tag_0;
            $2 = nat_chk(_x_37 + _x_38);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1048575) == 126) {
          const _35_11 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_11;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_39 = ((_t_1 - 48) >>> 0);
            const _x_40 = nat_chk(_n_0 * 10);
            const _x_41 = (_x_39 );
            $0 = _35_11;
            $1 = _tag_0;
            $2 = nat_chk(_x_40 + _x_41);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 524287) == 126) {
          const _35_12 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_12;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_42 = ((_t_1 - 48) >>> 0);
            const _x_43 = nat_chk(_n_0 * 10);
            const _x_44 = (_x_42 );
            $0 = _35_12;
            $1 = _tag_0;
            $2 = nat_chk(_x_43 + _x_44);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 262143) == 126) {
          const _35_13 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_13;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_45 = ((_t_1 - 48) >>> 0);
            const _x_46 = nat_chk(_n_0 * 10);
            const _x_47 = (_x_45 );
            $0 = _35_13;
            $1 = _tag_0;
            $2 = nat_chk(_x_46 + _x_47);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 131071) == 126) {
          const _35_14 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_14;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_48 = ((_t_1 - 48) >>> 0);
            const _x_49 = nat_chk(_n_0 * 10);
            const _x_50 = (_x_48 );
            $0 = _35_14;
            $1 = _tag_0;
            $2 = nat_chk(_x_49 + _x_50);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 65535) == 126) {
          const _35_15 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_15;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_51 = ((_t_1 - 48) >>> 0);
            const _x_52 = nat_chk(_n_0 * 10);
            const _x_53 = (_x_51 );
            $0 = _35_15;
            $1 = _tag_0;
            $2 = nat_chk(_x_52 + _x_53);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 32767) == 126) {
          const _35_16 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_16;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_54 = ((_t_1 - 48) >>> 0);
            const _x_55 = nat_chk(_n_0 * 10);
            const _x_56 = (_x_54 );
            $0 = _35_16;
            $1 = _tag_0;
            $2 = nat_chk(_x_55 + _x_56);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 16383) == 126) {
          const _35_17 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_17;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_57 = ((_t_1 - 48) >>> 0);
            const _x_58 = nat_chk(_n_0 * 10);
            const _x_59 = (_x_57 );
            $0 = _35_17;
            $1 = _tag_0;
            $2 = nat_chk(_x_58 + _x_59);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 8191) == 126) {
          const _35_18 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_18;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_60 = ((_t_1 - 48) >>> 0);
            const _x_61 = nat_chk(_n_0 * 10);
            const _x_62 = (_x_60 );
            $0 = _35_18;
            $1 = _tag_0;
            $2 = nat_chk(_x_61 + _x_62);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 4095) == 126) {
          const _35_19 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_19;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_63 = ((_t_1 - 48) >>> 0);
            const _x_64 = nat_chk(_n_0 * 10);
            const _x_65 = (_x_63 );
            $0 = _35_19;
            $1 = _tag_0;
            $2 = nat_chk(_x_64 + _x_65);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 2047) == 126) {
          const _35_20 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_20;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_66 = ((_t_1 - 48) >>> 0);
            const _x_67 = nat_chk(_n_0 * 10);
            const _x_68 = (_x_66 );
            $0 = _35_20;
            $1 = _tag_0;
            $2 = nat_chk(_x_67 + _x_68);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1023) == 126) {
          const _35_21 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_21;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_69 = ((_t_1 - 48) >>> 0);
            const _x_70 = nat_chk(_n_0 * 10);
            const _x_71 = (_x_69 );
            $0 = _35_21;
            $1 = _tag_0;
            $2 = nat_chk(_x_70 + _x_71);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 511) == 126) {
          const _35_22 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_22;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_72 = ((_t_1 - 48) >>> 0);
            const _x_73 = nat_chk(_n_0 * 10);
            const _x_74 = (_x_72 );
            $0 = _35_22;
            $1 = _tag_0;
            $2 = nat_chk(_x_73 + _x_74);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 255) == 126) {
          const _35_23 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_23;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_75 = ((_t_1 - 48) >>> 0);
            const _x_76 = nat_chk(_n_0 * 10);
            const _x_77 = (_x_75 );
            $0 = _35_23;
            $1 = _tag_0;
            $2 = nat_chk(_x_76 + _x_77);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 127) == 126) {
          const _35_24 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_24;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_78 = ((_t_1 - 48) >>> 0);
            const _x_79 = nat_chk(_n_0 * 10);
            const _x_80 = (_x_78 );
            $0 = _35_24;
            $1 = _tag_0;
            $2 = nat_chk(_x_79 + _x_80);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 63) == 62) {
          const _35_25 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_25;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_81 = ((_t_1 - 48) >>> 0);
            const _x_82 = nat_chk(_n_0 * 10);
            const _x_83 = (_x_81 );
            $0 = _35_25;
            $1 = _tag_0;
            $2 = nat_chk(_x_82 + _x_83);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 31) == 30) {
          const _35_26 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_26;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_84 = ((_t_1 - 48) >>> 0);
            const _x_85 = nat_chk(_n_0 * 10);
            const _x_86 = (_x_84 );
            $0 = _35_26;
            $1 = _tag_0;
            $2 = nat_chk(_x_85 + _x_86);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 15) == 14) {
          const _35_27 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_27;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_87 = ((_t_1 - 48) >>> 0);
            const _x_88 = nat_chk(_n_0 * 10);
            const _x_89 = (_x_87 );
            $0 = _35_27;
            $1 = _tag_0;
            $2 = nat_chk(_x_88 + _x_89);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 7) == 6) {
          const _35_28 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_28;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_90 = ((_t_1 - 48) >>> 0);
            const _x_91 = nat_chk(_n_0 * 10);
            const _x_92 = (_x_90 );
            $0 = _35_28;
            $1 = _tag_0;
            $2 = nat_chk(_x_91 + _x_92);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 3) == 2) {
          const _35_29 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_29;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_93 = ((_t_1 - 48) >>> 0);
            const _x_94 = nat_chk(_n_0 * 10);
            const _x_95 = (_x_93 );
            $0 = _35_29;
            $1 = _tag_0;
            $2 = nat_chk(_x_94 + _x_95);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1) == 0) {
          const _35_30 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_30;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_96 = ((_t_1 - 48) >>> 0);
            const _x_97 = nat_chk(_n_0 * 10);
            const _x_98 = (_x_96 );
            $0 = _35_30;
            $1 = _tag_0;
            $2 = nat_chk(_x_97 + _x_98);
            $3 = _acc_0;
            continue;
          }
        } else if (_t_1 == 59) {
          const _35_31 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_31;
            $1 = 0;
            $2 = 0;
            $3 = (";" + _acc_0);
            continue;
          } else {
            $0 = _35_31;
            $1 = 0;
            $2 = 0;
            $3 = $$______src_display_restore(char_new(_tag_0), _n_0, _acc_0);
            continue;
          }
        } else if ((_t_1 & 2147483647) == 59) {
          const _35_32 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_32;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_99 = ((_t_1 - 48) >>> 0);
            const _x_100 = nat_chk(_n_0 * 10);
            const _x_101 = (_x_99 );
            $0 = _35_32;
            $1 = _tag_0;
            $2 = nat_chk(_x_100 + _x_101);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1073741823) == 59) {
          const _35_33 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_33;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_102 = ((_t_1 - 48) >>> 0);
            const _x_103 = nat_chk(_n_0 * 10);
            const _x_104 = (_x_102 );
            $0 = _35_33;
            $1 = _tag_0;
            $2 = nat_chk(_x_103 + _x_104);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 536870911) == 59) {
          const _35_34 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_34;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_105 = ((_t_1 - 48) >>> 0);
            const _x_106 = nat_chk(_n_0 * 10);
            const _x_107 = (_x_105 );
            $0 = _35_34;
            $1 = _tag_0;
            $2 = nat_chk(_x_106 + _x_107);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 268435455) == 59) {
          const _35_35 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_35;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_108 = ((_t_1 - 48) >>> 0);
            const _x_109 = nat_chk(_n_0 * 10);
            const _x_110 = (_x_108 );
            $0 = _35_35;
            $1 = _tag_0;
            $2 = nat_chk(_x_109 + _x_110);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 134217727) == 59) {
          const _35_36 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_36;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_111 = ((_t_1 - 48) >>> 0);
            const _x_112 = nat_chk(_n_0 * 10);
            const _x_113 = (_x_111 );
            $0 = _35_36;
            $1 = _tag_0;
            $2 = nat_chk(_x_112 + _x_113);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 67108863) == 59) {
          const _35_37 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_37;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_114 = ((_t_1 - 48) >>> 0);
            const _x_115 = nat_chk(_n_0 * 10);
            const _x_116 = (_x_114 );
            $0 = _35_37;
            $1 = _tag_0;
            $2 = nat_chk(_x_115 + _x_116);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 33554431) == 59) {
          const _35_38 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_38;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_117 = ((_t_1 - 48) >>> 0);
            const _x_118 = nat_chk(_n_0 * 10);
            const _x_119 = (_x_117 );
            $0 = _35_38;
            $1 = _tag_0;
            $2 = nat_chk(_x_118 + _x_119);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 16777215) == 59) {
          const _35_39 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_39;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_120 = ((_t_1 - 48) >>> 0);
            const _x_121 = nat_chk(_n_0 * 10);
            const _x_122 = (_x_120 );
            $0 = _35_39;
            $1 = _tag_0;
            $2 = nat_chk(_x_121 + _x_122);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 8388607) == 59) {
          const _35_40 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_40;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_123 = ((_t_1 - 48) >>> 0);
            const _x_124 = nat_chk(_n_0 * 10);
            const _x_125 = (_x_123 );
            $0 = _35_40;
            $1 = _tag_0;
            $2 = nat_chk(_x_124 + _x_125);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 4194303) == 59) {
          const _35_41 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_41;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_126 = ((_t_1 - 48) >>> 0);
            const _x_127 = nat_chk(_n_0 * 10);
            const _x_128 = (_x_126 );
            $0 = _35_41;
            $1 = _tag_0;
            $2 = nat_chk(_x_127 + _x_128);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 2097151) == 59) {
          const _35_42 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_42;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_129 = ((_t_1 - 48) >>> 0);
            const _x_130 = nat_chk(_n_0 * 10);
            const _x_131 = (_x_129 );
            $0 = _35_42;
            $1 = _tag_0;
            $2 = nat_chk(_x_130 + _x_131);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1048575) == 59) {
          const _35_43 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_43;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_132 = ((_t_1 - 48) >>> 0);
            const _x_133 = nat_chk(_n_0 * 10);
            const _x_134 = (_x_132 );
            $0 = _35_43;
            $1 = _tag_0;
            $2 = nat_chk(_x_133 + _x_134);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 524287) == 59) {
          const _35_44 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_44;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_135 = ((_t_1 - 48) >>> 0);
            const _x_136 = nat_chk(_n_0 * 10);
            const _x_137 = (_x_135 );
            $0 = _35_44;
            $1 = _tag_0;
            $2 = nat_chk(_x_136 + _x_137);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 262143) == 59) {
          const _35_45 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_45;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_138 = ((_t_1 - 48) >>> 0);
            const _x_139 = nat_chk(_n_0 * 10);
            const _x_140 = (_x_138 );
            $0 = _35_45;
            $1 = _tag_0;
            $2 = nat_chk(_x_139 + _x_140);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 131071) == 59) {
          const _35_46 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_46;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_141 = ((_t_1 - 48) >>> 0);
            const _x_142 = nat_chk(_n_0 * 10);
            const _x_143 = (_x_141 );
            $0 = _35_46;
            $1 = _tag_0;
            $2 = nat_chk(_x_142 + _x_143);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 65535) == 59) {
          const _35_47 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_47;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_144 = ((_t_1 - 48) >>> 0);
            const _x_145 = nat_chk(_n_0 * 10);
            const _x_146 = (_x_144 );
            $0 = _35_47;
            $1 = _tag_0;
            $2 = nat_chk(_x_145 + _x_146);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 32767) == 59) {
          const _35_48 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_48;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_147 = ((_t_1 - 48) >>> 0);
            const _x_148 = nat_chk(_n_0 * 10);
            const _x_149 = (_x_147 );
            $0 = _35_48;
            $1 = _tag_0;
            $2 = nat_chk(_x_148 + _x_149);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 16383) == 59) {
          const _35_49 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_49;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_150 = ((_t_1 - 48) >>> 0);
            const _x_151 = nat_chk(_n_0 * 10);
            const _x_152 = (_x_150 );
            $0 = _35_49;
            $1 = _tag_0;
            $2 = nat_chk(_x_151 + _x_152);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 8191) == 59) {
          const _35_50 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_50;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_153 = ((_t_1 - 48) >>> 0);
            const _x_154 = nat_chk(_n_0 * 10);
            const _x_155 = (_x_153 );
            $0 = _35_50;
            $1 = _tag_0;
            $2 = nat_chk(_x_154 + _x_155);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 4095) == 59) {
          const _35_51 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_51;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_156 = ((_t_1 - 48) >>> 0);
            const _x_157 = nat_chk(_n_0 * 10);
            const _x_158 = (_x_156 );
            $0 = _35_51;
            $1 = _tag_0;
            $2 = nat_chk(_x_157 + _x_158);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 2047) == 59) {
          const _35_52 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_52;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_159 = ((_t_1 - 48) >>> 0);
            const _x_160 = nat_chk(_n_0 * 10);
            const _x_161 = (_x_159 );
            $0 = _35_52;
            $1 = _tag_0;
            $2 = nat_chk(_x_160 + _x_161);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 1023) == 59) {
          const _35_53 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_53;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_162 = ((_t_1 - 48) >>> 0);
            const _x_163 = nat_chk(_n_0 * 10);
            const _x_164 = (_x_162 );
            $0 = _35_53;
            $1 = _tag_0;
            $2 = nat_chk(_x_163 + _x_164);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 511) == 59) {
          const _35_54 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_54;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_165 = ((_t_1 - 48) >>> 0);
            const _x_166 = nat_chk(_n_0 * 10);
            const _x_167 = (_x_165 );
            $0 = _35_54;
            $1 = _tag_0;
            $2 = nat_chk(_x_166 + _x_167);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 255) == 59) {
          const _35_55 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_55;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_168 = ((_t_1 - 48) >>> 0);
            const _x_169 = nat_chk(_n_0 * 10);
            const _x_170 = (_x_168 );
            $0 = _35_55;
            $1 = _tag_0;
            $2 = nat_chk(_x_169 + _x_170);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 127) == 59) {
          const _35_56 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_56;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_171 = ((_t_1 - 48) >>> 0);
            const _x_172 = nat_chk(_n_0 * 10);
            const _x_173 = (_x_171 );
            $0 = _35_56;
            $1 = _tag_0;
            $2 = nat_chk(_x_172 + _x_173);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 63) == 59) {
          const _35_57 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_57;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_174 = ((_t_1 - 48) >>> 0);
            const _x_175 = nat_chk(_n_0 * 10);
            const _x_176 = (_x_174 );
            $0 = _35_57;
            $1 = _tag_0;
            $2 = nat_chk(_x_175 + _x_176);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 31) == 27) {
          const _35_58 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_58;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_177 = ((_t_1 - 48) >>> 0);
            const _x_178 = nat_chk(_n_0 * 10);
            const _x_179 = (_x_177 );
            $0 = _35_58;
            $1 = _tag_0;
            $2 = nat_chk(_x_178 + _x_179);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 15) == 11) {
          const _35_59 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_59;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_180 = ((_t_1 - 48) >>> 0);
            const _x_181 = nat_chk(_n_0 * 10);
            const _x_182 = (_x_180 );
            $0 = _35_59;
            $1 = _tag_0;
            $2 = nat_chk(_x_181 + _x_182);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 7) == 3) {
          const _35_60 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_60;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_183 = ((_t_1 - 48) >>> 0);
            const _x_184 = nat_chk(_n_0 * 10);
            const _x_185 = (_x_183 );
            $0 = _35_60;
            $1 = _tag_0;
            $2 = nat_chk(_x_184 + _x_185);
            $3 = _acc_0;
            continue;
          }
        } else if ((_t_1 & 3) == 3) {
          const _35_61 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_61;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_186 = ((_t_1 - 48) >>> 0);
            const _x_187 = nat_chk(_n_0 * 10);
            const _x_188 = (_x_186 );
            $0 = _35_61;
            $1 = _tag_0;
            $2 = nat_chk(_x_187 + _x_188);
            $3 = _acc_0;
            continue;
          }
        } else {
          const _35_62 = _s_0.slice(char_len(_s_0));
          if (_tag_0 == 0) {
            $0 = _35_62;
            $1 = 0;
            $2 = 0;
            $3 = (char_new(_t_1) + _acc_0);
            continue;
          } else {
            const _x_189 = ((_t_1 - 48) >>> 0);
            const _x_190 = nat_chk(_n_0 * 10);
            const _x_191 = (_x_189 );
            $0 = _35_62;
            $1 = _tag_0;
            $2 = nat_chk(_x_190 + _x_191);
            $3 = _acc_0;
            continue;
          }
        }
      }
    }
  }
}

function $______src_display_unframe($0, $1, $2) {
  for (;;) {
    {
      const _xs_0 = $0;
      const _initial_0 = $1;
      const _acc_0 = $2;
      if (_xs_0.$ === "Nil") {
        return $String_reverse(_acc_0);
      } else {
        const _t_0 = _xs_0["head"];
        if (_t_0 !== "") {
          const _t_1 = _t_0.slice(0, char_len(_t_0));
          const _t_2 = char_code(_t_1);
          if (_t_2 == 124) {
            const _t_3 = _t_0.slice(char_len(_t_0));
            if (_t_3 !== "") {
              const _t_4 = _t_3.slice(0, char_len(_t_3));
              const _t_5 = char_code(_t_4);
              if (_t_5 == 32) {
                const _s_0 = _t_3.slice(char_len(_t_3));
                const _t_6 = _xs_0["tail"];
                $0 = _t_6;
                $1 = false;
                $2 = $$______src_display_reverse_into(_s_0, $$Bool_pick(_initial_0, _acc_0, ("\n" + _acc_0)));
                continue;
              } else {
                return "";
              }
            } else {
              return "";
            }
          } else if (_t_2 == 62) {
            const _t_9 = _t_0.slice(char_len(_t_0));
            if (_t_9 !== "") {
              const _t_10 = _t_9.slice(0, char_len(_t_9));
              const _t_11 = char_code(_t_10);
              if (_t_11 == 32) {
                const _s_2 = _t_9.slice(char_len(_t_9));
                const _t_12 = _xs_0["tail"];
                $0 = _t_12;
                $1 = false;
                $2 = $$______src_display_reverse_into(_s_2, _acc_0);
                continue;
              } else {
                return "";
              }
            } else {
              return "";
            }
          } else {
            return "";
          }
        } else {
          return "";
        }
      }
    }
  }
}

function $______src_display_token(_tag_0, _n_0, _acc_0) {
  const _x_0 = $$______src_escape_show_nat(_n_0);
  const _x_1 = (_x_0 + ";");
  const _x_2 = $$String_reverse((_tag_0 + _x_1));
  return (_x_2 + _acc_0);
}

function $______src_display_range(_x_0, _lo_0, _hi_0) {
  return $Bool_and((_lo_0 <= _x_0), (_x_0 <= _hi_0));
}

function $______src_fold_ops_core_step_state(_o_0) {
  const _s_0 = _o_0["state"];
  return _s_0;
}

function $______core_kernel_step(_s_0, _e_0) {
  return $______core_kernel_commit(_s_0, $$______core_kernel_judge(_s_0, _e_0));
}

function $______src_model_inc_bad_lines(_p_0) {
  const _bf_0 = _p_0["board_floor"];
  const _cf_0 = _p_0["card_floors"];
  const _hs_0 = _p_0["holds"];
  const _ids_0 = _p_0["signers"];
  const _bad_0 = _p_0["bad_lines"];
  return {$: "Policy", "board_floor": _bf_0, "card_floors": _cf_0, "holds": _hs_0, "signers": _ids_0, "bad_lines": nat_chk(_bad_0 + 1)};
}

function $______src_fold_apply_event(_app_0, _line_no_0, _ev_0) {
  const _c_0 = _app_0["core"];
  const _t_0 = _app_0["clock"];
  const _la_0 = _t_0["last_at"];
  const _sl_cur_0 = _t_0["stop_line"];
  const _rseq_0 = _t_0["renew_seq"];
  const _cseq_0 = _t_0["clock_seq"];
  const _bid_0 = _t_0["board_id"];
  const _pol_0 = _t_0["policy"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  if (_ev_0.$ === "EvSetup") {
    const _raw_ts_0 = _ev_0["ts"];
    const _eid_0 = _ev_0["eid"];
    const _sun_0 = _ev_0["sunset"];
    const _ts_0 = $$______src_fold_ops_clamp_now(_raw_ts_0, _la_0);
    return {$: "AppState", "core": $$______src_fold_ops_apply_setup(_c_0, _ts_0, _sun_0), "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": 0, "renew_seq": 0, "clock_seq": 0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvBoardId") {
    const _raw_ts_1 = _ev_0["ts"];
    const _eid_1 = _ev_0["eid"];
    const _new_bid_0 = _ev_0["board_id"];
    const _ts_1 = $$______src_fold_ops_clamp_now(_raw_ts_1, _la_0);
    const _bid2_0 = $$Bool_pick($$String_is_empty(_bid_0), _new_bid_0, _bid_0);
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_1, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid2_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_1, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvOwnerNote") {
    const _raw_ts_2 = _ev_0["ts"];
    const _eid_2 = _ev_0["eid"];
    const _k_0 = _ev_0["key"];
    const _ti_0 = _ev_0["title"];
    const _par_0 = _ev_0["parent"];
    const _src_0 = _ev_0["source"];
    const _bd_0 = _ev_0["body"];
    const _ts_2 = $$______src_fold_ops_clamp_now(_raw_ts_2, _la_0);
    const _nxt_0 = $$Bool_pick($$String_is_empty(_par_0), "", ("Card: " + _par_0));
    return $______src_fold_apply_job_res(_c_0, {$: "CMeta", "last_at": _ts_2, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, _eid_2, $$______src_fold_ops_upsert_job(_jobs_0, _order_0, _k_0, _ti_0, "stopped", _bd_0, _src_0, _nxt_0, _ts_2), _qs_0, _se_0, _eq_0, _rej_0);
  } else if (_ev_0.$ === "EvJob") {
    const _raw_ts_3 = _ev_0["ts"];
    const _eid_3 = _ev_0["eid"];
    const _k_1 = _ev_0["key"];
    const _nm_0 = _ev_0["name"];
    const _st_0 = _ev_0["state"];
    const _ask_0 = _ev_0["asked"];
    const _rep_0 = _ev_0["report"];
    const _nxt_1 = _ev_0["next_step"];
    const _ts_3 = $$______src_fold_ops_clamp_now(_raw_ts_3, _la_0);
    const _c2_0 = $$______src_fold_ops_amend_open_qs(_qs_0, _c_0, _k_1, _ts_3);
    return $______src_fold_apply_job_res(_c2_0, {$: "CMeta", "last_at": _ts_3, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, _eid_3, $$______src_fold_ops_upsert_job(_jobs_0, _order_0, _k_1, _nm_0, _st_0, _ask_0, _rep_0, _nxt_1, _ts_3), _qs_0, _se_0, _eq_0, _rej_0);
  } else if (_ev_0.$ === "EvAsk") {
    const _raw_ts_4 = _ev_0["ts"];
    const _eid_4 = _ev_0["eid"];
    const _jk_0 = _ev_0["job_key"];
    const _kd_0 = _ev_0["kind"];
    const _ti_1 = _ev_0["title"];
    const _bd_1 = _ev_0["body"];
    const _dt_0 = _ev_0["details"];
    const _rc_0 = _ev_0["rec"];
    const _wh_0 = _ev_0["why"];
    const _mw_0 = _ev_0["meanwhile"];
    const _cs_0 = _ev_0["cost"];
    const _ts_4 = $$______src_fold_ops_clamp_now(_raw_ts_4, _la_0);
    return $______src_fold_ops_apply_ask({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_4, _eid_4, _line_no_0, _jk_0, _kd_0, _ti_1, _bd_1, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0);
  } else if (_ev_0.$ === "EvReplace") {
    const _raw_ts_5 = _ev_0["ts"];
    const _eid_5 = _ev_0["eid"];
    const _oq_0 = _ev_0["old_qid"];
    const _kd_1 = _ev_0["kind"];
    const _ti_2 = _ev_0["title"];
    const _bd_2 = _ev_0["body"];
    const _dt_1 = _ev_0["details"];
    const _rc_1 = _ev_0["rec"];
    const _wh_1 = _ev_0["why"];
    const _mw_1 = _ev_0["meanwhile"];
    const _cs_1 = _ev_0["cost"];
    const _ts_5 = $$______src_fold_ops_clamp_now(_raw_ts_5, _la_0);
    return $______src_fold_ops_apply_replace({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_5, _eid_5, _line_no_0, _oq_0, _kd_1, _ti_2, _bd_2, _dt_1, _rc_1, _wh_1, _mw_1, _cs_1);
  } else if (_ev_0.$ === "EvAnswer") {
    const _raw_ts_6 = _ev_0["ts"];
    const _eid_6 = _ev_0["eid"];
    const _qid_0 = _ev_0["qid"];
    const _sl_0 = _ev_0["seal"];
    const _ch_0 = _ev_0["choice"];
    const _sg_0 = _ev_0["signed"];
    const _ts_6 = $$______src_fold_ops_clamp_now(_raw_ts_6, _la_0);
    return $______src_fold_ops_apply_answer_res({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _eid_6, _qid_0, _ch_0, _sg_0, _ts_6, $$______src_fold_ops_try_answer({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _qid_0, _sl_0, _ch_0, _sg_0, _ts_6));
  } else if (_ev_0.$ === "EvDismiss") {
    const _raw_ts_7 = _ev_0["ts"];
    const _eid_7 = _ev_0["eid"];
    const _qid_1 = _ev_0["qid"];
    return $______src_fold_ops_apply_dismiss({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_7, _la_0), _eid_7, _qid_1);
  } else if (_ev_0.$ === "EvWithdraw") {
    const _raw_ts_8 = _ev_0["ts"];
    const _eid_8 = _ev_0["eid"];
    const _qid_2 = _ev_0["qid"];
    const _r_0 = _ev_0["reason"];
    return $______src_fold_ops_apply_withdraw({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_8, _la_0), _eid_8, _qid_2, _r_0);
  } else if (_ev_0.$ === "EvSeen") {
    const _raw_ts_9 = _ev_0["ts"];
    const _eid_9 = _ev_0["eid"];
    const _jk_1 = _ev_0["job_key"];
    const _ts_7 = $$______src_fold_ops_clamp_now(_raw_ts_9, _la_0);
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_7, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": $$______src_fold_ops_mark_seen_job(_jobs_0, _jk_1, _ts_7), "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_9, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvStop") {
    const _raw_ts_10 = _ev_0["ts"];
    const _eid_10 = _ev_0["eid"];
    const _ts_8 = $$______src_fold_ops_clamp_now(_raw_ts_10, _la_0);
    const _c2_1 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Brake", "device": 0, "cut": {$: "Stop"}}));
    const _sl2_0 = $$Bool_pick($$Nat_is_eq(_sl_cur_0, 0), _line_no_0, _sl_cur_0);
    return {$: "AppState", "core": _c2_1, "clock": {$: "CMeta", "last_at": _ts_8, "stop_line": _sl2_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_10, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvResume") {
    const _raw_ts_11 = _ev_0["ts"];
    const _eid_11 = _ev_0["eid"];
    const _ts_9 = $$______src_fold_ops_clamp_now(_raw_ts_11, _la_0);
    const _c2_2 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_9, "order": {$: "Resume"}}));
    return {$: "AppState", "core": _c2_2, "clock": {$: "CMeta", "last_at": _ts_9, "stop_line": 0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_11, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvRenew") {
    const _raw_ts_12 = _ev_0["ts"];
    const _eid_12 = _ev_0["eid"];
    const _sun_1 = _ev_0["sunset"];
    const _ts_10 = $$______src_fold_ops_clamp_now(_raw_ts_12, _la_0);
    const _c2_3 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_10, "order": {$: "Renew", "sunset": _sun_1}}));
    return {$: "AppState", "core": _c2_3, "clock": {$: "CMeta", "last_at": _ts_10, "stop_line": _sl_cur_0, "renew_seq": nat_chk(_rseq_0 + 1), "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_12, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvClockReset") {
    const _raw_ts_13 = _ev_0["ts"];
    const _eid_13 = _ev_0["eid"];
    const _target_0 = _ev_0["target"];
    const _ts_11 = $$______src_fold_ops_clamp_now(_raw_ts_13, _la_0);
    const _c2_4 = $$______src_fold_ops_apply_clock_reset(_c_0, _ts_11);
    return {$: "AppState", "core": _c2_4, "clock": {$: "CMeta", "last_at": _target_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": nat_chk(_cseq_0 + 1), "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_13, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_ev_0.$ === "EvReject") {
    const _raw_ts_14 = _ev_0["ts"];
    const _eid_14 = _ev_0["eid"];
    const _r_1 = _ev_0["reason"];
    const _ts_12 = $$______src_fold_ops_clamp_now(_raw_ts_14, _la_0);
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_12, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_14, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_14, _r_1)};
  } else if (_ev_0.$ === "EvPolicy") {
    const _raw_ts_15 = _ev_0["ts"];
    const _eid_15 = _ev_0["eid"];
    const _sc_0 = _ev_0["scope"];
    const _k_2 = _ev_0["key"];
    const _lv_0 = _ev_0["level"];
    return $______src_fold_ops_apply_policy({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_15, _la_0), _eid_15, _sc_0, _k_2, _lv_0);
  } else if (_ev_0.$ === "EvHoldStart") {
    const _raw_ts_16 = _ev_0["ts"];
    const _eid_16 = _ev_0["eid"];
    const _op_0 = _ev_0["op"];
    const _qid_3 = _ev_0["qid"];
    const _sl_1 = _ev_0["seal"];
    const _rev_0 = _ev_0["card_rev"];
    const _ctx_0 = _ev_0["ctx_sha"];
    const _dly_0 = _ev_0["delay"];
    const _txt_0 = _ev_0["sign_text"];
    return $______src_fold_ops_apply_hold_start({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_16, _la_0), _eid_16, _op_0, _qid_3, _sl_1, _rev_0, _ctx_0, _dly_0, _txt_0);
  } else if (_ev_0.$ === "EvHoldShown") {
    const _raw_ts_17 = _ev_0["ts"];
    const _eid_17 = _ev_0["eid"];
    const _hid_0 = _ev_0["hold_eid"];
    const _tty_0 = _ev_0["has_tty"];
    const _tot_0 = _ev_0["total_lines"];
    const _bot_0 = _ev_0["bottom_shown"];
    return $______src_fold_ops_apply_hold_shown({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_17, _la_0), _eid_17, _hid_0, _tty_0, _tot_0, _bot_0);
  } else if (_ev_0.$ === "EvHoldCancel") {
    const _raw_ts_18 = _ev_0["ts"];
    const _eid_18 = _ev_0["eid"];
    const _hid_1 = _ev_0["hold_eid"];
    const _rsn_0 = _ev_0["reason"];
    return $______src_fold_ops_apply_hold_cancel({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_18, _la_0), _eid_18, _hid_1, _rsn_0);
  } else {
    const _raw_ts_19 = _ev_0["ts"];
    const _eid_19 = _ev_0["eid"];
    const _hid_2 = _ev_0["hold_eid"];
    return $______src_fold_ops_apply_hold_commit({$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _la_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, $$______src_fold_ops_clamp_now(_raw_ts_19, _la_0), _eid_19, _hid_2);
  }
}

function $______src_escape_digit_char(_r_0) {
  if (_r_0 == 0) {
    return "0";
  } else if (_r_0 == 1) {
    return "1";
  } else if (_r_0 == 2) {
    return "2";
  } else if (_r_0 == 3) {
    return "3";
  } else if (_r_0 == 4) {
    return "4";
  } else if (_r_0 == 5) {
    return "5";
  } else if (_r_0 == 6) {
    return "6";
  } else if (_r_0 == 7) {
    return "7";
  } else if (_r_0 == 8) {
    return "8";
  } else {
    return "9";
  }
}

function $______src_json_hex_dig(_n_0) {
  return $Bool_pick((_n_0 < 10), char_new(((48 + _n_0) >>> 0)), char_new(((87 + _n_0) >>> 0)));
}

function $Map_bit_go(_key_0, _ci_0, _off_0) {
  if (_key_0 === "") {
    return {$: "Tuple", "fst": "", "snd": false};
  } else {
    const _c_0 = _key_0.slice(0, char_len(_key_0));
    const _t_0 = _key_0.slice(char_len(_key_0));
    if (_ci_0 == 0) {
      return $Map_bit_go_chr(_t_0, $$Map_bit_chr(_c_0, _off_0));
    } else {
      const _j_0 = (_ci_0 - 1);
      return $Map_bit_go_rec(_c_0, $$Map_bit_go(_t_0, _j_0, _off_0));
    }
  }
}

function $______src_board_non_empty(_a_0, _b_0) {
  return $Bool_pick($$String_is_empty(_a_0), _b_0, _a_0);
}

function $______src_words_w_unnamed() {
  return "沒有名字的工作";
}

function $______src_board_summary(_en_0, _qs_0, _j_0, _g_0) {
  const _key_0 = _j_0["key"];
  const _rep_0 = _j_0["report"];
  const __3 = _j_0["next_step"];
  if (_g_0.$ === "GrpWaiting") {
    return $______src_board_waiting_q_title($$______src_model_q_open_for_job(_qs_0, _key_0), $$______src_board_non_empty(_rep_0, $$Bool_pick(_en_0, "Needs you", $$______src_words_w_waiting())));
  } else if (_g_0.$ === "GrpReady") {
    return $______src_board_non_empty(_rep_0, $$Bool_pick(_en_0, "Ready to review", $$______src_words_w_ready()));
  } else if (_g_0.$ === "GrpWorking") {
    return $______src_board_non_empty(__3, $$______src_board_non_empty(_rep_0, $$Bool_pick(_en_0, "In progress", $$______src_words_w_working())));
  } else if (_g_0.$ === "GrpStopped") {
    return $______src_board_non_empty(_rep_0, $$Bool_pick(_en_0, "On hold", $$______src_words_w_stopped()));
  } else {
    return $______src_board_non_empty(_rep_0, $$Bool_pick(_en_0, "Done", $$______src_words_w_done()));
  }
}

function $______src_board_sections(_en_0, _j_0) {
  const _ask_0 = _j_0["asked"];
  const _rep_0 = _j_0["report"];
  const _nxt_0 = _j_0["next_step"];
  const _s3_0 = $$______src_board_cons_sec($$Bool_pick(_en_0, "Next", $$______src_words_w_next()), $$______src_wait_path_prose($$______src_wait_path_parse(_nxt_0)), {$: "Nil"});
  const _s2_0 = $$______src_board_cons_sec($$Bool_pick(_en_0, "Latest update", $$______src_words_w_last_reply()), _rep_0, _s3_0);
  return $______src_board_cons_sec($$Bool_pick(_en_0, "Request", $$______src_words_w_asked_for()), _ask_0, _s2_0);
}

function $______src_board_question(_en_0, _core_0, _mq_0) {
  if (_mq_0.$ === "None") {
    return {$: "None"};
  } else {
    const _t_0 = _mq_0["value"];
    const _qid_0 = _t_0["qid"];
    const __0 = _t_0["item_id"];
    const _seal_0 = _t_0["seal"];
    const __1 = _t_0["eid"];
    const __2 = _t_0["job_key"];
    const _kind_0 = _t_0["kind"];
    const _ti_0 = _t_0["title"];
    const _bd_0 = _t_0["body"];
    const _dt_0 = _t_0["details"];
    const _rc_0 = _t_0["rec"];
    const _wh_0 = _t_0["why"];
    const _mw_0 = _t_0["meanwhile"];
    const _cs_0 = _t_0["cost"];
    const __3 = _t_0["asked_at"];
    const __4 = _t_0["status"];
    const _ns_0 = $$______src_model_q_needs_sig(_core_0, {$: "QRec", "qid": _qid_0, "item_id": __0, "seal": _seal_0, "eid": __1, "job_key": __2, "kind": _kind_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": __3, "status": __4});
    const _mw_txt_0 = $$Bool_pick($$String_is_empty(_mw_0), $$Bool_pick(_en_0, "Kanban records your answer only.", $$______src_words_w_stands_still()), _mw_0);
    return {$: "Some", "value": {$: "QView", "qid": _qid_0, "seal": _seal_0, "kind": _kind_0, "kind_label": $$Bool_pick(_en_0, _kind_0, $$______src_words_kind_label(_kind_0)), "title": _ti_0, "body": _bd_0, "details_lead": $$Bool_pick(_en_0, "Proposed action", $$______src_words_w_details_lead()), "details": _dt_0, "recommend": _rc_0, "why": _wh_0, "meanwhile": _mw_txt_0, "cost": _cs_0, "needs_sig": _ns_0, "actions": $$______src_board_q_actions(_qid_0, _ns_0)}};
  }
}

function $______src_model_group_eq(_a_0, _b_0) {
  if (_a_0.$ === "GrpWaiting") {
    if (_b_0.$ === "GrpWaiting") {
      return true;
    } else {
      return false;
    }
  } else if (_a_0.$ === "GrpReady") {
    if (_b_0.$ === "GrpReady") {
      return true;
    } else {
      return false;
    }
  } else if (_a_0.$ === "GrpWorking") {
    if (_b_0.$ === "GrpWorking") {
      return true;
    } else {
      return false;
    }
  } else if (_a_0.$ === "GrpStopped") {
    if (_b_0.$ === "GrpStopped") {
      return true;
    } else {
      return false;
    }
  } else {
    if (_b_0.$ === "GrpDone") {
      return true;
    } else {
      return false;
    }
  }
}

function $______src_order_display_group(_qs_0, _j_0) {
  const _key_0 = _j_0["key"];
  const _st_0 = _j_0["state"];
  const _news_0 = _j_0["revision"];
  const _seen_0 = _j_0["seen_revision"];
  return $______src_model_job_group_st(_st_0, _news_0, _seen_0, $$______rules_kernel_waiting((_st_0 === "blocked"), $$______src_model_job_has_open_q(_qs_0, _key_0)));
}

function $______src_order_insert(_xs_0, _time_0, _row_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "Con", "head": _row_0, "tail": {$: "Nil"}};
  } else {
    const _t_0 = _xs_0["head"];
    const _t_1 = _t_0["time"];
    const _j_0 = _t_0["job"];
    const _tail_0 = _xs_0["tail"];
    return $______src_order_earlier($$______rules_kernel_before(_time_0, _t_1), _row_0, {$: "At", "time": _t_1, "job": _j_0}, _tail_0, run_clo($______src_order_insert_c0(_tail_0,_time_0)));
  }
}

function $______src_order_insert_c0(_tail_0,_time_0) {
  return (_x_0) => {
    return $______src_order_insert(_tail_0, _time_0, _x_0);
  }
}
function $______src_codec_pull_nat_r(_m_0, _rest_0) {
  if (_m_0.$ === "None") {
    return {$: "PNone"};
  } else {
    const _n_0 = _m_0["value"];
    return {$: "POk", "val": _n_0, "rest": _rest_0};
  }
}

function $______src_escape_read_nat_48(_s_0) {
  return $______src_escape_read_nat_48_if($$______src_escape_fits_u48_str(_s_0), _s_0);
}

function $______src_codec_pull_str_u(_m_0, _rest_0) {
  if (_m_0.$ === "None") {
    return {$: "PNone"};
  } else {
    const _v_0 = _m_0["value"];
    return {$: "POk", "val": _v_0, "rest": _rest_0};
  }
}

function $______src_scan_decode(_s_0) {
  return $______src_scan_decode_go(_s_0, false, {$: "Empty"});
}

function $______src_codec_parse_bind_bool(_p_0, _k_0) {
  if (_p_0.$ === "PNone") {
    return {$: "None"};
  } else {
    const _v_0 = _p_0["val"];
    const _r_0 = _p_0["rest"];
    return run_tail(_k_0(_v_0), _r_0);
  }
}

function $______src_codec_pull_bool(_s_0) {
  return $______src_codec_pull_bool_sp($$______src_scan_field(_s_0));
}

function $______src_codec_parse_parse_policy(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_policy_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_policy_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_policy_c1(_ts_0,_eid_0,_x_0));
  }
}
function $______src_codec_parse_parse_policy_c1(_ts_0,_eid_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_policy_c2(_ts_0,_eid_0,_x_0)));
  }
}
function $______src_codec_parse_parse_policy_c2(_ts_0,_eid_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_policy_c3(_ts_0,_eid_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_policy_c3(_ts_0,_eid_0,_x_0,_x_2) {
  return (_x_3) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_3), run_clo($______src_codec_parse_parse_policy_c4(_ts_0,_eid_0,_x_0,_x_2)));
  }
}
function $______src_codec_parse_parse_policy_c4(_ts_0,_eid_0,_x_0,_x_2) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_policy_c5(_ts_0,_x_4,_eid_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_policy_c5(_ts_0,_x_4,_eid_0,_x_0,_x_2) {
  return (_x_5) => {
    return $______src_codec_fin_ev(_x_5, {$: "EvPolicy", "ts": _ts_0, "eid": _eid_0, "scope": _x_0, "key": _x_2, "level": _x_4});
  }
}
function $______src_codec_parse_parse_hold_start48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_hold_start48_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_hold_start48_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c1(_eid_0,_x_0,_ts_0));
  }
}
function $______src_codec_parse_parse_hold_start48_c1(_eid_0,_x_0,_ts_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_1), run_clo($______src_codec_parse_parse_hold_start48_c2(_eid_0,_x_0,_ts_0)));
  }
}
function $______src_codec_parse_parse_hold_start48_c2(_eid_0,_x_0,_ts_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c3(_eid_0,_x_2,_x_0,_ts_0));
  }
}
function $______src_codec_parse_parse_hold_start48_c3(_eid_0,_x_2,_x_0,_ts_0) {
  return (_x_3) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_3), run_clo($______src_codec_parse_parse_hold_start48_c4(_eid_0,_x_2,_x_0,_ts_0)));
  }
}
function $______src_codec_parse_parse_hold_start48_c4(_eid_0,_x_2,_x_0,_ts_0) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c5(_eid_0,_x_2,_x_0,_ts_0,_x_4));
  }
}
function $______src_codec_parse_parse_hold_start48_c5(_eid_0,_x_2,_x_0,_ts_0,_x_4) {
  return (_x_5) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_5), run_clo($______src_codec_parse_parse_hold_start48_c6(_eid_0,_x_2,_x_0,_ts_0,_x_4)));
  }
}
function $______src_codec_parse_parse_hold_start48_c6(_eid_0,_x_2,_x_0,_ts_0,_x_4) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c7(_eid_0,_x_6,_x_2,_x_0,_ts_0,_x_4));
  }
}
function $______src_codec_parse_parse_hold_start48_c7(_eid_0,_x_6,_x_2,_x_0,_ts_0,_x_4) {
  return (_x_7) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_7), run_clo($______src_codec_parse_parse_hold_start48_c8(_eid_0,_x_6,_x_2,_x_0,_ts_0,_x_4)));
  }
}
function $______src_codec_parse_parse_hold_start48_c8(_eid_0,_x_6,_x_2,_x_0,_ts_0,_x_4) {
  return (_x_8) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c9(_eid_0,_x_6,_x_2,_x_8,_x_0,_ts_0,_x_4));
  }
}
function $______src_codec_parse_parse_hold_start48_c9(_eid_0,_x_6,_x_2,_x_8,_x_0,_ts_0,_x_4) {
  return (_x_9) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_9), run_clo($______src_codec_parse_parse_hold_start48_c10(_eid_0,_x_6,_x_2,_x_8,_x_0,_ts_0,_x_4)));
  }
}
function $______src_codec_parse_parse_hold_start48_c10(_eid_0,_x_6,_x_2,_x_8,_x_0,_ts_0,_x_4) {
  return (_x_10) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c11(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_4));
  }
}
function $______src_codec_parse_parse_hold_start48_c11(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_4) {
  return (_x_11) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_11), run_clo($______src_codec_parse_parse_hold_start48_c12(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_4)));
  }
}
function $______src_codec_parse_parse_hold_start48_c12(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_4) {
  return (_x_12) => {
    return run_clo($______src_codec_parse_parse_hold_start48_c13(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_12,_x_4));
  }
}
function $______src_codec_parse_parse_hold_start48_c13(_eid_0,_x_6,_x_10,_x_2,_x_8,_x_0,_ts_0,_x_12,_x_4) {
  return (_x_13) => {
    return $______src_codec_fin_ev(_x_13, {$: "EvHoldStart", "ts": _ts_0, "eid": _eid_0, "op": _x_0, "qid": _x_2, "seal": _x_4, "card_rev": _x_6, "ctx_sha": _x_8, "delay": _x_10, "sign_text": _x_12});
  }
}
function $______src_codec_parse_parse_hold_shown48(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_hold_shown48_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_hold_shown48_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_hold_shown48_c1(_ts_0,_x_0,_eid_0));
  }
}
function $______src_codec_parse_parse_hold_shown48_c1(_ts_0,_x_0,_eid_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_bool($$______src_codec_pull_bool(_x_1), run_clo($______src_codec_parse_parse_hold_shown48_c2(_ts_0,_x_0,_eid_0)));
  }
}
function $______src_codec_parse_parse_hold_shown48_c2(_ts_0,_x_0,_eid_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_hold_shown48_c3(_ts_0,_x_0,_x_2,_eid_0));
  }
}
function $______src_codec_parse_parse_hold_shown48_c3(_ts_0,_x_0,_x_2,_eid_0) {
  return (_x_3) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_3), run_clo($______src_codec_parse_parse_hold_shown48_c4(_ts_0,_x_0,_x_2,_eid_0)));
  }
}
function $______src_codec_parse_parse_hold_shown48_c4(_ts_0,_x_0,_x_2,_eid_0) {
  return (_x_4) => {
    return run_clo($______src_codec_parse_parse_hold_shown48_c5(_ts_0,_x_0,_x_4,_x_2,_eid_0));
  }
}
function $______src_codec_parse_parse_hold_shown48_c5(_ts_0,_x_0,_x_4,_x_2,_eid_0) {
  return (_x_5) => {
    return $______src_codec_parse_bind_nat($$______src_codec_pull_nat_48(_x_5), run_clo($______src_codec_parse_parse_hold_shown48_c6(_ts_0,_x_0,_x_4,_x_2,_eid_0)));
  }
}
function $______src_codec_parse_parse_hold_shown48_c6(_ts_0,_x_0,_x_4,_x_2,_eid_0) {
  return (_x_6) => {
    return run_clo($______src_codec_parse_parse_hold_shown48_c7(_ts_0,_x_0,_x_4,_x_2,_x_6,_eid_0));
  }
}
function $______src_codec_parse_parse_hold_shown48_c7(_ts_0,_x_0,_x_4,_x_2,_x_6,_eid_0) {
  return (_x_7) => {
    return $______src_codec_fin_ev(_x_7, {$: "EvHoldShown", "ts": _ts_0, "eid": _eid_0, "hold_eid": _x_0, "has_tty": _x_2, "total_lines": _x_4, "bottom_shown": _x_6});
  }
}
function $______src_codec_parse_parse_hold_cancel(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_hold_cancel_c0(_eid_0,_ts_0)));
}

function $______src_codec_parse_parse_hold_cancel_c0(_eid_0,_ts_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_hold_cancel_c1(_eid_0,_ts_0,_x_0));
  }
}
function $______src_codec_parse_parse_hold_cancel_c1(_eid_0,_ts_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_parse_bind_str($$______src_codec_pull_str(_x_1), run_clo($______src_codec_parse_parse_hold_cancel_c2(_eid_0,_ts_0,_x_0)));
  }
}
function $______src_codec_parse_parse_hold_cancel_c2(_eid_0,_ts_0,_x_0) {
  return (_x_2) => {
    return run_clo($______src_codec_parse_parse_hold_cancel_c3(_eid_0,_ts_0,_x_0,_x_2));
  }
}
function $______src_codec_parse_parse_hold_cancel_c3(_eid_0,_ts_0,_x_0,_x_2) {
  return (_x_3) => {
    return $______src_codec_fin_ev(_x_3, {$: "EvHoldCancel", "ts": _ts_0, "eid": _eid_0, "hold_eid": _x_0, "reason": _x_2});
  }
}
function $______src_codec_parse_parse_hold_commit(_ts_0, _eid_0, _s_0) {
  return $______src_codec_parse_bind_str($$______src_codec_pull_str(_s_0), run_clo($______src_codec_parse_parse_hold_commit_c0(_ts_0,_eid_0)));
}

function $______src_codec_parse_parse_hold_commit_c0(_ts_0,_eid_0) {
  return (_x_0) => {
    return run_clo($______src_codec_parse_parse_hold_commit_c1(_ts_0,_eid_0,_x_0));
  }
}
function $______src_codec_parse_parse_hold_commit_c1(_ts_0,_eid_0,_x_0) {
  return (_x_1) => {
    return $______src_codec_fin_ev(_x_1, {$: "EvHoldCommit", "ts": _ts_0, "eid": _eid_0, "hold_eid": _x_0});
  }
}
function $______src_escape_sp_cons(_c_0, _r_0) {
  if (_r_0.$ === "SpNone") {
    return {$: "SpNone"};
  } else {
    const _h_0 = _r_0["head"];
    const _rest_0 = _r_0["rest"];
    return {$: "SpOk", "head": (_c_0 + _h_0), "rest": _rest_0};
  }
}

function $______src_fnv_fnv_byte(_h_0, _b_0) {
  const _x_0 = ((_h_0 ^ _b_0) >>> 0);
  return (Math.imul(_x_0, 16777619) >>> 0);
}

function $______src_fnv_fnv_char_mid(_h_0, _c_0, _lt2_0) {
  if (_lt2_0) {
    return $______src_fnv_fnv_utf8_2(_h_0, _c_0);
  } else {
    return $______src_fnv_fnv_char_hi(_h_0, _c_0, (_c_0 < 65536));
  }
}

function $______src_display_restore(_tag_0, _n_0, _out_0) {
  const _t_0 = char_code(_tag_0);
  if (_t_0 == 115) {
    return $______src_display_repeat(_n_0, " ", _out_0);
  } else if ((_t_0 & 1) == 1) {
    return (char_new((_n_0 >>>0)) + _out_0);
  } else if (_t_0 == 110) {
    return $______src_display_repeat(_n_0, "n\\", _out_0);
  } else if (_t_0 == 98) {
    return $______src_display_repeat(_n_0, "\n", _out_0);
  } else {
    return (char_new((_n_0 >>>0)) + _out_0);
  }
}

function $______src_display_reverse_into($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return _acc_0;
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 124) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_t_2 === "") {
            return _acc_0;
          } else {
            $0 = _t_2;
            $1 = ("|" + _acc_0);
            continue;
          }
        } else {
          const _11_0 = _s_0.slice(char_len(_s_0));
          $0 = _11_0;
          $1 = (char_new(_t_1) + _acc_0);
          continue;
        }
      }
    }
  }
}

function $______core_kernel_commit(_s_0, _candidate_0) {
  const _d_0 = $$Bool_pick($$______core_kernel_gate(_s_0, _candidate_0), _candidate_0, {$: "Deny"});
  return {$: "Out", "state": $$______core_kernel_advance(_s_0, _d_0), "reply": _d_0};
}

function $______core_kernel_judge(_s_0, _e_0) {
  const _n_0 = _s_0["next"];
  const _p_0 = _s_0["policy"];
  const __0 = _s_0["budget"];
  const __1 = _s_0["table"];
  const __2 = _s_0["floors"];
  const _sp_0 = _s_0["screen"];
  const __3 = _s_0["items"];
  const __4 = _s_0["board"];
  const __5 = _s_0["checks"];
  const _disputes_0 = _s_0["disputes"];
  const __6 = _s_0["res"];
  const __7 = _s_0["alerts"];
  const _f_0 = _s_0["fleet"];
  if (_e_0.$ === "Untrusted") {
    return {$: "Deny"};
  } else if (_e_0.$ === "Tick") {
    return {$: "Deny"};
  } else if (_e_0.$ === "Notice") {
    return {$: "Deny"};
  } else if (_e_0.$ === "Report") {
    const _host_0 = _e_0["host"];
    const _seq_0 = _e_0["seq"];
    const _sample_0 = _e_0["sample"];
    const _now_0 = _e_0["now"];
    return $______core_kernel_report(_f_0, _host_0, _seq_0, _sample_0, _now_0);
  } else if (_e_0.$ === "Classify") {
    const _seal_0 = _e_0["seal"];
    const _floor_0 = _e_0["floor"];
    return $Bool_pick((0 < _seal_0), {$: "FloorSet", "seal": _seal_0, "floor": _floor_0}, {$: "Deny"});
  } else if (_e_0.$ === "PresenceAt") {
    const _pr_0 = _e_0["presence"];
    return {$: "ScreenSet", "screen": $$______core_kernel_screen_set_presence(_sp_0, _pr_0)};
  } else if (_e_0.$ === "ScreenSig") {
    const _sig_0 = _e_0["sig"];
    return $______core_kernel_screen_signal(_p_0, _sp_0, _sig_0);
  } else if (_e_0.$ === "Brake") {
    const _dev_0 = _e_0["device"];
    const _c_0 = _e_0["cut"];
    return $Bool_pick($$______core_kernel_member(_p_0, _dev_0), $$______core_kernel_cut(_p_0, _sp_0, _disputes_0, _c_0), {$: "Deny"});
  } else if (_e_0.$ === "Owner") {
    const _dev_1 = _e_0["device"];
    const _rev_0 = _e_0["rev"];
    const _now_1 = _e_0["now"];
    const _cmd_0 = _e_0["order"];
    const _x_0 = $$Bool_not($$______core_kernel_owner_needs_rev(_cmd_0));
    const _x_1 = $$Nat_is_eq(_rev_0, _n_0);
    const _rev_ok_0 = (_x_0 || _x_1);
    return $Bool_pick($$Bool_and($$______core_kernel_member(_p_0, _dev_1), _rev_ok_0), $$______core_kernel_order({$: "St", "next": _n_0, "policy": _p_0, "budget": __0, "table": __1, "floors": __2, "screen": _sp_0, "items": __3, "board": __4, "checks": __5, "disputes": _disputes_0, "res": __6, "alerts": __7, "fleet": _f_0}, _now_1, _cmd_0), {$: "Deny"});
  } else if (_e_0.$ === "Propose") {
    const _rev_1 = _e_0["rev"];
    const _now_2 = _e_0["now"];
    const _req_0 = _e_0["request"];
    return $Bool_pick($$Nat_is_eq(_rev_1, _n_0), $$______core_kernel_request({$: "St", "next": _n_0, "policy": _p_0, "budget": __0, "table": __1, "floors": __2, "screen": _sp_0, "items": __3, "board": __4, "checks": __5, "disputes": _disputes_0, "res": __6, "alerts": __7, "fleet": _f_0}, _now_2, _req_0), {$: "Deny"});
  } else {
    const _now_3 = _e_0["now"];
    const _r_0 = _e_0["record"];
    return $______core_kernel_record({$: "St", "next": _n_0, "policy": _p_0, "budget": __0, "table": __1, "floors": __2, "screen": _sp_0, "items": __3, "board": __4, "checks": __5, "disputes": _disputes_0, "res": __6, "alerts": __7, "fleet": _f_0}, _now_3, _r_0);
  }
}

function $______src_fold_ops_clamp_now(_raw_0, _last_at_0) {
  return $Bool_pick($$Nat_is_le(_last_at_0, _raw_0), _raw_0, _last_at_0);
}

function $______src_fold_ops_apply_setup(_s0_0, _ts_0, _sunset_0) {
  const _s1_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s0_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s0_0), "now": _ts_0, "order": {$: "Renew", "sunset": _sunset_0}}));
  const _s2_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s1_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s1_0), "now": _ts_0, "order": {$: "Resume"}}));
  const _s3_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s2_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s2_0), "now": _ts_0, "order": {$: "Configure", "edit": {$: "SourceRight", "key": 1, "allow": true}}}));
  const _s4_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s3_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s3_0), "now": _ts_0, "order": {$: "Configure", "edit": {$: "RouteRight", "dest": 2, "grade": 3}}}));
  const _s5_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s4_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s4_0), "now": _ts_0, "order": {$: "Configure", "edit": {$: "RouteRight", "dest": 0, "grade": 1}}}));
  return $______src_fold_ops_core_step_state($$______core_kernel_step(_s5_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s5_0), "now": _ts_0, "order": {$: "Quiet", "on": true, "exception": 1}}));
}

function $Map_set(_m_0, _key_0, _x_0) {
  if (_m_0.$ === "MTip") {
    return {$: "MLeaf", "key": _key_0, "val": _x_0};
  } else if (_m_0.$ === "MLeaf") {
    const _k_0 = _m_0["key"];
    const _v_0 = _m_0["val"];
    return $Map_set_fin($$Map_upd_leaf(_v_0, _x_0, _k_0, _key_0));
  } else {
    const _pos_0 = _m_0["pos"];
    const _lo_0 = _m_0["lo"];
    const _hi_0 = _m_0["hi"];
    return $Map_set_fin($$Map_upd_go({$: "MNode", "pos": _pos_0, "lo": _lo_0, "hi": _hi_0}, _x_0, $$Map_bit(_key_0, _pos_0)));
  }
}

function $______src_fold_apply_job_res(_c_0, _cm_0, _eid_0, _u_0, _qs_0, _se_0, _eq_0, _rej_0) {
  const _jobs2_0 = _u_0["jobs"];
  const _order2_0 = _u_0["order"];
  return {$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs2_0, "job_order": _order2_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
}

function $______src_fold_ops_upsert_job(_jobs_0, _order_0, _key_0, _nm_0, _st_0, _ask_0, _rep_0, _nxt_0, _ts_0) {
  return $______src_fold_ops_upsert_job_m($$______src_model_get_job(_jobs_0, _key_0), _jobs_0, _order_0, _key_0, _nm_0, _st_0, _ask_0, _rep_0, _nxt_0, _ts_0);
}

function $______src_fold_ops_amend_open_qs($0, $1, $2, $3) {
  for (;;) {
    {
      const _qs_0 = $0;
      const _c_0 = $1;
      const _jk_0 = $2;
      const _ts_0 = $3;
      if (_qs_0.$ === "Nil") {
        return _c_0;
      } else {
        const _t_0 = _qs_0["head"];
        const _it_0 = _t_0["item_id"];
        const _qjk_0 = _t_0["job_key"];
        const _t_1 = _t_0["status"];
        if (_t_1.$ === "QsOpen") {
          const _rest_0 = _qs_0["tail"];
          $0 = _rest_0;
          $1 = $$______src_fold_ops_amend_open_q_step((_qjk_0 === _jk_0), _c_0, _it_0, _ts_0);
          $2 = _jk_0;
          $3 = _ts_0;
          continue;
        } else {
          const _rest_1 = _qs_0["tail"];
          $0 = _rest_1;
          $1 = _c_0;
          $2 = _jk_0;
          $3 = _ts_0;
          continue;
        }
      }
    }
  }
}

function $______src_fold_ops_apply_ask(_app_0, _ts_0, _eid_0, _seal_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0) {
  const _c0_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _pol_0 = $$______src_fold_ops_cm_policy(_cm_0);
  const _eff_0 = $$______rules_channel_kernel_effective_risk($$______src_model_policy_board_floor(_pol_0), $$______src_model_policy_card_floor(_pol_0, _jk_0), $$______src_model_kind_risk(_kd_0));
  const _n0_0 = $$______src_fold_ops_core_next(_c0_0);
  const _c1_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c0_0, {$: "Owner", "device": 0, "rev": _n0_0, "now": _ts_0, "order": {$: "Accept", "area": _n0_0, "keeper": 1, "limit": 0, "req_checks": {$: "Con", "head": 1, "tail": {$: "Nil"}}, "after": {$: "Nil"}}}));
  const _c2_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c1_0, {$: "Classify", "seal": _seal_0, "floor": $$______src_model_risk_to_core(_eff_0)}));
  const _out_0 = $$______core_kernel_step(_c2_0, {$: "Propose", "rev": $$______src_fold_ops_core_next(_c2_0), "now": _ts_0, "request": {$: "Ask", "item": _n0_0, "plan": $$______src_fold_ops_make_plan(_seal_0, _ts_0)}});
  return $______src_fold_ops_finish_ask({$: "AppState", "core": _c0_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _eid_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0, _ts_0, _seal_0, _out_0);
}

function $______src_fold_ops_apply_replace(_app_0, _ts_0, _eid_0, _seal_0, _oq_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0) {
  const _c0_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_apply_replace_m($$______src_model_q_find(_qs_0, _oq_0), {$: "AppState", "core": _c0_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_0, _eid_0, _seal_0, _oq_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0);
}

function $______src_fold_ops_apply_answer_res(_app_0, _eid_0, _qid_0, _ch_0, _sg_0, _ts_0, _res_0) {
  const __0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  if (_res_0.$ === "AnsReleased") {
    const _s2_0 = _res_0["state"];
    const _fence_0 = _res_0["fence"];
    return {$: "AppState", "core": _s2_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": $$______src_fold_ops_set_q_state(_qs_0, _qid_0, {$: "QsAnswered", "choice": _ch_0, "fence": _fence_0, "at": _ts_0, "signed": _sg_0}), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else if (_res_0.$ === "AnsClosed") {
    const _s2_1 = _res_0["state"];
    return {$: "AppState", "core": _s2_1, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": $$______src_fold_ops_set_q_state(_qs_0, _qid_0, {$: "QsRefused", "at": _ts_0, "signed": _sg_0}), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else {
    const _why_0 = _res_0["reason"];
    return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, _why_0)};
  }
}

function $______src_fold_ops_try_answer(_app_0, _qid_0, _seal_0, _choice_0, _signed_0, _ts_0) {
  const _core_0 = _app_0["core"];
  const _qs_0 = _app_0["questions"];
  return $______src_fold_ops_try_answer_m(_core_0, $$______src_model_q_find(_qs_0, _qid_0), _qid_0, _seal_0, _choice_0, _signed_0, _ts_0);
}

function $______src_fold_ops_apply_dismiss(_app_0, _ts_0, _eid_0, _qid_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_finish_dismiss({$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _eid_0, _qid_0, _ts_0, $$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_0, "order": {$: "DismissQ", "qid": _qid_0}}));
}

function $______src_fold_ops_apply_withdraw(_app_0, _ts_0, _eid_0, _qid_0, _r_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_finish_withdraw({$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _eid_0, _qid_0, _r_0, _ts_0, $$______core_kernel_step(_c_0, {$: "RecordAt", "now": _ts_0, "record": {$: "WithdrawQ", "qid": _qid_0, "reason": _r_0}}));
}

function $______src_fold_ops_mark_seen_job(_jobs_0, _key_0, _ts_0) {
  return $______src_fold_ops_mark_seen_m($$______src_model_get_job(_jobs_0, _key_0), _jobs_0, _key_0, _ts_0);
}

function $______src_fold_ops_core_next(_s_0) {
  const _n_0 = _s_0["next"];
  return _n_0;
}

function $______src_fold_ops_apply_clock_reset(_s0_0, _ts_0) {
  const _s1_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_s0_0, {$: "Brake", "device": 0, "cut": {$: "Revoke"}}));
  return $______src_fold_ops_core_step_state($$______core_kernel_step(_s1_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_s1_0), "now": _ts_0, "order": {$: "Renew", "sunset": 0}}));
}

function $______src_fold_ops_apply_policy(_app_0, _ts_0, _eid_0, _scope_0, _key_0, _level_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _lv_0 = $$______src_model_parse_risk(_level_0);
  const _signers_0 = (_scope_0 === "signers");
  const _x_0 = (_scope_0 === "board");
  const _is_board_0 = (_signers_0 || _x_0);
  const _is_card_0 = (_scope_0 === "card");
  const _pol0_0 = $$______src_fold_ops_cm_policy(_cm_0);
  const _raised_0 = $$Bool_pick(_is_board_0, $$______src_model_policy_raise_board(_pol0_0, _lv_0), $$Bool_pick(_is_card_0, $$______src_model_policy_raise_card(_pol0_0, _key_0, _lv_0), _pol0_0));
  const _pol2_0 = $$Bool_pick(_signers_0, $$______src_model_set_signers(_raised_0, _key_0), _raised_0);
  const _c2_0 = $$Bool_pick($$Bool_and((_is_board_0 || _is_card_0), $$______rules_channel_kernel_risk_needs_sig(_lv_0)), $$______src_fold_ops_reclassify_open_qs(_qs_0, _c_0, _is_board_0, _key_0, $$______src_model_risk_to_core(_lv_0)), _c_0);
  return {$: "AppState", "core": _c2_0, "clock": $$______src_fold_ops_with_policy(_cm_0, _ts_0, _pol2_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
}

function $______src_fold_ops_apply_hold_start(_app_0, _ts_0, _eid_0, _op_0, _qid_0, _seal_0, _card_rev_0, _ctx_sha_0, _delay_0, _sign_text_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _pol_0 = $$______src_fold_ops_cm_policy(_cm_0);
  const _st_0 = $$______rules_hold_kernel_receive({$: "HNone"}, _ts_0, _delay_0);
  const _hs2_0 = $$______src_model_hold_put($$______src_model_policy_holds(_pol_0), _eid_0, {$: "HoldRec", "hold_eid": _eid_0, "op": _op_0, "qid": _qid_0, "seal": _seal_0, "card_rev": _card_rev_0, "ctx_sha": _ctx_sha_0, "sign_text": _sign_text_0, "state": _st_0});
  return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_with_policy(_cm_0, _ts_0, $$______src_model_policy_set_holds(_pol_0, _hs2_0)), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "held"), "eid_qid": _eq_0, "rejections": _rej_0};
}

function $______src_fold_ops_apply_hold_shown(_app_0, _ts_0, _eid_0, _hid_0, _tty_0, _tot_0, _bot_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_finish_hold_shown($$______src_model_hold_find($$______src_model_policy_holds($$______src_fold_ops_cm_policy(_cm_0)), _hid_0), {$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_0, _eid_0, _hid_0, _tty_0, _tot_0, _bot_0);
}

function $______src_fold_ops_apply_hold_cancel(_app_0, _ts_0, _eid_0, _hid_0, _reason_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_finish_hold_cancel($$______src_model_hold_find($$______src_model_policy_holds($$______src_fold_ops_cm_policy(_cm_0)), _hid_0), {$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_0, _eid_0, _hid_0, _reason_0);
}

function $______src_fold_ops_apply_hold_commit(_app_0, _ts_0, _eid_0, _hid_0) {
  const _c_0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  return $______src_fold_ops_finish_hold_commit($$______src_model_hold_find($$______src_model_policy_holds($$______src_fold_ops_cm_policy(_cm_0)), _hid_0), {$: "AppState", "core": _c_0, "clock": _cm_0, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": _se_0, "eid_qid": _eq_0, "rejections": _rej_0}, _ts_0, _eid_0, _hid_0);
}

function $Map_bit_go_chr(_t_0, _r_0) {
  const _c2_0 = _r_0["fst"];
  const _b_0 = _r_0["snd"];
  return {$: "Tuple", "fst": (_c2_0 + _t_0), "snd": _b_0};
}

function $Map_bit_go_rec(_c_0, _r_0) {
  const _t2_0 = _r_0["fst"];
  const _b_0 = _r_0["snd"];
  return {$: "Tuple", "fst": (_c_0 + _t2_0), "snd": _b_0};
}

function $______src_board_waiting_q_title(_mq_0, _fallback_0) {
  if (_mq_0.$ === "Some") {
    const _t_0 = _mq_0["value"];
    const _ti_0 = _t_0["title"];
    return _ti_0;
  } else {
    return _fallback_0;
  }
}

function $______src_board_cons_sec(_label_0, _body_0, _rest_0) {
  return $Bool_pick($$String_is_empty(_body_0), _rest_0, {$: "Con", "head": {$: "CSec", "label": _label_0, "body": _body_0}, "tail": _rest_0});
}

function $______src_words_w_next() {
  return "接下來";
}

function $______src_wait_path_prose(_step_0) {
  const _s_0 = _step_0["prose"];
  return _s_0;
}

function $______src_wait_path_parse(_raw_0) {
  return $______src_wait_path_marker("@after ", _raw_0, _raw_0);
}

function $______src_words_w_last_reply() {
  return "最近的回覆";
}

function $______src_words_w_asked_for() {
  return "交代的事";
}

function $______src_model_q_needs_sig(_core_0, _q_0) {
  const _fls_0 = _core_0["floors"];
  const _seal_0 = _q_0["seal"];
  const _kind_0 = _q_0["kind"];
  const _x_0 = $$Bool_not($$______src_words_kind_is_undoable(_kind_0));
  const _x_1 = $$Bool_not($$______core_kernel_floor_safe(_fls_0, _seal_0));
  return (_x_0 || _x_1);
}

function $______src_words_w_stands_still() {
  return "看板只會記錄你的回答。";
}

function $______src_words_kind_label(_k_0) {
  return $Bool_pick((_k_0 === "choice"), "選一個方向", $$Bool_pick((_k_0 === "draft"), "寫草稿", $$Bool_pick((_k_0 === "local"), "改那台電腦上的檔案", $$Bool_pick((_k_0 === "work"), "開始一件工作", $$Bool_pick((_k_0 === "setting"), "改設定", $$Bool_pick((_k_0 === "send"), "寄出或傳給別人", $$Bool_pick((_k_0 === "invite"), "寄出邀請", $$Bool_pick((_k_0 === "publish"), "公開發布", $$Bool_pick((_k_0 === "delete"), "刪除", $$Bool_pick((_k_0 === "pay"), "付款", $$Bool_pick((_k_0 === "access"), "改誰能存取", $$______src_words_w_unknown_kind())))))))))));
}

function $______src_words_w_details_lead() {
  return "提問者打算這樣做：";
}

function $______src_board_q_actions(_qid_0, _needs_sig_0) {
  if (_needs_sig_0) {
    return {$: "Con", "head": {$: "QaSign", "qid": _qid_0, "label": "簽章同意"}, "tail": {$: "Con", "head": {$: "QaDismiss", "qid": _qid_0, "label": "不用問了"}, "tail": {$: "Nil"}}};
  } else {
    return {$: "Con", "head": {$: "QaApprove", "qid": _qid_0, "label": "同意"}, "tail": {$: "Con", "head": {$: "QaDismiss", "qid": _qid_0, "label": "不用問了"}, "tail": {$: "Nil"}}};
  }
}

function $______src_model_job_group_st(_st_0, _news_at_0, _seen_at_0, _waiting_0) {
  if (_waiting_0) {
    return {$: "GrpWaiting"};
  } else {
    return $Bool_pick((_st_0 === "done"), $$Bool_pick($$______rules_kernel_review(_news_at_0, _seen_at_0), {$: "GrpReady"}, {$: "GrpDone"}), $$Bool_pick((_st_0 === "running"), {$: "GrpWorking"}, {$: "GrpStopped"}));
  }
}

function $______rules_kernel_waiting(_blocked_0, _question_0) {
  return (_blocked_0 || _question_0);
}

function $______src_model_job_has_open_q(_qs_0, _key_0) {
  return $______src_model_opt_is_some($$______src_model_q_open_for_job(_qs_0, _key_0));
}

function $______src_order_earlier(_first_0, _row_0, _head_0, _tail_0, _more_0) {
  if (_first_0) {
    return {$: "Con", "head": _row_0, "tail": {$: "Con", "head": _head_0, "tail": _tail_0}};
  } else {
    return {$: "Con", "head": _head_0, "tail": _more_0(_row_0)};
  }
}

function $______rules_kernel_before(_incoming_0, _head_0) {
  return $Nat_is_le(_head_0, _incoming_0);
}

function $______src_escape_read_nat_48_if(_ok_0, _s_0) {
  if (_ok_0) {
    return $______src_escape_read_nat(_s_0);
  } else {
    return {$: "None"};
  }
}

function $______src_escape_fits_u48_str(_s_0) {
  if (_s_0 === "") {
    return false;
  } else {
    const _c_0 = _s_0.slice(0, char_len(_s_0));
    const _t_0 = _s_0.slice(char_len(_s_0));
    const _raw_0 = (_c_0 + _t_0);
    const _tr_0 = $$______src_escape_trim_zeros(_raw_0);
    const _n_0 = $$______src_escape_str_len_u32(_tr_0, 0);
    const _x_0 = (_n_0 < 15);
    const _x_1 = $$Bool_and((_n_0 === 15), $$______src_escape_lex_le(_tr_0, "281474976710650"));
    return $Bool_and($$______src_escape_all_digits(_raw_0), (_x_0 || _x_1));
  }
}

function $______src_scan_decode_go($0, $1, $2) {
  for (;;) {
    {
      const _s_0 = $0;
      const _esc_0 = $1;
      const _k_0 = $2;
      if (_s_0 === "") {
        if (!_esc_0) {
          return $______src_scan_finish(_k_0, {$: "Some", "value": ""});
        } else {
          return $______src_scan_finish(_k_0, {$: "None"});
        }
      } else {
        const _c_0 = _s_0.slice(0, char_len(_s_0));
        const _t_0 = _s_0.slice(char_len(_s_0));
        if (_esc_0) {
          $0 = _t_0;
          $1 = false;
          $2 = {$: "Code", "c": _c_0, "rest": _k_0};
          continue;
        } else {
          $0 = _t_0;
          $1 = $$______src_escape_is_bs(_c_0);
          $2 = {$: "Plain", "c": _c_0, "rest": _k_0};
          continue;
        }
      }
    }
  }
}

function $______src_codec_pull_bool_sp(_sp_0) {
  if (_sp_0.$ === "SpNone") {
    return {$: "PNone"};
  } else {
    const _raw_0 = _sp_0["head"];
    const _rest_0 = _sp_0["rest"];
    return $______src_codec_pull_bool_r($$______src_escape_read_bool(_raw_0), _rest_0);
  }
}

function $______src_fnv_fnv_utf8_2(_h_0, _c_0) {
  const _x_0 = (6 >= 32 ? 0 : (_c_0 >>> 6) >>> 0);
  const _x_1 = ((_x_0 & 31) >>> 0);
  const _b0_0 = ((192 | _x_1) >>> 0);
  const _x_2 = ((_c_0 & 63) >>> 0);
  const _b1_0 = ((128 | _x_2) >>> 0);
  return $______src_fnv_fnv_byte($$______src_fnv_fnv_byte(_h_0, _b0_0), _b1_0);
}

function $______src_fnv_fnv_char_hi(_h_0, _c_0, _lt3_0) {
  if (_lt3_0) {
    return $______src_fnv_fnv_utf8_3(_h_0, _c_0);
  } else {
    return $______src_fnv_fnv_utf8_4(_h_0, _c_0);
  }
}

function $______src_display_repeat($0, $1, $2) {
  for (;;) {
    {
      const _n_0 = $0;
      const _part_0 = $1;
      const _out_0 = $2;
      if (_n_0 == 0) {
        return _out_0;
      } else {
        const _p_0 = (_n_0 - 1);
        $0 = _p_0;
        $1 = _part_0;
        $2 = (_part_0 + _out_0);
        continue;
      }
    }
  }
}

function $______core_kernel_gate(_s_0, _d_0) {
  const _n_0 = _s_0["next"];
  const _p_0 = _s_0["policy"];
  const _b_0 = _s_0["budget"];
  const _t_0 = _s_0["table"];
  const _fls_0 = _s_0["floors"];
  const __0 = _s_0["screen"];
  const _items_0 = _s_0["items"];
  const _board_0 = _s_0["board"];
  const _disputes_0 = _s_0["disputes"];
  if (_d_0.$ === "Start") {
    const _fence_0 = _d_0["fence"];
    const _area_0 = _d_0["area"];
    const _item_0 = _d_0["item"];
    const _qid_0 = _d_0["qid"];
    const _keeper_0 = _d_0["keeper"];
    const _t_1 = _d_0["plan"];
    const _seal_0 = _t_1["seal"];
    const _scope_0 = _t_1["scope"];
    const __5 = _t_1["cost"];
    const _dl_0 = _t_1["deadline"];
    const __6 = _t_1["claim"];
    const _path_0 = _t_1["path"];
    const _now_0 = _d_0["began"];
    const _cell_0 = $$______core_kernel_item_lookup(_items_0, _item_0);
    const _x_0 = $$Nat_is_eq(_qid_0, 0);
    const _x_1 = $$______core_kernel_q_is_open($$______core_kernel_q_lookup(_board_0, _qid_0));
    const _q_ok_0 = (_x_0 || _x_1);
    return $Bool_and($$______core_kernel_active(_p_0, _now_0), $$Bool_and($$______core_kernel_open_scope(_p_0, _scope_0), $$Bool_and($$Nat_is_eq(_fence_0, _n_0), $$Bool_and((0 < _seal_0), $$Bool_and($$______core_kernel_has_floor(_fls_0, _seal_0), $$Bool_and((_now_0 < _dl_0), $$Bool_and($$______core_kernel_allowed(_t_0, _path_0), $$Bool_and($$______core_kernel_solvent($$______core_kernel_debit(_b_0, {$: "PlanOf", "seal": _seal_0, "scope": _scope_0, "cost": __5, "deadline": _dl_0, "claim": __6, "path": _path_0})), $$Bool_and($$Bool_not($$______core_kernel_area_running(_items_0, _area_0)), $$Bool_and($$______core_kernel_item_start_ok(_cell_0, _area_0, _keeper_0, {$: "PlanOf", "seal": _seal_0, "scope": _scope_0, "cost": __5, "deadline": _dl_0, "claim": __6, "path": _path_0}), $$Bool_and(_q_ok_0, $$Bool_and($$Bool_not($$______core_kernel_has_other_open_q(_board_0, _item_0, _qid_0)), $$Bool_not($$______core_kernel_work_blocked(_disputes_0, _item_0, $$______core_kernel_item_after(_cell_0)))))))))))))));
  } else if (_d_0.$ === "ScreenStart") {
    const _fence_1 = _d_0["fence"];
    const _act_0 = _d_0["act"];
    const _hold_0 = _d_0["hold"];
    const _cur_0 = _d_0["current_pic"];
    const _origin_0 = _d_0["origin"];
    const _same_0 = _d_0["same"];
    const _cid_0 = _d_0["claim_id"];
    const _restrict_0 = _d_0["restrict"];
    const _now_1 = _d_0["now"];
    return $Bool_and($$Nat_is_eq(_fence_1, _n_0), $$______core_kernel_screen_gate(_p_0, __0, _act_0, _hold_0, _cur_0, _origin_0, _same_0, _cid_0, _restrict_0, _now_1));
  } else if (_d_0.$ === "Ring") {
    const _now_2 = _d_0["now"];
    return $______core_kernel_active(_p_0, _now_2);
  } else {
    return true;
  }
}

function $______core_kernel_advance(_s_0, _d_0) {
  const _n_0 = _s_0["next"];
  const _p_0 = _s_0["policy"];
  const _b_0 = _s_0["budget"];
  const _t_0 = _s_0["table"];
  const _fls_0 = _s_0["floors"];
  const _sp_0 = _s_0["screen"];
  const _items_0 = _s_0["items"];
  const _board_0 = _s_0["board"];
  const _checks_0 = _s_0["checks"];
  const _disputes_0 = _s_0["disputes"];
  const _res_0 = _s_0["res"];
  const _a_0 = _s_0["alerts"];
  const _f_0 = _s_0["fleet"];
  if (_d_0.$ === "Deny") {
    return {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "LateAnswer") {
    return {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "AskWhich") {
    return {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "SameAttempt") {
    return {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "Govern") {
    const _policy_0 = _d_0["policy"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _policy_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "StopBoth") {
    const _policy_1 = _d_0["policy"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _policy_1, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": $$______core_kernel_screen_latch_stop(_sp_0), "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ResumeActorOnly") {
    const _policy_2 = _d_0["policy"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _policy_2, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": $$______core_kernel_screen_resume_actor(_sp_0), "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ConfigureTo") {
    const _table_0 = _d_0["table"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _table_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "FloorSet") {
    const _seal_0 = _d_0["seal"];
    const _floor_0 = _d_0["floor"];
    const _joined_0 = $$______core_kernel_risk_join_cell($$______core_kernel_floor_lookup(_fls_0, _seal_0), _floor_0);
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": {$: "Con", "head": {$: "FloorAt", "seal": _seal_0, "floor": _joined_0}, "tail": _fls_0}, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ScreenSet") {
    const _new_sp_0 = _d_0["screen"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _new_sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ItemNote") {
    const _it_0 = _d_0["item"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": $$______core_kernel_item_put(_items_0, $$______core_kernel_item_id_of(_it_0), _it_0), "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "BoardNote") {
    const _new_board_0 = _d_0["board"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _new_board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "CheckAdded") {
    const _rec_0 = _d_0["rec"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": {$: "Con", "head": _rec_0, "tail": _checks_0}, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "DisputeNote") {
    const _policy_3 = _d_0["policy"];
    const _new_disps_0 = _d_0["disputes"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _policy_3, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _new_disps_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ResDone") {
    const _rid_0 = _d_0["res_id"];
    const _vres_0 = _d_0["vres"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": {$: "Con", "head": {$: "ResAt", "res_id": _rid_0, "vres": _vres_0}, "tail": _res_0}, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "JobClosed") {
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "Start") {
    const _fence_0 = _d_0["fence"];
    const _item_0 = _d_0["item"];
    const _qid_0 = _d_0["qid"];
    const _plan_0 = _d_0["plan"];
    const _now_0 = _d_0["began"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": $$______core_kernel_spend_rule(_p_0, _item_0), "budget": $$______core_kernel_debit(_b_0, _plan_0), "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": $$______core_kernel_item_set_running(_items_0, _item_0, _fence_0, _now_0), "board": $$______core_kernel_spend_q(_board_0, _qid_0, _fence_0), "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "ScreenStart") {
    const _cid_0 = _d_0["claim_id"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": $$______core_kernel_screen_spend_claim(_sp_0, _cid_0), "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": _f_0};
  } else if (_d_0.$ === "Ring") {
    const _matter_0 = _d_0["matter"];
    const _ver_0 = _d_0["version"];
    const _edge_0 = _d_0["edge"];
    const _count_0 = _d_0["count"];
    return {$: "St", "next": nat_chk(_n_0 + 1), "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": $$______core_kernel_told(_a_0, _matter_0, _ver_0, _edge_0, _count_0), "fleet": _f_0};
  } else {
    const _host_0 = _d_0["host"];
    const _seq_0 = _d_0["seq"];
    const _at_0 = _d_0["sample"];
    return {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _items_0, "board": _board_0, "checks": _checks_0, "disputes": _disputes_0, "res": _res_0, "alerts": _a_0, "fleet": $$______core_kernel_observed(_f_0, _host_0, _seq_0, _at_0)};
  }
}

function $______core_kernel_report(_f_0, _host_0, _seq_0, _at_0, _now_0) {
  const _seqs_0 = _f_0["sequences"];
  const _times_0 = _f_0["samples"];
  const _x_0 = $$______core_kernel_get(_seqs_0, _host_0);
  const _ok_0 = $$Bool_and((_x_0 < _seq_0), $$Bool_and($$Nat_is_le($$______core_kernel_get(_times_0, _host_0), _at_0), $$Nat_is_le(_at_0, _now_0)));
  return $Bool_pick(_ok_0, {$: "NewReport", "host": _host_0, "seq": _seq_0, "sample": _at_0}, {$: "Deny"});
}

function $______core_kernel_screen_set_presence(_sp_0, _pr_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pre_0 = _sp_0["preapproved"];
  const _l_0 = _sp_0["latches"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": _l_0, "vault": _vault_0};
}

function $______core_kernel_screen_signal(_p_0, _sp_0, _sig_0) {
  const _end_0 = _p_0["sunset"];
  const _ds_0 = _p_0["devices"];
  const _xs_0 = _p_0["frozen"];
  const _r_0 = _p_0["rule"];
  const _z_0 = _p_0["quiet"];
  const _x_0 = _p_0["exception"];
  if (_sig_0.$ === "StopThere") {
    return {$: "StopBoth", "policy": {$: "Guard", "stopped": true, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else {
    return {$: "ScreenSet", "screen": $$______core_kernel_screen_resume_screen(_sp_0)};
  }
}

function $______core_kernel_member(_p_0, _dev_0) {
  const _ds_0 = _p_0["devices"];
  return $Nat_is_eq($$______core_kernel_get(_ds_0, _dev_0), 1);
}

function $______core_kernel_cut(_p_0, _sp_0, _disputes_0, _c_0) {
  const __0 = _p_0["stopped"];
  const _end_0 = _p_0["sunset"];
  const _ds_0 = _p_0["devices"];
  const _xs_0 = _p_0["frozen"];
  const _r_0 = _p_0["rule"];
  const _z_0 = _p_0["quiet"];
  const _x_0 = _p_0["exception"];
  if (_c_0.$ === "Stop") {
    return {$: "StopBoth", "policy": {$: "Guard", "stopped": true, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_c_0.$ === "Remove") {
    const _d_0 = _c_0["device"];
    return {$: "Govern", "policy": {$: "Guard", "stopped": __0, "sunset": _end_0, "devices": {$: "Con", "head": {$: "At", "key": _d_0, "value": 0}, "tail": _ds_0}, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_c_0.$ === "Revoke") {
    return {$: "Govern", "policy": {$: "Guard", "stopped": __0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": {$: "Never"}, "quiet": _z_0, "exception": _x_0}};
  } else if (_c_0.$ === "Correct") {
    const _k_0 = _c_0["scope"];
    return {$: "Govern", "policy": {$: "Guard", "stopped": __0, "sunset": _end_0, "devices": _ds_0, "frozen": {$: "Con", "head": {$: "At", "key": _k_0, "value": 1}, "tail": _xs_0}, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_c_0.$ === "Dispute") {
    const _item_0 = _c_0["item"];
    const _scope_0 = _c_0["scope"];
    return {$: "DisputeNote", "policy": $$______core_kernel_apply_correction_policy({$: "Guard", "stopped": __0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _scope_0), "disputes": {$: "Con", "head": {$: "DispAt", "work": _item_0, "phase": {$: "DispOpen", "scope": _scope_0}}, "tail": _disputes_0}};
  } else if (_c_0.$ === "RevokeScreenCap") {
    const _cap_0 = _c_0["cap"];
    return {$: "ScreenSet", "screen": $$______core_kernel_screen_set_actor_cap(_sp_0, _cap_0, 0)};
  } else {
    const _sid_0 = _c_0["step_id"];
    return {$: "ScreenSet", "screen": $$______core_kernel_screen_set_preapprove(_sp_0, _sid_0, 0)};
  }
}

function $______core_kernel_owner_needs_rev(_cmd_0) {
  if (_cmd_0.$ === "AnswerQ") {
    return false;
  } else {
    return true;
  }
}

function $______core_kernel_order(_s_0, _now_0, _cmd_0) {
  const _n_0 = _s_0["next"];
  const _t_0 = _s_0["policy"];
  const _h_0 = _t_0["stopped"];
  const _end_0 = _t_0["sunset"];
  const _ds_0 = _t_0["devices"];
  const _xs_0 = _t_0["frozen"];
  const _r_0 = _t_0["rule"];
  const _z_0 = _t_0["quiet"];
  const _x_0 = _t_0["exception"];
  const _t_1 = _s_0["table"];
  const _sp_0 = _s_0["screen"];
  const _items_0 = _s_0["items"];
  const _board_0 = _s_0["board"];
  const _disputes_0 = _s_0["disputes"];
  if (_cmd_0.$ === "Resume") {
    return {$: "ResumeActorOnly", "policy": {$: "Guard", "stopped": false, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_cmd_0.$ === "Renew") {
    const _new_end_0 = _cmd_0["sunset"];
    return {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _new_end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_cmd_0.$ === "Enroll") {
    return {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": {$: "Con", "head": {$: "At", "key": _n_0, "value": 1}, "tail": _ds_0}, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_cmd_0.$ === "Restore") {
    const _k_0 = _cmd_0["scope"];
    return {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": {$: "Con", "head": {$: "At", "key": _k_0, "value": 0}, "tail": _xs_0}, "rule": _r_0, "quiet": _z_0, "exception": _x_0}};
  } else if (_cmd_0.$ === "Grant") {
    const _k_1 = _cmd_0["scope"];
    const _term_0 = _cmd_0["end"];
    const _family_0 = _cmd_0["family"];
    return $Bool_pick($$Bool_and($$______core_kernel_active({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _now_0), $$Bool_and($$______core_kernel_open_scope({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _k_1), (_now_0 < _term_0))), {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": {$: "Permit", "scope": _k_1, "end": _term_0, "family": _family_0}, "quiet": _z_0, "exception": _x_0}}, {$: "Deny"});
  } else if (_cmd_0.$ === "GrantOnce") {
    const _task_0 = _cmd_0["task"];
    const _k_2 = _cmd_0["scope"];
    const _family_1 = _cmd_0["family"];
    return $Bool_pick($$Bool_and($$______core_kernel_active({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _now_0), $$Bool_and((0 < _task_0), $$______core_kernel_open_scope({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _k_2))), {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": {$: "OneShot", "task": _task_0, "scope": _k_2, "family": _family_1}, "quiet": _z_0, "exception": _x_0}}, {$: "Deny"});
  } else if (_cmd_0.$ === "Configure") {
    const _e_0 = _cmd_0["edit"];
    return {$: "ConfigureTo", "table": $$______core_kernel_edit(_t_1, _e_0)};
  } else if (_cmd_0.$ === "Quiet") {
    const _on_0 = _cmd_0["on"];
    const _exception_0 = _cmd_0["exception"];
    return {$: "Govern", "policy": {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _on_0, "exception": _exception_0}};
  } else if (_cmd_0.$ === "SetOwnerSwitch") {
    const _cap_0 = _cmd_0["cap"];
    const _on_1 = _cmd_0["on"];
    return {$: "ScreenSet", "screen": $$______core_kernel_screen_set_owner_sw(_sp_0, _cap_0, _on_1)};
  } else if (_cmd_0.$ === "GrantScreenCap") {
    const _cap_1 = _cmd_0["cap"];
    const _cap_end_0 = _cmd_0["end"];
    return $Bool_pick($$Bool_and($$______core_kernel_active({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _now_0), (_now_0 < _cap_end_0)), {$: "ScreenSet", "screen": $$______core_kernel_screen_set_actor_cap(_sp_0, _cap_1, _cap_end_0)}, {$: "Deny"});
  } else if (_cmd_0.$ === "PreapproveScreen") {
    const _sid_0 = _cmd_0["step_id"];
    return $Bool_pick($$Bool_and($$______core_kernel_active({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _now_0), (0 < _sid_0)), {$: "ScreenSet", "screen": $$______core_kernel_screen_set_preapprove(_sp_0, _sid_0, 1)}, {$: "Deny"});
  } else if (_cmd_0.$ === "Accept") {
    const _a_0 = _cmd_0["area"];
    const _who_0 = _cmd_0["keeper"];
    const _lim_0 = _cmd_0["limit"];
    const _reqs_0 = _cmd_0["req_checks"];
    const _after_0 = _cmd_0["after"];
    return $Bool_pick($$Bool_and($$______core_kernel_active({$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, _now_0), $$Bool_and((0 < _who_0), $$______core_kernel_item_is_missing($$______core_kernel_item_lookup(_items_0, _n_0)))), {$: "ItemNote", "item": {$: "ItemOf", "id": _n_0, "area": _a_0, "keeper": _who_0, "ver": 0, "dep_ver": 0, "last_effect": 0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItOpen"}, "evidence_ref": 0}, "receipt": {$: "Taken", "item": _n_0, "area": _a_0, "keeper": _who_0}}, {$: "Deny"});
  } else if (_cmd_0.$ === "AmendNarrow") {
    const _id_0 = _cmd_0["item"];
    const _new_lim_0 = _cmd_0["new_limit"];
    return $______core_kernel_amend_narrow_on(_id_0, _new_lim_0, $$______core_kernel_item_lookup(_items_0, _id_0));
  } else if (_cmd_0.$ === "AmendReplace") {
    const _id_1 = _cmd_0["item"];
    const _who_1 = _cmd_0["keeper"];
    const _new_lim_1 = _cmd_0["new_limit"];
    const _reqs_1 = _cmd_0["req_checks"];
    const _after_1 = _cmd_0["after"];
    const _ev_0 = _cmd_0["evidence"];
    return $______core_kernel_amend_replace_on(_id_1, _who_1, _new_lim_1, _reqs_1, _after_1, _ev_0, $$______core_kernel_item_lookup(_items_0, _id_1));
  } else if (_cmd_0.$ === "UnblockItem") {
    const _id_2 = _cmd_0["item"];
    return $______core_kernel_unblock_on(_id_2, $$______core_kernel_item_lookup(_items_0, _id_2));
  } else if (_cmd_0.$ === "AnswerQ") {
    const _qid_0 = _cmd_0["qid"];
    const _item_ver_0 = _cmd_0["item_ver"];
    const _seal_0 = _cmd_0["seal"];
    return $______core_kernel_answer_q(_n_0, _now_0, _items_0, _qid_0, _item_ver_0, _seal_0, $$______core_kernel_q_lookup(_board_0, _qid_0));
  } else if (_cmd_0.$ === "BareYes") {
    return $______core_kernel_bare_yes(_n_0, _now_0, _items_0, _board_0, $$______core_kernel_q_open_count(_board_0));
  } else if (_cmd_0.$ === "DismissQ") {
    const _qid_1 = _cmd_0["qid"];
    return $______core_kernel_dismiss_q_on(_board_0, _qid_1, $$______core_kernel_q_lookup(_board_0, _qid_1));
  } else if (_cmd_0.$ === "HandOver") {
    const _id_3 = _cmd_0["item"];
    const _who_2 = _cmd_0["keeper"];
    const _isig_0 = _cmd_0["items_sig"];
    const _osig_0 = _cmd_0["objections_sig"];
    const _dsig_0 = _cmd_0["dates_sig"];
    const _ev_1 = _cmd_0["evidence"];
    return $______core_kernel_pass_on(_id_3, _who_2, _isig_0, _osig_0, _dsig_0, _ev_1, $$______core_kernel_item_lookup(_items_0, _id_3));
  } else if (_cmd_0.$ === "ConfirmHandOver") {
    const _id_4 = _cmd_0["item"];
    const _conf_0 = _cmd_0["confirmer"];
    const _isig_1 = _cmd_0["items_sig"];
    const _osig_1 = _cmd_0["objections_sig"];
    const _dsig_1 = _cmd_0["dates_sig"];
    return $______core_kernel_confirm_pass_on(_id_4, _conf_0, _isig_1, _osig_1, _dsig_1, $$______core_kernel_item_lookup(_items_0, _id_4));
  } else if (_cmd_0.$ === "GiveUp") {
    const _id_5 = _cmd_0["item"];
    const _why_0 = _cmd_0["reason"];
    return $______core_kernel_abandon_on(_id_5, _why_0, $$______core_kernel_item_lookup(_items_0, _id_5));
  } else if (_cmd_0.$ === "AcceptRepair") {
    const _w_0 = _cmd_0["item"];
    const _rid_0 = _cmd_0["repair_id"];
    const _seal_1 = _cmd_0["seal"];
    return $______core_kernel_accept_repair_on(_disputes_0, _w_0, _rid_0, _seal_1, {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0}, $$______core_kernel_disp_lookup(_disputes_0, _w_0));
  } else {
    const _ok_0 = $$Bool_and($$______core_kernel_can_close_job(_items_0), $$Bool_not($$______core_kernel_any_item_disputed(_disputes_0, _items_0)));
    return $Bool_pick(_ok_0, {$: "JobClosed"}, {$: "Deny"});
  }
}

function $______core_kernel_request(_s_0, _now_0, _req_0) {
  const _n_0 = _s_0["next"];
  const _p_0 = _s_0["policy"];
  const __1 = _s_0["table"];
  const __2 = _s_0["floors"];
  const _items_0 = _s_0["items"];
  const _board_0 = _s_0["board"];
  const __5 = _s_0["disputes"];
  const __6 = _s_0["res"];
  const __7 = _s_0["alerts"];
  if (_req_0.$ === "Ask") {
    const _id_0 = _req_0["item"];
    const _plan_0 = _req_0["plan"];
    return $Bool_pick($$______core_kernel_present(_p_0, _now_0, _plan_0), $$______core_kernel_ask_on(_n_0, _board_0, _id_0, _plan_0, $$______core_kernel_item_lookup(_items_0, _id_0)), {$: "Deny"});
  } else if (_req_0.$ === "ReplaceQ") {
    const _old_qid_0 = _req_0["old_qid"];
    const _plan_1 = _req_0["plan"];
    return $Bool_pick($$______core_kernel_present(_p_0, _now_0, _plan_1), $$______core_kernel_replace_q_on(_n_0, _items_0, _board_0, _old_qid_0, _plan_1, $$______core_kernel_q_lookup(_board_0, _old_qid_0)), {$: "Deny"});
  } else if (_req_0.$ === "Auto") {
    const _id_1 = _req_0["item"];
    const _plan_2 = _req_0["plan"];
    return $______core_kernel_automatic_on(_n_0, _p_0, __2, _now_0, _id_1, _plan_2, $$______core_kernel_item_lookup(_items_0, _id_1));
  } else if (_req_0.$ === "RunQueued") {
    const _id_2 = _req_0["item"];
    const _plan_3 = _req_0["plan"];
    return $______core_kernel_automatic_on(_n_0, _p_0, __2, _now_0, _id_2, _plan_3, $$______core_kernel_item_lookup(_items_0, _id_2));
  } else if (_req_0.$ === "RetryQ") {
    const _qid_0 = _req_0["qid"];
    return $______core_kernel_retry_on(_qid_0, $$______core_kernel_q_lookup(_board_0, _qid_0));
  } else if (_req_0.$ === "ProposeRepair") {
    const _w_0 = _req_0["item"];
    const _rid_0 = _req_0["repair_id"];
    const _seal_0 = _req_0["seal"];
    return $______core_kernel_propose_repair_on(__5, _w_0, _rid_0, _seal_0, _p_0, $$______core_kernel_disp_lookup(__5, _w_0));
  } else if (_req_0.$ === "Interrupt") {
    const _k_0 = _req_0["scope"];
    const _m_0 = _req_0["matter"];
    const _v_0 = _req_0["version"];
    const _cat_0 = _req_0["category"];
    const _dest_0 = _req_0["dest"];
    const _ok_0 = $$Bool_and($$______core_kernel_open_scope(_p_0, _k_0), $$Bool_and($$______core_kernel_disturbance(_p_0, _cat_0), $$______core_kernel_channel_ok(__1, _dest_0)));
    return $Bool_pick(_ok_0, $$______core_kernel_ring(__7, _n_0, _now_0, _m_0, _v_0), {$: "Deny"});
  } else if (_req_0.$ === "ResOp") {
    const _rid_1 = _req_0["res_id"];
    const _op_0 = _req_0["op"];
    return $Bool_pick($$______core_kernel_active(_p_0, _now_0), $$______core_kernel_res_op_on(_rid_1, $$______core_kernel_res_step($$______core_kernel_res_lookup(__6, _rid_1), _op_0)), {$: "Deny"});
  } else {
    const _act_0 = _req_0["act"];
    const _hold_0 = _req_0["hold"];
    const _cur_0 = _req_0["current_pic"];
    const _origin_0 = _req_0["origin"];
    const _same_0 = _req_0["same"];
    const _cid_0 = _req_0["claim_id"];
    const _restrict_0 = _req_0["restrict"];
    return {$: "ScreenStart", "fence": _n_0, "act": _act_0, "hold": _hold_0, "current_pic": _cur_0, "origin": _origin_0, "same": _same_0, "claim_id": _cid_0, "restrict": _restrict_0, "now": _now_0};
  }
}

function $______core_kernel_record(_s_0, _now_0, _rec_0) {
  const __6 = _s_0["items"];
  const _board_0 = _s_0["board"];
  const __7 = _s_0["checks"];
  const __8 = _s_0["disputes"];
  if (_rec_0.$ === "WithdrawQ") {
    const _qid_0 = _rec_0["qid"];
    const _why_0 = _rec_0["reason"];
    return $______core_kernel_withdraw_q_on(_board_0, _qid_0, _why_0, $$______core_kernel_q_lookup(_board_0, _qid_0));
  } else if (_rec_0.$ === "Ended") {
    const _id_0 = _rec_0["item"];
    const _f_0 = _rec_0["fence"];
    const _at_0 = _rec_0["at"];
    return $______core_kernel_ended_on(_id_0, _f_0, _at_0, _now_0, $$______core_kernel_item_lookup(__6, _id_0));
  } else if (_rec_0.$ === "EffectAt") {
    const _id_1 = _rec_0["item"];
    const _at_1 = _rec_0["at"];
    return $______core_kernel_effect_on(_id_1, _at_1, _now_0, $$______core_kernel_item_lookup(__6, _id_1));
  } else if (_rec_0.$ === "BumpDep") {
    const _id_2 = _rec_0["item"];
    return $______core_kernel_bump_dep_on(_id_2, $$______core_kernel_item_lookup(__6, _id_2));
  } else if (_rec_0.$ === "AddCheck") {
    const _it_0 = _rec_0["item"];
    const _cid_0 = _rec_0["check_id"];
    const _passed_0 = _rec_0["passed"];
    const _iver_0 = _rec_0["item_ver"];
    const _dver_0 = _rec_0["dep_ver"];
    const _at_2 = _rec_0["at"];
    return $Bool_pick($$Bool_and((0 < _cid_0), $$Nat_is_le(_at_2, _now_0)), {$: "CheckAdded", "rec": {$: "CheckRec", "item": _it_0, "check_id": _cid_0, "passed": _passed_0, "item_ver": _iver_0, "dep_ver": _dver_0, "at": _at_2}}, {$: "Deny"});
  } else if (_rec_0.$ === "MarkDone") {
    const _id_3 = _rec_0["item"];
    const _f_1 = _rec_0["fence"];
    const _ref_0 = _rec_0["ref"];
    const _at_3 = _rec_0["at"];
    return $______core_kernel_mark_done_on(__7, __8, _id_3, _f_1, _ref_0, _at_3, _now_0, $$______core_kernel_item_lookup(__6, _id_3));
  } else {
    const _id_4 = _rec_0["item"];
    const _mp_0 = _rec_0["missing_power"];
    return $______core_kernel_mark_blocked_on(_id_4, _mp_0, $$______core_kernel_item_lookup(__6, _id_4));
  }
}

function $Map_set_fin(_r_0) {
  const _m2_0 = _r_0["fst"];
  const _t_0 = _r_0["snd"];
  const _t_1 = _t_0["fst"];
  if (_t_1.$ === "None") {
    return _m2_0;
  } else {
    const _x_0 = _t_1["value"];
    const _t_2 = _t_0["snd"];
    const _key_0 = _t_2["fst"];
    const _t_3 = _t_2["snd"];
    if (_t_3.$ === "None") {
      return {$: "MLeaf", "key": _key_0, "val": _x_0};
    } else {
      const _p_0 = _t_3["value"];
      return $Map_ins(_m2_0, _key_0, _x_0, _p_0);
    }
  }
}

function $Map_upd_leaf(_v_0, _x_0, _k_0, _key_0) {
  return $Map_upd_fin(_v_0, _x_0, _k_0, _key_0, $$Map_diff(_key_0, _k_0, 0));
}

function $Map_upd_go(_node_0, _x_0, _kb_0) {
  if (_node_0.$ === "MNode") {
    const _p_0 = _node_0["pos"];
    const _t_0 = _node_0["lo"];
    if (_t_0.$ === "MLeaf") {
      const _k_0 = _t_0["key"];
      const _v_0 = _t_0["val"];
      const _t_1 = _node_0["hi"];
      if (_t_1.$ === "MLeaf") {
        const _k_1 = _t_1["key"];
        const _v_1 = _t_1["val"];
        const _key_0 = _kb_0["fst"];
        const _t_2 = _kb_0["snd"];
        if (!_t_2) {
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_1, "val": _v_1}, $$Map_upd_leaf(_v_0, _x_0, _k_0, _key_0));
        } else {
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_0, "val": _v_0}, $$Map_upd_leaf(_v_1, _x_0, _k_1, _key_0));
        }
      } else if (_t_1.$ === "MNode") {
        const _q_0 = _t_1["pos"];
        const _c_0 = _t_1["lo"];
        const _d_0 = _t_1["hi"];
        const _key_1 = _kb_0["fst"];
        const _t_3 = _kb_0["snd"];
        if (!_t_3) {
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_0, "lo": _c_0, "hi": _d_0}, $$Map_upd_leaf(_v_0, _x_0, _k_0, _key_1));
        } else {
          return $Map_hi(_p_0, {$: "MLeaf", "key": _k_0, "val": _v_0}, $$Map_upd_go({$: "MNode", "pos": _q_0, "lo": _c_0, "hi": _d_0}, _x_0, $$Map_bit(_key_1, _q_0)));
        }
      } else {
        const _key_2 = _kb_0["fst"];
        const _t_4 = _kb_0["snd"];
        if (!_t_4) {
          return $Map_lo(_p_0, _t_1, $$Map_upd_leaf(_v_0, _x_0, _k_0, _key_2));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MLeaf", "key": _k_0, "val": _v_0}, "hi": _t_1}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_2, "snd": {$: "None"}}}};
        }
      }
    } else if (_t_0.$ === "MNode") {
      const _q_1 = _t_0["pos"];
      const _c_1 = _t_0["lo"];
      const _d_1 = _t_0["hi"];
      const _t_5 = _node_0["hi"];
      if (_t_5.$ === "MLeaf") {
        const _k_2 = _t_5["key"];
        const _v_2 = _t_5["val"];
        const _key_3 = _kb_0["fst"];
        const _t_6 = _kb_0["snd"];
        if (!_t_6) {
          return $Map_lo(_p_0, {$: "MLeaf", "key": _k_2, "val": _v_2}, $$Map_upd_go({$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, _x_0, $$Map_bit(_key_3, _q_1)));
        } else {
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, $$Map_upd_leaf(_v_2, _x_0, _k_2, _key_3));
        }
      } else if (_t_5.$ === "MNode") {
        const _q_2 = _t_5["pos"];
        const _c_2 = _t_5["lo"];
        const _d_2 = _t_5["hi"];
        const _key_4 = _kb_0["fst"];
        const _t_7 = _kb_0["snd"];
        if (!_t_7) {
          return $Map_lo(_p_0, {$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, $$Map_upd_go({$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, _x_0, $$Map_bit(_key_4, _q_1)));
        } else {
          return $Map_hi(_p_0, {$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, $$Map_upd_go({$: "MNode", "pos": _q_2, "lo": _c_2, "hi": _d_2}, _x_0, $$Map_bit(_key_4, _q_2)));
        }
      } else {
        const _key_5 = _kb_0["fst"];
        const _t_8 = _kb_0["snd"];
        if (!_t_8) {
          return $Map_lo(_p_0, _t_5, $$Map_upd_go({$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, _x_0, $$Map_bit(_key_5, _q_1)));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": {$: "MNode", "pos": _q_1, "lo": _c_1, "hi": _d_1}, "hi": _t_5}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_5, "snd": {$: "None"}}}};
        }
      }
    } else {
      const _t_9 = _node_0["hi"];
      if (_t_9.$ === "MLeaf") {
        const _k_3 = _t_9["key"];
        const _v_3 = _t_9["val"];
        const _key_6 = _kb_0["fst"];
        const _t_10 = _kb_0["snd"];
        if (_t_10) {
          return $Map_hi(_p_0, _t_0, $$Map_upd_leaf(_v_3, _x_0, _k_3, _key_6));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": _t_0, "hi": {$: "MLeaf", "key": _k_3, "val": _v_3}}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_6, "snd": {$: "None"}}}};
        }
      } else if (_t_9.$ === "MNode") {
        const _q_3 = _t_9["pos"];
        const _c_3 = _t_9["lo"];
        const _d_3 = _t_9["hi"];
        const _key_7 = _kb_0["fst"];
        const _t_11 = _kb_0["snd"];
        if (_t_11) {
          return $Map_hi(_p_0, _t_0, $$Map_upd_go({$: "MNode", "pos": _q_3, "lo": _c_3, "hi": _d_3}, _x_0, $$Map_bit(_key_7, _q_3)));
        } else {
          return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": _t_0, "hi": {$: "MNode", "pos": _q_3, "lo": _c_3, "hi": _d_3}}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_7, "snd": {$: "None"}}}};
        }
      } else {
        const _key_8 = _kb_0["fst"];
        return {$: "Tuple", "fst": {$: "MNode", "pos": _p_0, "lo": _t_0, "hi": _t_9}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_8, "snd": {$: "None"}}}};
      }
    }
  } else {
    const _key_9 = _kb_0["fst"];
    return {$: "Tuple", "fst": _node_0, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_9, "snd": {$: "None"}}}};
  }
}

function $______src_fold_ops_upsert_job_m(_mj_0, _jobs_0, _order_0, _key_0, _nm_0, _st_0, _ask_0, _rep_0, _nxt_0, _ts_0) {
  if (_mj_0.$ === "None") {
    return {$: "URes", "jobs": $$Map_set(_jobs_0, _key_0, {$: "JobRec", "key": _key_0, "name": $$______src_fold_ops_non_empty(_nm_0, _key_0), "state": _st_0, "asked": _ask_0, "report": _rep_0, "next_step": _nxt_0, "times": {$: "Times", "updated_at": _ts_0, "news_at": _ts_0, "seen_at": 0, "previous_news_high": 0}, "revision": 1, "seen_revision": 0}), "order": {$: "Con", "head": _key_0, "tail": _order_0}};
  } else {
    const _t_0 = _mj_0["value"];
    const _old_nm_0 = _t_0["name"];
    const _old_st_0 = _t_0["state"];
    const _old_ask_0 = _t_0["asked"];
    const _old_rep_0 = _t_0["report"];
    const _old_nxt_0 = _t_0["next_step"];
    const _t_1 = _t_0["times"];
    const _old_news_0 = _t_1["news_at"];
    const _seen_0 = _t_1["seen_at"];
    const _prior_0 = _t_1["previous_news_high"];
    const _rev_0 = _t_0["revision"];
    const _read_rev_0 = _t_0["seen_revision"];
    const _high_0 = $$Bool_pick((_old_st_0 === "done"), (_prior_0 > _old_news_0 ? _prior_0 : _old_news_0), _prior_0);
    const _st2_0 = $$______src_fold_ops_non_empty(_st_0, _old_st_0);
    const _news2_0 = $$Bool_pick((_st2_0 === "done"), _ts_0, _old_news_0);
    return {$: "URes", "jobs": $$Map_set(_jobs_0, _key_0, {$: "JobRec", "key": _key_0, "name": $$______src_fold_ops_non_empty(_nm_0, _old_nm_0), "state": _st2_0, "asked": $$______src_fold_ops_non_empty(_ask_0, _old_ask_0), "report": $$______src_fold_ops_non_empty(_rep_0, _old_rep_0), "next_step": $$______src_fold_ops_non_empty(_nxt_0, _old_nxt_0), "times": {$: "Times", "updated_at": _ts_0, "news_at": _news2_0, "seen_at": _seen_0, "previous_news_high": _high_0}, "revision": $$______flow_attention_kernel_advance(_rev_0), "seen_revision": _read_rev_0}), "order": _order_0};
  }
}

function $______src_fold_ops_amend_open_q_step(_hit_0, _c_0, _it_0, _ts_0) {
  if (!_hit_0) {
    return _c_0;
  } else {
    return $______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_0, "order": {$: "AmendReplace", "item": _it_0, "keeper": 1, "new_limit": 0, "req_checks": {$: "Con", "head": 1, "tail": {$: "Nil"}}, "after": {$: "Nil"}, "evidence": 0}}));
  }
}

function $______src_fold_ops_cm_policy(_cm_0) {
  const _pol_0 = _cm_0["policy"];
  return _pol_0;
}

function $______rules_channel_kernel_effective_risk(_board_floor_0, _card_floor_0, _agent_kind_0) {
  return $______rules_channel_kernel_risk_join(_board_floor_0, $$______rules_channel_kernel_risk_join(_card_floor_0, _agent_kind_0));
}

function $______src_model_policy_card_floor(_p_0, _key_0) {
  const _cf_0 = _p_0["card_floors"];
  return $______src_model_get_card_floor_p($$Map_has(_cf_0, _key_0), _key_0);
}

function $______src_model_kind_risk(_kd_0) {
  return $Bool_pick($$______src_words_kind_is_undoable(_kd_0), {$: "RlLocal"}, $$Bool_pick($$______src_words_kind_is_protected(_kd_0), {$: "RlProtected"}, {$: "RlUnknown"}));
}

function $______src_model_risk_to_core(_r_0) {
  if (_r_0.$ === "RlLocal") {
    return {$: "Local"};
  } else if (_r_0.$ === "RlProtected") {
    return {$: "Protected"};
  } else {
    return {$: "Unknown"};
  }
}

function $______src_fold_ops_make_plan(_seal_0, _ts_0) {
  const _x_0 = (3650 );
  const _x_1 = (86400000 );
  const _x_2 = nat_chk(_x_0 * _x_1);
  const _dl_0 = nat_chk(_ts_0 + _x_2);
  return {$: "PlanOf", "seal": _seal_0, "scope": 1, "cost": {$: "PairCost", "cash": 0, "model": 0}, "deadline": _dl_0, "claim": {$: "Local"}, "path": {$: "Route", "kind": {$: "ReadOnly"}, "first": {$: "From", "key": 1, "label": {$: "Private"}, "may_export": true}, "rest": {$: "Nil"}, "dest": 2}};
}

function $______src_fold_ops_finish_ask(_app_0, _eid_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0, _ts_0, _seal_0, _out_0) {
  const __0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _s_fin_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "BoardNote") {
    const _t_1 = _t_0["receipt"];
    if (_t_1.$ === "Held") {
      const _qid_0 = _t_1["qid"];
      const _it_0 = _t_1["item"];
      const _pol2_0 = $$______src_model_policy_raise_card($$______src_fold_ops_cm_policy(_cm_0), _jk_0, $$______src_model_kind_risk(_kd_0));
      return $______src_fold_ops_finish_ask_u(_s_fin_0, $$______src_fold_ops_with_policy(_cm_0, _ts_0, _pol2_0), $$______src_fold_ops_ensure_job(_jobs_0, _order_0, _jk_0, _ti_0, _ts_0), _qs_0, _se_0, _eq_0, _rej_0, _eid_0, _qid_0, {$: "QRec", "qid": _qid_0, "item_id": _it_0, "seal": _seal_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _ts_0, "status": {$: "QsOpen"}});
    } else {
      return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "ask_denied")};
    }
  } else {
    return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "ask_denied")};
  }
}

function $______src_fold_ops_apply_replace_m(_mq_0, _app_0, _ts_0, _eid_0, _seal_0, _oq_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0) {
  if (_mq_0.$ === "None") {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "replace_denied")};
  } else {
    const _old_q_0 = _mq_0["value"];
    const _c0_0 = _app_0["core"];
    const _cm_1 = _app_0["clock"];
    const _jobs_1 = _app_0["jobs"];
    const _order_1 = _app_0["job_order"];
    const _qs_1 = _app_0["questions"];
    const _se_1 = _app_0["seen_eids"];
    const _eq_1 = _app_0["eid_qid"];
    const _rej_1 = _app_0["rejections"];
    const _dg_0 = $$Bool_and($$______src_model_q_needs_sig(_c0_0, _old_q_0), $$______src_words_kind_is_undoable(_kd_0));
    return $______src_fold_ops_replace_downgrade_ok(_dg_0, {$: "AppState", "core": _c0_0, "clock": _cm_1, "jobs": _jobs_1, "job_order": _order_1, "questions": _qs_1, "seen_eids": _se_1, "eid_qid": _eq_1, "rejections": _rej_1}, _ts_0, _eid_0, _seal_0, _oq_0, $$______src_fold_ops_q_job_key(_old_q_0), _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0);
  }
}

function $______src_fold_ops_bump_clock(_cm_0, _ts_0) {
  const _sl_0 = _cm_0["stop_line"];
  const _rs_0 = _cm_0["renew_seq"];
  const _cs_0 = _cm_0["clock_seq"];
  const _bid_0 = _cm_0["board_id"];
  const _pol_0 = _cm_0["policy"];
  return {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_0, "renew_seq": _rs_0, "clock_seq": _cs_0, "board_id": _bid_0, "policy": _pol_0};
}

function $______src_fold_ops_set_q_state(_qs_0, _qid_0, _st_0) {
  return $______src_fold_ops_put_q_state_m($$______src_model_q_find(_qs_0, _qid_0), _qs_0, _qid_0, _st_0);
}

function $______src_fold_ops_try_answer_m(_core_0, _mq_0, _qid_0, _seal_0, _choice_0, _signed_0, _ts_0) {
  if (_mq_0.$ === "None") {
    return {$: "AnsRefused", "reason": "unknown_question"};
  } else {
    const _q_0 = _mq_0["value"];
    return $______src_fold_ops_try_answer_choice((_choice_0 === "yes"), _core_0, _q_0, _qid_0, _seal_0, _choice_0, _signed_0, _ts_0);
  }
}

function $______src_fold_ops_finish_dismiss(_app_0, _eid_0, _qid_0, _ts_0, _out_0) {
  const __0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _c2_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "BoardNote") {
    const _t_1 = _t_0["receipt"];
    if (_t_1.$ === "Dismissed") {
      return {$: "AppState", "core": _c2_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": $$______src_fold_ops_set_q_state(_qs_0, _qid_0, {$: "QsDismissed"}), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
    } else {
      return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": _rej_0};
    }
  } else {
    return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": _rej_0};
  }
}

function $______src_fold_ops_finish_withdraw(_app_0, _eid_0, _qid_0, _r_0, _ts_0, _out_0) {
  const __0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _c2_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "BoardNote") {
    const _t_1 = _t_0["receipt"];
    if (_t_1.$ === "Withdrawn") {
      return {$: "AppState", "core": _c2_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": $$______src_fold_ops_set_q_state(_qs_0, _qid_0, {$: "QsWithdrawn", "reason": _r_0}), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
    } else {
      return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": _rej_0};
    }
  } else {
    return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": _rej_0};
  }
}

function $______src_fold_ops_mark_seen_m(_mj_0, _jobs_0, _key_0, _ts_0) {
  if (_mj_0.$ === "None") {
    return _jobs_0;
  } else {
    const _t_0 = _mj_0["value"];
    const _nm_0 = _t_0["name"];
    const _st_0 = _t_0["state"];
    const _ask_0 = _t_0["asked"];
    const _rep_0 = _t_0["report"];
    const _nxt_0 = _t_0["next_step"];
    const _t_1 = _t_0["times"];
    const _upd_0 = _t_1["updated_at"];
    const _news_0 = _t_1["news_at"];
    const _old_seen_0 = _t_1["seen_at"];
    const _high_0 = _t_1["previous_news_high"];
    const _rev_0 = _t_0["revision"];
    return $Map_set(_jobs_0, _key_0, {$: "JobRec", "key": _key_0, "name": _nm_0, "state": _st_0, "asked": _ask_0, "report": _rep_0, "next_step": _nxt_0, "times": {$: "Times", "updated_at": _upd_0, "news_at": _news_0, "seen_at": $$______src_fold_ops_clamp_now(_ts_0, _old_seen_0), "previous_news_high": _high_0}, "revision": _rev_0, "seen_revision": _rev_0});
  }
}

function $______src_model_parse_risk(_lv_0) {
  return $Bool_pick((_lv_0 === "protected"), {$: "RlProtected"}, $$Bool_pick((_lv_0 === "unknown"), {$: "RlUnknown"}, {$: "RlLocal"}));
}

function $______src_model_policy_raise_board(_p_0, _lv_0) {
  const _bf_0 = _p_0["board_floor"];
  const _cf_0 = _p_0["card_floors"];
  const _hs_0 = _p_0["holds"];
  const _ids_0 = _p_0["signers"];
  const _bad_0 = _p_0["bad_lines"];
  return {$: "Policy", "board_floor": $$______rules_channel_kernel_risk_join(_bf_0, _lv_0), "card_floors": _cf_0, "holds": _hs_0, "signers": _ids_0, "bad_lines": _bad_0};
}

function $______src_model_policy_raise_card(_p_0, _key_0, _lv_0) {
  const _bf_0 = _p_0["board_floor"];
  const _cf_0 = _p_0["card_floors"];
  const _hs_0 = _p_0["holds"];
  const _ids_0 = _p_0["signers"];
  const _bad_0 = _p_0["bad_lines"];
  const _cur_0 = $$______src_model_get_card_floor_p($$Map_has(_cf_0, _key_0), _key_0);
  return {$: "Policy", "board_floor": _bf_0, "card_floors": $$Map_set(_cf_0, _key_0, $$______rules_channel_kernel_risk_join(_cur_0, _lv_0)), "holds": _hs_0, "signers": _ids_0, "bad_lines": _bad_0};
}

function $______src_model_set_signers(_p_0, _ids_0) {
  const _bf_0 = _p_0["board_floor"];
  const _cf_0 = _p_0["card_floors"];
  const _hs_0 = _p_0["holds"];
  const _bad_0 = _p_0["bad_lines"];
  return {$: "Policy", "board_floor": _bf_0, "card_floors": _cf_0, "holds": _hs_0, "signers": _ids_0, "bad_lines": _bad_0};
}

function $______rules_channel_kernel_risk_needs_sig(_r_0) {
  if (_r_0.$ === "RlLocal") {
    return false;
  } else if (_r_0.$ === "RlProtected") {
    return true;
  } else {
    return true;
  }
}

function $______src_fold_ops_reclassify_open_qs($0, $1, $2, $3, $4) {
  for (;;) {
    {
      const _qs_0 = $0;
      const _c_0 = $1;
      const _all_cards_0 = $2;
      const _key_0 = $3;
      const _rk_0 = $4;
      if (_qs_0.$ === "Nil") {
        return _c_0;
      } else {
        const _t_0 = _qs_0["head"];
        const _seal_0 = _t_0["seal"];
        const _jk_0 = _t_0["job_key"];
        const _t_1 = _t_0["status"];
        if (_t_1.$ === "QsOpen") {
          const _rest_0 = _qs_0["tail"];
          const _x_0 = (_jk_0 === _key_0);
          const _hit_0 = (_all_cards_0 || _x_0);
          const _c2_0 = $$Bool_pick(_hit_0, $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Classify", "seal": _seal_0, "floor": _rk_0})), _c_0);
          $0 = _rest_0;
          $1 = _c2_0;
          $2 = _all_cards_0;
          $3 = _key_0;
          $4 = _rk_0;
          continue;
        } else {
          const _rest_1 = _qs_0["tail"];
          $0 = _rest_1;
          $1 = _c_0;
          $2 = _all_cards_0;
          $3 = _key_0;
          $4 = _rk_0;
          continue;
        }
      }
    }
  }
}

function $______src_fold_ops_with_policy(_cm_0, _ts_0, _pol_0) {
  const _sl_0 = _cm_0["stop_line"];
  const _rs_0 = _cm_0["renew_seq"];
  const _cs_0 = _cm_0["clock_seq"];
  const _bid_0 = _cm_0["board_id"];
  return {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_0, "renew_seq": _rs_0, "clock_seq": _cs_0, "board_id": _bid_0, "policy": _pol_0};
}

function $______rules_hold_kernel_receive(_st_0, _now_0, _delay_0) {
  if (_st_0.$ === "HNone") {
    return {$: "HPending", "received_at": _now_0, "delay": $$______rules_hold_kernel_effective_delay(_delay_0)};
  } else {
    return _st_0;
  }
}

function $______src_model_hold_put(_hs_0, _hid_0, _h_0) {
  if (_hs_0.$ === "Nil") {
    return {$: "Con", "head": _h_0, "tail": {$: "Nil"}};
  } else {
    const _t_0 = _hs_0["head"];
    const _id_0 = _t_0["hold_eid"];
    const _op_0 = _t_0["op"];
    const _q_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _t_1 = _hs_0["tail"];
    return $Bool_pick((_id_0 === _hid_0), {$: "Con", "head": _h_0, "tail": _t_1}, {$: "Con", "head": {$: "HoldRec", "hold_eid": _id_0, "op": _op_0, "qid": _q_0, "seal": _sl_0, "card_rev": _rev_0, "ctx_sha": _ctx_0, "sign_text": _txt_0, "state": _st_0}, "tail": $$______src_model_hold_put(_t_1, _hid_0, _h_0)});
  }
}

function $______src_model_policy_set_holds(_p_0, _hs_0) {
  const _bf_0 = _p_0["board_floor"];
  const _cf_0 = _p_0["card_floors"];
  const _ids_0 = _p_0["signers"];
  const _bad_0 = _p_0["bad_lines"];
  return {$: "Policy", "board_floor": _bf_0, "card_floors": _cf_0, "holds": _hs_0, "signers": _ids_0, "bad_lines": _bad_0};
}

function $______src_fold_ops_finish_hold_shown(_mh_0, _app_0, _ts_0, _eid_0, _hid_0, _tty_0, _tot_0, _bot_0) {
  if (_mh_0.$ === "None") {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "unknown_hold")};
  } else {
    const _t_0 = _mh_0["value"];
    const _id_0 = _t_0["hold_eid"];
    const _op_0 = _t_0["op"];
    const _q_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _c_1 = _app_0["core"];
    const _cm_1 = _app_0["clock"];
    const _jobs_1 = _app_0["jobs"];
    const _order_1 = _app_0["job_order"];
    const _qs_1 = _app_0["questions"];
    const _se_1 = _app_0["seen_eids"];
    const _eq_1 = _app_0["eid_qid"];
    const _rej_1 = _app_0["rejections"];
    const _pol_0 = $$______src_fold_ops_cm_policy(_cm_1);
    const _hs2_0 = $$______src_model_hold_put($$______src_model_policy_holds(_pol_0), _hid_0, {$: "HoldRec", "hold_eid": _id_0, "op": _op_0, "qid": _q_0, "seal": _sl_0, "card_rev": _rev_0, "ctx_sha": _ctx_0, "sign_text": _txt_0, "state": $$______rules_hold_kernel_mark_shown(_st_0, _ts_0, {$: "Disp", "has_tty": _tty_0, "total_lines": _tot_0, "bottom_shown": _bot_0})});
    return {$: "AppState", "core": _c_1, "clock": $$______src_fold_ops_with_policy(_cm_1, _ts_0, $$______src_model_policy_set_holds(_pol_0, _hs2_0)), "jobs": _jobs_1, "job_order": _order_1, "questions": _qs_1, "seen_eids": $$Map_set(_se_1, _eid_0, "ok"), "eid_qid": _eq_1, "rejections": _rej_1};
  }
}

function $______src_model_hold_find(_hs_0, _hid_0) {
  if (_hs_0.$ === "Nil") {
    return {$: "None"};
  } else {
    const _t_0 = _hs_0["head"];
    const _id_0 = _t_0["hold_eid"];
    const _op_0 = _t_0["op"];
    const _q_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _t_1 = _hs_0["tail"];
    return $Bool_pick((_id_0 === _hid_0), {$: "Some", "value": {$: "HoldRec", "hold_eid": _id_0, "op": _op_0, "qid": _q_0, "seal": _sl_0, "card_rev": _rev_0, "ctx_sha": _ctx_0, "sign_text": _txt_0, "state": _st_0}}, $$______src_model_hold_find(_t_1, _hid_0));
  }
}

function $______src_fold_ops_finish_hold_cancel(_mh_0, _app_0, _ts_0, _eid_0, _hid_0, _reason_0) {
  if (_mh_0.$ === "None") {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "unknown_hold")};
  } else {
    const _t_0 = _mh_0["value"];
    const _op_0 = _t_0["op"];
    const _q_0 = _t_0["qid"];
    const _st_0 = _t_0["state"];
    const _c_1 = _app_0["core"];
    const _cm_1 = _app_0["clock"];
    const _jobs_1 = _app_0["jobs"];
    const _order_1 = _app_0["job_order"];
    const _qs_1 = _app_0["questions"];
    const _se_1 = _app_0["seen_eids"];
    const _eq_1 = _app_0["eid_qid"];
    const _rej_1 = _app_0["rejections"];
    const _pol_0 = $$______src_fold_ops_cm_policy(_cm_1);
    const _hs_0 = $$______src_model_policy_holds(_pol_0);
    const _hs2_0 = $$Bool_pick($$______rules_hold_kernel_is_active(_st_0), $$______src_hold_target_cancel(_hs_0, _op_0, _q_0, (_reason_0 === "writer_restarted")), _hs_0);
    return {$: "AppState", "core": _c_1, "clock": $$______src_fold_ops_with_policy(_cm_1, _ts_0, $$______src_model_policy_set_holds(_pol_0, _hs2_0)), "jobs": _jobs_1, "job_order": _order_1, "questions": _qs_1, "seen_eids": $$Map_set(_se_1, _eid_0, "ok"), "eid_qid": _eq_1, "rejections": _rej_1};
  }
}

function $______src_fold_ops_finish_hold_commit(_mh_0, _app_0, _ts_0, _eid_0, _hid_0) {
  if (_mh_0.$ === "None") {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "unknown_hold")};
  } else {
    const _t_0 = _mh_0["value"];
    const _id_0 = _t_0["hold_eid"];
    const _op_0 = _t_0["op"];
    const _q_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _st2_0 = $$______rules_hold_kernel_commit(_st_0, _ts_0);
    return $______src_fold_ops_commit_hold_eff($$Bool_and($$______rules_hold_kernel_is_active(_st_0), $$______rules_hold_kernel_is_effective(_st2_0)), _app_0, _ts_0, _eid_0, _hid_0, _id_0, _op_0, _q_0, _sl_0, _rev_0, _ctx_0, _txt_0, _st2_0);
  }
}

function $______src_wait_path_marker(_prefix_0, _text_0, _raw_0) {
  if (_prefix_0 === "") {
    return $______src_wait_path_split(_text_0, _raw_0, "");
  } else {
    const __0 = _prefix_0.slice(0, char_len(_prefix_0));
    const __1 = _prefix_0.slice(char_len(_prefix_0));
    if (_text_0 === "") {
      return {$: "Next", "key": "", "prose": _raw_0};
    } else {
      const _b_0 = _text_0.slice(0, char_len(_text_0));
      const _t_0 = _text_0.slice(char_len(_text_0));
      return $______src_wait_path_follow($$Char_is_eq(__0, _b_0), _raw_0, run_clo($______src_wait_path_marker_c0(__1,_raw_0,_t_0)));
    }
  }
}

function $______src_wait_path_marker_c0(__1,_raw_0,_t_0) {
  return (_x_0) => {
    return $______src_wait_path_marker(__1, _t_0, _raw_0);
  }
}
function $______src_words_kind_is_undoable(_k_0) {
  const _x_0 = (_k_0 === "work");
  const _x_1 = (_k_0 === "setting");
  const _x_2 = (_k_0 === "local");
  const _x_3 = (_x_0 || _x_1);
  const _x_4 = (_k_0 === "draft");
  const _x_5 = (_x_2 || _x_3);
  const _x_6 = (_k_0 === "choice");
  const _x_7 = (_x_4 || _x_5);
  return (_x_6 || _x_7);
}

function $______core_kernel_floor_safe(_xs_0, _seal_0) {
  return $______core_kernel_floor_safe_cell($$______core_kernel_floor_lookup(_xs_0, _seal_0));
}

function $______src_words_w_unknown_kind() {
  return "不在表上的動作";
}

function $______rules_kernel_review(_news_0, _seen_0) {
  return (_seen_0 < _news_0);
}

function $______src_escape_read_nat(_s_0) {
  if (_s_0 === "") {
    return {$: "None"};
  } else {
    const _c_0 = _s_0.slice(0, char_len(_s_0));
    const _t_0 = _s_0.slice(char_len(_s_0));
    return $______src_escape_read_nat_go((_c_0 + _t_0), {$: "Some", "value": 0});
  }
}

function $______src_escape_trim_zeros($0) {
  for (;;) {
    {
      const _s_0 = $0;
      if (_s_0 !== "") {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 48) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_t_2 !== "") {
            const _c_0 = _t_2.slice(0, char_len(_t_2));
            const _t_3 = _t_2.slice(char_len(_t_2));
            $0 = (_c_0 + _t_3);
            continue;
          } else {
            return ("0" + _t_2);
          }
        } else {
          const _11_0 = _s_0.slice(char_len(_s_0));
          return (char_new(_t_1) + _11_0);
        }
      } else {
        return _s_0;
      }
    }
  }
}

function $______src_escape_str_len_u32($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return _acc_0;
      } else {
        const _t_0 = _s_0.slice(char_len(_s_0));
        $0 = _t_0;
        $1 = ((_acc_0 + 1) >>> 0);
        continue;
      }
    }
  }
}

function $______src_escape_all_digits(_s_0) {
  if (_s_0 === "") {
    return true;
  } else {
    const _t_0 = _s_0.slice(0, char_len(_s_0));
    const _x_0 = char_code(_t_0);
    const _t_1 = _s_0.slice(char_len(_s_0));
    return $Bool_and($$Bool_and((48 <= _x_0), (_x_0 <= 57)), $$______src_escape_all_digits(_t_1));
  }
}

function $______src_escape_lex_le(_a_0, _b_0) {
  if (_a_0 === "") {
    return true;
  } else {
    const _t_0 = _a_0.slice(0, char_len(_a_0));
    const _x_0 = char_code(_t_0);
    const __0 = _a_0.slice(char_len(_a_0));
    if (_b_0 === "") {
      return false;
    } else {
      const _t_1 = _b_0.slice(0, char_len(_b_0));
      const _y_0 = char_code(_t_1);
      const _bt_0 = _b_0.slice(char_len(_b_0));
      return $Bool_pick((_x_0 < _y_0), true, $$Bool_pick((_x_0 === _y_0), $$______src_escape_lex_le(__0, _bt_0), false));
    }
  }
}

function $______src_scan_finish($0, $1) {
  for (;;) {
    {
      const _k_0 = $0;
      const _out_0 = $1;
      if (_k_0.$ === "Empty") {
        return _out_0;
      } else if (_k_0.$ === "Code") {
        const _c_0 = _k_0["c"];
        const _t_0 = _k_0["rest"];
        $0 = _t_0;
        $1 = $$______src_escape_unesc_pair($$______src_escape_unesc_code(_c_0), _out_0);
        continue;
      } else {
        const _c_1 = _k_0["c"];
        const _t_1 = _k_0["rest"];
        $0 = _t_1;
        $1 = $$______src_escape_unesc_step($$______src_escape_esc_kind(_c_1), _out_0);
        continue;
      }
    }
  }
}

function $______src_escape_is_bs(_c_0) {
  const _x_0 = char_code(_c_0);
  return (_x_0 === 92);
}

function $______src_codec_pull_bool_r(_m_0, _rest_0) {
  if (_m_0.$ === "None") {
    return {$: "PNone"};
  } else {
    const _b_0 = _m_0["value"];
    return {$: "POk", "val": _b_0, "rest": _rest_0};
  }
}

function $______src_escape_read_bool(_s_0) {
  return $Bool_pick((_s_0 === "1"), {$: "Some", "value": true}, $$Bool_pick((_s_0 === "0"), {$: "Some", "value": false}, {$: "None"}));
}

function $______src_fnv_fnv_utf8_3(_h_0, _c_0) {
  const _x_0 = (12 >= 32 ? 0 : (_c_0 >>> 12) >>> 0);
  const _x_1 = ((_x_0 & 15) >>> 0);
  const _b0_0 = ((224 | _x_1) >>> 0);
  const _x_2 = (6 >= 32 ? 0 : (_c_0 >>> 6) >>> 0);
  const _x_3 = ((_x_2 & 63) >>> 0);
  const _b1_0 = ((128 | _x_3) >>> 0);
  const _x_4 = ((_c_0 & 63) >>> 0);
  const _b2_0 = ((128 | _x_4) >>> 0);
  return $______src_fnv_fnv_byte($$______src_fnv_fnv_byte($$______src_fnv_fnv_byte(_h_0, _b0_0), _b1_0), _b2_0);
}

function $______src_fnv_fnv_utf8_4(_h_0, _c_0) {
  const _x_0 = (18 >= 32 ? 0 : (_c_0 >>> 18) >>> 0);
  const _x_1 = ((_x_0 & 7) >>> 0);
  const _b0_0 = ((240 | _x_1) >>> 0);
  const _x_2 = (12 >= 32 ? 0 : (_c_0 >>> 12) >>> 0);
  const _x_3 = ((_x_2 & 63) >>> 0);
  const _b1_0 = ((128 | _x_3) >>> 0);
  const _x_4 = (6 >= 32 ? 0 : (_c_0 >>> 6) >>> 0);
  const _x_5 = ((_x_4 & 63) >>> 0);
  const _b2_0 = ((128 | _x_5) >>> 0);
  const _x_6 = ((_c_0 & 63) >>> 0);
  const _b3_0 = ((128 | _x_6) >>> 0);
  return $______src_fnv_fnv_byte($$______src_fnv_fnv_byte($$______src_fnv_fnv_byte($$______src_fnv_fnv_byte(_h_0, _b0_0), _b1_0), _b2_0), _b3_0);
}

function $______core_kernel_item_lookup(_xs_0, _id_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "NoItem"};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["id"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _id_0), {$: "HasItem", "item": {$: "ItemOf", "id": _k_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": _st_0, "evidence_ref": _ev_0}}, $$______core_kernel_item_lookup(_tail_0, _id_0));
  }
}

function $______core_kernel_q_is_open(_st_0) {
  if (_st_0.$ === "QOpen") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_q_lookup(_xs_0, _qid_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "QMissing"};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["qid"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _qid_0), _st_0, $$______core_kernel_q_lookup(_tail_0, _qid_0));
  }
}

function $______core_kernel_active(_p_0, _now_0) {
  const _halt_0 = _p_0["stopped"];
  const _end_0 = _p_0["sunset"];
  return $Bool_and($$Bool_not(_halt_0), (_now_0 < _end_0));
}

function $______core_kernel_open_scope(_p_0, _scope_0) {
  const _stops_0 = _p_0["frozen"];
  return $Bool_and((0 < _scope_0), $$Nat_is_eq($$______core_kernel_get(_stops_0, _scope_0), 0));
}

function $______core_kernel_has_floor(_xs_0, _seal_0) {
  return $______core_kernel_has_floor_cell($$______core_kernel_floor_lookup(_xs_0, _seal_0));
}

function $______core_kernel_allowed(_t_0, _path_0) {
  const _ss_0 = _t_0["sources"];
  const _ds_0 = _t_0["clearance"];
  const _m_0 = _t_0["mail"];
  const _k_0 = _path_0["kind"];
  const _t_1 = _path_0["first"];
  const _key_0 = _t_1["key"];
  const _label_0 = _t_1["label"];
  const _ex_0 = _t_1["may_export"];
  const _rest_0 = _path_0["rest"];
  const _dest_0 = _path_0["dest"];
  return $Bool_and($$______core_kernel_enabled_kind(_k_0, _m_0), $$Bool_and($$______core_kernel_readable(_ss_0, _key_0), $$Bool_and($$______core_kernel_all_open(_rest_0, _ss_0), $$Bool_and($$______core_kernel_export_ok(_dest_0, $$Bool_and(_ex_0, $$______core_kernel_all_export(_rest_0))), $$______core_kernel_destination(_dest_0, $$______core_kernel_strictest(_rest_0, $$______core_kernel_level(_label_0)), $$______core_kernel_get(_ds_0, _dest_0))))));
}

function $______core_kernel_solvent(_b_0) {
  const _cap_0 = _b_0["cap"];
  const _used_0 = _b_0["charged"];
  return $______core_kernel_within(_used_0, _cap_0);
}

function $______core_kernel_debit(_b_0, _plan_0) {
  const _cap_0 = _b_0["cap"];
  const _used_0 = _b_0["charged"];
  const _cost_0 = _plan_0["cost"];
  return {$: "Account", "cap": _cap_0, "charged": $$______core_kernel_charge(_used_0, _cost_0)};
}

function $______core_kernel_area_running(_xs_0, _area_0) {
  if (_xs_0.$ === "Nil") {
    return false;
  } else {
    const _t_0 = _xs_0["head"];
    const _a_0 = _t_0["area"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    const _x_0 = $$Bool_and($$Nat_is_eq(_a_0, _area_0), $$______core_kernel_status_running(_st_0));
    const _x_1 = $$______core_kernel_area_running(_tail_0, _area_0);
    return (_x_0 || _x_1);
  }
}

function $______core_kernel_item_start_ok(_cell_0, _area_0, _keeper_0, _plan_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _a_0 = _t_0["area"];
    const _k_0 = _t_0["keeper"];
    const _lim_0 = _t_0["limit"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOpen") {
      const _t_2 = _plan_0["cost"];
      const _cash_0 = _t_2["cash"];
      return $Bool_and($$Nat_is_eq(_a_0, _area_0), $$Bool_and($$Nat_is_eq(_k_0, _keeper_0), $$Nat_is_le(_cash_0, _lim_0)));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

function $______core_kernel_has_other_open_q(_xs_0, _item_0, _except_qid_0) {
  if (_xs_0.$ === "Nil") {
    return false;
  } else {
    const _t_0 = _xs_0["head"];
    const _qid_0 = _t_0["qid"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    const _x_0 = $$______core_kernel_q_open_other_entry(_qid_0, _st_0, _item_0, _except_qid_0);
    const _x_1 = $$______core_kernel_has_other_open_q(_tail_0, _item_0, _except_qid_0);
    return (_x_0 || _x_1);
  }
}

function $______core_kernel_work_blocked(_xs_0, _work_0, _after_0) {
  const _x_0 = $$______core_kernel_dispute_active($$______core_kernel_disp_lookup(_xs_0, _work_0));
  const _x_1 = $$______core_kernel_any_disputed(_xs_0, _after_0);
  return (_x_0 || _x_1);
}

function $______core_kernel_item_after(_cell_0) {
  if (_cell_0.$ === "NoItem") {
    return {$: "Nil"};
  } else {
    const _t_0 = _cell_0["item"];
    const _after_0 = _t_0["after"];
    return _after_0;
  }
}

function $______core_kernel_screen_gate(_p_0, _sp_0, _act_0, _hold_0, _current_pic_0, _origin_0, _same_0, _claim_id_0, _restrict_0, _now_0) {
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _t_0 = _sp_0["latches"];
  const _lk_0 = _t_0["actor"];
  const _ls_0 = _t_0["screen"];
  const _vault_0 = _sp_0["vault"];
  const __1 = _act_0["step_id"];
  const __2 = _act_0["picture"];
  const _kind_0 = _act_0["kind"];
  const __3 = _act_0["undo"];
  const __4 = _act_0["leaves_host"];
  const _typed_0 = _act_0["needs_typed_yes"];
  const _mode_ok_0 = $$Bool_pick($$______core_kernel_is_present(_pr_0), $$______core_kernel_screen_present_ok(_p_0, {$: "ScreenAct", "step_id": __1, "picture": __2, "kind": _kind_0, "undo": __3, "leaves_host": __4, "needs_typed_yes": _typed_0}, _hold_0, _current_pic_0, _origin_0), $$______core_kernel_screen_away_ok(_pre_0, {$: "ScreenAct", "step_id": __1, "picture": __2, "kind": _kind_0, "undo": __3, "leaves_host": __4, "needs_typed_yes": _typed_0}, _current_pic_0));
  return $Bool_and($$______core_kernel_active(_p_0, _now_0), $$Bool_and($$Bool_not(_restrict_0), $$Bool_and(_same_0, $$Bool_and($$______core_kernel_claim_ok(_vault_0, _claim_id_0), $$Bool_and($$Bool_not(_lk_0), $$Bool_and($$Bool_not(_ls_0), $$Bool_and($$______core_kernel_actor_has_cap(_caps_0, $$______core_kernel_cap_of_kind(_kind_0), _now_0), $$Bool_and($$Bool_not(_typed_0), _mode_ok_0))))))));
}

function $______core_kernel_screen_latch_stop(_sp_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": {$: "Paused", "actor": true, "screen": true}, "vault": _vault_0};
}

function $______core_kernel_screen_resume_actor(_sp_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _t_0 = _sp_0["latches"];
  const _ls_0 = _t_0["screen"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": {$: "Paused", "actor": false, "screen": _ls_0}, "vault": _vault_0};
}

function $______core_kernel_risk_join_cell(_cell_0, _r_0) {
  if (_cell_0.$ === "NoFloor") {
    return _r_0;
  } else {
    const _old_0 = _cell_0["floor"];
    return $______core_kernel_risk_join(_old_0, _r_0);
  }
}

function $______core_kernel_floor_lookup(_xs_0, _seal_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "NoFloor"};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["seal"];
    const _r_0 = _t_0["floor"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _seal_0), {$: "HasFloor", "floor": _r_0}, $$______core_kernel_floor_lookup(_tail_0, _seal_0));
  }
}

function $______core_kernel_item_put(_xs_0, _id_0, _it_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "Con", "head": _it_0, "tail": {$: "Nil"}};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["id"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _id_0), {$: "Con", "head": _it_0, "tail": _tail_0}, {$: "Con", "head": {$: "ItemOf", "id": _k_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": _st_0, "evidence_ref": _ev_0}, "tail": $$______core_kernel_item_put(_tail_0, _id_0, _it_0)});
  }
}

function $______core_kernel_item_id_of(_it_0) {
  const _id_0 = _it_0["id"];
  return _id_0;
}

function $______core_kernel_spend_rule(_p_0, _item_0) {
  const _h_0 = _p_0["stopped"];
  const _end_0 = _p_0["sunset"];
  const _ds_0 = _p_0["devices"];
  const _xs_0 = _p_0["frozen"];
  const _t_0 = _p_0["rule"];
  if (_t_0.$ === "OneShot") {
    const _t_1 = _t_0["task"];
    const _k_0 = _t_0["scope"];
    const _family_0 = _t_0["family"];
    const _z_0 = _p_0["quiet"];
    const _x_0 = _p_0["exception"];
    return {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": $$Bool_pick($$Nat_is_eq(_t_1, _item_0), {$: "Never"}, {$: "OneShot", "task": _t_1, "scope": _k_0, "family": _family_0}), "quiet": _z_0, "exception": _x_0};
  } else {
    const _z_1 = _p_0["quiet"];
    const _x_1 = _p_0["exception"];
    return {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _t_0, "quiet": _z_1, "exception": _x_1};
  }
}

function $______core_kernel_item_set_running(_xs_0, _id_0, _fence_0, _now_0) {
  return $______core_kernel_item_set_running_cell(_xs_0, _id_0, _fence_0, _now_0, $$______core_kernel_item_lookup(_xs_0, _id_0));
}

function $______core_kernel_spend_q(_board_0, _qid_0, _fence_0) {
  return $Bool_pick((0 < _qid_0), $$______core_kernel_q_put(_board_0, _qid_0, {$: "QSpent", "fence": _fence_0}), _board_0);
}

function $______core_kernel_screen_spend_claim(_sp_0, _claim_id_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _l_0 = _sp_0["latches"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": _l_0, "vault": {$: "Con", "head": {$: "At", "key": _claim_id_0, "value": 1}, "tail": _vault_0}};
}

function $______core_kernel_told(_a_0, _matter_0, _ver_0, _edge_0, _count_0) {
  const _limit_0 = _a_0["limit"];
  const _span_0 = _a_0["span"];
  const _history_0 = _a_0["told"];
  return {$: "Window", "limit": _limit_0, "span": _span_0, "edge": _edge_0, "count": _count_0, "told": {$: "Con", "head": {$: "At", "key": _matter_0, "value": _ver_0}, "tail": _history_0}};
}

function $______core_kernel_observed(_f_0, _host_0, _seq_0, _at_0) {
  const _ttl_0 = _f_0["ttl"];
  const _seqs_0 = _f_0["sequences"];
  const _times_0 = _f_0["samples"];
  return {$: "Watches", "ttl": _ttl_0, "sequences": {$: "Con", "head": {$: "At", "key": _host_0, "value": _seq_0}, "tail": _seqs_0}, "samples": {$: "Con", "head": {$: "At", "key": _host_0, "value": _at_0}, "tail": _times_0}};
}

function $______core_kernel_get(_xs_0, _key_0) {
  if (_xs_0.$ === "Nil") {
    return 0;
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["key"];
    const _v_0 = _t_0["value"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _key_0), _v_0, $$______core_kernel_get(_tail_0, _key_0));
  }
}

function $______core_kernel_screen_resume_screen(_sp_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _t_0 = _sp_0["latches"];
  const _lk_0 = _t_0["actor"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": {$: "Paused", "actor": _lk_0, "screen": false}, "vault": _vault_0};
}

function $______core_kernel_apply_correction_policy(_p_0, _scope_0) {
  const _h_0 = _p_0["stopped"];
  const _end_0 = _p_0["sunset"];
  const _ds_0 = _p_0["devices"];
  const _xs_0 = _p_0["frozen"];
  const _r_0 = _p_0["rule"];
  const _z_0 = _p_0["quiet"];
  const _x_0 = _p_0["exception"];
  if (_scope_0.$ === "StandingScope") {
    const _k_0 = _scope_0["scope"];
    return {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": {$: "Con", "head": {$: "At", "key": _k_0, "value": 1}, "tail": _xs_0}, "rule": _r_0, "quiet": _z_0, "exception": _x_0};
  } else if (_scope_0.$ === "OneEdit") {
    return {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0};
  } else {
    return {$: "Guard", "stopped": _h_0, "sunset": _end_0, "devices": _ds_0, "frozen": _xs_0, "rule": _r_0, "quiet": _z_0, "exception": _x_0};
  }
}

function $______core_kernel_screen_set_actor_cap(_sp_0, _cap_0, _end_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _l_0 = _sp_0["latches"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": $$______core_kernel_set_actor_cap(_caps_0, _cap_0, _end_0), "presence": _pr_0, "preapproved": _pre_0, "latches": _l_0, "vault": _vault_0};
}

function $______core_kernel_screen_set_preapprove(_sp_0, _sid_0, _allow_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _l_0 = _sp_0["latches"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": _sw_0, "actor_caps": _caps_0, "presence": _pr_0, "preapproved": {$: "Con", "head": {$: "At", "key": _sid_0, "value": _allow_0}, "tail": _pre_0}, "latches": _l_0, "vault": _vault_0};
}

function $______core_kernel_edit(_t_0, _e_0) {
  const _ss_0 = _t_0["sources"];
  const _ds_0 = _t_0["clearance"];
  const _m_0 = _t_0["mail"];
  if (_e_0.$ === "SourceRight") {
    const _k_0 = _e_0["key"];
    const _yes_0 = _e_0["allow"];
    return {$: "Limits", "sources": {$: "Con", "head": {$: "At", "key": _k_0, "value": $$Bool_pick(_yes_0, 1, 0)}, "tail": _ss_0}, "clearance": _ds_0, "mail": _m_0};
  } else if (_e_0.$ === "RouteRight") {
    const _d_0 = _e_0["dest"];
    const _grade_0 = _e_0["grade"];
    return {$: "Limits", "sources": _ss_0, "clearance": {$: "Con", "head": {$: "At", "key": _d_0, "value": _grade_0}, "tail": _ds_0}, "mail": _m_0};
  } else {
    const _family_0 = _e_0["family"];
    return {$: "Limits", "sources": _ss_0, "clearance": _ds_0, "mail": _family_0};
  }
}

function $______core_kernel_screen_set_owner_sw(_sp_0, _cap_0, _on_0) {
  const _sw_0 = _sp_0["owner_sw"];
  const _caps_0 = _sp_0["actor_caps"];
  const _pr_0 = _sp_0["presence"];
  const _pre_0 = _sp_0["preapproved"];
  const _l_0 = _sp_0["latches"];
  const _vault_0 = _sp_0["vault"];
  return {$: "ScreenPol", "owner_sw": $$______core_kernel_set_owner_sw(_sw_0, _cap_0, _on_0), "actor_caps": _caps_0, "presence": _pr_0, "preapproved": _pre_0, "latches": _l_0, "vault": _vault_0};
}

function $______core_kernel_item_is_missing(_cell_0) {
  if (_cell_0.$ === "NoItem") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_amend_narrow_on(_id_0, _new_lim_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _old_lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    return $Bool_pick($$Nat_is_le(_new_lim_0, _old_lim_0), {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _new_lim_0, "req_checks": _reqs_0, "after": _after_0, "status": _st_0, "evidence_ref": _ev_0}, "receipt": {$: "Amended", "item": _id_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_amend_replace_on(_id_0, _keeper_0, _lim_0, _reqs_0, _after_0, _ev_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _st_0 = _t_0["status"];
    return $Bool_pick($$Bool_and((0 < _keeper_0), $$Bool_not($$______core_kernel_status_running(_st_0))), {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": nat_chk(_ver_0 + 1), "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItOpen"}, "evidence_ref": _ev_0}, "receipt": {$: "Amended", "item": _id_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_unblock_on(_id_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItBlocked") {
      const _ev_0 = _t_0["evidence_ref"];
      return {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItOpen"}, "evidence_ref": _ev_0}, "receipt": {$: "Unblocked", "item": _id_0}};
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_answer_q(_n_0, _now_0, _items_0, _qid_0, _given_ver_0, _shown_0, _st_0) {
  if (_st_0.$ === "QOpen") {
    const _item_0 = _st_0["item"];
    const _qver_0 = _st_0["qver"];
    const _plan_0 = _st_0["plan"];
    return $______core_kernel_answer_q_open(_n_0, _now_0, _qid_0, _given_ver_0, _shown_0, _item_0, _qver_0, _plan_0, $$______core_kernel_item_lookup(_items_0, _item_0));
  } else if (_st_0.$ === "QReplaced") {
    const _by_0 = _st_0["by"];
    return {$: "LateAnswer", "qid": _qid_0, "given_ver": _given_ver_0, "why": {$: "LateReplaced", "by": _by_0}};
  } else if (_st_0.$ === "QSpent") {
    const _fence_0 = _st_0["fence"];
    return {$: "LateAnswer", "qid": _qid_0, "given_ver": _given_ver_0, "why": {$: "LateSpent", "fence": _fence_0}};
  } else if (_st_0.$ === "QClosed") {
    const _why_0 = _st_0["reason"];
    return {$: "LateAnswer", "qid": _qid_0, "given_ver": _given_ver_0, "why": {$: "LateClosed", "reason": _why_0}};
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_bare_yes(_n_0, _now_0, _items_0, _board_0, _count_0) {
  if (_count_0 == 0) {
    return {$: "Deny"};
  } else if (_count_0 == 1) {
    return $______core_kernel_bare_one(_n_0, _now_0, _items_0, $$______core_kernel_q_first_open(_board_0));
  } else {
    return {$: "AskWhich", "open_count": _count_0};
  }
}

function $______core_kernel_q_open_count(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return 0;
  } else {
    const _t_0 = _xs_0["head"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    const _x_0 = $$Bool_pick($$______core_kernel_q_is_open(_st_0), 1, 0);
    const _x_1 = $$______core_kernel_q_open_count(_tail_0);
    return nat_chk(_x_0 + _x_1);
  }
}

function $______core_kernel_dismiss_q_on(_board_0, _qid_0, _st_0) {
  if (_st_0.$ === "QOpen") {
    return {$: "BoardNote", "board": $$______core_kernel_q_put(_board_0, _qid_0, {$: "QClosed", "reason": 1}), "receipt": {$: "Dismissed", "qid": _qid_0}};
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_pass_on(_id_0, _who_0, _isig_0, _osig_0, _dsig_0, _ev_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _old_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ok_0 = $$Bool_and($$______core_kernel_item_idle(_st_0), $$Bool_and((0 < _who_0), $$Bool_not($$Nat_is_eq(_old_0, _who_0))));
    return $Bool_pick(_ok_0, {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _old_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItOffered", "to": _who_0, "items_sig": _isig_0, "objections_sig": _osig_0, "dates_sig": _dsig_0}, "evidence_ref": _ev_0}, "receipt": {$: "TransferOffered", "item": _id_0, "from_keeper": _old_0, "to_keeper": _who_0, "items_sig": _isig_0, "objections_sig": _osig_0, "dates_sig": _dsig_0, "evidence": _ev_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_confirm_pass_on(_id_0, _confirmer_0, _isig_0, _osig_0, _dsig_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOffered") {
      const _to_0 = _t_1["to"];
      const _oi_0 = _t_1["items_sig"];
      const _oo_0 = _t_1["objections_sig"];
      const _od_0 = _t_1["dates_sig"];
      const _ev_0 = _t_0["evidence_ref"];
      const _ok_0 = $$Bool_and($$Nat_is_eq(_confirmer_0, _to_0), $$Bool_and($$Nat_is_eq(_isig_0, _oi_0), $$Bool_and($$Nat_is_eq(_osig_0, _oo_0), $$Nat_is_eq(_dsig_0, _od_0))));
      return $Bool_pick(_ok_0, {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _to_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItOpen"}, "evidence_ref": _ev_0}, "receipt": {$: "Passed", "item": _id_0, "keeper": _to_0, "evidence": _ev_0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_abandon_on(_id_0, _why_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    const _ok_0 = $$Bool_and($$______core_kernel_item_idle(_st_0), (0 < _why_0));
    return $Bool_pick(_ok_0, {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItDropped", "reason": _why_0}, "evidence_ref": _ev_0}, "receipt": {$: "Abandoned", "item": _id_0, "reason": _why_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_accept_repair_on(_disputes_0, _work_0, _rid_0, _seal_0, _p_0, _ph_0) {
  if (_ph_0.$ === "DispProposed") {
    const _scope_0 = _ph_0["scope"];
    const _r_0 = _ph_0["repair_id"];
    const _rseal_0 = _ph_0["seal"];
    return $Bool_pick($$Bool_and($$Nat_is_eq(_rid_0, _r_0), $$Nat_is_eq(_seal_0, _rseal_0)), {$: "DisputeNote", "policy": _p_0, "disputes": {$: "Con", "head": {$: "DispAt", "work": _work_0, "phase": {$: "DispAccepted", "scope": _scope_0, "repair_id": _r_0}}, "tail": _disputes_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_disp_lookup(_xs_0, _work_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "DispNone"};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["work"];
    const _ph_0 = _t_0["phase"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _work_0), _ph_0, $$______core_kernel_disp_lookup(_tail_0, _work_0));
  }
}

function $______core_kernel_can_close_job(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return true;
  } else {
    const _t_0 = _xs_0["head"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_and($$______core_kernel_item_closed(_st_0), $$______core_kernel_can_close_job(_tail_0));
  }
}

function $______core_kernel_any_item_disputed(_ds_0, _items_0) {
  if (_items_0.$ === "Nil") {
    return false;
  } else {
    const _t_0 = _items_0["head"];
    const _id_0 = _t_0["id"];
    const _tail_0 = _items_0["tail"];
    const _x_0 = $$______core_kernel_dispute_active($$______core_kernel_disp_lookup(_ds_0, _id_0));
    const _x_1 = $$______core_kernel_any_item_disputed(_ds_0, _tail_0);
    return (_x_0 || _x_1);
  }
}

function $______core_kernel_present(_p_0, _now_0, _plan_0) {
  const _seal_0 = _plan_0["seal"];
  const _k_0 = _plan_0["scope"];
  return $Bool_and($$______core_kernel_active(_p_0, _now_0), $$Bool_and($$______core_kernel_open_scope(_p_0, _k_0), (0 < _seal_0)));
}

function $______core_kernel_ask_on(_n_0, _board_0, _item_0, _plan_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _ver_0 = _t_0["ver"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOpen") {
      return $Bool_pick($$Bool_and((0 < _n_0), $$______core_kernel_q_is_missing($$______core_kernel_q_lookup(_board_0, _n_0))), {$: "BoardNote", "board": $$______core_kernel_q_put(_board_0, _n_0, {$: "QOpen", "item": _item_0, "qver": _ver_0, "plan": _plan_0, "replaces": 0}), "receipt": {$: "Held", "qid": _n_0, "item": _item_0, "item_ver": _ver_0, "plan": _plan_0, "replaces": 0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_replace_q_on(_n_0, _items_0, _board_0, _old_qid_0, _plan_0, _st_0) {
  if (_st_0.$ === "QOpen") {
    const _item_0 = _st_0["item"];
    return $______core_kernel_replace_q_item(_n_0, _board_0, _old_qid_0, _item_0, _plan_0, $$______core_kernel_item_lookup(_items_0, _item_0));
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_automatic_on(_n_0, _p_0, _floors_0, _now_0, _item_0, _plan_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOpen") {
      return $Bool_pick($$______core_kernel_standing(_p_0, _floors_0, _item_0, _plan_0, _now_0), {$: "Start", "fence": _n_0, "area": _area_0, "item": _item_0, "qid": 0, "keeper": _keeper_0, "plan": _plan_0, "began": _now_0}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_retry_on(_qid_0, _st_0) {
  if (_st_0.$ === "QSpent") {
    const _fence_0 = _st_0["fence"];
    return {$: "SameAttempt", "fence": _fence_0, "qid": _qid_0};
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_propose_repair_on(_disputes_0, _work_0, _rid_0, _seal_0, _p_0, _ph_0) {
  if (_ph_0.$ === "DispOpen") {
    const _scope_0 = _ph_0["scope"];
    return $Bool_pick($$Bool_and((0 < _rid_0), (0 < _seal_0)), {$: "DisputeNote", "policy": _p_0, "disputes": {$: "Con", "head": {$: "DispAt", "work": _work_0, "phase": {$: "DispProposed", "scope": _scope_0, "repair_id": _rid_0, "seal": _seal_0}}, "tail": _disputes_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_disturbance(_p_0, _category_0) {
  const _quiet_0 = _p_0["quiet"];
  const _exception_0 = _p_0["exception"];
  const _x_0 = $$Bool_not(_quiet_0);
  const _x_1 = $$Bool_and((0 < _category_0), $$Nat_is_eq(_category_0, _exception_0));
  return (_x_0 || _x_1);
}

function $______core_kernel_channel_ok(_t_0, _dest_0) {
  const _ds_0 = _t_0["clearance"];
  const _g_0 = $$______core_kernel_get(_ds_0, _dest_0);
  return $Bool_and($$Nat_is_le(_g_0, 3), (0 < _g_0));
}

function $______core_kernel_ring(_a_0, _n_0, _now_0, _matter_0, _version_0) {
  const _limit_0 = _a_0["limit"];
  const _span_0 = _a_0["span"];
  const _edge_0 = _a_0["edge"];
  const _count_0 = _a_0["count"];
  const _told_0 = _a_0["told"];
  const _fresh_0 = $$Nat_is_le(_edge_0, _now_0);
  const _base_0 = $$Bool_pick(_fresh_0, 0, _count_0);
  const _until_0 = $$Bool_pick(_fresh_0, nat_chk(_now_0 + _span_0), _edge_0);
  const _x_0 = $$______core_kernel_get(_told_0, _matter_0);
  const _ok_0 = $$Bool_and((0 < _span_0), $$Bool_and((_base_0 < _limit_0), (_x_0 < _version_0)));
  return $Bool_pick(_ok_0, {$: "Ring", "id": _n_0, "matter": _matter_0, "version": _version_0, "edge": _until_0, "count": nat_chk(_base_0 + 1), "now": _now_0}, {$: "Deny"});
}

function $______core_kernel_res_op_on(_res_id_0, _out_0) {
  const _vres_0 = _out_0["res"];
  const _ok_0 = _out_0["ok"];
  return $Bool_pick(_ok_0, {$: "ResDone", "res_id": _res_id_0, "vres": _vres_0}, {$: "Deny"});
}

function $______core_kernel_res_step(_r_0, _op_0) {
  const _ver_0 = _r_0["ver"];
  const _readers_0 = _r_0["readers"];
  const _writing_0 = _r_0["writing"];
  if (_op_0.$ === "ReadBegin") {
    const _exp_0 = _op_0["expected"];
    const _ok_0 = $$Bool_and($$Bool_not(_writing_0), $$Nat_is_eq(_exp_0, _ver_0));
    return $Bool_pick(_ok_0, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": nat_chk(_readers_0 + 1), "writing": false}, "ok": true}, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": _readers_0, "writing": _writing_0}, "ok": false});
  } else if (_op_0.$ === "ReadEnd") {
    return $Bool_pick((0 < _readers_0), {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": (_readers_0 < 1 ? 0 : _readers_0 - 1), "writing": _writing_0}, "ok": true}, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": 0, "writing": _writing_0}, "ok": false});
  } else if (_op_0.$ === "WriteBegin") {
    const _exp_1 = _op_0["expected"];
    const _ok_1 = $$Bool_and($$Bool_not(_writing_0), $$Bool_and($$Nat_is_eq(_readers_0, 0), $$Nat_is_eq(_exp_1, _ver_0)));
    return $Bool_pick(_ok_1, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": 0, "writing": true}, "ok": true}, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": _readers_0, "writing": _writing_0}, "ok": false});
  } else {
    return $Bool_pick(_writing_0, {$: "AccOut", "res": {$: "VRes", "ver": nat_chk(_ver_0 + 1), "readers": 0, "writing": false}, "ok": true}, {$: "AccOut", "res": {$: "VRes", "ver": _ver_0, "readers": _readers_0, "writing": false}, "ok": false});
  }
}

function $______core_kernel_res_lookup(_xs_0, _id_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "VRes", "ver": 0, "readers": 0, "writing": false};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["res_id"];
    const _r_0 = _t_0["vres"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _id_0), _r_0, $$______core_kernel_res_lookup(_tail_0, _id_0));
  }
}

function $______core_kernel_withdraw_q_on(_board_0, _qid_0, _why_0, _st_0) {
  if (_st_0.$ === "QOpen") {
    return $Bool_pick((0 < _why_0), {$: "BoardNote", "board": $$______core_kernel_q_put(_board_0, _qid_0, {$: "QClosed", "reason": _why_0}), "receipt": {$: "Withdrawn", "qid": _qid_0, "reason": _why_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_ended_on(_id_0, _f_0, _at_0, _now_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItRunning") {
      const _fence_0 = _t_1["fence"];
      const _began_0 = _t_1["began"];
      const _ev_0 = _t_0["evidence_ref"];
      const _ok_0 = $$Bool_and($$Nat_is_eq(_f_0, _fence_0), $$Bool_and($$Nat_is_le(_began_0, _at_0), $$Nat_is_le(_at_0, _now_0)));
      return $Bool_pick(_ok_0, {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": $$______core_kernel_join(_eff_0, _at_0), "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItFinished", "fence": _fence_0, "ended": _at_0}, "evidence_ref": _ev_0}, "receipt": {$: "ClosedRun", "item": _id_0, "fence": _fence_0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_effect_on(_id_0, _at_0, _now_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    return $Bool_pick($$Nat_is_le(_at_0, _now_0), {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": $$______core_kernel_join(_eff_0, _at_0), "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": _st_0, "evidence_ref": _ev_0}, "receipt": {$: "EffectRecorded", "item": _id_0, "at": _at_0}}, {$: "Deny"});
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_bump_dep_on(_id_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _st_0 = _t_0["status"];
    const _ev_0 = _t_0["evidence_ref"];
    return {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": nat_chk(_dep_0 + 1), "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": _st_0, "evidence_ref": _ev_0}, "receipt": {$: "DepBumped", "item": _id_0, "dep_ver": nat_chk(_dep_0 + 1)}};
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_mark_done_on(_checks_0, _disputes_0, _id_0, _f_0, _ref_0, _at_0, _now_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItFinished") {
      const _fence_0 = _t_1["fence"];
      const _ended_0 = _t_1["ended"];
      const _disp_0 = $$______core_kernel_dispute_active($$______core_kernel_disp_lookup(_disputes_0, _id_0));
      const _ok_0 = $$Bool_and($$Nat_is_eq(_f_0, _fence_0), $$Bool_and((0 < _ref_0), $$Bool_and((_ended_0 < _at_0), $$Bool_and($$Nat_is_le(_at_0, _now_0), $$______core_kernel_item_done_ok(_reqs_0, _checks_0, _id_0, _ver_0, _dep_0, _eff_0, _disp_0, _now_0)))));
      return $Bool_pick(_ok_0, {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItDone", "ver": _ver_0}, "evidence_ref": _ref_0}, "receipt": {$: "DoneWith", "item": _id_0, "fence": _fence_0, "ref": _ref_0, "at": _at_0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_mark_blocked_on(_id_0, _mp_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOpen") {
      const _ev_0 = _t_0["evidence_ref"];
      return $Bool_pick((0 < _mp_0), {$: "ItemNote", "item": {$: "ItemOf", "id": _id_0, "area": _area_0, "keeper": _keeper_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": _eff_0, "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItBlocked", "missing_power": _mp_0}, "evidence_ref": _ev_0}, "receipt": {$: "Blocked", "item": _id_0, "missing_power": _mp_0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $Map_ins(_m_0, _key_0, _x_0, _p_0) {
  if (_m_0.$ === "MTip") {
    return {$: "MLeaf", "key": _key_0, "val": _x_0};
  } else if (_m_0.$ === "MLeaf") {
    const _k_0 = _m_0["key"];
    const _v_0 = _m_0["val"];
    return $Map_ins_splice(_p_0, _key_0, _x_0, {$: "MLeaf", "key": _k_0, "val": _v_0});
  } else {
    const _pos_0 = _m_0["pos"];
    const _lo_0 = _m_0["lo"];
    const _hi_0 = _m_0["hi"];
    return $Map_ins_go({$: "MNode", "pos": _pos_0, "lo": _lo_0, "hi": _hi_0}, _x_0, _p_0, $$Map_bit(_key_0, _pos_0), (_pos_0 < _p_0));
  }
}

function $Map_upd_fin(_v_0, _x_0, _k_0, _key_0, _d_0) {
  if (_d_0.$ === "None") {
    return {$: "Tuple", "fst": {$: "MLeaf", "key": _k_0, "val": _x_0}, "snd": {$: "Tuple", "fst": {$: "None"}, "snd": {$: "Tuple", "fst": _key_0, "snd": {$: "None"}}}};
  } else {
    const _p_0 = _d_0["value"];
    return {$: "Tuple", "fst": {$: "MLeaf", "key": _k_0, "val": _v_0}, "snd": {$: "Tuple", "fst": {$: "Some", "value": _x_0}, "snd": {$: "Tuple", "fst": _key_0, "snd": {$: "Some", "value": _p_0}}}};
  }
}

function $Map_diff($0, $1, $2, $3) {
  let $pc = 0;
  for (;;) switch ($pc) {
    case 0: {
      const _a_0 = $0;
      const _b_0 = $1;
      const _n_0 = $2;
      if (_a_0 === "") {
        if (_b_0 === "") {
          return {$: "None"};
        } else {
          return {$: "Some", "value": _n_0};
        }
      } else {
        const _h_1 = _a_0.slice(0, char_len(_a_0));
        const _t_1 = _a_0.slice(char_len(_a_0));
        if (_b_0 === "") {
          return {$: "Some", "value": _n_0};
        } else {
          const _y_0 = _b_0.slice(0, char_len(_b_0));
          const _yt_0 = _b_0.slice(char_len(_b_0));
          $0 = _t_1;
          $1 = _yt_0;
          $2 = _n_0;
          $3 = $$Map_diff_step(_h_1, _y_0);
          $pc = 1; continue;
        }
      }
    }
    case 1: {
      const _xt_0 = $0;
      const _yt_0 = $1;
      const _n_0 = $2;
      const _rc_0 = $3;
      const _r_0 = _rc_0["fst"];
      const _t_0 = _rc_0["snd"];
      if (_t_0) {
        $0 = _xt_0;
        $1 = _yt_0;
        $2 = nat_chk(_n_0 + 33);
        $pc = 0; continue;
      } else {
        return {$: "Some", "value": nat_chk(_n_0 + _r_0)};
      }
    }
  }
}

function $______src_fold_ops_non_empty(_next_0, _old_0) {
  return $Bool_pick($$String_is_empty(_next_0), _old_0, _next_0);
}

function $______flow_attention_kernel_advance(_rev_0) {
  return nat_chk(_rev_0 + 1);
}

function $______rules_channel_kernel_risk_join(_a_0, _b_0) {
  if (_a_0.$ === "RlLocal") {
    return _b_0;
  } else if (_a_0.$ === "RlProtected") {
    if (_b_0.$ === "RlUnknown") {
      return {$: "RlUnknown"};
    } else {
      return {$: "RlProtected"};
    }
  } else {
    return {$: "RlUnknown"};
  }
}

function $______src_model_get_card_floor_p(_p_0, _key_0) {
  const _m2_0 = _p_0["fst"];
  const _has_0 = _p_0["snd"];
  return $______src_model_get_card_floor_has(_m2_0, _key_0, _has_0);
}

function $______src_words_kind_is_protected(_k_0) {
  const _x_0 = (_k_0 === "pay");
  const _x_1 = (_k_0 === "access");
  const _x_2 = (_k_0 === "delete");
  const _x_3 = (_x_0 || _x_1);
  const _x_4 = (_k_0 === "publish");
  const _x_5 = (_x_2 || _x_3);
  const _x_6 = (_k_0 === "invite");
  const _x_7 = (_x_4 || _x_5);
  const _x_8 = (_k_0 === "send");
  const _x_9 = (_x_6 || _x_7);
  return (_x_8 || _x_9);
}

function $______src_fold_ops_finish_ask_u(_s_fin_0, _cm_0, _u_0, _qs_0, _se_0, _eq_0, _rej_0, _eid_0, _qid_0, _q_0) {
  const _jobs2_0 = _u_0["jobs"];
  const _order2_0 = _u_0["order"];
  return {$: "AppState", "core": _s_fin_0, "clock": _cm_0, "jobs": _jobs2_0, "job_order": _order2_0, "questions": $$______src_model_q_put(_qs_0, _qid_0, _q_0), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": $$Map_set(_eq_0, _eid_0, _qid_0), "rejections": _rej_0};
}

function $______src_fold_ops_ensure_job(_jobs_0, _order_0, _key_0, _nm_0, _ts_0) {
  return $______src_fold_ops_ensure_job_m($$______src_model_get_job(_jobs_0, _key_0), _jobs_0, _order_0, _key_0, _nm_0, _ts_0);
}

function $______src_fold_ops_replace_downgrade_ok(_downgraded_0, _app_0, _ts_0, _eid_0, _seal_0, _oq_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0) {
  if (_downgraded_0) {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "cannot_downgrade_risk")};
  } else {
    const _c0_0 = _app_0["core"];
    const _cm_1 = _app_0["clock"];
    const _jobs_1 = _app_0["jobs"];
    const _order_1 = _app_0["job_order"];
    const _qs_1 = _app_0["questions"];
    const _se_1 = _app_0["seen_eids"];
    const _eq_1 = _app_0["eid_qid"];
    const _rej_1 = _app_0["rejections"];
    const _pol_0 = $$______src_fold_ops_cm_policy(_cm_1);
    const _eff_0 = $$______rules_channel_kernel_effective_risk($$______src_model_policy_board_floor(_pol_0), $$______src_model_policy_card_floor(_pol_0, _jk_0), $$______src_model_kind_risk(_kd_0));
    const _c1_0 = $$______src_fold_ops_core_step_state($$______core_kernel_step(_c0_0, {$: "Classify", "seal": _seal_0, "floor": $$______src_model_risk_to_core(_eff_0)}));
    const _out_0 = $$______core_kernel_step(_c1_0, {$: "Propose", "rev": $$______src_fold_ops_core_next(_c1_0), "now": _ts_0, "request": {$: "ReplaceQ", "old_qid": _oq_0, "plan": $$______src_fold_ops_make_plan(_seal_0, _ts_0)}});
    return $______src_fold_ops_finish_replace({$: "AppState", "core": _c0_0, "clock": _cm_1, "jobs": _jobs_1, "job_order": _order_1, "questions": _qs_1, "seen_eids": _se_1, "eid_qid": _eq_1, "rejections": _rej_1}, _eid_0, _oq_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0, _ts_0, _seal_0, _out_0);
  }
}

function $______src_fold_ops_q_job_key(_q_0) {
  const _jk_0 = _q_0["job_key"];
  return _jk_0;
}

function $______src_fold_ops_put_q_state_m(_mq_0, _qs_0, _qid_0, _st_0) {
  if (_mq_0.$ === "None") {
    return _qs_0;
  } else {
    const _t_0 = _mq_0["value"];
    const _id_0 = _t_0["qid"];
    const _it_0 = _t_0["item_id"];
    const _sl_0 = _t_0["seal"];
    const _eid_0 = _t_0["eid"];
    const _jk_0 = _t_0["job_key"];
    const _kd_0 = _t_0["kind"];
    const _ti_0 = _t_0["title"];
    const _bd_0 = _t_0["body"];
    const _dt_0 = _t_0["details"];
    const _rc_0 = _t_0["rec"];
    const _wh_0 = _t_0["why"];
    const _mw_0 = _t_0["meanwhile"];
    const _cs_0 = _t_0["cost"];
    const _at_0 = _t_0["asked_at"];
    return $______src_model_q_put(_qs_0, _qid_0, {$: "QRec", "qid": _id_0, "item_id": _it_0, "seal": _sl_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _at_0, "status": _st_0});
  }
}

function $______src_fold_ops_try_answer_choice(_is_yes_0, _core_0, _q_0, _qid_0, _seal_0, _choice_0, _signed_0, _ts_0) {
  if (_is_yes_0) {
    return $______src_fold_ops_try_answer_sig(_core_0, _qid_0, $$______src_fold_ops_core_item_ver(_core_0, $$______src_fold_ops_q_item_id(_q_0)), _seal_0, _ts_0, $$Bool_and($$______src_model_q_needs_sig(_core_0, _q_0), $$Bool_not(_signed_0)));
  } else {
    return $______src_fold_ops_try_non_yes((_choice_0 === "no"), _core_0, _qid_0, _seal_0, _ts_0);
  }
}

function $______rules_hold_kernel_effective_delay(_requested_0) {
  const _x_0 = $$______rules_hold_kernel_min_hold_ms();
  return $Bool_pick((_requested_0 < _x_0), $$______rules_hold_kernel_min_hold_ms(), _requested_0);
}

function $______rules_hold_kernel_mark_shown(_st_0, _now_0, _w_0) {
  if (_st_0.$ === "HPending") {
    const _r_0 = _st_0["received_at"];
    const _d_0 = _st_0["delay"];
    return $______rules_hold_kernel_mark_shown_if($$______rules_hold_kernel_display_complete(_w_0), _r_0, _d_0, _now_0);
  } else {
    return _st_0;
  }
}

function $______rules_hold_kernel_is_active(_st_0) {
  if (_st_0.$ === "HPending") {
    return true;
  } else if (_st_0.$ === "HShown") {
    return true;
  } else {
    return false;
  }
}

function $______src_hold_target_cancel(_hs_0, _op_0, _arg_0, _restart_0) {
  if (_hs_0.$ === "Nil") {
    return {$: "Nil"};
  } else {
    const _t_0 = _hs_0["head"];
    const _id_0 = _t_0["hold_eid"];
    const _name_0 = _t_0["op"];
    const _value_0 = _t_0["qid"];
    const _sl_0 = _t_0["seal"];
    const _rev_0 = _t_0["card_rev"];
    const _ctx_0 = _t_0["ctx_sha"];
    const _txt_0 = _t_0["sign_text"];
    const _st_0 = _t_0["state"];
    const _rest_0 = _hs_0["tail"];
    const _stop_0 = $$Bool_pick(_restart_0, $$______rules_hold_kernel_restart(_st_0), $$______rules_hold_kernel_withdraw(_st_0));
    const _next_0 = $$Bool_pick($$______rules_review_kernel_remains($$______rules_hold_kernel_is_active(_st_0), $$______src_hold_target_same(_op_0, _arg_0, _name_0, _value_0)), _st_0, _stop_0);
    return {$: "Con", "head": {$: "HoldRec", "hold_eid": _id_0, "op": _name_0, "qid": _value_0, "seal": _sl_0, "card_rev": _rev_0, "ctx_sha": _ctx_0, "sign_text": _txt_0, "state": _next_0}, "tail": $$______src_hold_target_cancel(_rest_0, _op_0, _arg_0, _restart_0)};
  }
}

function $______rules_hold_kernel_commit(_st_0, _now_0) {
  if (_st_0.$ === "HShown") {
    const _s_0 = _st_0["shown_at"];
    const _d_0 = _st_0["delay"];
    return $______rules_hold_kernel_commit_if($$Bool_and($$Nat_is_le($$______rules_hold_kernel_min_hold_ms(), _d_0), $$______rules_hold_kernel_elapsed_ok(_now_0, _s_0, _d_0)), _s_0, _d_0, _now_0);
  } else {
    return _st_0;
  }
}

function $______src_fold_ops_commit_hold_eff(_ok_0, _app_0, _ts_0, _eid_0, _hid_0, _id_0, _op_0, _q_0, _sl_0, _rev_0, _ctx_0, _txt_0, _st2_0) {
  if (!_ok_0) {
    const _c_0 = _app_0["core"];
    const _cm_0 = _app_0["clock"];
    const _jobs_0 = _app_0["jobs"];
    const _order_0 = _app_0["job_order"];
    const _qs_0 = _app_0["questions"];
    const _se_0 = _app_0["seen_eids"];
    const _eq_0 = _app_0["eid_qid"];
    const _rej_0 = _app_0["rejections"];
    return {$: "AppState", "core": _c_0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "hold_not_ready")};
  } else {
    const _c_1 = _app_0["core"];
    const _cm_1 = _app_0["clock"];
    const _jobs_1 = _app_0["jobs"];
    const _order_1 = _app_0["job_order"];
    const _qs_1 = _app_0["questions"];
    const _se_1 = _app_0["seen_eids"];
    const _eq_1 = _app_0["eid_qid"];
    const _rej_1 = _app_0["rejections"];
    const _pol_0 = $$______src_fold_ops_cm_policy(_cm_1);
    const _hs2_0 = $$______src_model_hold_put($$______src_model_policy_holds(_pol_0), _hid_0, {$: "HoldRec", "hold_eid": _id_0, "op": _op_0, "qid": _q_0, "seal": _sl_0, "card_rev": _rev_0, "ctx_sha": _ctx_0, "sign_text": _txt_0, "state": _st2_0});
    const _app2_0 = {$: "AppState", "core": _c_1, "clock": $$______src_fold_ops_with_policy(_cm_1, _ts_0, $$______src_model_policy_set_holds(_pol_0, _hs2_0)), "jobs": _jobs_1, "job_order": _order_1, "questions": _qs_1, "seen_eids": _se_1, "eid_qid": _eq_1, "rejections": _rej_1};
    return $______src_fold_ops_commit_hold_op(_op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0);
  }
}

function $______rules_hold_kernel_is_effective(_st_0) {
  if (_st_0.$ === "HEffective") {
    return true;
  } else {
    return false;
  }
}

function $______src_wait_path_split($0, $1, $2) {
  for (;;) {
    {
      const _s_0 = $0;
      const _original_0 = $1;
      const _acc_0 = $2;
      if (_s_0 === "") {
        if (_acc_0 === "") {
          return {$: "Next", "key": "", "prose": _original_0};
        } else {
          return {$: "Next", "key": $$String_reverse(_acc_0), "prose": ""};
        }
      } else {
        const _t_0 = _s_0.slice(0, char_len(_s_0));
        const _t_1 = char_code(_t_0);
        if (_t_1 == 10) {
          const __0 = _s_0.slice(char_len(_s_0));
          if (_acc_0 === "") {
            return {$: "Next", "key": "", "prose": _original_0};
          } else {
            return {$: "Next", "key": $$String_reverse(_acc_0), "prose": __0};
          }
        } else if ((_t_1 & 1) == 0) {
          const __1 = _s_0.slice(char_len(_s_0));
          $0 = __1;
          $1 = _original_0;
          $2 = (char_new(_t_1) + _acc_0);
          continue;
        } else if (_t_1 == 13) {
          const _t_2 = _s_0.slice(char_len(_s_0));
          if (_t_2 !== "") {
            const _t_3 = _t_2.slice(0, char_len(_t_2));
            const _t_4 = char_code(_t_3);
            if (_t_4 == 10) {
              const __2 = _t_2.slice(char_len(_t_2));
              if (_acc_0 === "") {
                return {$: "Next", "key": "", "prose": _original_0};
              } else {
                return {$: "Next", "key": $$String_reverse(_acc_0), "prose": __2};
              }
            } else {
              return {$: "Next", "key": "", "prose": _original_0};
            }
          } else {
            return {$: "Next", "key": "", "prose": _original_0};
          }
        } else {
          const __4 = _s_0.slice(char_len(_s_0));
          $0 = __4;
          $1 = _original_0;
          $2 = (char_new(_t_1) + _acc_0);
          continue;
        }
      }
    }
  }
}

function $______src_wait_path_follow(_ok_0, _raw_0, _next_0) {
  if (_ok_0) {
    return run_tail(_next_0, {$: "Unit"});
  } else {
    return {$: "Next", "key": "", "prose": _raw_0};
  }
}

function $Char_is_eq(_a_0, _b_0) {
  const _x_0 = char_code(_a_0);
  const _y_0 = char_code(_b_0);
  return (_x_0 === _y_0);
}

function $______core_kernel_floor_safe_cell(_cell_0) {
  if (_cell_0.$ === "HasFloor") {
    const _r_0 = _cell_0["floor"];
    return $______core_kernel_safe(_r_0);
  } else {
    return false;
  }
}

function $______src_escape_read_nat_go($0, $1) {
  for (;;) {
    {
      const _s_0 = $0;
      const _acc_0 = $1;
      if (_s_0 === "") {
        return _acc_0;
      } else {
        const __0 = _s_0.slice(0, char_len(_s_0));
        const __1 = _s_0.slice(char_len(_s_0));
        if (_acc_0.$ === "None") {
          return {$: "None"};
        } else {
          const _a_0 = _acc_0["value"];
          $0 = __1;
          $1 = $$______src_escape_add_digit(_a_0, $$______src_escape_digit_opt(__0));
          continue;
        }
      }
    }
  }
}

function $______src_escape_unesc_pair(_mc_0, _rest_0) {
  if (_mc_0.$ === "None") {
    return {$: "None"};
  } else {
    const _ch_0 = _mc_0["value"];
    return $______src_escape_cons_some(_ch_0, _rest_0);
  }
}

function $______src_escape_unesc_code(_c_0) {
  const _x_0 = char_code(_c_0);
  return $Bool_pick((_x_0 === 92), {$: "Some", "value": "\\"}, $$Bool_pick((_x_0 === 110), {$: "Some", "value": "\n"}, $$Bool_pick((_x_0 === 114), {$: "Some", "value": "\r"}, $$Bool_pick((_x_0 === 116), {$: "Some", "value": "\t"}, $$Bool_pick((_x_0 === 101), {$: "Some", "value": "\u001b"}, {$: "None"})))));
}

function $______src_escape_unesc_step(_k_0, _rest_0) {
  if (_k_0.$ === "EkBs") {
    return _rest_0;
  } else if (_k_0.$ === "EkPlain") {
    const _ch_0 = _k_0["c"];
    return $______src_escape_cons_some(_ch_0, _rest_0);
  } else {
    return {$: "None"};
  }
}

function $______core_kernel_has_floor_cell(_cell_0) {
  if (_cell_0.$ === "HasFloor") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_enabled_kind(_k_0, _m_0) {
  if (_k_0.$ === "Send") {
    const _family_0 = _k_0["family"];
    return $______core_kernel_may_send(_family_0, _m_0);
  } else {
    return true;
  }
}

function $______core_kernel_readable(_ss_0, _key_0) {
  return $Bool_and((0 < _key_0), $$Nat_is_eq($$______core_kernel_get(_ss_0, _key_0), 1));
}

function $______core_kernel_all_open(_xs_0, _ss_0) {
  if (_xs_0.$ === "Nil") {
    return true;
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["key"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_and($$______core_kernel_readable(_ss_0, _k_0), $$______core_kernel_all_open(_tail_0, _ss_0));
  }
}

function $______core_kernel_export_ok(_dest_0, _can_export_0) {
  const _x_0 = $$Nat_is_eq(_dest_0, 2);
  return (_x_0 || _can_export_0);
}

function $______core_kernel_all_export(_xs_0) {
  if (_xs_0.$ === "Nil") {
    return true;
  } else {
    const _t_0 = _xs_0["head"];
    const _ex_0 = _t_0["may_export"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_and(_ex_0, $$______core_kernel_all_export(_tail_0));
  }
}

function $______core_kernel_destination(_d_0, _need_0, _grade_0) {
  const _x_0 = (0 < _d_0);
  const _x_1 = $$Nat_is_le(_need_0, 1);
  return $Bool_and($$Nat_is_le(_grade_0, 3), $$Bool_and($$Nat_is_le(_need_0, _grade_0), (_x_0 || _x_1)));
}

function $______core_kernel_strictest($0, $1) {
  for (;;) {
    {
      const _xs_0 = $0;
      const _acc_0 = $1;
      if (_xs_0.$ === "Nil") {
        return _acc_0;
      } else {
        const _t_0 = _xs_0["head"];
        const _l_0 = _t_0["label"];
        const _tail_0 = _xs_0["tail"];
        $0 = _tail_0;
        $1 = $$______core_kernel_join(_acc_0, $$______core_kernel_level(_l_0));
        continue;
      }
    }
  }
}

function $______core_kernel_level(_l_0) {
  if (_l_0.$ === "Public") {
    return 1;
  } else if (_l_0.$ === "Work") {
    return 2;
  } else {
    return 3;
  }
}

function $______core_kernel_within(_used_0, _cap_0) {
  const _u_0 = _used_0["cash"];
  const _v_0 = _used_0["model"];
  const _x_0 = _cap_0["cash"];
  const _y_0 = _cap_0["model"];
  return $Bool_and($$Nat_is_le(_u_0, _x_0), $$Nat_is_le(_v_0, _y_0));
}

function $______core_kernel_charge(_used_0, _cost_0) {
  const _u_0 = _used_0["cash"];
  const _v_0 = _used_0["model"];
  const _x_0 = _cost_0["cash"];
  const _y_0 = _cost_0["model"];
  return {$: "PairCost", "cash": nat_chk(_u_0 + _x_0), "model": nat_chk(_v_0 + _y_0)};
}

function $______core_kernel_status_running(_st_0) {
  if (_st_0.$ === "ItRunning") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_q_open_other_entry(_qid_0, _st_0, _item_0, _except_qid_0) {
  if (_st_0.$ === "QOpen") {
    const _it_0 = _st_0["item"];
    const _x_0 = $$Nat_is_eq(_except_qid_0, 0);
    const _x_1 = $$Bool_not($$Nat_is_eq(_qid_0, _except_qid_0));
    return $Bool_and($$Nat_is_eq(_it_0, _item_0), (_x_0 || _x_1));
  } else {
    return false;
  }
}

function $______core_kernel_dispute_active(_ph_0) {
  if (_ph_0.$ === "DispOpen") {
    return true;
  } else if (_ph_0.$ === "DispProposed") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_any_disputed(_xs_0, _queue_0) {
  if (_queue_0.$ === "Nil") {
    return false;
  } else {
    const _w_0 = _queue_0["head"];
    const _rest_0 = _queue_0["tail"];
    const _x_0 = $$______core_kernel_dispute_active($$______core_kernel_disp_lookup(_xs_0, _w_0));
    const _x_1 = $$______core_kernel_any_disputed(_xs_0, _rest_0);
    return (_x_0 || _x_1);
  }
}

function $______core_kernel_is_present(_pr_0) {
  if (_pr_0.$ === "OwnerPresent") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_screen_present_ok(_p_0, _act_0, _hold_0, _current_pic_0, _origin_0) {
  const _sid_0 = _act_0["step_id"];
  const _pic_0 = _act_0["picture"];
  const _hid_0 = _hold_0["step_id"];
  const _hpic_0 = _hold_0["picture"];
  return $Bool_and($$Nat_is_eq(_hid_0, _sid_0), $$Bool_and($$Nat_is_eq(_hpic_0, _pic_0), $$______core_kernel_forward(_p_0, {$: "Shown", "step_id": _hid_0, "picture": _hpic_0}, _current_pic_0, _origin_0)));
}

function $______core_kernel_screen_away_ok(_preapproved_0, _act_0, _current_pic_0) {
  const _sid_0 = _act_0["step_id"];
  const _pic_0 = _act_0["picture"];
  const _kind_0 = _act_0["kind"];
  const _undo_0 = _act_0["undo"];
  const _leaves_0 = _act_0["leaves_host"];
  return $Bool_and($$Nat_is_eq($$______core_kernel_get(_preapproved_0, _sid_0), 1), $$Bool_and($$______core_kernel_undo_ok(_undo_0), $$Bool_and($$______core_kernel_away_kind_ok(_kind_0), $$Bool_and($$Bool_not(_leaves_0), $$Nat_is_eq(_current_pic_0, _pic_0)))));
}

function $______core_kernel_claim_ok(_vault_0, _id_0) {
  return $Bool_and((0 < _id_0), $$Nat_is_eq($$______core_kernel_get(_vault_0, _id_0), 0));
}

function $______core_kernel_actor_has_cap(_caps_0, _cap_0, _now_0) {
  const _x_0 = $$______core_kernel_actor_cap_end(_caps_0, _cap_0);
  return (_now_0 < _x_0);
}

function $______core_kernel_cap_of_kind(_k_0) {
  if (_k_0.$ === "ScreenPicture") {
    return {$: "CapPictures"};
  } else if (_k_0.$ === "ScreenPointer") {
    return {$: "CapPointer"};
  } else if (_k_0.$ === "ScreenCommand") {
    return {$: "CapCommands"};
  } else {
    return {$: "CapNotifications"};
  }
}

function $______core_kernel_risk_join(_a_0, _b_0) {
  if (_a_0.$ === "Local") {
    return _b_0;
  } else if (_a_0.$ === "Protected") {
    if (_b_0.$ === "Unknown") {
      return {$: "Unknown"};
    } else {
      return {$: "Protected"};
    }
  } else {
    return {$: "Unknown"};
  }
}

function $______core_kernel_item_set_running_cell(_xs_0, _id_0, _fence_0, _now_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _a_0 = _t_0["area"];
    const _k_0 = _t_0["keeper"];
    const _ver_0 = _t_0["ver"];
    const _dep_0 = _t_0["dep_ver"];
    const _eff_0 = _t_0["last_effect"];
    const _lim_0 = _t_0["limit"];
    const _reqs_0 = _t_0["req_checks"];
    const _after_0 = _t_0["after"];
    const _ev_0 = _t_0["evidence_ref"];
    return $______core_kernel_item_put(_xs_0, _id_0, {$: "ItemOf", "id": _id_0, "area": _a_0, "keeper": _k_0, "ver": _ver_0, "dep_ver": _dep_0, "last_effect": $$______core_kernel_join(_eff_0, _now_0), "limit": _lim_0, "req_checks": _reqs_0, "after": _after_0, "status": {$: "ItRunning", "fence": _fence_0, "began": _now_0}, "evidence_ref": _ev_0});
  } else {
    return _xs_0;
  }
}

function $______core_kernel_q_put(_xs_0, _qid_0, _st_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "Con", "head": {$: "QAt", "qid": _qid_0, "status": _st_0}, "tail": {$: "Nil"}};
  } else {
    const _t_0 = _xs_0["head"];
    const _k_0 = _t_0["qid"];
    const _old_0 = _t_0["status"];
    const _tail_0 = _xs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_k_0, _qid_0), {$: "Con", "head": {$: "QAt", "qid": _k_0, "status": _st_0}, "tail": _tail_0}, {$: "Con", "head": {$: "QAt", "qid": _k_0, "status": _old_0}, "tail": $$______core_kernel_q_put(_tail_0, _qid_0, _st_0)});
  }
}

function $______core_kernel_set_actor_cap(_caps_0, _cap_0, _end_0) {
  const __0 = _caps_0["pictures_end"];
  const _po_0 = _caps_0["pointer_end"];
  const _co_0 = _caps_0["commands_end"];
  const _no_0 = _caps_0["notifications_end"];
  if (_cap_0.$ === "CapPictures") {
    return {$: "Caps", "pictures_end": _end_0, "pointer_end": _po_0, "commands_end": _co_0, "notifications_end": _no_0};
  } else if (_cap_0.$ === "CapPointer") {
    return {$: "Caps", "pictures_end": __0, "pointer_end": _end_0, "commands_end": _co_0, "notifications_end": _no_0};
  } else if (_cap_0.$ === "CapCommands") {
    return {$: "Caps", "pictures_end": __0, "pointer_end": _po_0, "commands_end": _end_0, "notifications_end": _no_0};
  } else {
    return {$: "Caps", "pictures_end": __0, "pointer_end": _po_0, "commands_end": _co_0, "notifications_end": _end_0};
  }
}

function $______core_kernel_set_owner_sw(_sw_0, _cap_0, _on_0) {
  const __0 = _sw_0["pictures"];
  const _po_0 = _sw_0["pointer"];
  const _co_0 = _sw_0["commands"];
  const _no_0 = _sw_0["notifications"];
  if (_cap_0.$ === "CapPictures") {
    return {$: "Sw", "pictures": _on_0, "pointer": _po_0, "commands": _co_0, "notifications": _no_0};
  } else if (_cap_0.$ === "CapPointer") {
    return {$: "Sw", "pictures": __0, "pointer": _on_0, "commands": _co_0, "notifications": _no_0};
  } else if (_cap_0.$ === "CapCommands") {
    return {$: "Sw", "pictures": __0, "pointer": _po_0, "commands": _on_0, "notifications": _no_0};
  } else {
    return {$: "Sw", "pictures": __0, "pointer": _po_0, "commands": _co_0, "notifications": _on_0};
  }
}

function $______core_kernel_answer_q_open(_n_0, _now_0, _qid_0, _given_ver_0, _shown_0, _item_0, _qver_0, _plan_0, _cell_0) {
  const _seal_0 = _plan_0["seal"];
  const __0 = _plan_0["scope"];
  const __1 = _plan_0["cost"];
  const __2 = _plan_0["deadline"];
  const __3 = _plan_0["claim"];
  const __4 = _plan_0["path"];
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _area_0 = _t_0["area"];
    const _keeper_0 = _t_0["keeper"];
    const _cur_ver_0 = _t_0["ver"];
    const _ok_0 = $$______rules_kernel_matches(_given_ver_0, _qver_0, _cur_ver_0, _shown_0, _seal_0);
    return $Bool_pick(_ok_0, {$: "Start", "fence": _n_0, "area": _area_0, "item": _item_0, "qid": _qid_0, "keeper": _keeper_0, "plan": {$: "PlanOf", "seal": _seal_0, "scope": __0, "cost": __1, "deadline": __2, "claim": __3, "path": __4}, "began": _now_0}, {$: "LateAnswer", "qid": _qid_0, "given_ver": _given_ver_0, "why": {$: "LateMismatch", "current_ver": _cur_ver_0, "current_seal": _seal_0}});
  } else {
    return {$: "LateAnswer", "qid": _qid_0, "given_ver": _given_ver_0, "why": {$: "LateMismatch", "current_ver": 0, "current_seal": _seal_0}};
  }
}

function $______core_kernel_bare_one(_n_0, _now_0, _items_0, _found_0) {
  if (_found_0.$ === "QSome") {
    const _qid_0 = _found_0["qid"];
    const _item_0 = _found_0["item"];
    const _qver_0 = _found_0["qver"];
    const _t_0 = _found_0["plan"];
    const _seal_0 = _t_0["seal"];
    const __0 = _t_0["scope"];
    const __1 = _t_0["cost"];
    const __2 = _t_0["deadline"];
    const __3 = _t_0["claim"];
    const __4 = _t_0["path"];
    return $______core_kernel_answer_q_open(_n_0, _now_0, _qid_0, _qver_0, _seal_0, _item_0, _qver_0, {$: "PlanOf", "seal": _seal_0, "scope": __0, "cost": __1, "deadline": __2, "claim": __3, "path": __4}, $$______core_kernel_item_lookup(_items_0, _item_0));
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_q_first_open($0) {
  for (;;) {
    {
      const _xs_0 = $0;
      if (_xs_0.$ === "Nil") {
        return {$: "QNone"};
      } else {
        const _t_0 = _xs_0["head"];
        const _qid_0 = _t_0["qid"];
        const _t_1 = _t_0["status"];
        if (_t_1.$ === "QOpen") {
          const _item_0 = _t_1["item"];
          const _qver_0 = _t_1["qver"];
          const _plan_0 = _t_1["plan"];
          return {$: "QSome", "qid": _qid_0, "item": _item_0, "qver": _qver_0, "plan": _plan_0};
        } else {
          const _tail_1 = _xs_0["tail"];
          $0 = _tail_1;
          continue;
        }
      }
    }
  }
}

function $______core_kernel_item_idle(_st_0) {
  if (_st_0.$ === "ItOpen") {
    return true;
  } else if (_st_0.$ === "ItFinished") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_item_closed(_st_0) {
  if (_st_0.$ === "ItDone") {
    return true;
  } else if (_st_0.$ === "ItDropped") {
    const _reason_0 = _st_0["reason"];
    return (0 < _reason_0);
  } else {
    return false;
  }
}

function $______core_kernel_q_is_missing(_st_0) {
  if (_st_0.$ === "QMissing") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_replace_q_item(_n_0, _board_0, _old_qid_0, _item_0, _plan_0, _cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _ver_0 = _t_0["ver"];
    const _t_1 = _t_0["status"];
    if (_t_1.$ === "ItOpen") {
      const _ok_0 = $$Bool_and((0 < _n_0), $$Bool_and($$Bool_not($$Nat_is_eq(_n_0, _old_qid_0)), $$______core_kernel_q_is_missing($$______core_kernel_q_lookup(_board_0, _n_0))));
      const _b1_0 = $$______core_kernel_q_put(_board_0, _old_qid_0, {$: "QReplaced", "by": _n_0});
      const _b2_0 = $$______core_kernel_q_put(_b1_0, _n_0, {$: "QOpen", "item": _item_0, "qver": _ver_0, "plan": _plan_0, "replaces": _old_qid_0});
      return $Bool_pick(_ok_0, {$: "BoardNote", "board": _b2_0, "receipt": {$: "Held", "qid": _n_0, "item": _item_0, "item_ver": _ver_0, "plan": _plan_0, "replaces": _old_qid_0}}, {$: "Deny"});
    } else {
      return {$: "Deny"};
    }
  } else {
    return {$: "Deny"};
  }
}

function $______core_kernel_standing(_p_0, _floors_0, _task_0, _plan_0, _now_0) {
  const _r_0 = _p_0["rule"];
  const _seal_0 = _plan_0["seal"];
  const _scope_0 = _plan_0["scope"];
  const _claim_0 = _plan_0["claim"];
  const _path_0 = _plan_0["path"];
  return $Bool_and($$______core_kernel_floor_safe(_floors_0, _seal_0), $$Bool_and($$______core_kernel_safe(_claim_0), $$______core_kernel_covers(_r_0, _task_0, _scope_0, _now_0, _path_0)));
}

function $______core_kernel_join(_a_0, _b_0) {
  return $Bool_pick($$Nat_is_le(_a_0, _b_0), _b_0, _a_0);
}

function $______core_kernel_item_done_ok(_req_0, _rs_0, _item_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0) {
  if (_req_0.$ === "Nil") {
    return false;
  } else {
    const _cid_0 = _req_0["head"];
    const _rest_0 = _req_0["tail"];
    return $Bool_and($$______core_kernel_check_valid(_rs_0, _item_0, _cid_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0), $$______core_kernel_every_check_valid(_rest_0, _rs_0, _item_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0));
  }
}

function $Map_ins_splice(_p_0, _key_0, _x_0, _rest_0) {
  return $Map_ins_splice_bit(_x_0, _rest_0, _p_0, $$Map_bit(_key_0, _p_0));
}

function $Map_ins_go(_node_0, _x_0, _p_0, _kb_0, _t_0) {
  if (_node_0.$ === "MNode") {
    const _q_0 = _node_0["pos"];
    const _t_1 = _node_0["lo"];
    if (_t_1.$ === "MTip") {
      const _t_2 = _node_0["hi"];
      if (_t_2.$ === "MTip") {
        const _key_0 = _kb_0["fst"];
        const _t_3 = _kb_0["snd"];
        if (!_t_3) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_0, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _key_0, "val": _x_0}, "hi": {$: "MTip"}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_0, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MLeaf", "key": _key_0, "val": _x_0}};
          }
        }
      } else if (_t_2.$ === "MLeaf") {
        const _k_0 = _t_2["key"];
        const _v_0 = _t_2["val"];
        const _key_1 = _kb_0["fst"];
        const _t_4 = _kb_0["snd"];
        if (!_t_4) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_1, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MLeaf", "key": _k_0, "val": _v_0}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _key_1, "val": _x_0}, "hi": {$: "MLeaf", "key": _k_0, "val": _v_0}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_1, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MLeaf", "key": _k_0, "val": _v_0}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": $$Map_ins_splice(_p_0, _key_1, _x_0, {$: "MLeaf", "key": _k_0, "val": _v_0})};
          }
        }
      } else {
        const _r_0 = _t_2["pos"];
        const _c_0 = _t_2["lo"];
        const _d_0 = _t_2["hi"];
        const _key_2 = _kb_0["fst"];
        const _t_5 = _kb_0["snd"];
        if (!_t_5) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_2, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MNode", "pos": _r_0, "lo": _c_0, "hi": _d_0}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _key_2, "val": _x_0}, "hi": {$: "MNode", "pos": _r_0, "lo": _c_0, "hi": _d_0}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_2, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": {$: "MNode", "pos": _r_0, "lo": _c_0, "hi": _d_0}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MTip"}, "hi": $$Map_ins_go({$: "MNode", "pos": _r_0, "lo": _c_0, "hi": _d_0}, _x_0, _p_0, $$Map_bit(_key_2, _r_0), (_r_0 < _p_0))};
          }
        }
      }
    } else if (_t_1.$ === "MLeaf") {
      const _k_1 = _t_1["key"];
      const _v_1 = _t_1["val"];
      const _t_6 = _node_0["hi"];
      if (_t_6.$ === "MTip") {
        const _key_3 = _kb_0["fst"];
        const _t_7 = _kb_0["snd"];
        if (!_t_7) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_3, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_splice(_p_0, _key_3, _x_0, {$: "MLeaf", "key": _k_1, "val": _v_1}), "hi": {$: "MTip"}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_3, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MLeaf", "key": _key_3, "val": _x_0}};
          }
        }
      } else if (_t_6.$ === "MLeaf") {
        const _k_2 = _t_6["key"];
        const _v_2 = _t_6["val"];
        const _key_4 = _kb_0["fst"];
        const _t_8 = _kb_0["snd"];
        if (!_t_8) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_4, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MLeaf", "key": _k_2, "val": _v_2}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_splice(_p_0, _key_4, _x_0, {$: "MLeaf", "key": _k_1, "val": _v_1}), "hi": {$: "MLeaf", "key": _k_2, "val": _v_2}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_4, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MLeaf", "key": _k_2, "val": _v_2}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": $$Map_ins_splice(_p_0, _key_4, _x_0, {$: "MLeaf", "key": _k_2, "val": _v_2})};
          }
        }
      } else {
        const _r_1 = _t_6["pos"];
        const _c_1 = _t_6["lo"];
        const _d_1 = _t_6["hi"];
        const _key_5 = _kb_0["fst"];
        const _t_9 = _kb_0["snd"];
        if (!_t_9) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_5, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MNode", "pos": _r_1, "lo": _c_1, "hi": _d_1}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_splice(_p_0, _key_5, _x_0, {$: "MLeaf", "key": _k_1, "val": _v_1}), "hi": {$: "MNode", "pos": _r_1, "lo": _c_1, "hi": _d_1}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_5, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": {$: "MNode", "pos": _r_1, "lo": _c_1, "hi": _d_1}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MLeaf", "key": _k_1, "val": _v_1}, "hi": $$Map_ins_go({$: "MNode", "pos": _r_1, "lo": _c_1, "hi": _d_1}, _x_0, _p_0, $$Map_bit(_key_5, _r_1), (_r_1 < _p_0))};
          }
        }
      }
    } else {
      const _r_2 = _t_1["pos"];
      const _c_2 = _t_1["lo"];
      const _d_2 = _t_1["hi"];
      const _t_10 = _node_0["hi"];
      if (_t_10.$ === "MTip") {
        const _key_6 = _kb_0["fst"];
        const _t_11 = _kb_0["snd"];
        if (!_t_11) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_6, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_go({$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, _x_0, _p_0, $$Map_bit(_key_6, _r_2), (_r_2 < _p_0)), "hi": {$: "MTip"}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_6, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MTip"}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MLeaf", "key": _key_6, "val": _x_0}};
          }
        }
      } else if (_t_10.$ === "MLeaf") {
        const _k_3 = _t_10["key"];
        const _v_3 = _t_10["val"];
        const _key_7 = _kb_0["fst"];
        const _t_12 = _kb_0["snd"];
        if (!_t_12) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_7, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MLeaf", "key": _k_3, "val": _v_3}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_go({$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, _x_0, _p_0, $$Map_bit(_key_7, _r_2), (_r_2 < _p_0)), "hi": {$: "MLeaf", "key": _k_3, "val": _v_3}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_7, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MLeaf", "key": _k_3, "val": _v_3}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": $$Map_ins_splice(_p_0, _key_7, _x_0, {$: "MLeaf", "key": _k_3, "val": _v_3})};
          }
        }
      } else {
        const _r_3 = _t_10["pos"];
        const _c_3 = _t_10["lo"];
        const _d_3 = _t_10["hi"];
        const _key_8 = _kb_0["fst"];
        const _t_13 = _kb_0["snd"];
        if (!_t_13) {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_8, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MNode", "pos": _r_3, "lo": _c_3, "hi": _d_3}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": $$Map_ins_go({$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, _x_0, _p_0, $$Map_bit(_key_8, _r_2), (_r_2 < _p_0)), "hi": {$: "MNode", "pos": _r_3, "lo": _c_3, "hi": _d_3}};
          }
        } else {
          if (!_t_0) {
            return $Map_ins_splice(_p_0, _key_8, _x_0, {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": {$: "MNode", "pos": _r_3, "lo": _c_3, "hi": _d_3}});
          } else {
            return {$: "MNode", "pos": _q_0, "lo": {$: "MNode", "pos": _r_2, "lo": _c_2, "hi": _d_2}, "hi": $$Map_ins_go({$: "MNode", "pos": _r_3, "lo": _c_3, "hi": _d_3}, _x_0, _p_0, $$Map_bit(_key_8, _r_3), (_r_3 < _p_0))};
          }
        }
      }
    }
  } else {
    return _node_0;
  }
}

function $Map_diff_fin($0, $1, $2, $3) {
  let $pc = 1;
  for (;;) switch ($pc) {
    case 0: {
      const _a_0 = $0;
      const _b_0 = $1;
      const _n_0 = $2;
      if (_a_0 === "") {
        if (_b_0 === "") {
          return {$: "None"};
        } else {
          return {$: "Some", "value": _n_0};
        }
      } else {
        const _h_1 = _a_0.slice(0, char_len(_a_0));
        const _t_1 = _a_0.slice(char_len(_a_0));
        if (_b_0 === "") {
          return {$: "Some", "value": _n_0};
        } else {
          const _y_0 = _b_0.slice(0, char_len(_b_0));
          const _yt_0 = _b_0.slice(char_len(_b_0));
          $0 = _t_1;
          $1 = _yt_0;
          $2 = _n_0;
          $3 = $$Map_diff_step(_h_1, _y_0);
          $pc = 1; continue;
        }
      }
    }
    case 1: {
      const _xt_0 = $0;
      const _yt_0 = $1;
      const _n_0 = $2;
      const _rc_0 = $3;
      const _r_0 = _rc_0["fst"];
      const _t_0 = _rc_0["snd"];
      if (_t_0) {
        $0 = _xt_0;
        $1 = _yt_0;
        $2 = nat_chk(_n_0 + 33);
        $pc = 0; continue;
      } else {
        return {$: "Some", "value": nat_chk(_n_0 + _r_0)};
      }
    }
  }
}

function $Map_diff_step(_x_0, _y_0) {
  const _cx_0 = char_code(_x_0);
  const _cy_0 = char_code(_y_0);
  return {$: "Tuple", "fst": $$Map_diff_chr(((_cx_0 ^ _cy_0) >>> 0)), "snd": (_cx_0 === _cy_0)};
}

function $______src_model_get_card_floor_has(_m_0, _key_0, _has_0) {
  if (!_has_0) {
    return {$: "RlLocal"};
  } else {
    return $______src_model_map_get_risk_val($$Map_get({$: "RlLocal"}, _m_0, _key_0));
  }
}

function $______src_model_q_put(_qs_0, _qid_0, _q_0) {
  if (_qs_0.$ === "Nil") {
    return {$: "Con", "head": _q_0, "tail": {$: "Nil"}};
  } else {
    const _t_0 = _qs_0["head"];
    const _id_0 = _t_0["qid"];
    const _it_0 = _t_0["item_id"];
    const _sl_0 = _t_0["seal"];
    const _eid_0 = _t_0["eid"];
    const _jk_0 = _t_0["job_key"];
    const _kd_0 = _t_0["kind"];
    const _ti_0 = _t_0["title"];
    const _bd_0 = _t_0["body"];
    const _dt_0 = _t_0["details"];
    const _rc_0 = _t_0["rec"];
    const _wh_0 = _t_0["why"];
    const _mw_0 = _t_0["meanwhile"];
    const _cs_0 = _t_0["cost"];
    const _at_0 = _t_0["asked_at"];
    const _st_0 = _t_0["status"];
    const _tail_0 = _qs_0["tail"];
    return $Bool_pick($$Nat_is_eq(_id_0, _qid_0), {$: "Con", "head": _q_0, "tail": _tail_0}, {$: "Con", "head": {$: "QRec", "qid": _id_0, "item_id": _it_0, "seal": _sl_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _at_0, "status": _st_0}, "tail": $$______src_model_q_put(_tail_0, _qid_0, _q_0)});
  }
}

function $______src_fold_ops_ensure_job_m(_mj_0, _jobs_0, _order_0, _key_0, _nm_0, _ts_0) {
  if (_mj_0.$ === "None") {
    return {$: "URes", "jobs": $$Map_set(_jobs_0, _key_0, {$: "JobRec", "key": _key_0, "name": $$______src_fold_ops_non_empty(_nm_0, _key_0), "state": "", "asked": "", "report": "", "next_step": "", "times": {$: "Times", "updated_at": _ts_0, "news_at": _ts_0, "seen_at": 0, "previous_news_high": 0}, "revision": 1, "seen_revision": 0}), "order": {$: "Con", "head": _key_0, "tail": _order_0}};
  } else {
    return {$: "URes", "jobs": _jobs_0, "order": _order_0};
  }
}

function $______src_fold_ops_finish_replace(_app_0, _eid_0, _oq_0, _jk_0, _kd_0, _ti_0, _bd_0, _dt_0, _rc_0, _wh_0, _mw_0, _cs_0, _ts_0, _seal_0, _out_0) {
  const __0 = _app_0["core"];
  const _cm_0 = _app_0["clock"];
  const _jobs_0 = _app_0["jobs"];
  const _order_0 = _app_0["job_order"];
  const _qs_0 = _app_0["questions"];
  const _se_0 = _app_0["seen_eids"];
  const _eq_0 = _app_0["eid_qid"];
  const _rej_0 = _app_0["rejections"];
  const _s_fin_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "BoardNote") {
    const _t_1 = _t_0["receipt"];
    if (_t_1.$ === "Held") {
      const _qid_0 = _t_1["qid"];
      const _it_0 = _t_1["item"];
      const _qs1_0 = $$______src_fold_ops_set_q_state(_qs_0, _oq_0, {$: "QsReplaced", "by": _qid_0});
      const _pol2_0 = $$______src_model_policy_raise_card($$______src_fold_ops_cm_policy(_cm_0), _jk_0, $$______src_model_kind_risk(_kd_0));
      return {$: "AppState", "core": _s_fin_0, "clock": $$______src_fold_ops_with_policy(_cm_0, _ts_0, _pol2_0), "jobs": _jobs_0, "job_order": _order_0, "questions": $$______src_model_q_put(_qs1_0, _qid_0, {$: "QRec", "qid": _qid_0, "item_id": _it_0, "seal": _seal_0, "eid": _eid_0, "job_key": _jk_0, "kind": _kd_0, "title": _ti_0, "body": _bd_0, "details": _dt_0, "rec": _rc_0, "why": _wh_0, "meanwhile": _mw_0, "cost": _cs_0, "asked_at": _ts_0, "status": {$: "QsOpen"}}), "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": $$Map_set(_eq_0, _eid_0, _qid_0), "rejections": _rej_0};
    } else {
      return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "replace_denied")};
    }
  } else {
    return {$: "AppState", "core": __0, "clock": $$______src_fold_ops_bump_clock(_cm_0, _ts_0), "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "denied"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "replace_denied")};
  }
}

function $______src_fold_ops_try_answer_sig(_core_0, _qid_0, _ver_0, _seal_0, _ts_0, _blocked_sig_0) {
  if (_blocked_sig_0) {
    return {$: "AnsRefused", "reason": "needs_signature"};
  } else {
    return $______src_fold_ops_eval_core_answer($$______core_kernel_step(_core_0, {$: "Owner", "device": 0, "rev": 0, "now": _ts_0, "order": {$: "AnswerQ", "qid": _qid_0, "item_ver": _ver_0, "seal": _seal_0}}));
  }
}

function $______src_fold_ops_core_item_ver(_s_0, _item_0) {
  const _items_0 = _s_0["items"];
  return $______src_fold_ops_item_ver_of_cell($$______core_kernel_item_lookup(_items_0, _item_0));
}

function $______src_fold_ops_q_item_id(_q_0) {
  const _it_0 = _q_0["item_id"];
  return _it_0;
}

function $______src_fold_ops_try_non_yes(_is_no_0, _core_0, _qid_0, _seal_0, _ts_0) {
  if (!_is_no_0) {
    return {$: "AnsRefused", "reason": "invalid_choice"};
  } else {
    const _n_0 = _core_0["next"];
    const _p_0 = _core_0["policy"];
    const _b_0 = _core_0["budget"];
    const _t_0 = _core_0["table"];
    const _fls_0 = _core_0["floors"];
    const _sp_0 = _core_0["screen"];
    const _its_0 = _core_0["items"];
    const _bd_0 = _core_0["board"];
    const _ch_0 = _core_0["checks"];
    const _dp_0 = _core_0["disputes"];
    const _rs_0 = _core_0["res"];
    const _al_0 = _core_0["alerts"];
    const _fl_0 = _core_0["fleet"];
    const _c0_0 = {$: "St", "next": _n_0, "policy": _p_0, "budget": _b_0, "table": _t_0, "floors": _fls_0, "screen": _sp_0, "items": _its_0, "board": _bd_0, "checks": _ch_0, "disputes": _dp_0, "res": _rs_0, "alerts": _al_0, "fleet": _fl_0};
    return $______src_fold_ops_try_refuse_ok($$______src_fold_ops_check_open_seal($$______core_kernel_q_lookup(_bd_0, _qid_0), _seal_0), _c0_0, _qid_0, _ts_0);
  }
}

function $______rules_hold_kernel_min_hold_ms() {
  return (5000 );
}

function $______rules_hold_kernel_mark_shown_if(_ok_0, _r_0, _d_0, _now_0) {
  if (_ok_0) {
    return {$: "HShown", "shown_at": _now_0, "delay": _d_0};
  } else {
    return {$: "HPending", "received_at": _r_0, "delay": _d_0};
  }
}

function $______rules_hold_kernel_display_complete(_w_0) {
  const _tty_0 = _w_0["has_tty"];
  const _total_0 = _w_0["total_lines"];
  const _bottom_0 = _w_0["bottom_shown"];
  return $Bool_and(_tty_0, $$Bool_and((0 < _total_0), $$Nat_is_le(_total_0, _bottom_0)));
}

function $______rules_hold_kernel_restart(_st_0) {
  if (_st_0.$ === "HPending") {
    return {$: "HWithdrawn"};
  } else if (_st_0.$ === "HShown") {
    return {$: "HWithdrawn"};
  } else {
    return _st_0;
  }
}

function $______rules_hold_kernel_withdraw(_st_0) {
  if (_st_0.$ === "HPending") {
    return {$: "HWithdrawn"};
  } else if (_st_0.$ === "HShown") {
    return {$: "HWithdrawn"};
  } else {
    return _st_0;
  }
}

function $______rules_review_kernel_remains(_active_0, _same_0) {
  return $Bool_and(_active_0, $$Bool_not(_same_0));
}

function $______src_hold_target_same(_op_0, _arg_0, _other_0, _value_0) {
  const _x_0 = $$Bool_not((_op_0 === "answer"));
  const _x_1 = $$Nat_is_eq(_arg_0, _value_0);
  return $Bool_and((_op_0 === _other_0), (_x_0 || _x_1));
}

function $______rules_hold_kernel_commit_if(_ok_0, _shown_at_0, _delay_0, _now_0) {
  if (_ok_0) {
    return {$: "HEffective", "shown_at": _shown_at_0, "delay": _delay_0, "at": _now_0};
  } else {
    return {$: "HShown", "shown_at": _shown_at_0, "delay": _delay_0};
  }
}

function $______rules_hold_kernel_elapsed_ok(_now_0, _shown_at_0, _delay_0) {
  return $Bool_and($$Nat_is_le(_shown_at_0, _now_0), $$Nat_is_le(_delay_0, (_now_0 < _shown_at_0 ? 0 : _now_0 - _shown_at_0)));
}

function $______src_fold_ops_commit_hold_op(_op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0) {
  return $______src_fold_ops_commit_hold_op_1((_op_0 === "renew"), _op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0);
}

function $______core_kernel_safe(_r_0) {
  if (_r_0.$ === "Local") {
    return true;
  } else {
    return false;
  }
}

function $______src_escape_add_digit(_acc_0, _md_0) {
  if (_md_0.$ === "None") {
    return {$: "None"};
  } else {
    const _d_0 = _md_0["value"];
    const _x_0 = nat_chk(_acc_0 * 10);
    return {$: "Some", "value": nat_chk(_x_0 + _d_0)};
  }
}

function $______src_escape_digit_opt(_c_0) {
  const _x_0 = char_code(_c_0);
  const _d_0 = ((_x_0 - 48) >>> 0);
  return $Bool_pick((_d_0 < 10), {$: "Some", "value": (_d_0 )}, {$: "None"});
}

function $______src_escape_cons_some(_c_0, _m_0) {
  if (_m_0.$ === "None") {
    return {$: "None"};
  } else {
    const _t_0 = _m_0["value"];
    return {$: "Some", "value": (_c_0 + _t_0)};
  }
}

function $______core_kernel_may_send(_family_0, _enabled_0) {
  return $Bool_and((0 < _family_0), $$Nat_is_eq(_family_0, _enabled_0));
}

function $______core_kernel_forward(_p_0, _h_0, _current_0, _origin_0) {
  const __0 = _h_0["step_id"];
  const __1 = _h_0["picture"];
  if (_origin_0.$ === "Requester") {
    return false;
  } else {
    const _dev_0 = _origin_0["device"];
    const _q_0 = _origin_0["step_id"];
    const _seen_0 = _origin_0["picture"];
    return $Bool_and($$______core_kernel_member(_p_0, _dev_0), $$Bool_and($$Nat_is_eq(_q_0, __0), $$Bool_and($$Nat_is_eq(_seen_0, __1), $$Nat_is_eq(_current_0, __1))));
  }
}

function $______core_kernel_undo_ok(_u_0) {
  if (_u_0.$ === "CanUndo") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_away_kind_ok(_k_0) {
  if (_k_0.$ === "ScreenPicture") {
    return true;
  } else if (_k_0.$ === "ScreenNotification") {
    return true;
  } else {
    return false;
  }
}

function $______core_kernel_actor_cap_end(_caps_0, _cap_0) {
  const _pi_0 = _caps_0["pictures_end"];
  const __0 = _caps_0["pointer_end"];
  const __1 = _caps_0["commands_end"];
  const __2 = _caps_0["notifications_end"];
  if (_cap_0.$ === "CapPictures") {
    return _pi_0;
  } else if (_cap_0.$ === "CapPointer") {
    return __0;
  } else if (_cap_0.$ === "CapCommands") {
    return __1;
  } else {
    return __2;
  }
}

function $______core_kernel_covers(_r_0, _task_0, _scope_0, _now_0, _path_0) {
  if (_r_0.$ === "Never") {
    return false;
  } else if (_r_0.$ === "OneShot") {
    const _t_0 = _r_0["task"];
    const _k_0 = _r_0["scope"];
    const _family_0 = _r_0["family"];
    return $Bool_and($$Nat_is_eq(_t_0, _task_0), $$Bool_and($$Nat_is_eq(_k_0, _scope_0), $$______core_kernel_delegable(_path_0, _family_0)));
  } else {
    const _k_1 = _r_0["scope"];
    const _end_0 = _r_0["end"];
    const _family_1 = _r_0["family"];
    return $Bool_and($$Nat_is_eq(_k_1, _scope_0), $$Bool_and((_now_0 < _end_0), $$______core_kernel_delegable(_path_0, _family_1)));
  }
}

function $______core_kernel_check_valid(_rs_0, _item_0, _cid_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0) {
  return $______core_kernel_check_cell_valid($$______core_kernel_latest_check(_rs_0, _item_0, _cid_0), _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0);
}

function $______core_kernel_every_check_valid(_req_0, _rs_0, _item_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0) {
  if (_req_0.$ === "Nil") {
    return true;
  } else {
    const _cid_0 = _req_0["head"];
    const _rest_0 = _req_0["tail"];
    return $Bool_and($$______core_kernel_check_valid(_rs_0, _item_0, _cid_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0), $$______core_kernel_every_check_valid(_rest_0, _rs_0, _item_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0));
  }
}

function $Map_ins_splice_bit(_x_0, _rest_0, _pb_0, _kb_0) {
  const _key2_0 = _kb_0["fst"];
  const _t_0 = _kb_0["snd"];
  if (!_t_0) {
    return {$: "MNode", "pos": _pb_0, "lo": {$: "MLeaf", "key": _key2_0, "val": _x_0}, "hi": _rest_0};
  } else {
    return {$: "MNode", "pos": _pb_0, "lo": _rest_0, "hi": {$: "MLeaf", "key": _key2_0, "val": _x_0}};
  }
}

function $Map_diff_chr(_x_0) {
  const _x_1 = $$Map_msb_u(32, _x_0);
  return (33 < _x_1 ? 0 : 33 - _x_1);
}

function $______src_model_map_get_risk_val(_p_0) {
  const _v_0 = _p_0["snd"];
  return _v_0;
}

function $______src_fold_ops_eval_core_answer(_out_0) {
  const _s2_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "Start") {
    const _fence_0 = _t_0["fence"];
    return {$: "AnsReleased", "state": _s2_0, "fence": _fence_0};
  } else if (_t_0.$ === "LateAnswer") {
    const _t_1 = _t_0["why"];
    if (_t_1.$ === "LateSpent") {
      return {$: "AnsRefused", "reason": "already_answered"};
    } else if (_t_1.$ === "LateReplaced") {
      return {$: "AnsRefused", "reason": "question_replaced"};
    } else if (_t_1.$ === "LateMismatch") {
      return {$: "AnsRefused", "reason": "text_mismatch"};
    } else {
      return {$: "AnsRefused", "reason": "question_closed"};
    }
  } else {
    return {$: "AnsRefused", "reason": "core_denied"};
  }
}

function $______src_fold_ops_item_ver_of_cell(_cell_0) {
  if (_cell_0.$ === "HasItem") {
    const _t_0 = _cell_0["item"];
    const _ver_0 = _t_0["ver"];
    return _ver_0;
  } else {
    return 0;
  }
}

function $______src_fold_ops_try_refuse_ok(_ok_0, _core_0, _qid_0, _ts_0) {
  if (!_ok_0) {
    return {$: "AnsRefused", "reason": "question_closed_or_mismatch"};
  } else {
    return $______src_fold_ops_eval_core_refuse($$______core_kernel_step(_core_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_core_0), "now": _ts_0, "order": {$: "DismissQ", "qid": _qid_0}}));
  }
}

function $______src_fold_ops_check_open_seal(_st_0, _seal_0) {
  if (_st_0.$ === "QOpen") {
    const _t_0 = _st_0["plan"];
    const _ps_0 = _t_0["seal"];
    return $Nat_is_eq(_seal_0, _ps_0);
  } else {
    return false;
  }
}

function $______src_fold_ops_commit_hold_op_1(_is_ren_0, _op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0) {
  if (_is_ren_0) {
    return $______src_fold_ops_commit_hold_renew(_app2_0, _ts_0, _eid_0, _q_0, _rev_0);
  } else {
    return $______src_fold_ops_commit_hold_op_2((_op_0 === "resume"), _op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0);
  }
}

function $______core_kernel_delegable(_path_0, _family_0) {
  const _k_0 = _path_0["kind"];
  const _d_0 = _path_0["dest"];
  return $______core_kernel_delegated(_k_0, _family_0, _d_0);
}

function $______core_kernel_check_cell_valid(_cell_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0) {
  if (_cell_0.$ === "NoCheck") {
    return false;
  } else {
    const _rec_0 = _cell_0["rec"];
    return $______core_kernel_check_rec_valid(_rec_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0);
  }
}

function $______core_kernel_latest_check(_rs_0, _item_0, _cid_0) {
  if (_rs_0.$ === "Nil") {
    return {$: "NoCheck"};
  } else {
    const _t_0 = _rs_0["head"];
    const _it_0 = _t_0["item"];
    const _k_0 = _t_0["check_id"];
    const _passed_0 = _t_0["passed"];
    const _iver_0 = _t_0["item_ver"];
    const _dver_0 = _t_0["dep_ver"];
    const _at_0 = _t_0["at"];
    const _tail_0 = _rs_0["tail"];
    return $Bool_pick($$Bool_and($$Nat_is_eq(_it_0, _item_0), $$Nat_is_eq(_k_0, _cid_0)), {$: "HasCheck", "rec": {$: "CheckRec", "item": _it_0, "check_id": _k_0, "passed": _passed_0, "item_ver": _iver_0, "dep_ver": _dver_0, "at": _at_0}}, $$______core_kernel_latest_check(_tail_0, _item_0, _cid_0));
  }
}

function $Map_msb_u(_n_0, _x_0) {
  if (_n_0 == 0) {
    return 0;
  } else {
    const _p_0 = (_n_0 - 1);
    return $Map_msb_u_if(_p_0, _x_0, (_x_0 === 0));
  }
}

function $______src_fold_ops_eval_core_refuse(_out_0) {
  const _s2_0 = _out_0["state"];
  const _t_0 = _out_0["reply"];
  if (_t_0.$ === "BoardNote") {
    const _t_1 = _t_0["receipt"];
    if (_t_1.$ === "Dismissed") {
      return {$: "AnsClosed", "state": _s2_0};
    } else {
      return {$: "AnsRefused", "reason": "core_denied"};
    }
  } else {
    return {$: "AnsRefused", "reason": "core_denied"};
  }
}

function $______src_fold_ops_commit_hold_renew(_app2_0, _ts_0, _eid_0, _sun_0, _rev_0) {
  const _c_0 = _app2_0["core"];
  const _t_0 = _app2_0["clock"];
  const _sl_cur_0 = _t_0["stop_line"];
  const _rseq_0 = _t_0["renew_seq"];
  const _cseq_0 = _t_0["clock_seq"];
  const _bid_0 = _t_0["board_id"];
  const _pol_0 = _t_0["policy"];
  const _jobs_0 = _app2_0["jobs"];
  const _order_0 = _app2_0["job_order"];
  const _qs_0 = _app2_0["questions"];
  const _se_0 = _app2_0["seen_eids"];
  const _eq_0 = _app2_0["eid_qid"];
  const _rej_0 = _app2_0["rejections"];
  return $______src_fold_ops_commit_hold_renew_if($$Nat_is_eq(_rev_0, _rseq_0), _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0, _sun_0);
}

function $______src_fold_ops_commit_hold_op_2(_is_res_0, _op_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0) {
  if (_is_res_0) {
    return $______src_fold_ops_commit_hold_resume(_app2_0, _ts_0, _eid_0, _sl_0);
  } else {
    return $______src_fold_ops_commit_hold_op_3((_op_0 === "reset-clock"), _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0);
  }
}

function $______core_kernel_delegated(_k_0, _family_0, _dest_0) {
  if (_k_0.$ === "Send") {
    const _f_0 = _k_0["family"];
    return $Bool_and($$Nat_is_eq(_dest_0, 1), $$______core_kernel_may_send(_f_0, _family_0));
  } else {
    return $Bool_and($$Nat_is_eq(_family_0, 0), $$Bool_and($$Nat_is_le(2, _dest_0), $$______core_kernel_ordinary(_k_0)));
  }
}

function $______core_kernel_check_rec_valid(_rec_0, _ver_0, _dep_ver_0, _last_effect_0, _disputed_0, _now_0) {
  const _passed_0 = _rec_0["passed"];
  const _iver_0 = _rec_0["item_ver"];
  const _dver_0 = _rec_0["dep_ver"];
  const _at_0 = _rec_0["at"];
  return $Bool_and($$Bool_not(_disputed_0), $$Bool_and(_passed_0, $$Bool_and($$Nat_is_eq(_iver_0, _ver_0), $$Bool_and($$Nat_is_eq(_dver_0, _dep_ver_0), $$Bool_and((_last_effect_0 < _at_0), $$Nat_is_le(_at_0, _now_0))))));
}

function $Map_msb_u_if(_p_0, _x2_0, _z_0) {
  if (_z_0) {
    return 0;
  } else {
    const _x_0 = $$Map_msb_u(_p_0, ((_x2_0 >>> 1) >>> 0));
    return nat_chk(1 + _x_0);
  }
}

function $______src_fold_ops_commit_hold_renew_if(_ok_0, _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0, _sun_0) {
  if (_ok_0) {
    return {$: "AppState", "core": $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_0, "order": {$: "Renew", "sunset": _sun_0}})), "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_cur_0, "renew_seq": nat_chk(_rseq_0 + 1), "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else {
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "stale_renew_seq")};
  }
}

function $______src_fold_ops_commit_hold_resume(_app2_0, _ts_0, _eid_0, _sl_0) {
  const _c_0 = _app2_0["core"];
  const _t_0 = _app2_0["clock"];
  const _sl_cur_0 = _t_0["stop_line"];
  const _rseq_0 = _t_0["renew_seq"];
  const _cseq_0 = _t_0["clock_seq"];
  const _bid_0 = _t_0["board_id"];
  const _pol_0 = _t_0["policy"];
  const _jobs_0 = _app2_0["jobs"];
  const _order_0 = _app2_0["job_order"];
  const _qs_0 = _app2_0["questions"];
  const _se_0 = _app2_0["seen_eids"];
  const _eq_0 = _app2_0["eid_qid"];
  const _rej_0 = _app2_0["rejections"];
  const _ok_0 = $$Bool_and($$______src_model_core_stopped(_c_0), $$Bool_and((0 < _sl_cur_0), $$Nat_is_eq(_sl_0, _sl_cur_0)));
  return $______src_fold_ops_commit_hold_resume_if(_ok_0, _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0);
}

function $______src_fold_ops_commit_hold_op_3(_is_clk_0, _app2_0, _ts_0, _eid_0, _q_0, _sl_0, _rev_0) {
  if (_is_clk_0) {
    return $______src_fold_ops_commit_hold_clock(_app2_0, _ts_0, _eid_0, _q_0, _rev_0);
  } else {
    return $______src_fold_ops_apply_answer_res(_app2_0, _eid_0, _q_0, "yes", true, _ts_0, $$______src_fold_ops_try_answer(_app2_0, _q_0, _sl_0, "yes", true, _ts_0));
  }
}

function $______core_kernel_ordinary(_k_0) {
  if (_k_0.$ === "ReadOnly") {
    return true;
  } else if (_k_0.$ === "Draft") {
    return true;
  } else if (_k_0.$ === "Reversible") {
    return true;
  } else {
    return false;
  }
}

function $______src_fold_ops_commit_hold_resume_if(_ok_0, _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0) {
  if (_ok_0) {
    return {$: "AppState", "core": $$______src_fold_ops_core_step_state($$______core_kernel_step(_c_0, {$: "Owner", "device": 0, "rev": $$______src_fold_ops_core_next(_c_0), "now": _ts_0, "order": {$: "Resume"}})), "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": 0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else {
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "not_stopped_or_stale_stop")};
  }
}

function $______src_fold_ops_commit_hold_clock(_app2_0, _ts_0, _eid_0, _tgt_0, _rev_0) {
  const _c_0 = _app2_0["core"];
  const _t_0 = _app2_0["clock"];
  const _sl_cur_0 = _t_0["stop_line"];
  const _rseq_0 = _t_0["renew_seq"];
  const _cseq_0 = _t_0["clock_seq"];
  const _bid_0 = _t_0["board_id"];
  const _pol_0 = _t_0["policy"];
  const _jobs_0 = _app2_0["jobs"];
  const _order_0 = _app2_0["job_order"];
  const _qs_0 = _app2_0["questions"];
  const _se_0 = _app2_0["seen_eids"];
  const _eq_0 = _app2_0["eid_qid"];
  const _rej_0 = _app2_0["rejections"];
  return $______src_fold_ops_commit_hold_clock_if($$Nat_is_eq(_rev_0, _cseq_0), _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0, _tgt_0);
}

function $______src_fold_ops_commit_hold_clock_if(_ok_0, _c_0, _sl_cur_0, _rseq_0, _cseq_0, _bid_0, _pol_0, _jobs_0, _order_0, _qs_0, _se_0, _eq_0, _rej_0, _ts_0, _eid_0, _tgt_0) {
  if (_ok_0) {
    return {$: "AppState", "core": $$______src_fold_ops_apply_clock_reset(_c_0, _ts_0), "clock": {$: "CMeta", "last_at": _tgt_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": nat_chk(_cseq_0 + 1), "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "ok"), "eid_qid": _eq_0, "rejections": _rej_0};
  } else {
    return {$: "AppState", "core": _c_0, "clock": {$: "CMeta", "last_at": _ts_0, "stop_line": _sl_cur_0, "renew_seq": _rseq_0, "clock_seq": _cseq_0, "board_id": _bid_0, "policy": _pol_0}, "jobs": _jobs_0, "job_order": _order_0, "questions": _qs_0, "seen_eids": $$Map_set(_se_0, _eid_0, "refused"), "eid_qid": _eq_0, "rejections": $$Map_set(_rej_0, _eid_0, "stale_clock_seq")};
  }
}

const $$______src_width_is_hidden_char = $______src_width_is_hidden_char;
const $$______src_board_split_lines_go = (a0,a1,a2) => run_loop($______src_board_split_lines_go(a0,a1,a2));
const $$______src_json_jnat = (a0) => run_loop($______src_json_jnat(a0));
const $$______src_json_jkv = $______src_json_jkv;
const $$______src_json_jstr = $______src_json_jstr;
const $$______src_json_jbool = $______src_json_jbool;
const $$______src_model_q_open_for_job = $______src_model_q_open_for_job;
const $$______src_order_since = $______src_order_since;
const $$______src_model_opt_is_some = $______src_model_opt_is_some;
const $$______src_order_name = $______src_order_name;
const $$enc_question = $enc_question;
const $$fields = $fields;
const $$______src_json_jobj = $______src_json_jobj;
const $$______src_model_get_job = $______src_model_get_job;
const $$enc_cards = $enc_cards;
const $$enc_groups = $enc_groups;
const $$enc_hold_state = $enc_hold_state;
const $$enc_holds = $enc_holds;
const $$______src_board_build_board = $______src_board_build_board;
const $$groups_of = $groups_of;
const $$______src_model_core_sunset = $______src_model_core_sunset;
const $$______src_model_core_stopped = $______src_model_core_stopped;
const $$______src_model_policy_board_floor = $______src_model_policy_board_floor;
const $$risk_name = $risk_name;
const $$______src_model_policy_holds = $______src_model_policy_holds;
const $$______src_json_jarr = $______src_json_jarr;
const $$______src_model_policy_signers = $______src_model_policy_signers;
const $$______src_json_jstr_list = $______src_json_jstr_list;
const $$______src_codec_parse_parse_line_48 = (a0) => run_loop($______src_codec_parse_parse_line_48(a0));
const $$enc_events = $enc_events;
const $$______src_codec_ev_eid = $______src_codec_ev_eid;
const $$______src_receipts_recorded = $______src_receipts_recorded;
const $$______flow_attention_kernel_dispatch = $______flow_attention_kernel_dispatch;
const $$______src_receipts_record = $______src_receipts_record;
const $$delta = (a0,a1) => run_loop($delta(a0,a1));
const $$String_is_empty = $String_is_empty;
const $$Bool_not = $Bool_not;
const $$______src_model_q_is_open = $______src_model_q_is_open;
const $$Bool_and = $Bool_and;
const $$______src_sign_text_card_snap_of = $______src_sign_text_card_snap_of;
const $$______src_sign_text_approval = $______src_sign_text_approval;
const $$______src_model_q_find = $______src_model_q_find;
const $$______src_sign_text_sign_text_renew = $______src_sign_text_sign_text_renew;
const $$______src_sign_text_sign_text_resume = $______src_sign_text_sign_text_resume;
const $$______src_sign_text_sign_text_clock_reset = $______src_sign_text_sign_text_clock_reset;
const $$Map_get = $Map_get;
const $$map_str = $map_str;
const $$String_reverse = $String_reverse;
const $$______src_display_encode = $______src_display_encode;
const $$______src_width_document_rows = $______src_width_document_rows;
const $$______src_width_is_ctrl = $______src_width_is_ctrl;
const $$______src_width_is_invisible_u32 = $______src_width_is_invisible_u32;
const $$______src_model_empty_app = $______src_model_empty_app;
const $$______src_fold_fold_line_48 = $______src_fold_fold_line_48;
const $$______src_json_join_comma = $______src_json_join_comma;
const $$______src_json_jesc_rev = $______src_json_jesc_rev;
const $$Map_has = $Map_has;
const $$______src_json_map_jstr = $______src_json_map_jstr;
const $$______src_scan_field = (a0) => run_loop($______src_scan_field(a0));
const $$______src_fnv_fnv32 = $______src_fnv_fnv32;
const $$______src_codec_f_nat = $______src_codec_f_nat;
const $$______src_codec_f_str = $______src_codec_f_str;
const $$______src_codec_f_bool = $______src_codec_f_bool;
const $$______rules_kernel_matches_view = $______rules_kernel_matches_view;
const $$______src_sign_text_fields_view = $______src_sign_text_fields_view;
const $$______src_scan_encode = $______src_scan_encode;
const $$______src_sign_text_values = $______src_sign_text_values;
const $$______src_sign_text_render = $______src_sign_text_render;
const $$______rules_review_kernel_document = $______rules_review_kernel_document;
const $$Nat_is_eq = $Nat_is_eq;
const $$Nat_is_le = $Nat_is_le;
const $$Bool_pick = $Bool_pick;
const $$______src_escape_show_nat = (a0) => run_loop($______src_escape_show_nat(a0));
const $$Nat_div = $Nat_div;
const $$String_drop = $String_drop;
const $$Nat_mod = $Nat_mod;
const $$Map_get_bit = $Map_get_bit;
const $$______src_width_visible_step = $______src_width_visible_step;
const $$______src_display_agrees = $______src_display_agrees;
const $$______src_width_framed = $______src_width_framed;
const $$______src_width_finish_row = $______src_width_finish_row;
const $$______src_width_in_range = $______src_width_in_range;
const $$______src_width_extra_format = $______src_width_extra_format;
const $$______src_width_hidden_spacing = $______src_width_hidden_spacing;
const $$______core_kernel_initial = $______core_kernel_initial;
const $$______src_model_empty_policy = $______src_model_empty_policy;
const $$Map_new = $Map_new;
const $$______src_board_finish_line = $______src_board_finish_line;
const $$______src_json_jesc_char = $______src_json_jesc_char;
const $$Map_bit = $Map_bit;
const $$______src_order_lane = $______src_order_lane;
const $$______src_board_build_cards = $______src_board_build_cards;
const $$______src_board_cards_empty = $______src_board_cards_empty;
const $$______src_words_w_done = $______src_words_w_done;
const $$______src_board_cons_group_if = $______src_board_cons_group_if;
const $$______src_words_w_stopped = $______src_words_w_stopped;
const $$______src_words_w_working = $______src_words_w_working;
const $$______src_words_w_ready = $______src_words_w_ready;
const $$______src_profile_title = $______src_profile_title;
const $$______src_words_w_stopped_banner = $______src_words_w_stopped_banner;
const $$______src_words_w_none_waiting = $______src_words_w_none_waiting;
const $$______src_words_w_waiting = $______src_words_w_waiting;
const $$______src_codec_pull_nat_48 = $______src_codec_pull_nat_48;
const $$______src_codec_pull_str = $______src_codec_pull_str;
const $$______src_receipts_keys = $______src_receipts_keys;
const $$______src_receipts_bit = $______src_receipts_bit;
const $$______src_receipts_child = $______src_receipts_child;
const $$______src_receipts_put = $______src_receipts_put;
const $$______src_codec_tab = $______src_codec_tab;
const $$______src_escape_show_bool = $______src_escape_show_bool;
const $$______rules_kernel_matches = $______rules_kernel_matches;
const $$______src_sign_text_label = $______src_sign_text_label;
const $$Map_get_leaf = $Map_get_leaf;
const $$Map_get_skip = $Map_get_skip;
const $$Map_get_go = $Map_get_go;
const $$Map_bit_chr = $Map_bit_chr;
const $$______src_display_recover = $______src_display_recover;
const $$______src_display_flush = $______src_display_flush;
const $$______src_display_plain = $______src_display_plain;
const $$______src_display_put = $______src_display_put;
const $$______core_kernel_locked = $______core_kernel_locked;
const $$______core_kernel_initial_screen = $______core_kernel_initial_screen;
const $$______src_fold_record_damage = $______src_fold_record_damage;
const $$______src_fold_apply_once = $______src_fold_apply_once;
const $$______src_json_enc_hex4 = $______src_json_enc_hex4;
const $$Map_has_leaf = $Map_has_leaf;
const $$Map_has_go = $Map_has_go;
const $$______src_board_card = $______src_board_card;
const $$______src_codec_parse_parse_setup48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_setup48(a0,a1,a2));
const $$______src_codec_parse_parse_board_id = (a0,a1,a2) => run_loop($______src_codec_parse_parse_board_id(a0,a1,a2));
const $$______src_codec_parse_parse_owner_note = (a0,a1,a2) => run_loop($______src_codec_parse_parse_owner_note(a0,a1,a2));
const $$______src_codec_parse_parse_job = (a0,a1,a2) => run_loop($______src_codec_parse_parse_job(a0,a1,a2));
const $$______src_codec_parse_parse_ask = (a0,a1,a2) => run_loop($______src_codec_parse_parse_ask(a0,a1,a2));
const $$______src_codec_parse_parse_replace48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_replace48(a0,a1,a2));
const $$______src_codec_parse_parse_answer48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_answer48(a0,a1,a2));
const $$______src_codec_parse_parse_dismiss48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_dismiss48(a0,a1,a2));
const $$______src_codec_parse_parse_withdraw48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_withdraw48(a0,a1,a2));
const $$______src_codec_parse_parse_seen = (a0,a1,a2) => run_loop($______src_codec_parse_parse_seen(a0,a1,a2));
const $$______src_codec_fin_ev = $______src_codec_fin_ev;
const $$______src_codec_parse_parse_renew48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_renew48(a0,a1,a2));
const $$______src_codec_parse_parse_clock_reset48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_clock_reset48(a0,a1,a2));
const $$______src_codec_parse_parse_reject = (a0,a1,a2) => run_loop($______src_codec_parse_parse_reject(a0,a1,a2));
const $$______src_codec_parse_parse_body_ext48 = $______src_codec_parse_parse_body_ext48;
const $$______history_kernel_contains = $______history_kernel_contains;
const $$______src_fnv_fnv_char = $______src_fnv_fnv_char;
const $$______src_escape_esc_kind = $______src_escape_esc_kind;
const $$______src_escape_escape_kind = $______src_escape_escape_kind;
const $$Map_bit_u = $Map_bit_u;
const $$______src_width_hex_nib = $______src_width_hex_nib;
const $$______src_display_unframe = $______src_display_unframe;
const $$______src_display_token = $______src_display_token;
const $$______src_display_range = $______src_display_range;
const $$______core_kernel_step = $______core_kernel_step;
const $$______src_fold_ops_core_step_state = $______src_fold_ops_core_step_state;
const $$______src_model_inc_bad_lines = $______src_model_inc_bad_lines;
const $$______src_escape_digit_char = $______src_escape_digit_char;
const $$______src_json_hex_dig = $______src_json_hex_dig;
const $$______src_words_w_unnamed = $______src_words_w_unnamed;
const $$______src_board_non_empty = $______src_board_non_empty;
const $$______src_board_summary = $______src_board_summary;
const $$______src_board_sections = $______src_board_sections;
const $$______src_board_question = $______src_board_question;
const $$______src_order_display_group = $______src_order_display_group;
const $$______src_model_group_eq = $______src_model_group_eq;
const $$______src_order_insert = $______src_order_insert;
const $$______src_escape_read_nat_48 = $______src_escape_read_nat_48;
const $$______src_scan_decode = $______src_scan_decode;
const $$______src_codec_pull_bool = $______src_codec_pull_bool;
const $$______src_codec_parse_parse_policy = (a0,a1,a2) => run_loop($______src_codec_parse_parse_policy(a0,a1,a2));
const $$______src_codec_parse_parse_hold_start48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_hold_start48(a0,a1,a2));
const $$______src_codec_parse_parse_hold_shown48 = (a0,a1,a2) => run_loop($______src_codec_parse_parse_hold_shown48(a0,a1,a2));
const $$______src_codec_parse_parse_hold_cancel = (a0,a1,a2) => run_loop($______src_codec_parse_parse_hold_cancel(a0,a1,a2));
const $$______src_codec_parse_parse_hold_commit = (a0,a1,a2) => run_loop($______src_codec_parse_parse_hold_commit(a0,a1,a2));
const $$______src_escape_sp_cons = $______src_escape_sp_cons;
const $$______src_display_restore = $______src_display_restore;
const $$______src_display_reverse_into = $______src_display_reverse_into;
const $$______core_kernel_judge = $______core_kernel_judge;
const $$______src_fold_ops_clamp_now = $______src_fold_ops_clamp_now;
const $$______src_fold_ops_apply_setup = $______src_fold_ops_apply_setup;
const $$Map_set = $Map_set;
const $$______src_fold_ops_upsert_job = $______src_fold_ops_upsert_job;
const $$______src_fold_ops_amend_open_qs = $______src_fold_ops_amend_open_qs;
const $$______src_fold_ops_try_answer = $______src_fold_ops_try_answer;
const $$______src_fold_ops_mark_seen_job = $______src_fold_ops_mark_seen_job;
const $$______src_fold_ops_core_next = $______src_fold_ops_core_next;
const $$______src_fold_ops_apply_clock_reset = $______src_fold_ops_apply_clock_reset;
const $$Map_bit_go = $Map_bit_go;
const $$______src_words_w_next = $______src_words_w_next;
const $$______src_wait_path_parse = (a0) => run_loop($______src_wait_path_parse(a0));
const $$______src_wait_path_prose = $______src_wait_path_prose;
const $$______src_board_cons_sec = $______src_board_cons_sec;
const $$______src_words_w_last_reply = $______src_words_w_last_reply;
const $$______src_words_w_asked_for = $______src_words_w_asked_for;
const $$______src_model_q_needs_sig = $______src_model_q_needs_sig;
const $$______src_words_w_stands_still = $______src_words_w_stands_still;
const $$______src_words_kind_label = $______src_words_kind_label;
const $$______src_words_w_details_lead = $______src_words_w_details_lead;
const $$______src_board_q_actions = $______src_board_q_actions;
const $$______src_model_job_has_open_q = $______src_model_job_has_open_q;
const $$______rules_kernel_waiting = $______rules_kernel_waiting;
const $$______rules_kernel_before = $______rules_kernel_before;
const $$______src_escape_fits_u48_str = $______src_escape_fits_u48_str;
const $$______core_kernel_gate = $______core_kernel_gate;
const $$______core_kernel_advance = $______core_kernel_advance;
const $$______core_kernel_screen_set_presence = $______core_kernel_screen_set_presence;
const $$______core_kernel_member = $______core_kernel_member;
const $$______core_kernel_cut = $______core_kernel_cut;
const $$______core_kernel_owner_needs_rev = $______core_kernel_owner_needs_rev;
const $$______core_kernel_order = $______core_kernel_order;
const $$______core_kernel_request = $______core_kernel_request;
const $$Map_upd_leaf = $Map_upd_leaf;
const $$Map_upd_go = $Map_upd_go;
const $$______src_fold_ops_amend_open_q_step = $______src_fold_ops_amend_open_q_step;
const $$______src_fold_ops_cm_policy = $______src_fold_ops_cm_policy;
const $$______src_model_policy_card_floor = $______src_model_policy_card_floor;
const $$______src_model_kind_risk = $______src_model_kind_risk;
const $$______rules_channel_kernel_effective_risk = $______rules_channel_kernel_effective_risk;
const $$______src_model_risk_to_core = $______src_model_risk_to_core;
const $$______src_fold_ops_make_plan = $______src_fold_ops_make_plan;
const $$______src_fold_ops_bump_clock = $______src_fold_ops_bump_clock;
const $$______src_fold_ops_set_q_state = $______src_fold_ops_set_q_state;
const $$______src_model_parse_risk = $______src_model_parse_risk;
const $$______src_model_policy_raise_board = $______src_model_policy_raise_board;
const $$______src_model_policy_raise_card = $______src_model_policy_raise_card;
const $$______src_model_set_signers = $______src_model_set_signers;
const $$______rules_channel_kernel_risk_needs_sig = $______rules_channel_kernel_risk_needs_sig;
const $$______src_fold_ops_reclassify_open_qs = $______src_fold_ops_reclassify_open_qs;
const $$______src_fold_ops_with_policy = $______src_fold_ops_with_policy;
const $$______rules_hold_kernel_receive = $______rules_hold_kernel_receive;
const $$______src_model_hold_put = $______src_model_hold_put;
const $$______src_model_policy_set_holds = $______src_model_policy_set_holds;
const $$______src_model_hold_find = $______src_model_hold_find;
const $$______src_words_kind_is_undoable = $______src_words_kind_is_undoable;
const $$______core_kernel_floor_safe = $______core_kernel_floor_safe;
const $$______src_words_w_unknown_kind = $______src_words_w_unknown_kind;
const $$______rules_kernel_review = $______rules_kernel_review;
const $$______src_escape_trim_zeros = $______src_escape_trim_zeros;
const $$______src_escape_str_len_u32 = $______src_escape_str_len_u32;
const $$______src_escape_all_digits = $______src_escape_all_digits;
const $$______src_escape_lex_le = $______src_escape_lex_le;
const $$______src_escape_is_bs = $______src_escape_is_bs;
const $$______src_escape_read_bool = $______src_escape_read_bool;
const $$______src_fnv_fnv_byte = $______src_fnv_fnv_byte;
const $$______core_kernel_item_lookup = $______core_kernel_item_lookup;
const $$______core_kernel_q_lookup = $______core_kernel_q_lookup;
const $$______core_kernel_q_is_open = $______core_kernel_q_is_open;
const $$______core_kernel_active = $______core_kernel_active;
const $$______core_kernel_open_scope = $______core_kernel_open_scope;
const $$______core_kernel_has_floor = $______core_kernel_has_floor;
const $$______core_kernel_allowed = $______core_kernel_allowed;
const $$______core_kernel_debit = $______core_kernel_debit;
const $$______core_kernel_solvent = $______core_kernel_solvent;
const $$______core_kernel_area_running = $______core_kernel_area_running;
const $$______core_kernel_item_start_ok = $______core_kernel_item_start_ok;
const $$______core_kernel_has_other_open_q = $______core_kernel_has_other_open_q;
const $$______core_kernel_item_after = $______core_kernel_item_after;
const $$______core_kernel_work_blocked = $______core_kernel_work_blocked;
const $$______core_kernel_screen_gate = $______core_kernel_screen_gate;
const $$______core_kernel_screen_latch_stop = $______core_kernel_screen_latch_stop;
const $$______core_kernel_screen_resume_actor = $______core_kernel_screen_resume_actor;
const $$______core_kernel_floor_lookup = $______core_kernel_floor_lookup;
const $$______core_kernel_risk_join_cell = $______core_kernel_risk_join_cell;
const $$______core_kernel_item_id_of = $______core_kernel_item_id_of;
const $$______core_kernel_item_put = $______core_kernel_item_put;
const $$______core_kernel_spend_rule = $______core_kernel_spend_rule;
const $$______core_kernel_item_set_running = $______core_kernel_item_set_running;
const $$______core_kernel_spend_q = $______core_kernel_spend_q;
const $$______core_kernel_screen_spend_claim = $______core_kernel_screen_spend_claim;
const $$______core_kernel_told = $______core_kernel_told;
const $$______core_kernel_observed = $______core_kernel_observed;
const $$______core_kernel_get = $______core_kernel_get;
const $$______core_kernel_screen_resume_screen = $______core_kernel_screen_resume_screen;
const $$______core_kernel_apply_correction_policy = $______core_kernel_apply_correction_policy;
const $$______core_kernel_screen_set_actor_cap = $______core_kernel_screen_set_actor_cap;
const $$______core_kernel_screen_set_preapprove = $______core_kernel_screen_set_preapprove;
const $$______core_kernel_edit = $______core_kernel_edit;
const $$______core_kernel_screen_set_owner_sw = $______core_kernel_screen_set_owner_sw;
const $$______core_kernel_item_is_missing = $______core_kernel_item_is_missing;
const $$______core_kernel_q_open_count = $______core_kernel_q_open_count;
const $$______core_kernel_disp_lookup = $______core_kernel_disp_lookup;
const $$______core_kernel_can_close_job = $______core_kernel_can_close_job;
const $$______core_kernel_any_item_disputed = $______core_kernel_any_item_disputed;
const $$______core_kernel_present = $______core_kernel_present;
const $$______core_kernel_ask_on = $______core_kernel_ask_on;
const $$______core_kernel_replace_q_on = $______core_kernel_replace_q_on;
const $$______core_kernel_disturbance = $______core_kernel_disturbance;
const $$______core_kernel_channel_ok = $______core_kernel_channel_ok;
const $$______core_kernel_ring = $______core_kernel_ring;
const $$______core_kernel_res_lookup = $______core_kernel_res_lookup;
const $$______core_kernel_res_step = $______core_kernel_res_step;
const $$______core_kernel_res_op_on = $______core_kernel_res_op_on;
const $$Map_diff = $Map_diff;
const $$______src_fold_ops_non_empty = $______src_fold_ops_non_empty;
const $$______flow_attention_kernel_advance = $______flow_attention_kernel_advance;
const $$______rules_channel_kernel_risk_join = $______rules_channel_kernel_risk_join;
const $$______src_words_kind_is_protected = $______src_words_kind_is_protected;
const $$______src_fold_ops_ensure_job = $______src_fold_ops_ensure_job;
const $$______src_fold_ops_q_job_key = $______src_fold_ops_q_job_key;
const $$______src_model_get_card_floor_p = $______src_model_get_card_floor_p;
const $$______rules_hold_kernel_effective_delay = $______rules_hold_kernel_effective_delay;
const $$______rules_hold_kernel_mark_shown = $______rules_hold_kernel_mark_shown;
const $$______rules_hold_kernel_is_active = $______rules_hold_kernel_is_active;
const $$______src_hold_target_cancel = $______src_hold_target_cancel;
const $$______rules_hold_kernel_commit = $______rules_hold_kernel_commit;
const $$______rules_hold_kernel_is_effective = $______rules_hold_kernel_is_effective;
const $$Char_is_eq = $Char_is_eq;
const $$______src_escape_unesc_code = $______src_escape_unesc_code;
const $$______src_escape_unesc_pair = $______src_escape_unesc_pair;
const $$______src_escape_unesc_step = $______src_escape_unesc_step;
const $$______core_kernel_enabled_kind = $______core_kernel_enabled_kind;
const $$______core_kernel_readable = $______core_kernel_readable;
const $$______core_kernel_all_open = $______core_kernel_all_open;
const $$______core_kernel_all_export = $______core_kernel_all_export;
const $$______core_kernel_export_ok = $______core_kernel_export_ok;
const $$______core_kernel_level = $______core_kernel_level;
const $$______core_kernel_strictest = $______core_kernel_strictest;
const $$______core_kernel_destination = $______core_kernel_destination;
const $$______core_kernel_charge = $______core_kernel_charge;
const $$______core_kernel_status_running = $______core_kernel_status_running;
const $$______core_kernel_q_open_other_entry = $______core_kernel_q_open_other_entry;
const $$______core_kernel_dispute_active = $______core_kernel_dispute_active;
const $$______core_kernel_any_disputed = $______core_kernel_any_disputed;
const $$______core_kernel_is_present = $______core_kernel_is_present;
const $$______core_kernel_screen_present_ok = $______core_kernel_screen_present_ok;
const $$______core_kernel_screen_away_ok = $______core_kernel_screen_away_ok;
const $$______core_kernel_claim_ok = $______core_kernel_claim_ok;
const $$______core_kernel_cap_of_kind = $______core_kernel_cap_of_kind;
const $$______core_kernel_actor_has_cap = $______core_kernel_actor_has_cap;
const $$______core_kernel_q_put = $______core_kernel_q_put;
const $$______core_kernel_set_actor_cap = $______core_kernel_set_actor_cap;
const $$______core_kernel_set_owner_sw = $______core_kernel_set_owner_sw;
const $$______core_kernel_q_first_open = $______core_kernel_q_first_open;
const $$______core_kernel_item_idle = $______core_kernel_item_idle;
const $$______core_kernel_item_closed = $______core_kernel_item_closed;
const $$______core_kernel_q_is_missing = $______core_kernel_q_is_missing;
const $$______core_kernel_standing = $______core_kernel_standing;
const $$______core_kernel_join = $______core_kernel_join;
const $$______core_kernel_item_done_ok = $______core_kernel_item_done_ok;
const $$Map_diff_step = $Map_diff_step;
const $$______src_model_q_put = $______src_model_q_put;
const $$______src_fold_ops_q_item_id = $______src_fold_ops_q_item_id;
const $$______src_fold_ops_core_item_ver = $______src_fold_ops_core_item_ver;
const $$______rules_hold_kernel_min_hold_ms = $______rules_hold_kernel_min_hold_ms;
const $$______rules_hold_kernel_display_complete = $______rules_hold_kernel_display_complete;
const $$______rules_hold_kernel_restart = $______rules_hold_kernel_restart;
const $$______rules_hold_kernel_withdraw = $______rules_hold_kernel_withdraw;
const $$______src_hold_target_same = $______src_hold_target_same;
const $$______rules_review_kernel_remains = $______rules_review_kernel_remains;
const $$______rules_hold_kernel_elapsed_ok = $______rules_hold_kernel_elapsed_ok;
const $$______src_escape_digit_opt = $______src_escape_digit_opt;
const $$______src_escape_add_digit = $______src_escape_add_digit;
const $$______core_kernel_forward = $______core_kernel_forward;
const $$______core_kernel_undo_ok = $______core_kernel_undo_ok;
const $$______core_kernel_away_kind_ok = $______core_kernel_away_kind_ok;
const $$______core_kernel_actor_cap_end = $______core_kernel_actor_cap_end;
const $$______core_kernel_safe = $______core_kernel_safe;
const $$______core_kernel_covers = $______core_kernel_covers;
const $$______core_kernel_check_valid = $______core_kernel_check_valid;
const $$______core_kernel_every_check_valid = $______core_kernel_every_check_valid;
const $$Map_ins_splice = $Map_ins_splice;
const $$Map_ins_go = $Map_ins_go;
const $$Map_diff_chr = $Map_diff_chr;
const $$______src_fold_ops_check_open_seal = $______src_fold_ops_check_open_seal;
const $$______core_kernel_delegable = $______core_kernel_delegable;
const $$______core_kernel_latest_check = $______core_kernel_latest_check;
const $$Map_msb_u = $Map_msb_u;
const $$______core_kernel_may_send = $______core_kernel_may_send;
const $$______core_kernel_ordinary = $______core_kernel_ordinary;export default {
  "visible_text": run_lib((a0) => str_out(run_loop($visible_text(str_in(a0)))), 1),
  "approval_lines": run_lib((a0) => run_loop($approval_lines(str_in(a0))), 1),
  "review_rows": run_lib((a0,a1) => run_loop($review_rows(str_in(a0),nat_in(a1))), 2),
  "expand_escaped_nl": run_lib((a0) => str_out(run_loop($expand_escaped_nl(str_in(a0)))), 1),
  "scan_hidden": run_lib((a0,a1) => run_loop($scan_hidden(str_in(a0),a1)), 2),
  "has_hidden": run_lib((a0) => run_loop($has_hidden(str_in(a0))), 1),
  "start": run_lib(() => run_loop($start()), 0),
  "feed": run_lib((a0,a1) => run_loop($feed(a0,str_in(a1))), 2),
  "enc_question": run_lib((a0) => str_out(run_loop($enc_question(a0))), 1),
  "fields": run_lib((a0,a1) => run_loop($fields(a0,a1)), 2),
  "enc_card": run_lib((a0,a1,a2,a3) => run_loop($enc_card(a0,a1,a2,a3)), 4),
  "enc_cards": run_lib((a0,a1,a2,a3) => run_loop($enc_cards(a0,a1,a2,a3)), 4),
  "enc_groups": run_lib((a0,a1,a2) => run_loop($enc_groups(a0,a1,a2)), 3),
  "groups_of": run_lib((a0) => run_loop($groups_of(a0)), 1),
  "risk_name": run_lib((a0) => str_out(run_loop($risk_name(a0))), 1),
  "enc_hold_state": run_lib((a0) => run_loop($enc_hold_state(a0)), 1),
  "enc_holds": run_lib((a0) => run_loop($enc_holds(a0)), 1),
  "board_json": run_lib((a0) => str_out(run_loop($board_json(a0))), 1),
  "cons_event": run_lib((a0,a1) => run_loop($cons_event(a0,a1)), 2),
  "enc_events": run_lib((a0) => run_loop($enc_events(a0)), 1),
  "history_json": run_lib((a0) => str_out(run_loop($history_json(str_in(a0)))), 1),
  "history_item": run_lib((a0,a1,a2) => run_loop($history_item(a0,a1,a2)), 3),
  "delta_item": run_lib((a0,a1,a2) => run_loop($delta_item(a0,a1,a2)), 3),
  "delta": run_lib((a0,a1) => run_loop($delta(a0,a1)), 2),
  "history_delta": run_lib((a0,a1) => str_out(run_loop($history_delta(a0,str_in(a1)))), 2),
  "job_line": run_lib((a0,a1,a2,a3,a4,a5,a6) => str_out(run_loop($job_line(str_in(a0),str_in(a1),str_in(a2),str_in(a3),str_in(a4),str_in(a5),str_in(a6)))), 7),
  "note_line": run_lib((a0,a1,a2,a3,a4,a5) => str_out(run_loop($note_line(str_in(a0),str_in(a1),str_in(a2),str_in(a3),str_in(a4),str_in(a5)))), 6),
  "enc_note": run_lib((a0) => str_out(run_loop($enc_note(a0))), 1),
  "parse_note_json": run_lib((a0) => str_out(run_loop($parse_note_json(str_in(a0)))), 1),
  "seen_line": run_lib((a0,a1,a2) => str_out(run_loop($seen_line(str_in(a0),str_in(a1),nat_in(a2)))), 3),
  "dismiss_line": run_lib((a0,a1) => str_out(run_loop($dismiss_line(str_in(a0),nat_in(a1)))), 2),
  "hold_cancel_line": run_lib((a0,a1,a2) => str_out(run_loop($hold_cancel_line(str_in(a0),str_in(a1),str_in(a2)))), 3),
  "stop_line": run_lib((a0) => str_out(run_loop($stop_line(str_in(a0)))), 1),
  "matches_view_str": run_lib((a0,a1,a2,a3,a4,a5,a6,a7) => run_loop($matches_view_str(nat_in(a0),nat_in(a1),nat_in(a2),nat_in(a3),nat_in(a4),nat_in(a5),str_in(a6),str_in(a7))), 8),
  "answer_line": run_lib((a0,a1,a2,a3) => str_out(run_loop($answer_line(str_in(a0),nat_in(a1),nat_in(a2),str_in(a3)))), 4),
  "signed_answer_line": run_lib((a0,a1,a2,a3) => str_out(run_loop($signed_answer_line(str_in(a0),nat_in(a1),str_in(a2),str_in(a3)))), 4),
  "signed_answer_bound_line": run_lib((a0,a1,a2,a3,a4,a5) => str_out(run_loop($signed_answer_bound_line(str_in(a0),nat_in(a1),nat_in(a2),nat_in(a3),str_in(a4),str_in(a5)))), 6),
  "signed_renew_line": run_lib((a0,a1,a2) => str_out(run_loop($signed_renew_line(str_in(a0),nat_in(a1),str_in(a2)))), 3),
  "signed_renew_bound_line": run_lib((a0,a1,a2,a3) => str_out(run_loop($signed_renew_bound_line(str_in(a0),nat_in(a1),nat_in(a2),str_in(a3)))), 4),
  "signed_resume_bound_line": run_lib((a0,a1,a2,a3) => str_out(run_loop($signed_resume_bound_line(str_in(a0),nat_in(a1),nat_in(a2),str_in(a3)))), 4),
  "signed_clock_reset_bound_line": run_lib((a0,a1,a2,a3) => str_out(run_loop($signed_clock_reset_bound_line(str_in(a0),nat_in(a1),nat_in(a2),str_in(a3)))), 4),
  "open_text_view": run_lib((a0,a1,a2,a3,a4,a5,a6,a7) => str_out(run_loop($open_text_view(str_in(a0),a1,a2,str_in(a3),str_in(a4),str_in(a5),str_in(a6),nat_in(a7)))), 8),
  "answer_text": run_lib((a0,a1,a2) => str_out(run_loop($answer_text(a0,nat_in(a1),str_in(a2)))), 3),
  "answer_text_bound": run_lib((a0,a1,a2,a3,a4,a5,a6) => str_out(run_loop($answer_text_bound(a0,nat_in(a1),str_in(a2),str_in(a3),str_in(a4),str_in(a5),nat_in(a6)))), 7),
  "advance": run_lib((a0,a1,a2) => run_loop($advance(nat_in(a0),nat_in(a1),nat_in(a2))), 3),
  "complete": run_lib((a0,a1,a2) => run_loop($complete(nat_in(a0),nat_in(a1),a2)), 3),
  "stream_slot": run_lib((a0,a1,a2,a3) => run_loop($stream_slot(a0,nat_in(a1),nat_in(a2),nat_in(a3))), 4),
  "phone_ready": run_lib((a0,a1) => run_loop($phone_ready(a0,a1)), 2),
  "is_answer": run_lib((a0,a1,a2) => run_loop($is_answer(a0,a1,a2)), 3),
  "renew_text": run_lib((a0,a1) => str_out(run_loop($renew_text(a0,nat_in(a1)))), 2),
  "renew_text_bound": run_lib((a0,a1,a2,a3) => str_out(run_loop($renew_text_bound(a0,nat_in(a1),str_in(a2),nat_in(a3)))), 4),
  "resume_text_bound": run_lib((a0,a1,a2) => str_out(run_loop($resume_text_bound(a0,str_in(a1),nat_in(a2)))), 3),
  "clock_reset_text_bound": run_lib((a0,a1,a2,a3) => str_out(run_loop($clock_reset_text_bound(a0,nat_in(a1),str_in(a2),nat_in(a3)))), 4),
  "map_str": run_lib((a0) => str_out(run_loop($map_str(a0))), 1),
  "outcome": run_lib((a0,a1) => str_out(run_loop($outcome(a0,str_in(a1)))), 2),
};
