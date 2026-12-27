# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule

# ===== 1. Sparse map, action kinds, derived export & information flow =====
# Missing key confers no rights. Source 0 is permanently closed.
type Entry is Data:
  At{key: Nat, value: Nat}

def get(xs: +List<Entry>, +key: Nat) -> Nat:
  match xs:
    case Nil{}:
      0n
    case Con{At{k, v}, tail}:
      Bool.pick(Nat, Nat.is_eq(k, key), v, get(tail, key))

type Label is Data:
  Public{}
  Work{}
  Private{}
  Unclassified{}

# Every input source carries its label and whether it may leave this machine.
type Source is Data:
  From{key: Nat, label: Label, may_export: Bool}

type ActionKind is Data:
  ReadOnly{}
  Draft{}
  Reversible{}
  Send{family: Nat}
  CalendarOut{}
  Publish{}
  SyncEdit{}
  Payment{}
  Subscription{}
  MachineChange{}
  AccessChange{}
  Irreversible{}
  Other{}

type Path is Data:
  Route{kind: ActionKind, first: Source, rest: +List<Source>, dest: Nat}

# Destination 0 = lock screen, 1 = other people, 2 = local machine,
# 3 = logged-in board, 4+ = specific enrolled machines / model providers.
type Table is Data:
  Limits{sources: +List<Entry>, clearance: +List<Entry>, mail: Nat}

type Edit is Data:
  SourceRight{key: Nat, allow: Bool}
  RouteRight{dest: Nat, grade: Nat}
  MailFamily{family: Nat}

def locked() -> Table:
  Limits{Nil{}, Nil{}, 0n}

def edit(t: Table, e: Edit) -> Table:
  match t e:
    case Limits{ss, ds, m} SourceRight{k, yes}:
      Limits{Con{At{k, Bool.pick(Nat, yes, 1n, 0n)}, ss}, ds, m}
    case Limits{ss, ds, m} RouteRight{d, grade}:
      Limits{ss, Con{At{d, grade}, ds}, m}
    case Limits{ss, ds, _} MailFamily{family}:
      Limits{ss, ds, family}

def level(l: Label) -> Nat:
  match l:
    case Public{}:
      1n
    case Work{}:
      2n
    case _:
      3n

def join(+a: Nat, +b: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_le(a, b), b, a)

def strictest(xs: +List<Source>, acc: Nat) -> Nat:
  match xs:
    case Nil{}:
      acc
    case Con{From{_, l, _}, tail}:
      strictest(tail, join(acc, level(l)))

def all_export(xs: +List<Source>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{From{_, _, ex}, tail}:
      Bool.and(ex, all_export(tail))

# Any destination other than local machine (2n) requires every input to allow export.
def export_ok(dest: Nat, can_export: Bool) -> Bool:
  Bool.or(Nat.is_eq(dest, 2n), can_export)

def readable(+ss: +List<Entry>, +key: Nat) -> Bool:
  Bool.and(Nat.is_lt(0n, key), Nat.is_eq(get(ss, key), 1n))

def all_open(xs: +List<Source>, +ss: +List<Entry>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{From{k, _, _}, tail}:
      Bool.and(readable(ss, k), all_open(tail, ss))

def destination(+d: Nat, +need: Nat, +grade: Nat) -> Bool:
  Bool.and(Nat.is_le(grade, 3n), Bool.and(Nat.is_le(need, grade),
    Bool.or(Nat.is_lt(0n, d), Nat.is_le(need, 1n))))

def channel_ok(t: Table, +dest: Nat) -> Bool:
  match t:
    case Limits{_, ds, _}:
      +g = get(ds, dest)
      Bool.and(Nat.is_le(g, 3n), Nat.is_lt(0n, g))

def may_send(+family: Nat, enabled: Nat) -> Bool:
  Bool.and(Nat.is_lt(0n, family), Nat.is_eq(family, enabled))

def enabled_kind(k: ActionKind, m: Nat) -> Bool:
  match k:
    case Send{family}:
      may_send(family, m)
    case _:
      True{}

def allowed(t: Table, path: Path) -> Bool:
  match t path:
    case Limits{+ss, ds, m} Route{k, From{key, label, ex}, +rest, +dest}:
      Bool.and(enabled_kind(k, m), Bool.and(readable(ss, key), Bool.and(all_open(rest, ss),
        Bool.and(export_ok(dest, Bool.and(ex, all_export(rest))),
          destination(dest, strictest(rest, level(label)), get(ds, dest))))))

def ordinary(k: ActionKind) -> Bool:
  match k:
    case ReadOnly{}:
      True{}
    case Draft{}:
      True{}
    case Reversible{}:
      True{}
    case _:
      False{}

def delegated(+k: ActionKind, +family: Nat, +dest: Nat) -> Bool:
  match k:
    case Send{f}:
      Bool.and(Nat.is_eq(dest, 1n), may_send(f, family))
    case _:
      Bool.and(Nat.is_eq(family, 0n), Bool.and(Nat.is_le(2n, dest), ordinary(k)))

def delegable(path: Path, family: Nat) -> Bool:
  match path:
    case Route{k, _, _, d}:
      delegated(k, family, d)

# ===== 2. Trusted risk floor, policy, budget & bounded standing rules =====
type Risk is Data:
  Local{}
  Protected{}
  Unknown{}

def safe(r: Risk) -> Bool:
  match r:
    case Local{}:
      True{}
    case _:
      False{}

# Monotone risk join: Local < Protected < Unknown. Re-classifying can only raise floor.
def risk_join(a: Risk, b: Risk) -> Risk:
  match a b:
    case Local{} x:
      x
    case Protected{} Unknown{}:
      Unknown{}
    case Protected{} _:
      Protected{}
    case Unknown{} _:
      Unknown{}

type FloorEntry is Data:
  FloorAt{seal: Nat, floor: Risk}

type FloorCell is Data:
  NoFloor{}
  HasFloor{floor: Risk}

def floor_lookup(xs: +List<FloorEntry>, +seal: Nat) -> FloorCell:
  match xs:
    case Nil{}:
      NoFloor{}
    case Con{FloorAt{k, r}, tail}:
      Bool.pick(FloorCell, Nat.is_eq(k, seal), HasFloor{r}, floor_lookup(tail, seal))

def risk_join_cell(cell: FloorCell, r: Risk) -> Risk:
  match cell:
    case NoFloor{}:
      r
    case HasFloor{old}:
      risk_join(old, r)

def has_floor_cell(cell: FloorCell) -> Bool:
  match cell:
    case HasFloor{_}:
      True{}
    case NoFloor{}:
      False{}

def has_floor(xs: +List<FloorEntry>, +seal: Nat) -> Bool:
  has_floor_cell(floor_lookup(xs, seal))

def floor_safe_cell(cell: FloorCell) -> Bool:
  match cell:
    case HasFloor{r}:
      safe(r)
    case NoFloor{}:
      False{}

def floor_safe(xs: +List<FloorEntry>, +seal: Nat) -> Bool:
  floor_safe_cell(floor_lookup(xs, seal))

# Standing rules without an end are not possible: every Permit has an explicit end.
type Rule is Data:
  Never{}
  OneShot{task: Nat, scope: Nat, family: Nat}
  Permit{scope: Nat, end: Nat, family: Nat}

type Policy is Data:
  Guard{stopped: Bool, sunset: Nat, devices: +List<Entry>, frozen: +List<Entry>, rule: Rule, quiet: Bool, exception: Nat}

type Cost is Data:
  PairCost{cash: Nat, model: Nat}

type Budget is Data:
  Account{cap: Cost, charged: Cost}

# Plan carries ONLY the proposer's claim; trusted floor arrives via Input.Classify.
type Plan is Data:
  PlanOf{seal: Nat, scope: Nat, cost: Cost, deadline: Nat, claim: Risk, path: Path}

def active(p: Policy, now: Nat) -> Bool:
  match p:
    case Guard{halt, end, _, _, _, _, _}:
      Bool.and(Bool.not(halt), Nat.is_lt(now, end))

def member(p: Policy, dev: Nat) -> Bool:
  match p:
    case Guard{_, _, ds, _, _, _, _}:
      Nat.is_eq(get(ds, dev), 1n)

def open_scope(p: Policy, +scope: Nat) -> Bool:
  match p:
    case Guard{_, _, _, stops, _, _, _}:
      Bool.and(Nat.is_lt(0n, scope), Nat.is_eq(get(stops, scope), 0n))

def covers(r: Rule, task: Nat, scope: Nat, now: Nat, path: Path) -> Bool:
  match r:
    case Never{}:
      False{}
    case OneShot{t, k, family}:
      Bool.and(Nat.is_eq(t, task), Bool.and(Nat.is_eq(k, scope), delegable(path, family)))
    case Permit{k, end, family}:
      Bool.and(Nat.is_eq(k, scope), Bool.and(Nat.is_lt(now, end), delegable(path, family)))

def standing(p: Policy, floors: +List<FloorEntry>, task: Nat, plan: Plan, now: Nat) -> Bool:
  match p plan:
    case Guard{_, _, _, _, r, _, _} PlanOf{seal, scope, _, _, claim, path}:
      Bool.and(floor_safe(floors, seal), Bool.and(safe(claim), covers(r, task, scope, now, path)))

def spend_rule(p: Policy, item: Nat) -> Policy:
  match p:
    case Guard{h, end, ds, xs, r, z, x}:
      match r:
        case OneShot{+t, k, family}:
          Guard{h, end, ds, xs,
            Bool.pick(Rule, Nat.is_eq(t, item), Never{}, OneShot{t, k, family}), z, x}
        case _:
          Guard{h, end, ds, xs, r, z, x}

def charge(used: Cost, cost: Cost) -> Cost:
  match used cost:
    case PairCost{u, v} PairCost{x, y}:
      PairCost{Nat.add(u, x), Nat.add(v, y)}

def within(used: Cost, cap: Cost) -> Bool:
  match used cap:
    case PairCost{u, v} PairCost{x, y}:
      Bool.and(Nat.is_le(u, x), Nat.is_le(v, y))

def debit(b: Budget, plan: Plan) -> Budget:
  match b plan:
    case Account{cap, used} PlanOf{_, _, cost, _, _, _}:
      Account{cap, charge(used, cost)}

def solvent(b: Budget) -> Bool:
  match b:
    case Account{cap, used}:
      within(used, cap)

# ===== 3. Screen governance, presence, latches & shared vault =====
type ScreenCap is Data:
  CapPictures{}
  CapPointer{}
  CapCommands{}
  CapNotifications{}

type Switches is Data:
  Sw{pictures: Bool, pointer: Bool, commands: Bool, notifications: Bool}

type ActorCaps is Data:
  Caps{pictures_end: Nat, pointer_end: Nat, commands_end: Nat, notifications_end: Nat}

type Undoable is Data:
  CanUndo{}
  CannotUndo{}
  UndoUnknown{}

type ScreenStepKind is Data:
  ScreenPicture{}
  ScreenPointer{}
  ScreenCommand{}
  ScreenNotification{}

type PresenceState is Data:
  OwnerPresent{}
  OwnerAway{}
  OwnerPresenceUnknown{}

type Origin is Data:
  Requester{}
  Person{device: Nat, step_id: Nat, picture: Nat}

type Hold is Data:
  Shown{step_id: Nat, picture: Nat}

type Latches is Data:
  Paused{actor: Bool, screen: Bool}

type Signal is Data:
  StopThere{}
  ResumeScreen{}

type ScreenAction is Data:
  ScreenAct{step_id: Nat, picture: Nat, kind: ScreenStepKind, undo: Undoable, leaves_host: Bool, needs_typed_yes: Bool}

type ScreenPolicy is Data:
  ScreenPol{owner_sw: Switches, actor_caps: ActorCaps, presence: PresenceState, preapproved: +List<Entry>, latches: Latches, vault: +List<Entry>}

def initial_screen() -> ScreenPolicy:
  ScreenPol{Sw{False{}, False{}, False{}, False{}}, Caps{0n, 0n, 0n, 0n},
    OwnerPresenceUnknown{}, Nil{}, Paused{True{}, True{}}, Nil{}}

def set_owner_sw(sw: Switches, cap: ScreenCap, on: Bool) -> Switches:
  match sw cap:
    case Sw{_, po, co, no} CapPictures{}:
      Sw{on, po, co, no}
    case Sw{pi, _, co, no} CapPointer{}:
      Sw{pi, on, co, no}
    case Sw{pi, po, _, no} CapCommands{}:
      Sw{pi, po, on, no}
    case Sw{pi, po, co, _} CapNotifications{}:
      Sw{pi, po, co, on}

def set_actor_cap(caps: ActorCaps, cap: ScreenCap, end: Nat) -> ActorCaps:
  match caps cap:
    case Caps{_, po, co, no} CapPictures{}:
      Caps{end, po, co, no}
    case Caps{pi, _, co, no} CapPointer{}:
      Caps{pi, end, co, no}
    case Caps{pi, po, _, no} CapCommands{}:
      Caps{pi, po, end, no}
    case Caps{pi, po, co, _} CapNotifications{}:
      Caps{pi, po, co, end}

def cap_of_kind(k: ScreenStepKind) -> ScreenCap:
  match k:
    case ScreenPicture{}:
      CapPictures{}
    case ScreenPointer{}:
      CapPointer{}
    case ScreenCommand{}:
      CapCommands{}
    case ScreenNotification{}:
      CapNotifications{}

def actor_cap_end(caps: ActorCaps, cap: ScreenCap) -> Nat:
  match caps cap:
    case Caps{pi, _, _, _} CapPictures{}:
      pi
    case Caps{_, po, _, _} CapPointer{}:
      po
    case Caps{_, _, co, _} CapCommands{}:
      co
    case Caps{_, _, _, no} CapNotifications{}:
      no

def actor_has_cap(caps: ActorCaps, cap: ScreenCap, now: Nat) -> Bool:
  Nat.is_lt(now, actor_cap_end(caps, cap))

def is_present(pr: PresenceState) -> Bool:
  match pr:
    case OwnerPresent{}:
      True{}
    case _:
      False{}

def undo_ok(u: Undoable) -> Bool:
  match u:
    case CanUndo{}:
      True{}
    case _:
      False{}

def away_kind_ok(k: ScreenStepKind) -> Bool:
  match k:
    case ScreenPicture{}:
      True{}
    case ScreenNotification{}:
      True{}
    case _:
      False{}

def forward(p: Policy, h: Hold, current: Nat, origin: Origin) -> Bool:
  match h origin:
    case Shown{_, _} Requester{}:
      False{}
    case Shown{id, +picture} Person{dev, q, seen}:
      Bool.and(member(p, dev), Bool.and(Nat.is_eq(q, id),
        Bool.and(Nat.is_eq(seen, picture), Nat.is_eq(current, picture))))

def claim_ok(vault: +List<Entry>, +id: Nat) -> Bool:
  Bool.and(Nat.is_lt(0n, id), Nat.is_eq(get(vault, id), 0n))

def screen_present_ok(p: Policy, act: ScreenAction, hold: Hold, current_pic: Nat, origin: Origin) -> Bool:
  match act hold:
    case ScreenAct{sid, pic, _, _, _, _} Shown{+hid, +hpic}:
      Bool.and(Nat.is_eq(hid, sid), Bool.and(Nat.is_eq(hpic, pic),
        forward(p, Shown{hid, hpic}, current_pic, origin)))

def screen_away_ok(preapproved: +List<Entry>, act: ScreenAction, current_pic: Nat) -> Bool:
  match act:
    case ScreenAct{sid, pic, kind, undo, leaves, _}:
      Bool.and(Nat.is_eq(get(preapproved, sid), 1n),
        Bool.and(undo_ok(undo),
          Bool.and(away_kind_ok(kind),
            Bool.and(Bool.not(leaves), Nat.is_eq(current_pic, pic)))))

def screen_gate(+p: Policy, sp: ScreenPolicy, +act: ScreenAction, hold: Hold, +current_pic: Nat, origin: Origin, same: Bool, claim_id: Nat, restrict: Bool, +now: Nat) -> Bool:
  match sp act:
    case ScreenPol{_, caps, pr, pre, Paused{lk, ls}, vault} ScreenAct{_, _, kind, _, _, typed}:
      mode_ok = Bool.pick(Bool, is_present(pr),
        screen_present_ok(p, act, hold, current_pic, origin),
        screen_away_ok(pre, act, current_pic))
      Bool.and(active(p, now),
        Bool.and(Bool.not(restrict),
          Bool.and(same,
            Bool.and(claim_ok(vault, claim_id),
              Bool.and(Bool.not(lk),
                Bool.and(Bool.not(ls),
                  Bool.and(actor_has_cap(caps, cap_of_kind(kind), now),
                    Bool.and(Bool.not(typed), mode_ok))))))))

def screen_set_owner_sw(sp: ScreenPolicy, cap: ScreenCap, on: Bool) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, l, vault}:
      ScreenPol{set_owner_sw(sw, cap, on), caps, pr, pre, l, vault}

def screen_set_actor_cap(sp: ScreenPolicy, cap: ScreenCap, end: Nat) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, l, vault}:
      ScreenPol{sw, set_actor_cap(caps, cap, end), pr, pre, l, vault}

def screen_set_presence(sp: ScreenPolicy, pr: PresenceState) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, _, pre, l, vault}:
      ScreenPol{sw, caps, pr, pre, l, vault}

def screen_set_preapprove(sp: ScreenPolicy, sid: Nat, allow: Nat) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, l, vault}:
      ScreenPol{sw, caps, pr, Con{At{sid, allow}, pre}, l, vault}

def screen_latch_stop(sp: ScreenPolicy) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, _, vault}:
      ScreenPol{sw, caps, pr, pre, Paused{True{}, True{}}, vault}

def screen_resume_actor(sp: ScreenPolicy) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, Paused{_, ls}, vault}:
      ScreenPol{sw, caps, pr, pre, Paused{False{}, ls}, vault}

def screen_resume_screen(sp: ScreenPolicy) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, Paused{lk, _}, vault}:
      ScreenPol{sw, caps, pr, pre, Paused{lk, False{}}, vault}

def screen_spend_claim(sp: ScreenPolicy, claim_id: Nat) -> ScreenPolicy:
  match sp:
    case ScreenPol{sw, caps, pr, pre, l, vault}:
      ScreenPol{sw, caps, pr, pre, l, Con{At{claim_id, 1n}, vault}}

# ===== 4. Unified items, amendments, custody, board, checks, disputes & versions =====
type ItemStatus is Data:
  ItOpen{}
  ItRunning{fence: Nat, began: Nat}
  ItFinished{fence: Nat, ended: Nat}
  ItOffered{to: Nat, items_sig: Nat, objections_sig: Nat, dates_sig: Nat}
  ItBlocked{missing_power: Nat}
  ItDone{ver: Nat}
  ItDropped{reason: Nat}

type Item is Data:
  ItemOf{id: Nat, area: Nat, keeper: Nat, ver: Nat, dep_ver: Nat, last_effect: Nat, limit: Nat, req_checks: +List<Nat>, after: +List<Nat>, status: ItemStatus, evidence_ref: Nat}

type ItemCell is Data:
  NoItem{}
  HasItem{item: Item}

def item_lookup(xs: +List<Item>, +id: Nat) -> ItemCell:
  match xs:
    case Nil{}:
      NoItem{}
    case Con{ItemOf{+k, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}, tail}:
      Bool.pick(ItemCell, Nat.is_eq(k, id),
        HasItem{ItemOf{k, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}},
        item_lookup(tail, id))

def item_put(xs: +List<Item>, +id: Nat, +it: Item) -> +List<Item>:
  match xs:
    case Nil{}:
      Con{it, Nil{}}
    case Con{ItemOf{+k, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}, +tail}:
      Bool.pick(+List<Item>, Nat.is_eq(k, id),
        Con{it, tail},
        Con{ItemOf{k, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}, item_put(tail, id, it)})

def item_is_missing(cell: ItemCell) -> Bool:
  match cell:
    case NoItem{}:
      True{}
    case HasItem{_}:
      False{}

def status_running(st: ItemStatus) -> Bool:
  match st:
    case ItRunning{_, _}:
      True{}
    case _:
      False{}

def area_running(xs: +List<Item>, +area: Nat) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{ItemOf{_, a, _, _, _, _, _, _, _, st, _}, tail}:
      Bool.or(Bool.and(Nat.is_eq(a, area), status_running(st)), area_running(tail, area))

def item_idle(st: ItemStatus) -> Bool:
  match st:
    case ItOpen{}:
      True{}
    case ItFinished{_, _}:
      True{}
    case _:
      False{}

def item_closed(st: ItemStatus) -> Bool:
  match st:
    case ItDone{_}:
      True{}
    case ItDropped{reason}:
      Nat.is_lt(0n, reason)
    case _:
      False{}

def can_close_job(xs: +List<Item>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{ItemOf{_, _, _, _, _, _, _, _, _, st, _}, tail}:
      Bool.and(item_closed(st), can_close_job(tail))

def item_after(cell: ItemCell) -> +List<Nat>:
  match cell:
    case NoItem{}:
      Nil{}
    case HasItem{ItemOf{_, _, _, _, _, _, _, _, after, _, _}}:
      after

def item_start_ok(cell: ItemCell, area: Nat, keeper: Nat, plan: Plan) -> Bool:
  match cell plan:
    case HasItem{ItemOf{_, a, k, _, _, _, lim, _, _, ItOpen{}, _}} PlanOf{_, _, PairCost{cash, _}, _, _, _}:
      Bool.and(Nat.is_eq(a, area), Bool.and(Nat.is_eq(k, keeper), Nat.is_le(cash, lim)))
    case _ _:
      False{}

def item_set_running_cell(xs: +List<Item>, +id: Nat, fence: Nat, +now: Nat, cell: ItemCell) -> +List<Item>:
  match cell:
    case HasItem{ItemOf{_, a, k, ver, dep, eff, lim, reqs, after, _, ev}}:
      item_put(xs, id, ItemOf{id, a, k, ver, dep, join(eff, now), lim, reqs, after, ItRunning{fence, now}, ev})
    case NoItem{}:
      xs

def item_set_running(+xs: +List<Item>, +id: Nat, fence: Nat, +now: Nat) -> +List<Item>:
  item_set_running_cell(xs, id, fence, now, item_lookup(xs, id))

# Multi-question board unified into State
type QStatus is Data:
  QMissing{}
  QOpen{item: Nat, qver: Nat, plan: Plan, replaces: Nat}
  QReplaced{by: Nat}
  QSpent{fence: Nat}
  QClosed{reason: Nat}

type QEntry is Data:
  QAt{qid: Nat, status: QStatus}

def q_lookup(xs: +List<QEntry>, +qid: Nat) -> QStatus:
  match xs:
    case Nil{}:
      QMissing{}
    case Con{QAt{k, st}, tail}:
      Bool.pick(QStatus, Nat.is_eq(k, qid), st, q_lookup(tail, qid))

def q_put(xs: +List<QEntry>, +qid: Nat, +st: QStatus) -> +List<QEntry>:
  match xs:
    case Nil{}:
      Con{QAt{qid, st}, Nil{}}
    case Con{QAt{+k, old}, +tail}:
      Bool.pick(+List<QEntry>, Nat.is_eq(k, qid),
        Con{QAt{k, st}, tail},
        Con{QAt{k, old}, q_put(tail, qid, st)})

def q_is_open(st: QStatus) -> Bool:
  match st:
    case QOpen{_, _, _, _}:
      True{}
    case _:
      False{}

def q_is_missing(st: QStatus) -> Bool:
  match st:
    case QMissing{}:
      True{}
    case _:
      False{}

def q_open_count(xs: +List<QEntry>) -> Nat:
  match xs:
    case Nil{}:
      0n
    case Con{QAt{_, st}, tail}:
      Nat.add(Bool.pick(Nat, q_is_open(st), 1n, 0n), q_open_count(tail))

type QFound is Data:
  QNone{}
  QSome{qid: Nat, item: Nat, qver: Nat, plan: Plan}

def q_first_open(xs: +List<QEntry>) -> QFound:
  match xs:
    case Nil{}:
      QNone{}
    case Con{QAt{qid, st}, tail}:
      match st:
        case QOpen{item, qver, plan, _}:
          QSome{qid, item, qver, plan}
        case _:
          q_first_open(tail)

def q_open_other_entry(qid: Nat, st: QStatus, item: Nat, +except_qid: Nat) -> Bool:
  match st:
    case QOpen{it, _, _, _}:
      Bool.and(Nat.is_eq(it, item), Bool.or(Nat.is_eq(except_qid, 0n), Bool.not(Nat.is_eq(qid, except_qid))))
    case _:
      False{}

# True iff some open question other than except_qid is pending for item.
# For Auto/RunQueued (except_qid = 0n), any real open question (qid >= 1n) blocks release.
def has_other_open_q(xs: +List<QEntry>, +item: Nat, +except_qid: Nat) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{QAt{qid, st}, tail}:
      Bool.or(q_open_other_entry(qid, st, item, except_qid), has_other_open_q(tail, item, except_qid))

def spend_q(+board: +List<QEntry>, +qid: Nat, fence: Nat) -> +List<QEntry>:
  Bool.pick(+List<QEntry>, Nat.is_lt(0n, qid), q_put(board, qid, QSpent{fence}), board)

# Checks and freshness (Law 4)
type CheckRec is Data:
  CheckRec{item: Nat, check_id: Nat, passed: Bool, item_ver: Nat, dep_ver: Nat, at: Nat}

type CheckCell is Data:
  NoCheck{}
  HasCheck{rec: CheckRec}

def latest_check(rs: +List<CheckRec>, +item: Nat, +cid: Nat) -> CheckCell:
  match rs:
    case Nil{}:
      NoCheck{}
    case Con{CheckRec{+it, +k, passed, iver, dver, at}, tail}:
      Bool.pick(CheckCell, Bool.and(Nat.is_eq(it, item), Nat.is_eq(k, cid)),
        HasCheck{CheckRec{it, k, passed, iver, dver, at}},
        latest_check(tail, item, cid))

def check_rec_valid(rec: CheckRec, ver: Nat, dep_ver: Nat, last_effect: Nat, disputed: Bool, now: Nat) -> Bool:
  match rec:
    case CheckRec{_, _, passed, iver, dver, +at}:
      Bool.and(Bool.not(disputed),
        Bool.and(passed,
          Bool.and(Nat.is_eq(iver, ver),
            Bool.and(Nat.is_eq(dver, dep_ver),
              Bool.and(Nat.is_lt(last_effect, at), Nat.is_le(at, now))))))

def check_cell_valid(cell: CheckCell, ver: Nat, dep_ver: Nat, last_effect: Nat, disputed: Bool, now: Nat) -> Bool:
  match cell:
    case NoCheck{}:
      False{}
    case HasCheck{rec}:
      check_rec_valid(rec, ver, dep_ver, last_effect, disputed, now)

def check_valid(rs: +List<CheckRec>, +item: Nat, +cid: Nat, ver: Nat, dep_ver: Nat, last_effect: Nat, disputed: Bool, now: Nat) -> Bool:
  check_cell_valid(latest_check(rs, item, cid), ver, dep_ver, last_effect, disputed, now)

def every_check_valid(req: +List<Nat>, +rs: +List<CheckRec>, +item: Nat, +ver: Nat, +dep_ver: Nat, +last_effect: Nat, +disputed: Bool, +now: Nat) -> Bool:
  match req:
    case Nil{}:
      True{}
    case Con{cid, rest}:
      Bool.and(check_valid(rs, item, cid, ver, dep_ver, last_effect, disputed, now),
        every_check_valid(rest, rs, item, ver, dep_ver, last_effect, disputed, now))

def item_done_ok(req: +List<Nat>, +rs: +List<CheckRec>, +item: Nat, +ver: Nat, +dep_ver: Nat, +last_effect: Nat, +disputed: Bool, +now: Nat) -> Bool:
  match req:
    case Nil{}:
      False{}
    case Con{cid, rest}:
      Bool.and(check_valid(rs, item, cid, ver, dep_ver, last_effect, disputed, now),
        every_check_valid(rest, rs, item, ver, dep_ver, last_effect, disputed, now))

# Disputes, queues, proposed vs accepted repair, correction scope (Law 5)
type CorrectionScope is Data:
  OneEdit{edit_id: Nat}
  OneJob{job_id: Nat}
  StandingScope{scope: Nat}

type DisputePhase is Data:
  DispNone{}
  DispOpen{scope: CorrectionScope}
  DispProposed{scope: CorrectionScope, repair_id: Nat, seal: Nat}
  DispAccepted{scope: CorrectionScope, repair_id: Nat}

type DispEntry is Data:
  DispAt{work: Nat, phase: DisputePhase}

def disp_lookup(xs: +List<DispEntry>, +work: Nat) -> DisputePhase:
  match xs:
    case Nil{}:
      DispNone{}
    case Con{DispAt{k, ph}, tail}:
      Bool.pick(DisputePhase, Nat.is_eq(k, work), ph, disp_lookup(tail, work))

def dispute_active(ph: DisputePhase) -> Bool:
  match ph:
    case DispOpen{_}:
      True{}
    case DispProposed{_, _, _}:
      True{}
    case _:
      False{}

def any_disputed(+xs: +List<DispEntry>, queue: +List<Nat>) -> Bool:
  match queue:
    case Nil{}:
      False{}
    case Con{w, rest}:
      Bool.or(dispute_active(disp_lookup(xs, w)), any_disputed(xs, rest))

def work_blocked(+xs: +List<DispEntry>, +work: Nat, after: +List<Nat>) -> Bool:
  Bool.or(dispute_active(disp_lookup(xs, work)), any_disputed(xs, after))

def any_item_disputed(+ds: +List<DispEntry>, items: +List<Item>) -> Bool:
  match items:
    case Nil{}:
      False{}
    case Con{ItemOf{id, _, _, _, _, _, _, _, _, _, _}, tail}:
      Bool.or(dispute_active(disp_lookup(ds, id)), any_item_disputed(ds, tail))

def apply_correction_policy(p: Policy, scope: CorrectionScope) -> Policy:
  match p scope:
    case Guard{h, end, ds, xs, r, z, x} StandingScope{k}:
      Guard{h, end, ds, Con{At{k, 1n}, xs}, r, z, x}
    case Guard{h, end, ds, xs, r, z, x} OneEdit{_}:
      Guard{h, end, ds, xs, r, z, x}
    case Guard{h, end, ds, xs, r, z, x} OneJob{_}:
      Guard{h, end, ds, xs, r, z, x}

# Versioned concurrency (Law 6)
type VersionedRes is Data:
  VRes{ver: Nat, readers: Nat, writing: Bool}

type ResRow is Data:
  ResAt{res_id: Nat, vres: VersionedRes}

type AccessOp is Data:
  ReadBegin{expected: Nat}
  ReadEnd{}
  WriteBegin{expected: Nat}
  WriteCommit{}

type AccessOut is Data:
  AccOut{res: VersionedRes, ok: Bool}

def res_lookup(xs: +List<ResRow>, +id: Nat) -> VersionedRes:
  match xs:
    case Nil{}:
      VRes{0n, 0n, False{}}
    case Con{ResAt{k, r}, tail}:
      Bool.pick(VersionedRes, Nat.is_eq(k, id), r, res_lookup(tail, id))

def res_step(r: VersionedRes, op: AccessOp) -> AccessOut:
  match r op:
    case VRes{+ver, +readers, +writing} ReadBegin{exp}:
      ok = Bool.and(Bool.not(writing), Nat.is_eq(exp, ver))
      Bool.pick(AccessOut, ok,
        AccOut{VRes{ver, 1n+readers, False{}}, True{}},
        AccOut{VRes{ver, readers, writing}, False{}})
    case VRes{+ver, +readers, +writing} ReadEnd{}:
      Bool.pick(AccessOut, Nat.is_lt(0n, readers),
        AccOut{VRes{ver, Nat.sub(readers, 1n), writing}, True{}},
        AccOut{VRes{ver, 0n, writing}, False{}})
    case VRes{+ver, +readers, +writing} WriteBegin{exp}:
      ok = Bool.and(Bool.not(writing), Bool.and(Nat.is_eq(readers, 0n), Nat.is_eq(exp, ver)))
      Bool.pick(AccessOut, ok,
        AccOut{VRes{ver, 0n, True{}}, True{}},
        AccOut{VRes{ver, readers, writing}, False{}})
    case VRes{+ver, readers, +writing} WriteCommit{}:
      Bool.pick(AccessOut, writing,
        AccOut{VRes{1n+ver, 0n, False{}}, True{}},
        AccOut{VRes{ver, readers, False{}}, False{}})

# ===== 5. Attention, fleet, unified State, Input, Decision & step =====
type Attention is Data:
  Window{limit: Nat, span: Nat, edge: Nat, count: Nat, told: +List<Entry>}

type Fleet is Data:
  Watches{ttl: Nat, sequences: +List<Entry>, samples: +List<Entry>}

type State is Data:
  St{
    next: Nat,
    policy: Policy,
    budget: Budget,
    table: Table,
    floors: +List<FloorEntry>,
    screen: ScreenPolicy,
    items: +List<Item>,
    board: +List<QEntry>,
    checks: +List<CheckRec>,
    disputes: +List<DispEntry>,
    res: +List<ResRow>,
    alerts: Attention,
    fleet: Fleet
  }

type Transient is Data:
  Timeout{}
  Disconnect{}
  NoticeDismissed{question: Nat}
  ModelChanged{}
  TurnEnded{}

type Cut is Data:
  Stop{}
  Remove{device: Nat}
  Revoke{}
  Correct{scope: Nat}
  Dispute{item: Nat, scope: CorrectionScope}
  RevokeScreenCap{cap: ScreenCap}
  RevokePreapprove{step_id: Nat}

type Order is Data:
  Resume{}
  Renew{sunset: Nat}
  Enroll{}
  Restore{scope: Nat}
  Grant{scope: Nat, end: Nat, family: Nat}
  GrantOnce{task: Nat, scope: Nat, family: Nat}
  Configure{edit: Edit}
  Quiet{on: Bool, exception: Nat}
  SetOwnerSwitch{cap: ScreenCap, on: Bool}
  GrantScreenCap{cap: ScreenCap, end: Nat}
  PreapproveScreen{step_id: Nat}
  Accept{area: Nat, keeper: Nat, limit: Nat, req_checks: +List<Nat>, after: +List<Nat>}
  AmendNarrow{item: Nat, new_limit: Nat}
  AmendReplace{item: Nat, keeper: Nat, new_limit: Nat, req_checks: +List<Nat>, after: +List<Nat>, evidence: Nat}
  UnblockItem{item: Nat}
  AnswerQ{qid: Nat, item_ver: Nat, seal: Nat}
  BareYes{}
  DismissQ{qid: Nat}
  HandOver{item: Nat, keeper: Nat, items_sig: Nat, objections_sig: Nat, dates_sig: Nat, evidence: Nat}
  ConfirmHandOver{item: Nat, confirmer: Nat, items_sig: Nat, objections_sig: Nat, dates_sig: Nat}
  GiveUp{item: Nat, reason: Nat}
  AcceptRepair{item: Nat, repair_id: Nat, seal: Nat}
  CloseJob{}

type Request is Data:
  Ask{item: Nat, plan: Plan}
  ReplaceQ{old_qid: Nat, plan: Plan}
  Auto{item: Nat, plan: Plan}
  RunQueued{item: Nat, plan: Plan}
  RetryQ{qid: Nat}
  ProposeRepair{item: Nat, repair_id: Nat, seal: Nat}
  Interrupt{scope: Nat, matter: Nat, version: Nat, category: Nat, dest: Nat}
  ResOp{res_id: Nat, op: AccessOp}
  ScreenReq{act: ScreenAction, hold: Hold, current_pic: Nat, origin: Origin, same: Bool, claim_id: Nat, restrict: Bool}

type Record is Data:
  WithdrawQ{qid: Nat, reason: Nat}
  Ended{item: Nat, fence: Nat, at: Nat}
  EffectAt{item: Nat, at: Nat}
  BumpDep{item: Nat}
  AddCheck{item: Nat, check_id: Nat, passed: Bool, item_ver: Nat, dep_ver: Nat, at: Nat}
  MarkDone{item: Nat, fence: Nat, ref: Nat, at: Nat}
  MarkBlocked{item: Nat, missing_power: Nat}

type Input is Data:
  Untrusted{}
  Tick{}
  Notice{ev: Transient}
  Report{host: Nat, seq: Nat, sample: Nat, now: Nat}
  Classify{seal: Nat, floor: Risk}
  PresenceAt{presence: PresenceState}
  ScreenSig{sig: Signal}
  Brake{device: Nat, cut: Cut}
  Owner{device: Nat, rev: Nat, now: Nat, order: Order}
  Propose{rev: Nat, now: Nat, request: Request}
  RecordAt{now: Nat, record: Record}

type LateReason is Data:
  LateMismatch{current_ver: Nat, current_seal: Nat}
  LateReplaced{by: Nat}
  LateSpent{fence: Nat}
  LateClosed{reason: Nat}

type Receipt is Data:
  Taken{item: Nat, area: Nat, keeper: Nat}
  Amended{item: Nat}
  Unblocked{item: Nat}
  Blocked{item: Nat, missing_power: Nat}
  Held{qid: Nat, item: Nat, item_ver: Nat, plan: Plan, replaces: Nat}
  Dismissed{qid: Nat}
  Withdrawn{qid: Nat, reason: Nat}
  TransferOffered{item: Nat, from_keeper: Nat, to_keeper: Nat, items_sig: Nat, objections_sig: Nat, dates_sig: Nat, evidence: Nat}
  Passed{item: Nat, keeper: Nat, evidence: Nat}
  Abandoned{item: Nat, reason: Nat}
  ClosedRun{item: Nat, fence: Nat}
  EffectRecorded{item: Nat, at: Nat}
  DepBumped{item: Nat, dep_ver: Nat}
  DoneWith{item: Nat, fence: Nat, ref: Nat, at: Nat}

type Decision is Data:
  Deny{}
  LateAnswer{qid: Nat, given_ver: Nat, why: LateReason}
  AskWhich{open_count: Nat}
  SameAttempt{fence: Nat, qid: Nat}
  Govern{policy: Policy}
  StopBoth{policy: Policy}
  ResumeActorOnly{policy: Policy}
  ConfigureTo{table: Table}
  FloorSet{seal: Nat, floor: Risk}
  ScreenSet{screen: ScreenPolicy}
  ItemNote{item: Item, receipt: Receipt}
  BoardNote{board: +List<QEntry>, receipt: Receipt}
  CheckAdded{rec: CheckRec}
  DisputeNote{policy: Policy, disputes: +List<DispEntry>}
  ResDone{res_id: Nat, vres: VersionedRes}
  JobClosed{}
  Start{fence: Nat, area: Nat, item: Nat, qid: Nat, keeper: Nat, plan: Plan, began: Nat}
  ScreenStart{fence: Nat, act: ScreenAction, hold: Hold, current_pic: Nat, origin: Origin, same: Bool, claim_id: Nat, restrict: Bool, now: Nat}
  Ring{id: Nat, matter: Nat, version: Nat, edge: Nat, count: Nat, now: Nat}
  NewReport{host: Nat, seq: Nat, sample: Nat}

type Outcome is Data:
  Out{state: State, reply: Decision}

def initial(sunset: Nat, cap: Cost, limit: Nat, span: Nat, ttl: Nat) -> State:
  St{
    1n,
    Guard{True{}, sunset, Con{At{0n, 1n}, Nil{}}, Nil{}, Never{}, True{}, 0n},
    Account{cap, PairCost{0n, 0n}},
    locked(),
    Nil{},
    initial_screen(),
    Nil{},
    Nil{},
    Nil{},
    Nil{},
    Nil{},
    Window{limit, span, 0n, 0n, Nil{}},
    Watches{ttl, Nil{}, Nil{}}
  }

# Read-time freshness check for machines (never cached).
def current(f: Fleet, +host: Nat, +now: Nat) -> Bool:
  match f:
    case Watches{ttl, seqs, times}:
      +at = get(times, host)
      Bool.and(Nat.is_lt(0n, get(seqs, host)),
        Bool.and(Nat.is_le(at, now), Nat.is_lt(now, Nat.add(at, ttl))))

def report(f: Fleet, +host: Nat, +seq: Nat, +at: Nat, now: Nat) -> Decision:
  match f:
    case Watches{_, seqs, times}:
      ok = Bool.and(Nat.is_lt(get(seqs, host), seq),
        Bool.and(Nat.is_le(get(times, host), at), Nat.is_le(at, now)))
      Bool.pick(Decision, ok, NewReport{host, seq, at}, Deny{})

def disturbance(p: Policy, +category: Nat) -> Bool:
  match p:
    case Guard{_, _, _, _, _, quiet, exception}:
      Bool.or(Bool.not(quiet), Bool.and(Nat.is_lt(0n, category), Nat.is_eq(category, exception)))

def ring(a: Attention, n: Nat, +now: Nat, +matter: Nat, +version: Nat) -> Decision:
  match a:
    case Window{limit, +span, +edge, count, told}:
      +fresh = Nat.is_le(edge, now)
      +base = Bool.pick(Nat, fresh, 0n, count)
      until = Bool.pick(Nat, fresh, Nat.add(now, span), edge)
      ok = Bool.and(Nat.is_lt(0n, span),
        Bool.and(Nat.is_lt(base, limit), Nat.is_lt(get(told, matter), version)))
      Bool.pick(Decision, ok, Ring{n, matter, version, until, 1n+base, now}, Deny{})

def present(+p: Policy, now: Nat, +plan: Plan) -> Bool:
  match plan:
    case PlanOf{seal, k, _, _, _, _}:
      Bool.and(active(p, now), Bool.and(open_scope(p, k), Nat.is_lt(0n, seal)))

def answer_q_open(+n: Nat, now: Nat, +qid: Nat, +given_ver: Nat, +shown: Nat, +item: Nat, +qver: Nat, +plan: Plan, cell: ItemCell) -> Decision:
  match plan cell:
    case PlanOf{+seal, _, _, _, _, _} HasItem{ItemOf{_, area, keeper, +cur_ver, _, _, _, _, _, _, _}}:
      ok = Rule.matches(given_ver, qver, cur_ver, shown, seal)
      Bool.pick(Decision, ok,
        Start{n, area, item, qid, keeper, plan, now},
        LateAnswer{qid, given_ver, LateMismatch{cur_ver, seal}})
    case PlanOf{seal, _, _, _, _, _} NoItem{}:
      LateAnswer{qid, given_ver, LateMismatch{0n, seal}}

def answer_q(+n: Nat, now: Nat, items: +List<Item>, +qid: Nat, +given_ver: Nat, shown: Nat, st: QStatus) -> Decision:
  match st:
    case QOpen{+item, qver, plan, _}:
      answer_q_open(n, now, qid, given_ver, shown, item, qver, plan, item_lookup(items, item))
    case QReplaced{by}:
      LateAnswer{qid, given_ver, LateReplaced{by}}
    case QSpent{fence}:
      LateAnswer{qid, given_ver, LateSpent{fence}}
    case QClosed{why}:
      LateAnswer{qid, given_ver, LateClosed{why}}
    case QMissing{}:
      Deny{}

def bare_one(+n: Nat, now: Nat, items: +List<Item>, found: QFound) -> Decision:
  match found:
    case QSome{+qid, +item, +qver, +plan}:
      match plan:
        case PlanOf{+seal, _, _, _, _, _}:
          answer_q_open(n, now, qid, qver, seal, item, qver, plan, item_lookup(items, item))
    case QNone{}:
      Deny{}

def bare_yes(+n: Nat, now: Nat, items: +List<Item>, +board: +List<QEntry>, count: Nat) -> Decision:
  match count:
    case 0n:
      Deny{}
    case 1n:
      bare_one(n, now, items, q_first_open(board))
    case 2n+rest:
      AskWhich{2n+rest}

def ask_on(+n: Nat, +board: +List<QEntry>, +item: Nat, +plan: Plan, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, _, _, +ver, _, _, _, _, _, ItOpen{}, _}}:
      Bool.pick(Decision, Bool.and(Nat.is_lt(0n, n), q_is_missing(q_lookup(board, n))),
        BoardNote{q_put(board, n, QOpen{item, ver, plan, 0n}), Held{n, item, ver, plan, 0n}},
        Deny{})
    case _:
      Deny{}

def replace_q_item(+n: Nat, +board: +List<QEntry>, +old_qid: Nat, +item: Nat, +plan: Plan, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, _, _, +ver, _, _, _, _, _, ItOpen{}, _}}:
      ok = Bool.and(Nat.is_lt(0n, n), Bool.and(Bool.not(Nat.is_eq(n, old_qid)), q_is_missing(q_lookup(board, n))))
      +b1 = q_put(board, old_qid, QReplaced{n})
      +b2 = q_put(b1, n, QOpen{item, ver, plan, old_qid})
      Bool.pick(Decision, ok, BoardNote{b2, Held{n, item, ver, plan, old_qid}}, Deny{})
    case _:
      Deny{}

def replace_q_on(+n: Nat, items: +List<Item>, board: +List<QEntry>, +old_qid: Nat, +plan: Plan, st: QStatus) -> Decision:
  match st:
    case QOpen{+item, _, _, _}:
      replace_q_item(n, board, old_qid, item, plan, item_lookup(items, item))
    case _:
      Deny{}

def automatic_on(+n: Nat, p: Policy, floors: +List<FloorEntry>, +now: Nat, +item: Nat, +plan: Plan, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, _, _, _, _, _, _, ItOpen{}, _}}:
      Bool.pick(Decision, standing(p, floors, item, plan, now),
        Start{n, area, item, 0n, keeper, plan, now}, Deny{})
    case _:
      Deny{}

def retry_on(+qid: Nat, st: QStatus) -> Decision:
  match st:
    case QSpent{fence}:
      SameAttempt{fence, qid}
    case _:
      Deny{}

def amend_narrow_on(+id: Nat, +new_lim: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, +old_lim, reqs, after, st, ev}}:
      Bool.pick(Decision, Nat.is_le(new_lim, old_lim),
        ItemNote{ItemOf{id, area, keeper, ver, dep, eff, new_lim, reqs, after, st, ev}, Amended{id}},
        Deny{})
    case NoItem{}:
      Deny{}

def amend_replace_on(+id: Nat, +keeper: Nat, lim: Nat, reqs: +List<Nat>, after: +List<Nat>, ev: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, _, ver, dep, eff, _, _, _, st, _}}:
      Bool.pick(Decision, Bool.and(Nat.is_lt(0n, keeper), Bool.not(status_running(st))),
        ItemNote{ItemOf{id, area, keeper, 1n+ver, dep, eff, lim, reqs, after, ItOpen{}, ev}, Amended{id}},
        Deny{})
    case NoItem{}:
      Deny{}

def unblock_on(+id: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, lim, reqs, after, ItBlocked{_}, ev}}:
      ItemNote{ItemOf{id, area, keeper, ver, dep, eff, lim, reqs, after, ItOpen{}, ev}, Unblocked{id}}
    case _:
      Deny{}

def pass_on(+id: Nat, +who: Nat, +isig: Nat, +osig: Nat, +dsig: Nat, +ev: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, +old, ver, dep, eff, lim, reqs, after, st, _}}:
      ok = Bool.and(item_idle(st), Bool.and(Nat.is_lt(0n, who), Bool.not(Nat.is_eq(old, who))))
      Bool.pick(Decision, ok,
        ItemNote{ItemOf{id, area, old, ver, dep, eff, lim, reqs, after, ItOffered{who, isig, osig, dsig}, ev},
          TransferOffered{id, old, who, isig, osig, dsig, ev}},
        Deny{})
    case NoItem{}:
      Deny{}

def confirm_pass_on(+id: Nat, +confirmer: Nat, isig: Nat, osig: Nat, dsig: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, _, ver, dep, eff, lim, reqs, after, ItOffered{+to, oi, oo, od}, +ev}}:
      ok = Bool.and(Nat.is_eq(confirmer, to),
        Bool.and(Nat.is_eq(isig, oi), Bool.and(Nat.is_eq(osig, oo), Nat.is_eq(dsig, od))))
      Bool.pick(Decision, ok,
        ItemNote{ItemOf{id, area, to, ver, dep, eff, lim, reqs, after, ItOpen{}, ev}, Passed{id, to, ev}},
        Deny{})
    case _:
      Deny{}

def abandon_on(+id: Nat, +why: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}}:
      ok = Bool.and(item_idle(st), Nat.is_lt(0n, why))
      Bool.pick(Decision, ok,
        ItemNote{ItemOf{id, area, keeper, ver, dep, eff, lim, reqs, after, ItDropped{why}, ev}, Abandoned{id, why}},
        Deny{})
    case NoItem{}:
      Deny{}

def dismiss_q_on(board: +List<QEntry>, +qid: Nat, st: QStatus) -> Decision:
  match st:
    case QOpen{_, _, _, _}:
      BoardNote{q_put(board, qid, QClosed{1n}), Dismissed{qid}}
    case _:
      Deny{}

def withdraw_q_on(board: +List<QEntry>, +qid: Nat, +why: Nat, st: QStatus) -> Decision:
  match st:
    case QOpen{_, _, _, _}:
      Bool.pick(Decision, Nat.is_lt(0n, why),
        BoardNote{q_put(board, qid, QClosed{why}), Withdrawn{qid, why}},
        Deny{})
    case _:
      Deny{}

def ended_on(+id: Nat, f: Nat, +at: Nat, now: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, lim, reqs, after, ItRunning{+fence, began}, ev}}:
      ok = Bool.and(Nat.is_eq(f, fence), Bool.and(Nat.is_le(began, at), Nat.is_le(at, now)))
      Bool.pick(Decision, ok,
        ItemNote{ItemOf{id, area, keeper, ver, dep, join(eff, at), lim, reqs, after, ItFinished{fence, at}, ev},
          ClosedRun{id, fence}},
        Deny{})
    case _:
      Deny{}

def effect_on(+id: Nat, +at: Nat, now: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, lim, reqs, after, st, ev}}:
      Bool.pick(Decision, Nat.is_le(at, now),
        ItemNote{ItemOf{id, area, keeper, ver, dep, join(eff, at), lim, reqs, after, st, ev},
          EffectRecorded{id, at}},
        Deny{})
    case NoItem{}:
      Deny{}

def bump_dep_on(+id: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, +dep, eff, lim, reqs, after, st, ev}}:
      ItemNote{ItemOf{id, area, keeper, ver, 1n+dep, eff, lim, reqs, after, st, ev}, DepBumped{id, 1n+dep}}
    case NoItem{}:
      Deny{}

def mark_done_on(checks: +List<CheckRec>, disputes: +List<DispEntry>, +id: Nat, f: Nat, +ref: Nat, +at: Nat, +now: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, +ver, +dep, +eff, lim, +reqs, after, ItFinished{+fence, ended}, _}}:
      +disp = dispute_active(disp_lookup(disputes, id))
      ok = Bool.and(Nat.is_eq(f, fence),
        Bool.and(Nat.is_lt(0n, ref),
          Bool.and(Nat.is_lt(ended, at),
            Bool.and(Nat.is_le(at, now),
              item_done_ok(reqs, checks, id, ver, dep, eff, disp, now)))))
      Bool.pick(Decision, ok,
        ItemNote{ItemOf{id, area, keeper, ver, dep, eff, lim, reqs, after, ItDone{ver}, ref},
          DoneWith{id, fence, ref, at}},
        Deny{})
    case _:
      Deny{}

def mark_blocked_on(+id: Nat, +mp: Nat, cell: ItemCell) -> Decision:
  match cell:
    case HasItem{ItemOf{_, area, keeper, ver, dep, eff, lim, reqs, after, ItOpen{}, ev}}:
      Bool.pick(Decision, Nat.is_lt(0n, mp),
        ItemNote{ItemOf{id, area, keeper, ver, dep, eff, lim, reqs, after, ItBlocked{mp}, ev},
          Blocked{id, mp}},
        Deny{})
    case _:
      Deny{}

def propose_repair_on(disputes: +List<DispEntry>, +work: Nat, +rid: Nat, +seal: Nat, p: Policy, ph: DisputePhase) -> Decision:
  match ph:
    case DispOpen{scope}:
      Bool.pick(Decision, Bool.and(Nat.is_lt(0n, rid), Nat.is_lt(0n, seal)),
        DisputeNote{p, Con{DispAt{work, DispProposed{scope, rid, seal}}, disputes}},
        Deny{})
    case _:
      Deny{}

def accept_repair_on(disputes: +List<DispEntry>, +work: Nat, rid: Nat, seal: Nat, p: Policy, ph: DisputePhase) -> Decision:
  match ph:
    case DispProposed{scope, +r, rseal}:
      Bool.pick(Decision, Bool.and(Nat.is_eq(rid, r), Nat.is_eq(seal, rseal)),
        DisputeNote{p, Con{DispAt{work, DispAccepted{scope, r}}, disputes}},
        Deny{})
    case _:
      Deny{}

def res_op_on(res_id: Nat, out: AccessOut) -> Decision:
  match out:
    case AccOut{vres, ok}:
      Bool.pick(Decision, ok, ResDone{res_id, vres}, Deny{})

def cut(p: Policy, sp: ScreenPolicy, disputes: +List<DispEntry>, c: Cut) -> Decision:
  match p c:
    case Guard{_, end, ds, xs, r, z, x} Stop{}:
      StopBoth{Guard{True{}, end, ds, xs, r, z, x}}
    case Guard{h, end, ds, xs, r, z, x} Remove{d}:
      Govern{Guard{h, end, Con{At{d, 0n}, ds}, xs, r, z, x}}
    case Guard{h, end, ds, xs, _, z, x} Revoke{}:
      Govern{Guard{h, end, ds, xs, Never{}, z, x}}
    case Guard{h, end, ds, xs, r, z, x} Correct{k}:
      Govern{Guard{h, end, ds, Con{At{k, 1n}, xs}, r, z, x}}
    case Guard{h, end, ds, xs, r, z, x} Dispute{item, +scope}:
      DisputeNote{apply_correction_policy(Guard{h, end, ds, xs, r, z, x}, scope),
        Con{DispAt{item, DispOpen{scope}}, disputes}}
    case Guard{_, _, _, _, _, _, _} RevokeScreenCap{cap}:
      ScreenSet{screen_set_actor_cap(sp, cap, 0n)}
    case Guard{_, _, _, _, _, _, _} RevokePreapprove{sid}:
      ScreenSet{screen_set_preapprove(sp, sid, 0n)}

def order(+s: State, +now: Nat, cmd: Order) -> Decision:
  match s:
    case St{+n, +p, _, t, _, sp, items, board, _, disputes, _, _, _}:
      match p:
        case Guard{h, end, ds, xs, r, z, x}:
          match cmd:
            case Resume{}:
              ResumeActorOnly{Guard{False{}, end, ds, xs, r, z, x}}
            case Renew{new_end}:
              Govern{Guard{h, new_end, ds, xs, r, z, x}}
            case Enroll{}:
              Govern{Guard{h, end, Con{At{n, 1n}, ds}, xs, r, z, x}}
            case Restore{k}:
              Govern{Guard{h, end, ds, Con{At{k, 0n}, xs}, r, z, x}}
            case Grant{+k, +term, family}:
              Bool.pick(Decision, Bool.and(active(p, now), Bool.and(open_scope(p, k), Nat.is_lt(now, term))),
                Govern{Guard{h, end, ds, xs, Permit{k, term, family}, z, x}}, Deny{})
            case GrantOnce{+task, +k, family}:
              Bool.pick(Decision, Bool.and(active(p, now), Bool.and(Nat.is_lt(0n, task), open_scope(p, k))),
                Govern{Guard{h, end, ds, xs, OneShot{task, k, family}, z, x}}, Deny{})
            case Configure{e}:
              ConfigureTo{edit(t, e)}
            case Quiet{on, exception}:
              Govern{Guard{h, end, ds, xs, r, on, exception}}
            case SetOwnerSwitch{cap, on}:
              ScreenSet{screen_set_owner_sw(sp, cap, on)}
            case GrantScreenCap{cap, +cap_end}:
              Bool.pick(Decision, Bool.and(active(p, now), Nat.is_lt(now, cap_end)),
                ScreenSet{screen_set_actor_cap(sp, cap, cap_end)},
                Deny{})
            case PreapproveScreen{+sid}:
              Bool.pick(Decision, Bool.and(active(p, now), Nat.is_lt(0n, sid)),
                ScreenSet{screen_set_preapprove(sp, sid, 1n)},
                Deny{})
            case Accept{+a, +who, lim, reqs, after}:
              Bool.pick(Decision, Bool.and(active(p, now), Bool.and(Nat.is_lt(0n, who), item_is_missing(item_lookup(items, n)))),
                ItemNote{ItemOf{n, a, who, 0n, 0n, 0n, lim, reqs, after, ItOpen{}, 0n}, Taken{n, a, who}},
                Deny{})
            case AmendNarrow{+id, new_lim}:
              amend_narrow_on(id, new_lim, item_lookup(items, id))
            case AmendReplace{+id, who, new_lim, reqs, after, ev}:
              amend_replace_on(id, who, new_lim, reqs, after, ev, item_lookup(items, id))
            case UnblockItem{+id}:
              unblock_on(id, item_lookup(items, id))
            case AnswerQ{+qid, +item_ver, seal}:
              answer_q(n, now, items, qid, item_ver, seal, q_lookup(board, qid))
            case BareYes{}:
              bare_yes(n, now, items, board, q_open_count(board))
            case DismissQ{+qid}:
              dismiss_q_on(board, qid, q_lookup(board, qid))
            case HandOver{+id, who, isig, osig, dsig, ev}:
              pass_on(id, who, isig, osig, dsig, ev, item_lookup(items, id))
            case ConfirmHandOver{+id, conf, isig, osig, dsig}:
              confirm_pass_on(id, conf, isig, osig, dsig, item_lookup(items, id))
            case GiveUp{+id, why}:
              abandon_on(id, why, item_lookup(items, id))
            case AcceptRepair{+w, rid, seal}:
              accept_repair_on(disputes, w, rid, seal, p, disp_lookup(disputes, w))
            case CloseJob{}:
              ok = Bool.and(can_close_job(items), Bool.not(any_item_disputed(disputes, items)))
              Bool.pick(Decision, ok, JobClosed{}, Deny{})

def request(+s: State, +now: Nat, req: Request) -> Decision:
  match s req:
    case St{n, p, _, _, _, _, items, board, _, _, _, _, _} Ask{+id, +plan}:
      Bool.pick(Decision, present(p, now, plan), ask_on(n, board, id, plan, item_lookup(items, id)), Deny{})
    case St{n, p, _, _, _, _, items, board, _, _, _, _, _} ReplaceQ{+old_qid, +plan}:
      Bool.pick(Decision, present(p, now, plan),
        replace_q_on(n, items, board, old_qid, plan, q_lookup(board, old_qid)), Deny{})
    case St{n, p, _, _, floors, _, items, _, _, _, _, _, _} Auto{+id, plan}:
      automatic_on(n, p, floors, now, id, plan, item_lookup(items, id))
    case St{n, p, _, _, floors, _, items, _, _, _, _, _, _} RunQueued{+id, plan}:
      automatic_on(n, p, floors, now, id, plan, item_lookup(items, id))
    case St{_, _, _, _, _, _, _, board, _, _, _, _, _} RetryQ{+qid}:
      retry_on(qid, q_lookup(board, qid))
    case St{_, p, _, _, _, _, _, _, _, disputes, _, _, _} ProposeRepair{+w, rid, seal}:
      propose_repair_on(disputes, w, rid, seal, p, disp_lookup(disputes, w))
    case St{n, p, _, t, _, _, _, _, _, _, _, alerts, _} Interrupt{k, m, v, cat, dest}:
      ok = Bool.and(open_scope(p, k), Bool.and(disturbance(p, cat), channel_ok(t, dest)))
      Bool.pick(Decision, ok, ring(alerts, n, now, m, v), Deny{})
    case St{_, p, _, _, _, _, _, _, _, _, res, _, _} ResOp{+rid, op}:
      Bool.pick(Decision, active(p, now), res_op_on(rid, res_step(res_lookup(res, rid), op)), Deny{})
    case St{n, _, _, _, _, _, _, _, _, _, _, _, _} ScreenReq{act, hold, cur, origin, same, cid, restrict}:
      ScreenStart{n, act, hold, cur, origin, same, cid, restrict, now}

def record(+s: State, +now: Nat, rec: Record) -> Decision:
  match s rec:
    case St{_, _, _, _, _, _, _, board, _, _, _, _, _} WithdrawQ{+qid, why}:
      withdraw_q_on(board, qid, why, q_lookup(board, qid))
    case St{_, _, _, _, _, _, items, _, _, _, _, _, _} Ended{+id, f, at}:
      ended_on(id, f, at, now, item_lookup(items, id))
    case St{_, _, _, _, _, _, items, _, _, _, _, _, _} EffectAt{+id, at}:
      effect_on(id, at, now, item_lookup(items, id))
    case St{_, _, _, _, _, _, items, _, _, _, _, _, _} BumpDep{+id}:
      bump_dep_on(id, item_lookup(items, id))
    case St{_, _, _, _, _, _, _, _, _, _, _, _, _} AddCheck{it, +cid, passed, iver, dver, +at}:
      Bool.pick(Decision, Bool.and(Nat.is_lt(0n, cid), Nat.is_le(at, now)),
        CheckAdded{CheckRec{it, cid, passed, iver, dver, at}}, Deny{})
    case St{_, _, _, _, _, _, items, _, checks, disputes, _, _, _} MarkDone{+id, f, ref, at}:
      mark_done_on(checks, disputes, id, f, ref, at, now, item_lookup(items, id))
    case St{_, _, _, _, _, _, items, _, _, _, _, _, _} MarkBlocked{+id, mp}:
      mark_blocked_on(id, mp, item_lookup(items, id))

def owner_needs_rev(cmd: Order) -> Bool:
  match cmd:
    case AnswerQ{_, _, _}:
      False{}
    case _:
      True{}

def screen_signal(p: Policy, sp: ScreenPolicy, sig: Signal) -> Decision:
  match p sig:
    case Guard{_, end, ds, xs, r, z, x} StopThere{}:
      StopBoth{Guard{True{}, end, ds, xs, r, z, x}}
    case Guard{_, _, _, _, _, _, _} ResumeScreen{}:
      ScreenSet{screen_resume_screen(sp)}

def judge(+s: State, e: Input) -> Decision:
  match s:
    case St{+n, p, _, _, _, sp, _, _, _, disputes, _, _, f}:
      match e:
        case Untrusted{}:
          Deny{}
        case Tick{}:
          Deny{}
        case Notice{_}:
          Deny{}
        case Report{host, seq, sample, now}:
          report(f, host, seq, sample, now)
        case Classify{+seal, floor}:
          Bool.pick(Decision, Nat.is_lt(0n, seal), FloorSet{seal, floor}, Deny{})
        case PresenceAt{pr}:
          ScreenSet{screen_set_presence(sp, pr)}
        case ScreenSig{sig}:
          screen_signal(p, sp, sig)
        case Brake{dev, c}:
          Bool.pick(Decision, member(p, dev), cut(p, sp, disputes, c), Deny{})
        case Owner{dev, rev, now, +cmd}:
          rev_ok = Bool.or(Bool.not(owner_needs_rev(cmd)), Nat.is_eq(rev, n))
          Bool.pick(Decision, Bool.and(member(p, dev), rev_ok), order(s, now, cmd), Deny{})
        case Propose{rev, now, req}:
          Bool.pick(Decision, Nat.is_eq(rev, n), request(s, now, req), Deny{})
        case RecordAt{now, r}:
          record(s, now, r)

def told(a: Attention, matter: Nat, ver: Nat, edge: Nat, count: Nat) -> Attention:
  match a:
    case Window{limit, span, _, _, history}:
      Window{limit, span, edge, count, Con{At{matter, ver}, history}}

def observed(f: Fleet, +host: Nat, seq: Nat, at: Nat) -> Fleet:
  match f:
    case Watches{ttl, seqs, times}:
      Watches{ttl, Con{At{host, seq}, seqs}, Con{At{host, at}, times}}

def item_id_of(it: Item) -> Nat:
  match it:
    case ItemOf{id, _, _, _, _, _, _, _, _, _, _}:
      id

def advance(+s: State, d: Decision) -> State:
  match s:
    case St{n, p, b, t, fls, sp, items, board, checks, disputes, res, a, f}:
      match d:
        case Deny{}:
          s
        case LateAnswer{_, _, _}:
          s
        case AskWhich{_}:
          s
        case SameAttempt{_, _}:
          s
        case Govern{policy}:
          St{1n+n, policy, b, t, fls, sp, items, board, checks, disputes, res, a, f}
        case StopBoth{policy}:
          St{1n+n, policy, b, t, fls, screen_latch_stop(sp), items, board, checks, disputes, res, a, f}
        case ResumeActorOnly{policy}:
          St{1n+n, policy, b, t, fls, screen_resume_actor(sp), items, board, checks, disputes, res, a, f}
        case ConfigureTo{table}:
          St{1n+n, p, b, table, fls, sp, items, board, checks, disputes, res, a, f}
        case FloorSet{+seal, floor}:
          joined = risk_join_cell(floor_lookup(fls, seal), floor)
          St{1n+n, p, b, t, Con{FloorAt{seal, joined}, fls}, sp, items, board, checks, disputes, res, a, f}
        case ScreenSet{new_sp}:
          St{1n+n, p, b, t, fls, new_sp, items, board, checks, disputes, res, a, f}
        case ItemNote{+it, _}:
          St{1n+n, p, b, t, fls, sp, item_put(items, item_id_of(it), it), board, checks, disputes, res, a, f}
        case BoardNote{new_board, _}:
          St{1n+n, p, b, t, fls, sp, items, new_board, checks, disputes, res, a, f}
        case CheckAdded{rec}:
          St{1n+n, p, b, t, fls, sp, items, board, Con{rec, checks}, disputes, res, a, f}
        case DisputeNote{policy, new_disps}:
          St{1n+n, policy, b, t, fls, sp, items, board, checks, new_disps, res, a, f}
        case ResDone{rid, vres}:
          St{1n+n, p, b, t, fls, sp, items, board, checks, disputes, Con{ResAt{rid, vres}, res}, a, f}
        case JobClosed{}:
          St{1n+n, p, b, t, fls, sp, items, board, checks, disputes, res, a, f}
        case Start{+fence, _, +item, qid, _, plan, +now}:
          St{1n+n, spend_rule(p, item), debit(b, plan), t, fls, sp,
            item_set_running(items, item, fence, now), spend_q(board, qid, fence),
            checks, disputes, res, a, f}
        case ScreenStart{_, _, _, _, _, _, cid, _, _}:
          St{1n+n, p, b, t, fls, screen_spend_claim(sp, cid), items, board, checks, disputes, res, a, f}
        case Ring{_, matter, ver, edge, count, _}:
          St{1n+n, p, b, t, fls, sp, items, board, checks, disputes, res, told(a, matter, ver, edge, count), f}
        case NewReport{+host, seq, at}:
          St{n, p, b, t, fls, sp, items, board, checks, disputes, res, a, observed(f, host, seq, at)}

# Single final release gate: EVERY Start, ScreenStart and Ring passes here.
def gate(+s: State, d: Decision) -> Bool:
  match s d:
    case St{n, p, b, t, fls, _, items, board, _, disputes, _, _, _} Start{fence, +area, +item, +qid, keeper, +plan, +now}:
      match plan:
        case PlanOf{+seal, scope, _, dl, _, path}:
          +cell = item_lookup(items, item)
          q_ok = Bool.or(Nat.is_eq(qid, 0n), q_is_open(q_lookup(board, qid)))
          Bool.and(active(p, now),
            Bool.and(open_scope(p, scope),
              Bool.and(Nat.is_eq(fence, n),
                Bool.and(Nat.is_lt(0n, seal),
                  Bool.and(has_floor(fls, seal),
                    Bool.and(Nat.is_lt(now, dl),
                      Bool.and(allowed(t, path),
                        Bool.and(solvent(debit(b, plan)),
                          Bool.and(Bool.not(area_running(items, area)),
                            Bool.and(item_start_ok(cell, area, keeper, plan),
                              Bool.and(q_ok,
                                Bool.and(Bool.not(has_other_open_q(board, item, qid)),
                                  Bool.not(work_blocked(disputes, item, item_after(cell)))))))))))))))
    case St{n, p, _, _, _, sp, _, _, _, _, _, _, _} ScreenStart{fence, act, hold, cur, origin, same, cid, restrict, now}:
      Bool.and(Nat.is_eq(fence, n), screen_gate(p, sp, act, hold, cur, origin, same, cid, restrict, now))
    case St{_, p, _, _, _, _, _, _, _, _, _, _, _} Ring{_, _, _, _, _, now}:
      active(p, now)
    case _ _:
      True{}

def commit(+s: State, +candidate: Decision) -> Outcome:
  +d = Bool.pick(Decision, gate(s, candidate), candidate, Deny{})
  Out{advance(s, d), d}

def step(+s: State, e: Input) -> Outcome:
  commit(s, judge(s, e))
