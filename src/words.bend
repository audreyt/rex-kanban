# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K


def w_title() -> String:
  "看板"

def w_waiting() -> String:
  "等你"

def w_ready() -> String:
  "可以看了"

def w_working() -> String:
  "在做"

def w_stopped() -> String:
  "等別人"

def w_done() -> String:
  "做完了"

def w_none_waiting() -> String:
  "現在沒有事情等你。"

def w_back() -> String:
  "回清單"

def w_asked_for() -> String:
  "交代的事"

def w_last_reply() -> String:
  "最近的回覆"

def w_next() -> String:
  "接下來"

def w_for_you() -> String:
  "給你的話"

def w_details_lead() -> String:
  "提問者打算這樣做："

def w_stands_still() -> String:
  "看板只會記錄你的回答。"

def w_needs_proof() -> String:
  "同意前需要 SSH 簽章"

def w_needs_proof_how() -> String:
  "請在簽章後執行："

def w_refused_sig() -> String:
  "需要簽章，不能直接按同意。"

def w_stopped_banner() -> String:
  "kanban 停了。新的問題進不來，你的回答也送不出去。"

def w_unnamed() -> String:
  "沒有名字的工作"

def w_context_none() -> String:
  "這件工作還沒有留下更多內容。"

def w_answered() -> String:
  "已經回答："

def w_yes_btn() -> String:
  "[ y 同意 ]"

def w_dismiss_btn() -> String:
  "[ d 不用問了 ]"

def w_unknown_kind() -> String:
  "不在表上的動作"

def kind_is_undoable(+k: String) -> Bool:
  Bool.or(String.eq(k, "choice"),
    Bool.or(String.eq(k, "draft"),
      Bool.or(String.eq(k, "local"),
        Bool.or(String.eq(k, "work"), String.eq(k, "setting")))))

def kind_is_protected(+k: String) -> Bool:
  Bool.or(String.eq(k, "send"),
    Bool.or(String.eq(k, "invite"),
      Bool.or(String.eq(k, "publish"),
        Bool.or(String.eq(k, "delete"),
          Bool.or(String.eq(k, "pay"), String.eq(k, "access"))))))

def risk_of_kind(+k: String) -> K.Risk:
  Bool.pick(K.Risk, kind_is_undoable(k), K.Local{},
    Bool.pick(K.Risk, kind_is_protected(k), K.Protected{}, K.Unknown{}))

def kind_label(+k: String) -> String:
  Bool.pick(String, String.eq(k, "choice"), "選一個方向",
    Bool.pick(String, String.eq(k, "draft"), "寫草稿",
      Bool.pick(String, String.eq(k, "local"), "改那台電腦上的檔案",
        Bool.pick(String, String.eq(k, "work"), "開始一件工作",
          Bool.pick(String, String.eq(k, "setting"), "改設定",
            Bool.pick(String, String.eq(k, "send"), "寄出或傳給別人",
              Bool.pick(String, String.eq(k, "invite"), "寄出邀請",
                Bool.pick(String, String.eq(k, "publish"), "公開發布",
                  Bool.pick(String, String.eq(k, "delete"), "刪除",
                    Bool.pick(String, String.eq(k, "pay"), "付款",
                      Bool.pick(String, String.eq(k, "access"), "改誰能存取",
                        w_unknown_kind())))))))))))
