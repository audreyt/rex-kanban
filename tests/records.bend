# SPDX-License-Identifier: CC0-1.0
import Base
import ../src/native.bend as N

def verify(ok: Bool, f: File) -> IO(File):
  match ok:
    case True{}: IO.pure(File,f)
    case False{}: IO.die(File, 1, "unexpected incoming record")

def check(pair: File & Result<&1,&1,U32 & String,String>, expected: String) -> IO(File):
  match pair:
    case (f, Done{text}): verify(String.eq(text,expected),f)
    case (f, Fail{_}): verify(False{},f)

def next(f: File, expected: String) -> IO(File):
  do IO<File>:
    pair : File & Result<&1,&1,U32 & String,String> <- N.read_incoming(f)
    check(pair, expected)

def main() -> IO(Unit):
  do IO<Unit>:
    first : File <- IO.try(File, File.open("lines.txt","r"))
    a : File <- next(first,"start\n")
    b : File <- next(a,"\n")
    c : File <- next(b,"\n")
    d : File <- next(c,"結尾\n")
    e : File <- next(d,"partial")
    File.close(e)
    IO.print("PASS incoming records: NUL and invalid UTF-8 skipped, next and partial lines intact")
