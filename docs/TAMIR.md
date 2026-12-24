# Sayt hozir YOPIQ (24.12.2026, 13:28 dan)

Sayt egasi o'zi aytmaguncha ochilmaydi. Shu vaqtda `main` ga boshqa ish qo'shilsa, quyidagi fayllarga **tegilmasin**:
`index.html`, `mini/index.html`, `sw.js`, `mini/tamir.json`, `img/tamir/`.

- Ma'lumotlar bazasi ham alohida yopilgan, shuning uchun eski sahifa qaytib qolsa ham hech narsa saqlanmaydi va ko'rinmaydi.
- Oddiy (ochiq) holatdagi fayllar: `510e22c0b94b72606835caa3dbf0923344af86c3` commitidagi (`claude/bayram-bezagi`) `index.html`, `mini/index.html`, `sw.js`. Ular v56, bayram bezaklari bilan. `cb18528` dagisi eski (v55): u bilan ochilsa, bezaklar ko'rinmaydi.
- Ochishda: `git checkout 510e22c -- index.html mini/index.html sw.js` (VERSIYA allaqachon `da-v56`), `mini/tamir.json`, `img/tamir/` va shu fayl o'chiriladi, so'ng baza ochiladi.
