# SPDX-License-Identifier: CC0-1.0
import Base

# POSIX effects only. No proof imports this module.
def pid() -> IO(U32):
  import "./native.c"

def realtime_ms() -> IO(Result<&1, &1, U32 & String, Nat>):
  import "./native.c"

def size_or_missing(path: String) -> IO(Result<&1, &1, U32 & String, Nat>):
  import "./native.c"

# 0: exclusive directory (home); 1: shared directory (receiver);
# 2: exclusive, blocking file (serialize simultaneous receivers).
# The returned descriptor owns the kernel lock until File.close or process exit.
def lock_fd(path: String, mode: U32) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

# One physical record, including its LF if present; "" only at EOF.
def read_record(file: File) -> IO(File & Result<&1, &1, U32 & String, String>):
  import "./record.c"

# Byte position of this open descriptor, not the size of its pathname.
def read_position(file: File) -> IO(File & Result<&1, &1, U32 & String, Nat>):
  import "./record.c"

# Never turn an inbox write into a ledger write through a filesystem alias.
def open_sink(path: String, other: String) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"

def std_file(stream: U32) -> IO(Result<&1, &1, U32 & String, File>):
  import "./native.c"
