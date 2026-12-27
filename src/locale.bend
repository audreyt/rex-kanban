# SPDX-License-Identifier: CC0-1.0
import Base
import ./io_sys.bend as IS
import ./profile.bend as Profile

def prefer(+value: String, fallback: String) -> String:
  Bool.pick(String, String.is_empty(value), fallback, value)

def english(+name: String) -> Bool:
  Bool.not(Bool.or(IS.starts_with("zh_TW", name),
    Bool.or(IS.starts_with("zh-TW", name),
      Bool.or(IS.starts_with("zh_Hant", name), IS.starts_with("zh-Hant", name)))))

def read() -> IO(Bool):
  do IO<Bool>:
    lang : String <- IS.get_env_or("LANG", "")
    messages : String <- IS.get_env_or("LC_MESSAGES", "")
    all : String <- IS.get_env_or("LC_ALL", "")
    override : String <- IS.get_env_or("KANBAN_LANG", "")
    system : String = prefer(all, prefer(messages, lang))
    return english(prefer(override, Bool.pick(String, Profile.localize(), system, "zh-TW")))
