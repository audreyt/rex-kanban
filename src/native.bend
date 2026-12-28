# SPDX-License-Identifier: CC0-1.0
import Base

def board_access(dir: String, keys: String, posting: U32) -> IO(U32):
  import "./board_guard.c"

def signer_rows(path: String) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def pid() -> IO(U32):
  import "./native.c"

def realtime_ms() -> IO(Result<&1, &1, U32 & String, Nat>):
  import "./native.c"

def size_or_missing(path: String) -> IO(Result<&1, &1, U32 & String, Nat>):
  import "./native.c"

def lock_fd(path: String, mode: U32) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def read_record(file: File) -> IO(File & Result<&1, &1, U32 & String, String>):
  import "./record.c"

def read_incoming(file: File) -> IO(File & Result<&1, &1, U32 & String, String>):
  import "./record.c"

def read_position(file: File) -> IO(File & Result<&1, &1, U32 & String, Nat>):
  import "./record.c"

def open_sink(path: String, other: String) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def open_owner_sink(dir: String) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def std_file(stream: U32) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def open_context(dir: String, key: String) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def read_sig_safe(dir: String, path: String, mode: U32) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def web_server_active(dir: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def read_issued_nonce(dir: String, eid: String) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def inbox_inspect(path: String, prefix_len: Nat) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def open_at_offset(path: String, offset: Nat) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def stage_sig(dir: String, eid: String, src: String) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def verify_ssh_sig_c(dir: String, keys: String, sig_pem: String, payload: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def verify_manifest_c(root: String, manifest: String) -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def notify_user(title: String, body: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def unlink_file(path: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def get_cwd() -> IO(Result<&1, &1, U32 & String, String>):
  import "./native.c"

def tty_raw(enable: U32) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def tty_size_packed() -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def has_signers_c(path: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def stdout_is_tty() -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def sign_output() -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def stdin_is_tty() -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"

def cleanup_sigverify(dir: String) -> IO(Result<&1, &1, U32 & String, U32>):
  import "./native.c"
