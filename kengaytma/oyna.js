const $ = id => document.getElementById(id);
const vaqt = v => v ? new Date(v).toLocaleString("uz-UZ", { dateStyle: "short", timeStyle: "short" }) : "—";
async function chiz() {
  const { kalit, holat } = await chrome.storage.local.get(["kalit", "holat"]);
  $("k").placeholder = kalit ? "Kalit saqlangan (almashtirish uchun yangisini qo'ying)" : "Kalitni shu yerga qo'ying";
  const h = $("holat");
  if (!holat) { h.className = "h"; h.textContent = kalit ? "Hali yuborilmagan — Kelajak edu sahifasini oching." : "Avval kalitni kiriting."; return; }
  h.className = "h " + (holat.xato ? "xato" : "ok");
  h.innerHTML = holat.xato ? `<b>Xato:</b> ${holat.xato}<br><small>${vaqt(holat.vaqt)}</small>`
    : `<b>Yuborildi:</b> ${vaqt(holat.vaqt)}<br>${(holat.natija || []).map(n => n.otkazildi ? `${n.oy}: ${n.otkazildi}` : `${n.oy}: ${n.soni} ta qator, moslandi ${n.moslandi}${n.pul ? "" : " (faqat hisobot)"}`).join("<br>")}
       <br><small>Kelajak edu sessiyasi tugaydi: ${vaqt(holat.tokenTugash)}</small>`;
}
$("s").onclick = async () => { const v = $("k").value.trim(); if (!/^[0-9a-f]{20,}$/i.test(v)) { alert("Kalit noto'g'ri"); return; } await chrome.storage.local.set({ kalit: v }); $("k").value = ""; chiz(); };
$("h").onclick = async () => {
  const [t] = await chrome.tabs.query({ url: "https://kelajak.uzedu.uz/*" });
  if (!t) { alert("Avval Kelajak edu sahifasini oching va OneID bilan kiring"); return; }
  $("holat").textContent = "Yangilanmoqda…";
  try { await chrome.tabs.sendMessage(t.id, { tur: "hozir" }); } catch (e) { alert("Kelajak edu sahifasini yangilang (F5) va qayta urinib ko'ring"); }
  chiz();
};
chrome.storage.onChanged.addListener(chiz);
chiz();
