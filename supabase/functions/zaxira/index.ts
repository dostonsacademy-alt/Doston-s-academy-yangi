// Doston Academy — zaxira nusxani Telegram'ga yuborish (Supabase Edge Function).
// Bazadagi public.zaxira_boshla() jurnalga yozib, shu funksiyani { id } bilan chaqiradi.
// Funksiya service_role bilan public.zaxira_tayyorla(id) ni oladi (faqat yangi, haqiqiy so'rov bo'lsa ishlaydi),
// JSON ni gzip qiladi va har superadminga sendDocument bilan yuboradi, natijani public.zaxira_natija() ga yozadi.
// Joylash: verify_jwt = false (bazadan pg_net chaqiradi); begona chaqiruv jurnal id'siz hech narsa qila olmaydi.

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KALIT = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

async function rpc(nom: string, args: Record<string, unknown>) {
  const r = await fetch(`${URL_}/rest/v1/rpc/${nom}`, {
    method: "POST",
    headers: { apikey: KALIT, Authorization: `Bearer ${KALIT}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  const t = await r.text();
  if (!r.ok) throw new Error(`${nom}: ${r.status} ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("POST kerak", { status: 405 });
  const { id } = await req.json().catch(() => ({}));
  if (!Number.isInteger(id)) return Response.json({ ok: false, xato: "id yo'q" }, { status: 400 });

  let d: { token: string; chatlar: number[]; nom: string; izoh: string; fayl: unknown };
  try {
    d = await rpc("zaxira_tayyorla", { p_id: id });
  } catch (e) {
    return Response.json({ ok: false, xato: String(e) }, { status: 400 });
  }

  let hajm = 0, yuborildi = 0;
  const xatolar: string[] = [];
  try {
    if (!d.token) throw new Error("Bot tokeni yo'q (Vault: telegram_bot_token)");
    const gz = await new Response(
      new Blob([JSON.stringify(d.fayl)]).stream().pipeThrough(new CompressionStream("gzip")),
    ).arrayBuffer();
    hajm = gz.byteLength;
    for (const chat of d.chatlar) {
      const fd = new FormData();
      fd.append("chat_id", String(chat));
      fd.append("caption", d.izoh);
      fd.append("document", new Blob([gz], { type: "application/gzip" }), d.nom);
      const r = await fetch(`https://api.telegram.org/bot${d.token}/sendDocument`, { method: "POST", body: fd });
      const j = await r.json().catch(() => ({ ok: false, description: `HTTP ${r.status}` }));
      if (j.ok) yuborildi++;
      else xatolar.push(`${chat}: ${j.description}`);
    }
  } catch (e) {
    xatolar.push(String(e));
  }

  await rpc("zaxira_natija", {
    p_id: id,
    p_holat: yuborildi > 0 ? "yuborildi" : "xato",
    p_hajm: hajm || null,
    p_xato: xatolar.length ? xatolar.join("; ").slice(0, 1000) : null,
  }).catch(() => {});
  return Response.json({ ok: yuborildi > 0, yuborildi, hajm, xatolar });
});
