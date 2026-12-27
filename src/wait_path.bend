# SPDX-License-Identifier: CC0-1.0
import Base
import ./model.bend as M
import ../flow/trace/kernel.bend as T

# Keep the raw --next field in the ledger. Only a nonempty, literal first
# line is a dependency, just as in the page adapter.
type Step is Data:
  Next{key: String, prose: String}

def split(s: String, +original: String, acc: String) -> Step:
  match s acc:
    case SNil{} SNil{}: Next{"",original}
    case SNil{} k: Next{String.reverse(k),""}
    case SCon{Chr{10},_} SNil{}: Next{"",original}
    case SCon{Chr{10},rest} k: Next{String.reverse(k),rest}
    case SCon{Chr{13},SCon{Chr{10},_}} SNil{}: Next{"",original}
    case SCon{Chr{13},SCon{Chr{10},rest}} k: Next{String.reverse(k),rest}
    case SCon{Chr{13},_} _: Next{"",original}
    case SCon{c,tail} k: split(tail,original,SCon{c,k})

def follow(ok: Bool, raw: String, next: Unit -> Step) -> Step:
  match ok:
    case True{}: next(Unit{})
    case False{}: Next{"",raw}

def marker(prefix: String, text: String, +raw: String) -> Step:
  match prefix text:
    case SNil{} rest: split(rest,raw,"")
    case SCon{_,_} SNil{}: Next{"",raw}
    case SCon{a,p} SCon{b,t}: follow(Char.is_eq(a,b),raw,_ => marker(p,t,raw))

def parse(+raw: String) -> Step:
  marker("@after ",raw,raw)

def prose(step: Step) -> String:
  match step:
    case Next{_,s}: s

def dependency(job: Maybe<&2,M.JobRec>) -> Step:
  match job:
    case None{}: Next{"",""}
    case Some{M.JobRec{_,_,_,_,_,s,_,_,_}}: parse(s)

def done(job: Maybe<&2,M.JobRec>, qs: +List<M.QRec>) -> Bool:
  match job:
    case None{}: False{}
    case Some{M.JobRec{k,_,st,_,_,_,_,_,_}}:
      Bool.and(String.eq(st,"done"),Bool.not(M.job_has_open_q(qs,k)))

# The board contains unique keys. Assign 1..n in input order. Zero is
# absent from the tree, so a missing target cannot alias a real card.
def index(keys: +List<String>, +i: Nat, acc: +Map<&2,Nat>) -> +Map<&2,Nat>:
  match keys:
    case Nil{}: acc
    case Con{k,tail}: index(tail,1n+i,Map.set(&2,Nat,acc,k,i))

def second(p: Map<&2,Nat> & Nat) -> Nat:
  match p:
    case (_,v): v

type Directory is Data:
  Dir{jobs: +Map<&2,M.JobRec>, qs: +List<M.QRec>, ids: +Map<&2,Nat>}

def link(step: Step, d: Directory) -> T.Link:
  match step d:
    case Next{SNil{},_} _: T.Free{}
    case Next{+k,_} Dir{jobs,qs,ids}:
      Bool.pick(T.Link,done(M.get_job(jobs,k),qs),T.Free{},T.Needs{second(Map.get(Nat,0n,ids,k))})

def tree(fuel: Nat, +n: Nat, +i: Nat, +keys: +List<String>, +d: Directory) -> T.Board:
  match fuel n keys d:
    case 0n _ _ _: T.Empty{}
    case _ 0n _ _: T.Empty{}
    case _ _ Nil{} _: T.Empty{}
    case _ 1n Con{k,_} Dir{jobs,_,_}: T.Leaf{i,link(dependency(M.get_job(jobs,k)),d)}
    case 1n++f _ _ _:
      +left = Nat.div(n,2n)
      +at = Nat.add(i,left)
      T.Fork{at,tree(f,left,i,keys,d),tree(f,Nat.sub(n,left),at,List.drop(&2,String,keys,left),d)}

def first(xs: +List<String>) -> String:
  match xs:
    case Nil{}: ""
    case Con{k,_}: k

def key(keys: +List<String>, i: Nat) -> String:
  first(List.drop(&2,String,keys,Nat.sub(i,1n)))

def chain(+keys: +List<String>, past: +List<Nat>, end: String) -> String:
  match past:
    case Nil{}: end
    case Con{i,tail}: chain(keys,tail,key(keys,i) ++ " → " ++ end)

def target(step: Step) -> String:
  match step:
    case Next{k,_}: k

def describe(en: Bool, +keys: +List<String>, jobs: +Map<&2,M.JobRec>, trail: T.Trail) -> String:
  match trail:
    case T.Action{_,Nil{}}: Bool.pick(String,en,"Prerequisite complete.","前一件已完成。")
    case T.Action{k,past}: Bool.pick(String,en,"Start at the last card: ","先做最後一張：") ++ chain(keys,past,key(keys,k))
    case T.Cycle{k,past}: Bool.pick(String,en,"Cycle: ","循環等待：") ++ chain(keys,past,key(keys,k))
    case T.Missing{_,Con{+prev,t}}:
      missing = target(dependency(M.get_job(jobs,key(keys,prev))))
      Bool.pick(String,en,"Missing card: ","找不到卡片：") ++ chain(keys,Con{prev,t},missing)
    case _: Bool.pick(String,en,"Path unavailable.","無法確認路徑。")

def resolve(en: Bool, +keys: +List<String>, +jobs: +Map<&2,M.JobRec>, qs: +List<M.QRec>, start: String, step: Step, finished: Bool) -> String:
  match step finished:
    case _ True{}: ""
    case Next{SNil{},_} _: ""
    case _ _:
      +ids = index(keys,1n,Map.new(&2,Nat))
      +n = List.length(&2,String,keys)
      board = tree(n,n,1n,keys,Dir{jobs,qs,ids})
      describe(en,keys,jobs,T.trace(board,second(Map.get(Nat,0n,ids,start))))

def path(en: Bool, +jobs: +Map<&2,M.JobRec>, keys: +List<String>, +qs: +List<M.QRec>, +k: String) -> String:
  +job = M.get_job(jobs,k)
  resolve(en,keys,jobs,qs,k,dependency(job),done(job,qs))
