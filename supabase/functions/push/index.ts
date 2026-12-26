// Doston Academy — push bildirishnomalarni yuborish (Supabase Edge Function, tashqi kutubxonasiz: faqat WebCrypto).
// Bazadagi push.jonat() navbatda xabar bo'lsa shu funksiyani chaqiradi; matn, manzil va kalitlarni service_role bilan bazaning o'zidan oladi.
// { "ish": "ornat" } — imzo kaliti (VAPID) hali bo'lmasa bir marta yaratadi va maxfiy qismini Vault'ga qo'yadi; javobda kalit qaytmaydi.
// Joylash: verify_jwt = false (pg_net chaqiradi). Begona chaqiruv faqat navbatdagi tayyor xabarlarni o'z egasiga jo'natishi mumkin.
import { kalitYarat, yuborish } from "./webpush.js";

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KALIT = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SAYT = "https://dostonsacademy-alt.github.io/Doston-s-academy-yangi/";

async function rpc(nom: string, args: Record<string, unknown> = {}) {
  const r = await fetch(`${URL_}/rest/v1/rpc/${nom}`, {
    method: "POST",
    headers: { apikey: KALIT, Authorization: `Bearer ${KALIT}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  const t = await r.text();
  if (!r.ok) throw new Error(`${nom}: ${r.status} ${t.slice(0, 200)}`);
  return t ? JSON.parse(t) : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("POST kerak", { status: 405 });
  const { ish } = await req.json().catch(() => ({}));
  try {
    if (ish === "ornat") {
      if (await rpc("push_kalit_bormi")) return Response.json({ ok: true, yangi: false });
      const k = await kalitYarat();
      return Response.json({ ok: true, yangi: await rpc("push_kalit_ornat", { p_ochiq: k.ochiq, p_maxfiy: k.maxfiy }) });
    }
    if (ish !== "yubor") return Response.json({ ok: false }, { status: 400 });
    const d = await rpc("push_tayyorla");
    if (!d) return Response.json({ ok: true, soni: 0 });
    const natija = await Promise.all(d.xabarlar.map(async (x: Record<string, any>) => {
      // Safari 18.4+ shu ko'rinishni o'zi tushunadi (declarative web push), qolganlarida sw.js ko'rsatadi
      const yuk = { web_push: 8030, notification: { title: x.sarlavha, body: x.matn, navigate: SAYT + x.havola.split("/").map((q: string, i: number) => i ? encodeURI(q) : q).join("/"), tag: x.teg, lang: "uz" } };
      try { return { id: x.id, kod: await yuborish(x, JSON.stringify(yuk), { ochiq: d.ochiq, maxfiy: d.maxfiy, egasi: SAYT }) }; }
      catch (_) { return { id: x.id, kod: 0 }; }
    }));
    await rpc("push_natija", { p: natija });
    return Response.json({ ok: true, soni: natija.length });
  } catch (e) {
    console.error(String(e));
    return Response.json({ ok: false }, { status: 500 });
  }
});
