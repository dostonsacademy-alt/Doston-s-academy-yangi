/* FAQAT KO'RISH UCHUN: o'ylab topilgan ma'lumot, jonli bazaga ulanmaydi. main'ga qo'shilmaydi. */
(function () {
  window.DA_CONFIG = { SUPABASE_URL: "https://namuna.invalid", SUPABASE_ANON_KEY: "namuna", MARKAZ: "Doston's Academy" };
  const ekran = new URLSearchParams(location.search).get("e") || "kirish", b = o => btoa(JSON.stringify(o)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
  localStorage.clear(); sessionStorage.clear(); localStorage.setItem("da_otp", "1");
  try { Object.defineProperty(window, "PublicKeyCredential", { value: { isUserVerifyingPlatformAuthenticatorAvailable: async () => true }, configurable: true }); } catch (e) { }
  const T = Date.now(), v = k => new Date(T - k * 3600e3).toISOString(), uid = "00000000-0000-0000-0000-000000000001";
  if (ekran !== "kirish") {
    const exp = Math.floor(T / 1000) + 3600, t = b({ alg: "HS256", typ: "JWT" }) + "." + b({ sub: uid, session_id: uid, role: "authenticated", exp }) + ".x";
    localStorage.setItem("da_auth", JSON.stringify({ access_token: t, refresh_token: "r", token_type: "bearer", expires_in: 3600, expires_at: exp, user: { id: uid } }));
    localStorage.setItem("da_login", "namuna"); localStorage.setItem("da_pin_vaqt", String(T));
    if (ekran === "profil" || ekran === "xodimlar") location.hash = "#/" + ekran; else location.hash = "#/profil";
  }
  const oy = new Date(T + 5 * 36e5).toISOString().slice(0, 7);
  const Q = [{ id: "1", nom: "Android telefon (SM-A546), Chrome", ism: "Namuna Admin", qoshildi: v(50), oxirgi: v(1), shu: true }, { id: "2", nom: "iPhone, Safari", ism: "Namuna Ustoz", qoshildi: v(30), oxirgi: v(5) }, { id: "3", nom: "Windows kompyuter, Chrome", ism: "Namuna Kassir", qoshildi: v(20), oxirgi: null }];
  const J = {
    sayt_men: { foy: { ism: "Namuna Admin", rol: "admin", login: "namuna", oqituvchi: "" }, admin: true, markaz: "Doston's Academy", joriy: oy, oylar: [oy], yopiq: [], oqituvchilar: [], pinDaqiqa: 60, sifatida: "", bildirishnoma: 0, sorovSoni: 0, yangilandi: v(0) },
    sayt_otpechatka: { ruxsat: true, kimga: "hamma", men: Q.slice(0, 1), hammasi: Q },
    sayt_foydalanuvchilar: { oqituvchilar: ["Namuna Ustoz"], foy: [["namuna", "Namuna Admin", "admin"], ["ustoz", "Namuna Ustoz", "oqituvchi"], ["kassa", "Namuna Kassir", "kassir"]].map(x => ({ login: x[0], ism: x[1], rol: x[2], oqituvchi: x[1], faol: true, pin: true, parol: true, oxirgi: v(3) })) }
  };
  window.fetch = async u => { const m = /rpc\/(\w+)/.exec(String(u && u.url || u)), j = m && J[m[1]]; return new Response(JSON.stringify(j === undefined ? {} : j), { status: 200, headers: { "Content-Type": "application/json" } }); };
  if (ekran === "qulf") window.addEventListener("load", () => { const t = setInterval(() => { if (window.App && App.men && document.getElementById("sahifa")) { clearInterval(t); App.pinEkran("PIN"); } }, 100); });
})();
