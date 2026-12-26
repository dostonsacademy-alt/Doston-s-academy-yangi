/* Sinov: asosiy holatlarni tekshirib, natijani sahifa ustiga yozadi */
(async () => {
  const N = [], ok = (n, v) => N.push((v ? "OK  " : "XATO ") + n), kut = ms => new Promise(r => setTimeout(r, ms)), $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];
  const q0 = () => $$(".by-qor").length;
  ok("qor " + q0() + " kartada", q0() >= 4);
  ok("jadvalli kartada qor yo'q", !$$(".by-qorli").some(k => k.querySelector("table")));
  ok("pingvincha bor", !!$(".by-pingvin .pv"));
  ok("tugmalar bosiladi", $$(".salom .btn, .salom .chip").every(b => { const r = b.getBoundingClientRect(); return [.05, .5, .95].every(x => { const t = document.elementFromPoint(r.left + r.width * x, r.top + r.height / 2); return !t || r.top > innerHeight || t.closest(".btn, .chip") === b; }); }));
  const a = $("a.card.by-qorli"), qa = a.querySelector(".by-qor"), h0 = location.hash;
  qa.click(); await kut(60); ok("qor bosilsa havola ochilmaydi", location.hash === h0); ok("qor to'kildi", !!a.querySelector(".by-tokil") && qa.classList.contains("yoq"));
  await kut(1300); ok("to'kilgan bo'laklar yo'qoldi", !$(".by-tokil"));
  Qish.qadam(); ok("qor qayta yig'iladi", !qa.classList.contains("yoq"));
  const tg = $(".pv-tugma"); tg.click(); await kut(300); ok("pingvin bosilganda sahifa o'zgarmaydi", location.hash === h0 && !$(".by-tokil"));
  a.click(); await kut(700); ok("karta bosilsa sahifa ochiladi", location.hash !== h0 && location.hash !== ""); ok("boshqa sahifada qor yo'q", !q0() && !$(".by-pingvin") && !$(".by-yogin"));
  history.back(); await kut(900); ok("qaytganda qor bor", q0() > 3 && $$(".by-pingvin").length === 1);
  ok("yonga surilmaydi", document.documentElement.scrollWidth <= innerWidth);
  Bayram.almashtir(false); await kut(200); ok("o'chirilsa hammasi yo'qoladi", !q0() && !$(".by-pingvin") && !$(".by-yogin") && !$(".by-qorli") && !$(".by-hero"));
  const mb = $(".salom").style.marginBottom; ok("oraliq joyiga qaytdi " + mb, mb === "16px");
  Bayram.almashtir(true); await kut(600); ok("yoqilsa qaytadi", q0() > 3 && $$(".by-pingvin").length === 1);
  App.route(); await kut(700); ok("qayta chizilganda takrorlanmaydi", $$(".by-pingvin").length === 1 && q0() === $$(".by-qorli").length);
  const d = document.createElement("pre"); d.style.cssText = "position:fixed;z-index:999;left:0;top:0;margin:0;padding:10px;background:#fff;color:#000;font:13px/1.5 monospace;border:2px solid #000"; d.textContent = N.join("\n"); document.body.append(d);
})().catch(e => { document.body.insertAdjacentHTML("beforeend", `<pre style="position:fixed;z-index:999;left:0;top:0;background:#fdd;color:#000;padding:10px">${e.stack}</pre>`); });
