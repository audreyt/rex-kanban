# SPDX-License-Identifier: CC0-1.0
import Base
import ./src/io_sys.bend as IS
import ./src/io_owner.bend as IT
import ./src/io_cli.bend as IC
import ./src/io_cli_auth.bend as IA
import ./src/io_cli2.bend as I2
import ./src/extra.bend as Extra
import ./src/profile.bend as Profile
import ./src/native.bend as Native
import ./rules/review/kernel.bend as Review

# Entry point for kanban: dispatches CLI subcommands or runs the Rex-pane TUI.

def to_data_list(xs: List<String>) -> +List<String>:
  match xs:
    case Nil{}: Nil{}
    case Con{h, t}: Con{h, to_data_list(t)}

def tail_args(xs: +List<String>) -> +List<String>:
  match xs:
    case Nil{}: Nil{}
    case Con{_, t}: t

def if_io(b: Bool, t: Unit -> IO(Unit), f: Unit -> IO(Unit)) -> IO(Unit):
  match b:
    case True{}: t(Unit{})
    case False{}: f(Unit{})

def dispatch(+cmd: String, +dir: String, +keys: String, +argv: +List<String>, +args: +List<String>, +pos: +List<String>) -> IO(Unit):
  is_help = Bool.or(String.eq(cmd, "help"), Bool.or(IC.has_flag(args, "--help"), IC.has_flag(args, "-h")))
  if_io(is_help, _ => Extra.cmd_help(), _ =>
    if_io(String.is_empty(cmd), _ => IT.run_tui(dir, keys, argv, IC.has_flag(args, "--follow")), _ =>
      if_io(String.eq(cmd, "job"), _ => I2.cmd_job(dir, args, pos), _ =>
        if_io(String.eq(cmd, "done"), _ => I2.cmd_done(dir, args, pos), _ =>
          if_io(String.eq(cmd, "ask"), _ => I2.cmd_ask(dir, args, pos), _ =>
            if_io(String.eq(cmd, "replace"), _ => I2.cmd_replace(dir, args, pos), _ =>
              if_io(String.eq(cmd, "sign-text"), _ => IA.cmd_sign_text(dir, pos), _ =>
                if_io(String.eq(cmd, "answer"), _ => IA.cmd_answer(dir, args, pos), _ =>
                  if_io(String.eq(cmd, "renew"), _ => IA.cmd_renew(dir, args, pos), _ =>
                    if_io(String.eq(cmd, "resume"), _ => IA.cmd_resume(dir, args), _ =>
                      if_io(String.eq(cmd, "reset-clock"), _ => IA.cmd_reset_clock(dir, args, pos), _ =>
                        if_io(String.eq(cmd, "status"), _ => I2.cmd_status(dir), _ =>
                          Extra.more(cmd, dir, keys, args, pos)))))))))))))

def check_board(skip: Bool, +cmd: String, dir: String, keys: String) -> IO(Unit):
  match skip:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      post = Bool.or(String.eq(cmd, "job"), Bool.or(String.eq(cmd, "done"), Bool.or(String.eq(cmd, "ask"), String.eq(cmd, "replace"))))
      do IO<Unit>:
        +bits : U32 <- Native.board_access(dir, keys, Bool.pick(U32, String.eq(cmd, "status"), 2, Bool.to_u32(post)))
        ok : Bool = Review.trusted(U32.is_ne(U32.and(bits, 1), 0), U32.is_ne(U32.and(bits, 16), 0), U32.is_ne(U32.and(bits, 2), 0))
        if_io(ok, _ => IO.pure(Unit, Unit{}), _ => IO.die(Unit, 1, "kanban: check board owner, directory mode (0700), and private files (0600)"))

def main() -> IO(Unit):
  do IO<Unit>:
    raw_argv : List<String> <- IO.args()
    +argv : +List<String> = to_data_list(raw_argv)
    +args : +List<String> = tail_args(argv)
    +pos : +List<String> = IC.pos_args(args)
    home : String <- IS.get_env_or("HOME", ".")
    env_dir : String <- IS.get_env_or("KANBAN_DIR", Bool.pick(String, Profile.localize(), home ++ "/.local/share/rex-kanban", "."))
    +dir : String = IC.flag_val(args, "--dir", env_dir)
    env_keys : String <- IS.get_env_or("KANBAN_KEYS", dir ++ "/allowed_signers")
    +keys : String = IC.flag_val(args, "--keys", env_keys)
    +cmd : String = IC.nth_str(pos, 0n, "")
    +help : Bool = Bool.or(String.eq(cmd, "help"), Bool.or(IC.has_flag(args, "--help"), IC.has_flag(args, "-h")))
    if_io(Bool.or(help, IC.valid_target(cmd,pos)), _ => IO.pure(Unit,Unit{}),
      _ => IO.die(Unit, 2, "kanban: specify a nonempty card key, positive question ID or timestamp; see kanban help"))
    check_board(Bool.or(help, Bool.or(String.eq(cmd, "demo"), String.eq(cmd, "laws"))), cmd, dir, keys)
    if_io(Bool.and(IC.has_flag(args, "--follow"), Bool.not(String.is_empty(cmd))),
      _ => IO.die(Unit, 2, "kanban: --follow is a board mode, not a subcommand flag"),
      _ => dispatch(cmd, dir, keys, argv, args, pos))
