# SPDX-License-Identifier: CC0-1.0
import Base

def app() -> String:
  "rex-kanban"

def title(en: Bool) -> String:
  app()

def heading(en: Bool) -> String:
  app() ++ Bool.pick(String, en, " j/k Move Enter Open q Quit", " j/k 移動 Enter 開啟 q 離開")

def localize() -> Bool:
  True{}
