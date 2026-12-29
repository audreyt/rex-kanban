# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ../rules/hold/kernel.bend as Hold
import ./profile.bend as Profile
import ./board.bend as B
import ./words.bend as W
import ./model.bend as M
import ./width.bend as U
import ./screen_list.bend as SL
import ./sign_text.bend as ST

# Pure card view, viewport slicing, hit-map lookup, hold banner, and tap handler.

def push_wrapped(xs: +List<String>, b: SL.VBuf, +sty: SL.LineStyle, +cols: Nat) -> SL.VBuf:
  match xs:
    case Nil{}:
      b
    case Con{h, t}:
      push_wrapped(t, SL.push_line(b, SL.SLine{sty, "  " ++ h}), sty, cols)

def add_section_if(b: SL.VBuf, title: String, body: String, +cols: Nat, empty: Bool) -> SL.VBuf:
  match empty:
    case True{}:
      b
    case False{}:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      b1 = SL.push_line(b, SL.SLine{SL.StyGroup{}, title})
      push_wrapped(U.wrap_text(body, mw), b1, SL.StyNorm{}, cols)

def add_section(b: SL.VBuf, title: String, +body: String, cols: Nat) -> SL.VBuf:
  add_section_if(b, title, body, cols, String.is_empty(body))

def add_btn(+b: SL.VBuf, label: String, +sty: SL.LineStyle, target: SL.HitTarget, +cols: Nat) -> SL.VBuf:
  +y0 = SL.vbuf_y(b)
  b1 = SL.push_line(b, SL.SLine{sty, "  " ++ label})
  b2 = SL.push_line(b1, SL.SLine{sty, ""})
  SL.push_hit(b2, y0, 1n+y0, target)

def alternatives(+en: Bool, b: SL.VBuf, +qid: Nat, +cols: Nat) -> SL.VBuf:
  no = add_btn(b, Bool.pick(String, en, "[ n No ]", "[ n 不同意 ]"), SL.StyBtn{}, SL.HitDecline{qid}, cols)
  add_btn(no, Bool.pick(String, en, "[ d Dismiss ]", W.w_dismiss_btn()), SL.StyBtn{}, SL.HitDismiss{qid}, cols)

def buttons_live(+en: Bool, b: SL.VBuf, +qid: Nat, +cols: Nat, needs_sig: Bool, cooling: Bool) -> SL.VBuf:
  match needs_sig cooling:
    case False{} False{}:
      b1 = add_btn(b, Bool.pick(String, en, "[ y Yes ]", W.w_yes_btn()), SL.StyBtnSel{}, SL.HitApprove{qid}, cols)
      alternatives(en, b1, qid, cols)
    case False{} True{}:
      b1 = SL.push_line(b, SL.SLine{SL.StyWarn{}, Bool.pick(String, en, "  [ y Yes — disabled for 3s after change ]", "  [ y 同意 — 內容變更後停用 3 秒 ]")})
      b2 = SL.push_line(b1, SL.SLine{SL.StyNorm{}, ""})
      alternatives(en, b2, qid, cols)
    case True{} _:
      mw = Nat.sub(cols, 2n)
      b1 = SL.push_line(b, SL.SLine{SL.StyWarn{}, Bool.pick(String, en, "SSH signature required", W.w_needs_proof())})
      b2 = SL.push_line(b1, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "After signing, run:", W.w_needs_proof_how())})
      cmd = "kanban answer " ++ Nat.show(qid) ++ " yes --signature FILE"
      b3 = push_wrapped(U.wrap_text(cmd, mw), b2, SL.StyNorm{}, cols)
      alternatives(en, b3, qid, cols)

def buttons(+en: Bool, b: SL.VBuf, +qid: Nat, +cols: Nat, needs_sig: Bool) -> SL.VBuf:
  buttons_live(en, b, qid, cols, needs_sig, False{})

type CardCtx is Data:
  CardCtx{
    sha: String,
    lines: Nat,
    text: String,
    valid: Bool,
    bound_q: Bool,
    shown_qid: Nat,
    shown_seal: Nat,
    changed: Bool,
    cooling: Bool
  }

def no_ctx() -> CardCtx:
  CardCtx{"none", 0n, "", True{}, False{}, 0n, 0n, False{}, False{}}

def ctx_label(+en: Bool, ctx: CardCtx) -> String:
  match ctx:
    case CardCtx{_, _, _, False{}, _, _, _, _, _}:
      Bool.pick(String, en, "context: unreadable (cannot approve)", "脈絡檔案無法讀取（不能直接同意）")
    case CardCtx{+sha, +lines, _, True{}, _, _, _, _, _}:
      Bool.pick(String, String.eq(sha, "none"),
        Bool.pick(String, en, "context: none", "脈絡檔案：無"),
        Bool.pick(String, en,
          "context (written by agent): sha256 " ++ sha ++ " (" ++ Nat.show(lines) ++ " lines)",
          "脈絡檔案（代理程式填寫）：sha256 " ++ sha ++ "（" ++ Nat.show(lines) ++ " 行）"))

def ctx_body(ctx: CardCtx) -> String:
  match ctx:
    case CardCtx{_, _, txt, True{}, _, _, _, _, _}: txt
    case _: ""

def ctx_changed(ctx: CardCtx) -> Bool:
  match ctx:
    case CardCtx{_, _, _, _, _, _, _, ch, _}: ch

def ctx_cooling(ctx: CardCtx) -> Bool:
  match ctx:
    case CardCtx{_, _, _, _, _, _, _, _, cl}: cl

def hold_op_title(+en: Bool, +op: String, +qid: Nat) -> String:
  Bool.pick(String, String.eq(op, "renew"),
    Bool.pick(String, en, "PENDING WEB RENEWAL", "待核准的網頁續期"),
    Bool.pick(String, String.eq(op, "resume"),
      Bool.pick(String, en, "PENDING WEB RESUME", "待核准的網頁恢復"),
      Bool.pick(String, String.eq(op, "reset-clock"),
        Bool.pick(String, en, "PENDING WEB CLOCK RESET", "待核准的網頁校時"),
        Bool.pick(String, en, "PENDING WEB APPROVAL #" ++ Nat.show(qid), "待核准的網頁同意 #" ++ Nat.show(qid)))))

def hold_state_hint(+en: Bool, st: Hold.HoldState) -> String:
  match st:
    case Hold.HPending{_, _}:
      Bool.pick(String, en,
        "read from the top (j/Space/G), then press H to start timer or x to CANCEL",
        "從頭逐頁捲動（j/Space/G）後按 H 開始倒數，或按 x 撤回")
    case _:
      Bool.pick(String, en,
        "shown (timer running) — press x to CANCEL",
        "已顯示（倒數中）— 按 x 立即撤回")

def display_error() -> String:
  "[NO PREVIEW]"

def document_block(rows: +List<String>, b: SL.VBuf, cols: Nat) -> SL.VBuf:
  match rows:
    case Nil{}: SL.push_line(b, SL.SLine{SL.StyWarn{}, display_error()})
    case Con{first, rest}:
      start = SL.push_line(b, SL.SLine{SL.StyGroup{}, "[BEGIN]"})
      body = push_wrapped(Con{first, rest}, start, SL.StyNorm{}, cols)
      SL.push_line(body, SL.SLine{SL.StyGroup{}, "[END]"})

def signed_block(+en: Bool, +txt: String, +b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  warn = U.caution(txt, 0n, 0n)
  lead = Bool.pick(SL.VBuf, warn, push_wrapped(U.wrap_text(U.review_warning(en), Nat.sub(cols,2n)), b, SL.StyWarn{}, cols), b)
  +dates = U.date_guide(en,txt)
  dated = push_wrapped(Bool.pick(+List<String>, String.is_empty(dates), Nil{}, U.wrap_text(dates,Nat.sub(cols,2n))), lead, SL.StyDim{}, cols)
  document_block(U.wrap_document(txt, Nat.sub(cols, 5n)), dated, cols)

def push_hold_one(+en: Bool, h: M.HoldRec, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match h:
    case M.HoldRec{+hid, op, +qid, _, _, _, txt, st}:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      hdr = hold_op_title(en, op, qid) ++ " [" ++ hid ++ "] — " ++ hold_state_hint(en, st)
      b1 = push_wrapped(U.wrap_text(hdr, mw), b, SL.StyWarn{}, cols)
      b2 = signed_block(en, txt, b1, cols)
      SL.push_line(b2, SL.SLine{SL.StyDim{}, "--------------------"})

def push_holds(+en: Bool, hs: +List<M.HoldRec>, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match hs:
    case Nil{}: b
    case Con{h, t}: push_holds(en, t, push_hold_one(en, h, b, cols), cols)

def active_holds_of_app(app: M.AppState) -> +List<M.HoldRec>:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      M.active_holds_of(M.policy_holds(pol))

def hold_banner_lines(+en: Bool, app: M.AppState, +cols: Nat) -> Nat:
  SL.vbuf_y(push_holds(en, active_holds_of_app(app), SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, cols))

def push_change_banner(+en: Bool, b: SL.VBuf, changed: Bool, cooling: Bool, +cols: Nat) -> SL.VBuf:
  match changed cooling:
    case False{} False{}: b
    case _ True{}:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      msg = Bool.pick(String, en,
        "CHANGED: this question, card, or context just changed. Approve is disabled for 3 seconds; re-read carefully.",
        "已變更：此問題、卡片或脈絡剛剛更動，3 秒內停用同意鍵，請重新仔細閱讀。")
      push_wrapped(U.wrap_text(msg, mw), b, SL.StyWarn{}, cols)
    case True{} False{}:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      msg = Bool.pick(String, en,
        "NOTICE: this question or card changed while open. Verify the new plan before pressing y.",
        "注意：此問題或卡片開啟期間曾變更，按 y 前請再次核對新內容。")
      push_wrapped(U.wrap_text(msg, mw), b, SL.StyWarn{}, cols)

def push_ctx_block(+en: Bool, b: SL.VBuf, +ctx: CardCtx, +cols: Nat) -> SL.VBuf:
  +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
  b1 = push_wrapped(U.wrap_text(ctx_label(en, ctx), mw), b, SL.StyDim{}, cols)
  add_section(b1, Bool.pick(String, en, "Attached context (written by agent — untrusted)", "附加脈絡檔（代理程式填寫，不受信任）"), U.visible_text(ctx_body(ctx)), cols)

def question_ctx(+en: Bool, b: SL.VBuf, mq: Maybe<&2, B.QuestionView>, +ctx: CardCtx, +cols: Nat) -> SL.VBuf:
  match mq:
    case None{}: b
    case Some{B.QView{+qid, _, _, kl, ti, +bd, dl, dt, rc, wh, mw_txt, cs, ns, _}}:
      +mw = Nat.sub(cols, 2n)
      b_ch = push_change_banner(en, b, ctx_changed(ctx), ctx_cooling(ctx), cols)
      title = Bool.pick(String, en, "Question — written by agent", W.w_for_you() ++ "（代理程式填寫）") ++ " (#" ++ Nat.show(qid) ++ " " ++ kl ++ ")"
      b0 = SL.push_line(b_ch, SL.SLine{SL.StyGroup{}, title})
      b1 = push_wrapped(U.wrap_text(U.visible_text(ti), mw), b0, SL.StyNorm{}, cols)
      b2 = push_wrapped(Bool.pick(+List<String>, String.is_empty(bd), Nil{}, U.wrap_text(U.visible_text(bd), mw)), b1, SL.StyNorm{}, cols)
      b3 = add_section(b2, dl, U.visible_text(dt), cols)
      b4 = add_section(b3, Bool.pick(String, en, "Suggestion (agent)", "建議（代理程式）"), U.visible_text(rc), cols)
      b5 = add_section(b4, Bool.pick(String, en, "Why (agent)", "原因（代理程式）"), U.visible_text(wh), cols)
      b6 = push_wrapped(U.wrap_text(U.visible_text(mw_txt), mw), b5, SL.StyDim{}, cols)
      b7 = add_section(b6, Bool.pick(String, en, "Cost / impact (agent note)", "影響說明（代理程式填寫）"), U.visible_text(cs), cols)
      b8 = push_ctx_block(en, b7, ctx, cols)
      buttons_live(en, b8, qid, cols, ns, ctx_cooling(ctx))

def question(+en: Bool, b: SL.VBuf, mq: Maybe<&2, B.QuestionView>, +cols: Nat) -> SL.VBuf:
  question_ctx(en, b, mq, no_ctx(), cols)

def sections(xs: +List<B.CardSection>, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match xs:
    case Nil{}: b
    case Con{B.CSec{title, body}, rest}: sections(rest, add_section(b, title, U.visible_text(body), cols), cols)

def detail_ctx(+en: Bool, b: SL.VBuf, +cols: Nat, mc: Maybe<&2, B.CardView>, +ctx: CardCtx) -> SL.VBuf:
  match mc:
    case None{}: SL.push_line(b, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "No details yet.", W.w_context_none())})
    case Some{B.CView{_, _, _, _, Nil{}, None{}}}: SL.push_line(b, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "No details yet.", W.w_context_none())})
    case Some{B.CView{_, _, _, _, xs, None{}}}: push_ctx_block(en, sections(xs, b, cols), ctx, cols)
    case Some{B.CView{_, _, _, _, xs, Some{qv}}}: question_ctx(en, sections(xs, b, cols), Some{qv}, ctx, cols)

def detail(+en: Bool, b: SL.VBuf, +cols: Nat, mc: Maybe<&2, B.CardView>) -> SL.VBuf:
  detail_ctx(en, b, cols, mc, no_ctx())

def local_notice(en: Bool, +text: String) -> String:
  match en:
    case False{}: text
    case True{}:
      Bool.pick(String, String.eq(text, W.w_refused_sig()), "Sign this answer with an SSH key.",
        Bool.pick(String, String.eq(text, W.w_answered() ++ "yes"), "Answered: yes",
          Bool.pick(String, String.eq(text, W.w_answered() ++ "no"), "Answered: no", text)))

# Never carry a previous answer or signature prompt across a ledger update.
def clear_notice(ui: SL.UiMode) -> SL.UiMode:
  match ui:
    case SL.ModeCard{k, sc, _}: SL.ModeCard{k, sc, ""}
    case u: u

# A follower has no receipt yet. Even the writer can have a rejected append.
def after_answer(en: Bool, ui: SL.UiMode, receipt: Maybe<&2, String>) -> SL.UiMode:
  match ui receipt:
    case SL.ModeCard{k, sc, text} Some{status}:
      failure = Bool.pick(String, en, "Answer not accepted.", "回答未獲接受。")
      SL.ModeCard{k, sc, Bool.pick(String, String.eq(status, "ok"), text, failure)}
    case u _: clear_notice(u)

def answer_notice(+en: Bool, +ui: SL.UiMode, +receipt: Maybe<&2,String>, now: Nat, app: M.AppState) -> SL.UiMode:
  match ui receipt app:
    case SL.ModeCard{k,sc,_} Some{+status} M.AppState{+core,M.CMeta{last,_,_,_,_,_},_,_,_,_,_,_}:
      expired = Bool.not(Nat.is_lt(Nat.max(last,now),M.core_sunset(core)))
      note = Bool.pick(String,en,"Answer not accepted. Term expired.","授權已到期，回答未獲接受。")
      explain = Bool.and(Bool.not(String.eq(status,"ok")),expired)
      Bool.pick(SL.UiMode,explain,SL.ModeCard{k,sc,note},after_answer(en,ui,receipt))
    case _ _ _: after_answer(en,ui,receipt)

def signed_card(+en: Bool, +app: M.AppState, +key: String, b: SL.VBuf, +ctx: CardCtx, +cols: Nat, mq: Maybe<&2, M.QRec>) -> SL.VBuf:
  match app ctx mq:
    case M.AppState{core, M.CMeta{_, _, _, _, bid, _}, jobs, _, _, _, _, _} CardCtx{sha, _, body, True{}, True{}, qid, _, changed, +cooling} Some{+q}:
      msg = ST.approval(bid, q, "yes", ST.card_snap_of(M.get_job(jobs, key), sha), body, "", 0n)
      lead = push_change_banner(en, b, changed, cooling, cols)
      label = Bool.pick(String, en, "Review every line. Agent text is untrusted.", "請逐行核對。代理程式填寫的內容不受信任。")
      +mw = Nat.sub(cols, 2n)
      start = push_wrapped(U.wrap_text(label, mw), lead, SL.StyWarn{}, cols)
      doc = signed_block(en, msg, start, cols)
      buttons_live(en, doc, qid, cols, M.q_needs_sig(core, q), cooling)
    case _ _ _: detail_ctx(en, b, cols, B.card_for(en, app, key), ctx)

def damage_heading(en: Bool, bad: Nat) -> String:
  match en:
    case True{}: "LEDGER DAMAGE: " ++ Nat.show(bad) ++ " unreadable line(s) — decisions may be missing"
    case False{}: "帳本損壞：" ++ Nat.show(bad) ++ " 行無法讀取——部分決定可能遺失"

def damage_detail(en: Bool) -> String:
  match en:
    case True{}: "Board stopped until inspected and resumed (run kanban status)."
    case False{}: "看板已停止，待核對帳本並簽署恢復（可執行 kanban status）。"

def push_damage_count(+en: Bool, bad: Nat, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match bad:
    case 0n: b
    case 1n+p:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      b1 = SL.push_line(b, SL.SLine{SL.StyWarn{}, damage_heading(en, 1n+p)})
      push_wrapped(U.wrap_text(damage_detail(en), mw), b1, SL.StyWarn{}, cols)

def push_damage_banner(+en: Bool, app: M.AppState, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  push_damage_count(en, M.app_bad_lines(app), b, cols)

def damage_banner_lines(+en: Bool, app: M.AppState, +cols: Nat) -> Nat:
  SL.vbuf_y(push_damage_banner(en, app, SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, cols))

def card_in_ctx(+en: Bool, +app: M.AppState, +job_key: String, +notice: String, ctx: CardCtx, +cols: Nat) -> SL.VBuf:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}:
      +b : SL.VBuf = SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}
      +b_h = push_holds(en, active_holds_of_app(app), b, cols)
      +b_d = push_damage_banner(en, app, b_h, cols)
      intro = Bool.pick(SL.VBuf, String.is_empty(notice), b_d, SL.push_line(b_d, SL.SLine{SL.StyWarn{}, local_notice(en, notice)}))
      signed_card(en, app, job_key, intro, ctx, cols, M.q_open_for_job(qs, job_key))

def card_in(+en: Bool, app: M.AppState, job_key: String, +notice: String, cols: Nat) -> SL.VBuf:
  card_in_ctx(en, app, job_key, notice, no_ctx(), cols)

def build_card_vbuf(app: M.AppState, key: String, notice: String, cols: Nat) -> SL.VBuf:
  card_in(False{}, app, key, notice, cols)

def pad_lines(n: Nat, xs: +List<SL.ScreenLine>, +cols: Nat) -> +List<SL.ScreenLine>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      match xs:
        case Nil{}:
          Con{SL.clean_line(SL.StyNorm{}, "", cols), pad_lines(p, Nil{}, cols)}
        case Con{SL.SLine{style, text}, t}:
          Con{SL.clean_line(style, text, cols), pad_lines(p, t, cols)}

def shift_hits_cons(vis: Bool, sy0: Nat, sy1: Nat, t: SL.HitTarget, rest: +List<SL.HitRow>) -> +List<SL.HitRow>:
  match vis:
    case True{}:
      Con{SL.HitAt{sy0, sy1, t}, rest}
    case False{}:
      rest

def shift_hits(hs: +List<SL.HitRow>, +scroll: Nat, +max_y: Nat) -> +List<SL.HitRow>:
  match hs:
    case Nil{}:
      Nil{}
    case Con{SL.HitAt{+y0, +y1, t}, rest}:
      visible = Bool.and(Nat.is_le(scroll, y1), Nat.is_lt(y0, Nat.add(scroll, max_y)))
      sy0 = Nat.add(2n, Nat.sub(y0, scroll))
      sy1 = Nat.add(2n, Nat.sub(y1, scroll))
      shift_hits_cons(visible, sy0, sy1, t, shift_hits(rest, scroll, max_y))

def max_scroll(total: Nat, rows: Nat) -> Nat:
  Nat.sub(total, Nat.sub(rows, 1n))

def clamp_scroll(+sc: Nat, total: Nat, rows: Nat) -> Nat:
  +lim = max_scroll(total, rows)
  Bool.pick(Nat, Nat.is_le(sc, lim), sc, lim)

def shown_bottom_of(scroll: Nat, +total: Nat, +rows: Nat) -> Nat:
  +body_h = Nat.sub(rows, 1n)
  +sc = clamp_scroll(scroll, total, rows)
  +more = Nat.is_lt(sc, max_scroll(total, rows))
  Bool.pick(Nat, more, Nat.add(sc, Nat.sub(body_h, 1n)), Nat.add(sc, body_h))

def replace_last_line(xs: +List<SL.ScreenLine>, last_ln: SL.ScreenLine) -> +List<SL.ScreenLine>:
  match xs:
    case Nil{}: Nil{}
    case Con{_, Nil{}}: Con{last_ln, Nil{}}
    case Con{h, Con{h2, t}}: Con{h, replace_last_line(Con{h2, t}, last_ln)}

def with_more_bar(more: Bool, xs: +List<SL.ScreenLine>, +cols: Nat) -> +List<SL.ScreenLine>:
  match more:
    case False{}: xs
    case True{}: replace_last_line(xs, SL.clean_line(SL.StyWarn{}, "↓ More below — scroll down (j/↓/Space/PgDn/G)", cols))

def slice_vbuf(hdr: String, vb: SL.VBuf, scroll: Nat, +cols: Nat, +rows: Nat, with_back: Bool) -> SL.Frame:
  match vb:
    case SL.VBuf{rls, rhs, _, +total}:
      +body_h = Nat.sub(rows, 1n)
      +sc = clamp_scroll(scroll, total, rows)
      +more = Nat.is_lt(sc, max_scroll(total, rows))
      vls = List.reverse(&2, SL.ScreenLine, rls)
      vis0 = pad_lines(body_h, List.drop(&2, SL.ScreenLine, vls, sc), cols)
      vis = with_more_bar(more, vis0, cols)
      +hit_h = Bool.pick(Nat, more, Nat.sub(body_h, 1n), body_h)
      +shs = shift_hits(List.reverse(&2, SL.HitRow, rhs), sc, hit_h)
      hits = Bool.pick(+List<SL.HitRow>, with_back, Con{SL.HitAt{1n, 1n, SL.HitBack{}}, shs}, shs)
      SL.Frame{Con{SL.clean_line(SL.StyHead{}, hdr, cols), vis}, hits, cols, rows}

def list_title(+en: Bool, app: M.AppState) -> String:
  match app:
    case M.AppState{core, _, _, _, _, _, _, _}:
      title = Profile.heading(en)
      stop = Profile.title(en) ++ Bool.pick(String, en, "  [Stopped]", " [已停止]")
      Bool.pick(String, M.core_stopped(core), stop, title)

def card_title(en: Bool, app: M.AppState, +jk: String) -> String:
  match app:
    case M.AppState{_, _, jobs, _, _, _, _, _}:
      Bool.pick(String, en, "← b Back  ", "← b 回清單  ") ++ M.job_name_or(jobs, jk, jk) ++ " [" ++ jk ++ "]"

def shift_hits_raw(hs: +List<SL.HitRow>, +dy: Nat) -> +List<SL.HitRow>:
  match hs:
    case Nil{}: Nil{}
    case Con{SL.HitAt{y0, y1, t}, rest}:
      Con{SL.HitAt{Nat.add(y0, dy), Nat.add(y1, dy), t}, shift_hits_raw(rest, dy)}

def append_lines(xs: +List<SL.ScreenLine>, ys: +List<SL.ScreenLine>) -> +List<SL.ScreenLine>:
  match xs:
    case Nil{}: ys
    case Con{h, t}: Con{h, append_lines(t, ys)}

def combine_vbuf(hb: SL.VBuf, vb: SL.VBuf) -> SL.VBuf:
  match hb vb:
    case SL.VBuf{hls, _, _, +hy} SL.VBuf{vls, vhs, vnav, vy}:
      SL.VBuf{append_lines(vls, hls), shift_hits_raw(vhs, hy), vnav, Nat.add(vy, hy)}

def prepend_holds_list(en: Bool, hs: +List<M.HoldRec>, vb: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match hs:
    case Nil{}: vb
    case Con{h, t}:
      combine_vbuf(push_holds(en, Con{h, t}, SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, cols), vb)

def prepend_holds_vbuf(en: Bool, +app: M.AppState, vb: SL.VBuf, +cols: Nat) -> SL.VBuf:
  prepend_holds_list(en, active_holds_of_app(app), vb, cols)

def signer_notice(en: Bool, +ids: String, vb: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match ids:
    case SNil{}: vb
    case other:
      title = Bool.pick(String, en, "Check allowed_signers (line SHA-256). Plain SSH skips the hold.", "請核對簽署者（逐行 SHA-256）。一般 SSH 金鑰不經保留期。")
      notice = push_wrapped(U.wrap_text(title ++ "\n" ++ other, Nat.sub(cols, 2n)), SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, SL.StyWarn{}, cols)
      combine_vbuf(notice, vb)

def damage_notice_count(+en: Bool, bad: Nat, vb: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match bad:
    case 0n: vb
    case 1n+p:
      combine_vbuf(push_damage_count(en, 1n+p, SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}, cols), vb)

def damage_notice(+en: Bool, app: M.AppState, vb: SL.VBuf, +cols: Nat) -> SL.VBuf:
  damage_notice_count(en, M.app_bad_lines(app), vb, cols)

def list_vbuf_with_holds(+en: Bool, +app: M.AppState, +cols: Nat, sel: Nat, done_open: Bool) -> SL.VBuf:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      vb = SL.from_view(B.view(en, app), cols, sel, done_open)
      prepend_holds_vbuf(en, app, damage_notice(en, app, signer_notice(en, M.policy_signers(pol), vb, cols), cols), cols)

def render_in_ctx(+en: Bool, +app: M.AppState, ui: SL.UiMode, ctx: CardCtx, +cols: Nat, rows: Nat) -> SL.Frame:
  match ui:
    case SL.ModeList{sel, scroll, done_open}:
      vb = list_vbuf_with_holds(en, app, cols, sel, done_open)
      slice_vbuf(list_title(en, app), vb, scroll, cols, rows, False{})
    case SL.ModeCard{+jk, scroll, notice}:
      vb = card_in_ctx(en, app, jk, notice, ctx, cols)
      slice_vbuf(card_title(en, app, jk), vb, scroll, cols, rows, True{})

def render_in(+en: Bool, +app: M.AppState, ui: SL.UiMode, +cols: Nat, rows: Nat) -> SL.Frame:
  render_in_ctx(en, app, ui, no_ctx(), cols, rows)

def render_frame(app: M.AppState, ui: SL.UiMode, cols: Nat, rows: Nat) -> SL.Frame:
  render_in(False{}, app, ui, cols, rows)

# Pure hit-map lookup and tap handling (acts on the drawn hit-map!).
def hit_lookup_chk(hit: Bool, t: SL.HitTarget, rest: Unit -> Maybe<&2, SL.HitTarget>) -> Maybe<&2, SL.HitTarget>:
  match hit:
    case True{}:
      Some{t}
    case False{}:
      rest(Unit{})

def hit_lookup(hs: +List<SL.HitRow>, +y: Nat) -> Maybe<&2, SL.HitTarget>:
  match hs:
    case Nil{}:
      None{}
    case Con{SL.HitAt{y0, y1, t}, rest}:
      hit_lookup_chk(Rule.hit(y0, y1, y), t, _ => hit_lookup(rest, y))

def apply_tap_target(mt: Maybe<&2, SL.HitTarget>, ui: SL.UiMode) -> SL.UiMode:
  match mt:
    case None{}:
      ui
    case Some{SL.HitJob{k}}:
      SL.ModeCard{k, 0n, ""}
    case Some{SL.HitBack{}}:
      SL.ModeList{0n, 0n, False{}}
    case Some{SL.HitToggleDone{}}:
      match ui:
        case SL.ModeList{sel, sc, d}:
          SL.ModeList{sel, sc, Bool.not(d)}
        case other:
          other
    case Some{_}:
      ui

def apply_tap(ui: SL.UiMode, hits: +List<SL.HitRow>, y: Nat) -> SL.UiMode:
  apply_tap_target(hit_lookup(hits, y), ui)

def open_job_of(ui: SL.UiMode) -> Maybe<&2, String>:
  match ui:
    case SL.ModeCard{k, _, _}:
      Some{k}
    case SL.ModeList{_, _, _}:
      None{}

def frame_lines_clean_go(ls: +List<SL.ScreenLine>) -> Bool:
  match ls:
    case Nil{}:
      True{}
    case Con{SL.SLine{_, txt}, t}:
      Bool.and(Bool.not(U.has_ctrl(txt)), frame_lines_clean_go(t))

def frame_lines_clean(f: SL.Frame) -> Bool:
  match f:
    case SL.Frame{ls, _, _, _}:
      frame_lines_clean_go(ls)

def settle_ms() -> Nat:
  3000n

def view_settled_ok(ch_flag: Bool, now: Nat, ch_at: Nat) -> Bool:
  Bool.pick(Bool, ch_flag, Rule.settled(now, ch_at, settle_ms()), True{})
