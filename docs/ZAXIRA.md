# Zaxira nusxa (backup)

## Qanday ishlaydi
* **Har yakshanba 22:00 (Toshkent)** bazadagi barcha jadvallar bitta faylga yig'iladi (`doston-zaxira-YYYY-MM-DD_HH-MM.json.gz`)
  va botga ulangan har bir **superadmin**ning Telegram'iga hujjat bo'lib keladi. Izohda: jadvallar, qatorlar, o'quvchilar va to'lovlar soni.
* **Sozlamalar → Zaxira nusxa**: oxirgi yuborishlar (muvaffaqiyatli / xato), «Hozir Telegram'ga yuborish» va «Kompyuterga yuklab olish».
* Faylni Telegram'da saqlab qo'yish kifoya (bot chatida turadi). Muhim oylarda (oy yopilgandan keyin) kompyuterga ham yuklab oling.

Texnik: `public.zaxira_boshla()` (pg_cron `zaxira-haftalik`) → Edge Function `zaxira` (`supabase/functions/zaxira/index.ts`,
service_role bilan `zaxira_tayyorla(id)` → gzip → Telegram `sendDocument`) → `zaxira_natija()`. Jurnal: `public.zaxira_jurnal`.
Edge Function'ni qayta joylash — Supabase Management API `functions/deploy?slug=zaxira` (verify_jwt = false; begona chaqiruv
jurnalda yangi «boshlandi» yozuvi bo'lmasa hech narsa qilmaydi).

## Faylda nima bor / yo'q
* Bor: `public` sxemadagi **barcha jadvallar** (o'quvchilar, yozilishlar, guruhlar, davomat, to'lovlar, oylik hisob, reestr, Kelajak edu,
  sozlamalar, amallar jurnali va h.k.).
* Yo'q: kirish loginlari/parollari (Supabase Auth — Supabase o'zida saqlaydi), Vault'dagi bot tokeni, Storage fayllari.
* Fayl shaxsiy ma'lumotlarni (ism, telefon, JSHSHIR) o'z ichiga oladi — begona chatlarga yubormang.

## Tiklash
```bash
python3 supabase/zaxira_tikla.py doston-zaxira-2026-12-06_22-00.json.gz > tikla.sql
```
```bash
python3 supabase/sql_yubor.py tikla.sql
```
* Faqat ayrim jadvallarni tiklash: `--jadval tolovlar,tolov_taqsimot`.
* Tanlangan jadvallardagi hozirgi ma'lumotlar **o'chiriladi** va fayldagisi yoziladi — bitta tranzaksiyada (xato bo'lsa hech narsa o'zgarmaydi).
  Triggerlar (oy qulfi, amallar jurnali) tiklash vaqtida o'chiriladi, keyin yoqiladi; `id` ketma-ketliklari davom ettiriladi.
* Avval hozirgi holatdan ham zaxira oling. Tiklagandan keyin Sozlamalar → «Hammasini qayta hisoblash».
