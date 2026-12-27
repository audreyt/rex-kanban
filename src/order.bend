# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ./model.bend as M

def since(mq: Maybe<&2, M.QRec>, updated: Nat) -> Nat:
  match mq:
    case Some{M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, asked, _}}: asked
    case None{}: updated

def display_group(+qs: +List<M.QRec>, j: M.JobRec) -> M.GroupKind:
  match j:
    case M.JobRec{key, _, +st, _, _, _, _, news, seen}:
      M.job_group_st(st, news, seen, Rule.waiting(String.eq(st, "blocked"), M.job_has_open_q(qs, key)))

type Row is Data:
  At{time: Nat, job: M.JobRec}

def earlier(first: Bool, row: Row, +head: Row, tail: +List<Row>, more: Row -> +List<Row>) -> +List<Row>:
  match first:
    case True{}: Con{row, Con{head, tail}}
    case False{}: Con{head, more(row)}

def insert(xs: +List<Row>, +time: Nat, row: Row) -> +List<Row>:
  match xs:
    case Nil{}: Con{row, Nil{}}
    case Con{At{+t, j}, +tail}:
      earlier(Rule.before(time, t), row, At{t, j}, tail, r => insert(tail, time, r))

def consider(mj: Maybe<&2, M.JobRec>, +qs: +List<M.QRec>, group: M.GroupKind, +rest: +List<Row>) -> +List<Row>:
  match mj:
    case None{}: rest
    case Some{+j}:
      match j:
        case M.JobRec{key, _, _, _, _, _, M.Times{+updated, _, _, _}, _, _}:
          +asked = since(M.q_open_for_job(qs, key), updated)
          +time = Bool.pick(Nat, Nat.is_le(updated, asked), asked, updated)
          Bool.pick(+List<Row>, M.group_eq(display_group(qs, j), group), insert(rest, time, At{time, j}), rest)

def lane(keys: +List<String>, +jobs: +Map<&2, M.JobRec>, +qs: +List<M.QRec>, +group: M.GroupKind) -> +List<Row>:
  match keys:
    case Nil{}: Nil{}
    case Con{k, t}: consider(M.get_job(jobs, k), qs, group, lane(t, jobs, qs, group))

def name(g: M.GroupKind) -> String:
  match g:
    case M.GrpWaiting{}: "waiting"
    case M.GrpReady{}: "ready"
    case M.GrpWorking{}: "working"
    case M.GrpStopped{}: "stopped"
    case M.GrpDone{}: "done"
