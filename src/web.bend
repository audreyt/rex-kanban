# SPDX-License-Identifier: CC0-1.0
import Base
import ./io_sys.bend as IS
import ./io_cli.bend as IC
import ./laws.bend as Laws

# Replace the foreground process only on the explicit web command.
def web_start(ev_dir: String, dir: String, keys: String, sub: String, port: String, pflag: String) -> IO(Unit):
  import "./web.c"

def start_if_verified(ok: Bool, ev_dir: String, dir: String, keys: String, sub: String, port: String, pflag: String) -> IO(Unit):
  match ok:
    case True{}: web_start(ev_dir, dir, keys, sub, port, pflag)
    case False{}: IO.die(Unit, 1, "kanban web: refusing to start — installed web files failed integrity check (run kanban laws)")

def run(+dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    home : String <- IS.get_env_or("HOME", "")
    env_keys : String <- IS.get_env_or("KANBAN_KEYS", dir ++ "/allowed_signers")
    keys : String = IC.flag_val(args, "--keys", env_keys)
    port : String = IC.flag_val(args, "--port", "")
    pflag : String = Bool.pick(String, IC.has_flag(args, "--print"), "--print", "")
    sub : String = IC.nth_str(pos, 1n, "")
    +ev_dir : String = home ++ "/.local/share/rex-kanban/evidence"
    ok : Bool <- Laws.verify_dir(ev_dir)
    start_if_verified(ok, ev_dir, dir, keys, sub, port, pflag)
