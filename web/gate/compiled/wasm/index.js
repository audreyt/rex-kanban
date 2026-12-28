// SPDX-License-Identifier: CC0-1.0
// Written by bend2rattle; do not edit.
import { connect, load } from "./host.js";
import { connectBatch } from "./batch.js";

const b2r_compiled = await load(new URL("./index.wasm", import.meta.url));
const define = connect(b2r_compiled, [
  {"name":"InviteMask","chain":false,"ctors":[{"tag":"InvMask","link":false,"fields":[["login_open","Bool"],["approve_open","Bool"]]}]},
  {"name":"Role","chain":false,"ctors":[{"tag":"RoleLogin","link":false,"fields":[]},{"tag":"RoleApprove","link":false,"fields":[]}]},
  {"name":"Entries","chain":true,"ctors":[{"tag":"Empty","link":false,"fields":[]},{"tag":"Entry","link":true,"fields":[["id","Nat"],["board","Nat"],["purpose","Nat"],["nonce","Nat"],["born","Nat"],["tail",2]]}]},
  {"name":"Pool","chain":false,"ctors":[{"tag":"PoolOf","link":false,"fields":[["next_id","Nat"],["entries",2]]}]},
  {"name":"Slot","chain":false,"ctors":[{"tag":"Unissued","link":false,"fields":[]},{"tag":"Live","link":false,"fields":[["board","Nat"],["purpose","Nat"],["nonce","Nat"],["born","Nat"]]}]},
  {"name":"TakeResult","chain":false,"ctors":[{"tag":"Took","link":false,"fields":[["ok","Bool"],["pool",3]]}]},
  {"name":"DualPool","chain":false,"ctors":[{"tag":"Dual","link":false,"fields":[["strangers",3],["owners",3]]}]},
]);

const functions = {
  ["le"]: {"name":"le","call":0,"arity":2,"params":["Nat","Nat"],"answer":"Bool","scalar":true},
  ["lt"]: {"name":"lt","call":1,"arity":2,"params":["Nat","Nat"],"answer":"Bool","scalar":true},
  ["in_time"]: {"name":"in_time","call":2,"arity":3,"params":["Nat","Nat","Nat"],"answer":"Bool","scalar":true},
  ["expired"]: {"name":"expired","call":3,"arity":3,"params":["Nat","Nat","Nat"],"answer":"Bool","scalar":true},
  ["admit"]: {"name":"admit","call":4,"arity":6,"params":["Nat","Nat","Nat","Nat","Nat","Bool"],"answer":"Bool","scalar":true},
  ["role_open"]: {"name":"role_open","call":5,"arity":2,"params":[0,1],"answer":"Bool"},
  ["spend_role"]: {"name":"spend_role","call":6,"arity":2,"params":[0,1],"answer":0},
  ["invite_ok"]: {"name":"invite_ok","call":7,"arity":5,"params":["Nat","Nat","Nat",0,1],"answer":"Bool"},
  ["may_sign_answer"]: {"name":"may_sign_answer","call":8,"arity":4,"params":["Bool","Nat","Nat","Nat"],"answer":"Bool","scalar":true},
  ["empty_pool"]: {"name":"empty_pool","call":9,"arity":0,"params":[],"answer":3},
  ["pool_next"]: {"name":"pool_next","call":10,"arity":1,"params":[3],"answer":"Nat"},
  ["pool_entries"]: {"name":"pool_entries","call":11,"arity":1,"params":[3],"answer":2},
  ["entries_len"]: {"name":"entries_len","call":12,"arity":1,"params":[2],"answer":"Nat"},
  ["lookup"]: {"name":"lookup","call":13,"arity":2,"params":[2,"Nat"],"answer":4},
  ["all_below"]: {"name":"all_below","call":14,"arity":2,"params":[2,"Nat"],"answer":"Bool"},
  ["pool_valid"]: {"name":"pool_valid","call":15,"arity":1,"params":[3],"answer":"Bool"},
  ["prune_cons"]: {"name":"prune_cons","call":16,"arity":7,"params":["Bool","Nat","Nat","Nat","Nat","Nat",2],"answer":2},
  ["prune"]: {"name":"prune","call":17,"arity":3,"params":[2,"Nat","Nat"],"answer":2},
  ["trim"]: {"name":"trim","call":18,"arity":2,"params":[2,"Nat"],"answer":2},
  ["remove_cons"]: {"name":"remove_cons","call":19,"arity":7,"params":["Bool","Nat","Nat","Nat","Nat","Nat",2],"answer":2},
  ["remove_id"]: {"name":"remove_id","call":20,"arity":2,"params":[2,"Nat"],"answer":2},
  ["mint_entries"]: {"name":"mint_entries","call":21,"arity":8,"params":[2,"Nat","Nat","Nat","Nat","Nat","Nat","Nat"],"answer":2},
  ["mint_pool"]: {"name":"mint_pool","call":22,"arity":7,"params":[3,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":3},
  ["prune_pool"]: {"name":"prune_pool","call":23,"arity":3,"params":[3,"Nat","Nat"],"answer":3},
  ["restart_pool"]: {"name":"restart_pool","call":24,"arity":1,"params":[3],"answer":3},
  ["accepts"]: {"name":"accepts","call":25,"arity":6,"params":[4,"Nat","Nat","Nat","Nat","Nat"],"answer":"Bool"},
  ["finish_take"]: {"name":"finish_take","call":26,"arity":6,"params":["Bool","Nat",2,"Nat","Nat","Nat"],"answer":5},
  ["take_pool"]: {"name":"take_pool","call":27,"arity":7,"params":[3,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":5},
  ["pool_of_take"]: {"name":"pool_of_take","call":28,"arity":1,"params":[5],"answer":3},
  ["accepted_of_take"]: {"name":"accepted_of_take","call":29,"arity":1,"params":[5],"answer":"Bool"},
  ["empty_dual"]: {"name":"empty_dual","call":30,"arity":0,"params":[],"answer":6},
  ["strangers_of"]: {"name":"strangers_of","call":31,"arity":1,"params":[6],"answer":3},
  ["owners_of"]: {"name":"owners_of","call":32,"arity":1,"params":[6],"answer":3},
  ["mint_stranger"]: {"name":"mint_stranger","call":33,"arity":7,"params":[6,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":6},
  ["mint_owner"]: {"name":"mint_owner","call":34,"arity":7,"params":[6,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":6},
  ["take_stranger_pool"]: {"name":"take_stranger_pool","call":35,"arity":7,"params":[6,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":6},
  ["take_owner_pool"]: {"name":"take_owner_pool","call":36,"arity":7,"params":[6,"Nat","Nat","Nat","Nat","Nat","Nat"],"answer":6},
  ["restart_dual"]: {"name":"restart_dual","call":37,"arity":1,"params":[6],"answer":6},
  ["bit"]: {"name":"bit","call":38,"arity":2,"params":["Nat","Nat"],"answer":"Bool","scalar":true},
  ["flags_ok"]: {"name":"flags_ok","call":39,"arity":1,"params":["Nat"],"answer":"Bool","scalar":true},
  ["ext_ok"]: {"name":"ext_ok","call":40,"arity":2,"params":["Nat","Bool"],"answer":"Bool","scalar":true},
  ["webauthn_flags_valid"]: {"name":"webauthn_flags_valid","call":41,"arity":2,"params":["Nat","Bool"],"answer":"Bool","scalar":true},
};
const all = (wait, forceWire) => Object.fromEntries(Object.entries(functions).map(([name, f]) => [name, define(f, wait, forceWire)]));

export default all();
export const stock = all(undefined, true);
export const batch = connectBatch(b2r_compiled, [{"name":"le","call":0,"params":["Nat","Nat"],"answer":"Bool"},{"name":"lt","call":1,"params":["Nat","Nat"],"answer":"Bool"},{"name":"in_time","call":2,"params":["Nat","Nat","Nat"],"answer":"Bool"},{"name":"expired","call":3,"params":["Nat","Nat","Nat"],"answer":"Bool"},{"name":"admit","call":4,"params":["Nat","Nat","Nat","Nat","Nat","Bool"],"answer":"Bool"},{"name":"may_sign_answer","call":8,"params":["Bool","Nat","Nat","Nat"],"answer":"Bool"},{"name":"bit","call":38,"params":["Nat","Nat"],"answer":"Bool"},{"name":"flags_ok","call":39,"params":["Nat"],"answer":"Bool"},{"name":"ext_ok","call":40,"params":["Nat","Bool"],"answer":"Bool"},{"name":"webauthn_flags_valid","call":41,"params":["Nat","Bool"],"answer":"Bool"}]);
