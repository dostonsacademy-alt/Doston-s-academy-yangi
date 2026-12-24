# Sayt hozir YOPIQ (24.12.2026, 18:17 dan)

Yangi qismlar (baza 55-58, ob-havo) chiqib bo'lgach ochiladi. Shu vaqtda `main` ga boshqa ish qo'shilsa, quyidagi fayllarga **tegilmasin**:
`index.html`, `mini/index.html`, `sw.js`, `mini/tamir.json`, `img/tamir/`.

- Ma'lumotlar bazasi ham alohida yopilgan (`tamir.tekshir`), shuning uchun eski sahifa qaytib qolsa ham hech narsa saqlanmaydi.
- Oddiy (ochiq) holatdagi fayllar: `claude/tarix-56` shoxidagi `index.html`, `mini/index.html`, `sw.js` (v60 va undan keyingisi).
- Ochishda: shu uch fayl qaytariladi, `mini/tamir.json`, `img/tamir/` va shu fayl o'chiriladi, so'ng baza ochiladi (`alter role authenticator reset pgrst.db_pre_request; notify pgrst, 'reload config';`).
