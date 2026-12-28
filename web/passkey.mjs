// SPDX-License-Identifier: CC0-1.0
// WebAuthn (ES256 only) and the OpenSSH form of its signatures, checked by `ssh-keygen -Y verify`.
import { createHash, createPublicKey, verify } from 'node:crypto';

const SK = 'sk-ecdsa-sha2-nistp256@openssh.com';
const WEBAUTHN_SK = `webauthn-${SK}`;
const NAMESPACE = 'kanban';
const HASH = 'sha512';
const B64URL = /^[A-Za-z0-9_-]+$/;
const P256_P = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffffn;
const P256_B = 0x5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604bn;

const sha = (algorithm, data) => createHash(algorithm).update(data).digest();
const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b; };
const str = (value) => { const b = Buffer.from(value); return Buffer.concat([u32(b.length), b]); };
export const b64url = (bytes) => Buffer.from(bytes).toString('base64url');
export function unb64url(text) {
  if (typeof text !== 'string' || !text || !B64URL.test(text)) throw new Error('malformed base64url');
  return Buffer.from(text, 'base64url');
}

function validP256Point(xBuf, yBuf) {
  if (xBuf.length !== 32 || yBuf.length !== 32) return false;
  const x = BigInt(`0x${xBuf.toString('hex')}`);
  const y = BigInt(`0x${yBuf.toString('hex')}`);
  if (x >= P256_P || y >= P256_P) return false;
  const lhs = (y * y) % P256_P;
  const rhs = ((((x * x) % P256_P) * x) % P256_P - 3n * x + P256_B) % P256_P;
  return lhs === (rhs < 0n ? rhs + P256_P : rhs);
}

function mpint(bytes) {
  let at = 0;
  while (at < bytes.length - 1 && bytes[at] === 0) at++;
  const body = bytes.subarray(at);
  return str(body[0] & 0x80 ? Buffer.concat([Buffer.of(0), body]) : body);
}

function derInts(der) {
  const need = (ok) => { if (!ok) throw new Error('malformed signature'); };
  need(der.length >= 8 && der[0] === 0x30 && der[1] === der.length - 2);
  const out = [];
  for (let at = 2; at < der.length;) {
    need(der[at] === 0x02 && at + 1 < der.length);
    const len = der[at + 1], end = at + 2 + len;
    need(len > 0 && end <= der.length);
    out.push(der.subarray(at + 2, end));
    at = end;
  }
  need(out.length === 2);
  return out;
}

export function readAuthData(data) {
  if (!Buffer.isBuffer(data) || data.length < 37) throw new Error('short authenticator data');
  return { rpHash: data.subarray(0, 32), flags: data[32], counter: data.readUInt32BE(33), rest: data.subarray(37) };
}

/** The credential id and the uncompressed P-256 point of a new passkey. */
export function readRegistration({ authData, clientData, rpId, origin, challenge }) {
  const { rpHash, flags, rest } = readAuthData(authData);
  checkClient(clientData, 'webauthn.create', origin, challenge);
  if (!rpHash.equals(sha('sha256', rpId))) throw new Error('passkey for another site');
  if ((flags & 0x45) !== 0x45) throw new Error('user was not verified');
  if (rest.length < 18) throw new Error('short attested credential data');
  const idLength = rest.readUInt16BE(16);
  if (idLength === 0 || rest.length < 18 + idLength + 77) throw new Error('short credential key');
  const id = rest.subarray(18, 18 + idLength), key = rest.subarray(18 + idLength);
  const [head, middle] = [Buffer.from('a5010203262001215820', 'hex'), Buffer.from('225820', 'hex')];
  if (!key.subarray(0, 10).equals(head) || !key.subarray(42, 45).equals(middle) || key.length < 77) {
    throw new Error('not an ES256 passkey');
  }
  const x = key.subarray(10, 42), y = key.subarray(45, 77);
  if (!validP256Point(x, y)) throw new Error('invalid P-256 public key');
  try {
    createPublicKey({ format: 'jwk', key: { kty: 'EC', crv: 'P-256', x: b64url(x), y: b64url(y) } });
  } catch {
    throw new Error('invalid P-256 public key');
  }
  return { id: b64url(id), point: b64url(Buffer.concat([Buffer.of(4), x, y])) };
}

export function checkClient(clientData, type, origin, challenge) {
  const client = JSON.parse(clientData.toString('utf8'));
  if (!client || typeof client !== 'object') throw new Error('malformed client data');
  if (client.type !== type) throw new Error('wrong kind of passkey answer');
  if (client.origin !== origin || client.crossOrigin === true) throw new Error('answer from another page');
  if (typeof challenge !== 'string' || !challenge || client.challenge !== challenge) {
    throw new Error('answer to another question');
  }
}

/** What the browser signed, checked against the stored key. Flags are decided by the proved gate. */
export function signatureHolds({ point, rpId, authData, clientData, signature }) {
  const raw = unb64url(point);
  if (raw.length !== 65 || raw[0] !== 4) return false;
  const key = createPublicKey({
    format: 'jwk',
    key: { kty: 'EC', crv: 'P-256', x: b64url(raw.subarray(1, 33)), y: b64url(raw.subarray(33)) },
  });
  return readAuthData(authData).rpHash.equals(sha('sha256', rpId))
    && verify('sha256', Buffer.concat([authData, sha('sha256', clientData)]), key, signature);
}

const publicBlob = (point, rpId) => Buffer.concat([str(SK), str('nistp256'), str(unb64url(point)), str(rpId)]);

/** The bytes ssh-keygen expects to be signed for this text; the passkey signs them as its challenge. */
export const challengeFor = (text) => b64url(Buffer.concat([
  Buffer.from('SSHSIG'), str(NAMESPACE), str(''), str(HASH), str(sha(HASH, text)),
]));

export const signerLine = (who, point, rpId) =>
  `${who} namespaces="${NAMESPACE}" ${SK} ${publicBlob(point, rpId).toString('base64')}\n`;

export function toSshSignature({ point, rpId, origin, authData, clientData, signature }) {
  const { flags, counter, rest } = readAuthData(authData), [r, s] = derInts(signature);
  const inner = Buffer.concat([
    str(WEBAUTHN_SK), str(Buffer.concat([mpint(r), mpint(s)])),
    Buffer.of(flags), u32(counter), str(origin), str(clientData), str(rest),
  ]);
  const blob = Buffer.concat([
    Buffer.from('SSHSIG'), u32(1), str(publicBlob(point, rpId)), str(NAMESPACE), str(''), str(HASH), str(inner),
  ]);
  const lines = blob.toString('base64').match(/.{1,70}/g).join('\n');
  return `-----BEGIN SSH SIGNATURE-----\n${lines}\n-----END SSH SIGNATURE-----\n`;
}
