// Web Push: yukni shifrlash (RFC 8291, aes128gcm) va imzo (RFC 8292, VAPID). Faqat WebCrypto — Deno'da ham, Node'da (sinov) ham ishlaydi.
const te = new TextEncoder(), S = crypto.subtle, P = { name: "ECDH", namedCurve: "P-256" };
export const b64 = (u) => btoa(String.fromCharCode(...new Uint8Array(u))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
export const ub64 = (s) => Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const qosh = (...a) => { const r = new Uint8Array(a.reduce((n, x) => n + x.length, 0)); let i = 0; for (const x of a) { r.set(x, i); i += x.length; } return r; };
async function hkdf(tuz, asos, info, n) {
  const k = await S.importKey("raw", asos, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(await S.deriveBits({ name: "HKDF", hash: "SHA-256", salt: tuz, info }, k, n * 8));
}
const jwk = (ochiq, d) => { const o = ub64(ochiq); return { kty: "EC", crv: "P-256", x: b64(o.slice(1, 33)), y: b64(o.slice(33, 65)), ...(d ? { d } : {}) }; };

export async function kalitYarat() {
  const k = await S.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  return { ochiq: b64(await S.exportKey("raw", k.publicKey)), maxfiy: (await S.exportKey("jwk", k.privateKey)).d };
}

// sinov: { juft, tuz } — RFC 8291 dagi namuna bilan solishtirish uchun
export async function shifrla(matn, p256dh, auth, sinov) {
  const ular = ub64(p256dh), tuz = sinov ? sinov.tuz : crypto.getRandomValues(new Uint8Array(16));
  const juft = sinov ? sinov.juft : await S.generateKey(P, true, ["deriveBits"]);
  const biz = new Uint8Array(await S.exportKey("raw", juft.publicKey));
  const umumiy = new Uint8Array(await S.deriveBits({ name: "ECDH", public: await S.importKey("raw", ular, P, false, []) }, juft.privateKey, 256));
  const asos = await hkdf(ub64(auth), umumiy, qosh(te.encode("WebPush: info\0"), ular, biz), 32);
  const kalit = await S.importKey("raw", await hkdf(tuz, asos, te.encode("Content-Encoding: aes128gcm\0"), 16), "AES-GCM", false, ["encrypt"]);
  const iv = await hkdf(tuz, asos, te.encode("Content-Encoding: nonce\0"), 12);
  const yopiq = new Uint8Array(await S.encrypt({ name: "AES-GCM", iv }, kalit, qosh(te.encode(matn), new Uint8Array([2]))));
  return qosh(tuz, new Uint8Array([0, 0, 16, 0, 65]), biz, yopiq);
}

export async function imzo(endpoint, { ochiq, maxfiy, egasi }) {
  const j = (o) => b64(te.encode(JSON.stringify(o)));
  const t = j({ typ: "JWT", alg: "ES256" }) + "." + j({ aud: new URL(endpoint).origin, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: egasi });
  const k = await S.importKey("jwk", jwk(ochiq, maxfiy), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  return `vapid t=${t}.${b64(await S.sign({ name: "ECDSA", hash: "SHA-256" }, k, te.encode(t)))}, k=${ochiq}`;
}

export async function yuborish(x, matn, kalit) {
  const r = await fetch(x.endpoint, {
    method: "POST", redirect: "error", signal: AbortSignal.timeout(10000),
    headers: { Authorization: await imzo(x.endpoint, kalit), "Content-Encoding": "aes128gcm", "Content-Type": "application/octet-stream", TTL: String(x.ttl), Urgency: x.shosh ? "high" : "normal", Topic: x.teg },
    body: await shifrla(matn, x.p256dh, x.auth),
  });
  await r.body?.cancel();
  return r.status;
}
