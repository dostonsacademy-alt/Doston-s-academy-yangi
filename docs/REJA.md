# Doston Academy — Supabase'ga o'tish rejasi (v2)

> Holat: **reja tasdiqlandi** (qarorlar 10-bo'limda). Hozirgi ishlab turgan tizim — Google Sheets + Apps Script (v11.0) va sayt v1.
> Maqsad: hamma narsa **faqat saytda**, tez (0.1–0.3 soniya), xavfsiz rollar bilan; Telegram bot — xodimlar va **ota-onalar** uchun;
> oxirida **Kelajak edu** bilan ulanish.

---

## 1. Umumiy tuzilma

```
 Sayt (GitHub Pages)          Telegram Mini App (GitHub Pages)
   login + parol + PIN          Telegram imzosi (parolsiz)
            │                              │
            └──────────────┬───────────────┘
                           ▼
 ┌──────────────────── Supabase (bepul reja) ─────────────────────┐
 │ PostgreSQL: jadvallar, hisob funksiyalari, hisobotlar          │
 │ RLS + RPC: har kim faqat ruxsat etilganini ko'radi / yozadi    │
 │ pg_cron: rejali ishlar · pg_net: Telegram'ga xabar yuborish    │
 │ Vault: bot tokeni (maxfiy)                                     │
 └────────────────────────────────────────────────────────────────┘
                           │
              Zaxira: har kecha yopiq joyga eksport
```

* **Mantiq bazada**: to'lov taqsimoti (avval eski qarz — FIFO), oylik hisob, reestr, ulush — PostgreSQL funksiyalari.
  Natija tayyor jadvallarga yoziladi → hisobotlar bir zumda chiqadi.
* **Hech narsa o'chirilmaydi**: har jadvalda `ochirilgan_vaqt` (yumshoq o'chirish), har o'zgarish — `amallar_jurnali` ga (kim, qachon, eski → yangi).
* Summalar bazada **so'mda** (butun son). Hozirgi "ming so'm" ko'chirishda ×1000 qilinadi.

---

## 2. Rollar, filiallar va kirish

| Rol | Kim | Nimani qiladi |
|---|---|---|
| **Superadmin** | Markaz egasi (bir nechta bo'lishi mumkin) | Hammasi, **barcha filiallar** (yuqorida filial tanlovi: "Barcha filiallar" / bitta filial), xodimlar, sozlamalar, oyni yopish, ota-ona so'rovlarini tasdiqlash, istalgan o'qituvchi "sifatida" ko'rish |
| **O'qituvchi** | Ustozlar | Faqat **o'z guruhlari**: davomat, vazifa, test; o'z oyligi; guruhidagi to'lov holati (summasiz). Boshqa filial / guruhni bazadan ham ololmaydi |
| **Ota-ona** | Faqat Telegram bot | Superadmin tasdiqlagandan keyin — faqat o'z farzand(lar)i ma'lumoti |

* Hozircha alohida admin rollari **kerak emas**. Baza kelajakda "Admin" rolini (ruxsatlar bilan) qo'shishga tayyor qilib quriladi.
* **Filiallar**: har guruh bitta filialga tegishli; o'qituvchi bir yoki bir nechta filialga biriktiriladi. Hisobotlar filial bo'yicha ham, umumiy ham chiqadi.
* **Kirish**: login + parol (bir marta) → har N daqiqada **PIN** (N — sozlamada). PIN baza darajasida tekshiriladi: muddati o'tsa, so'rovlar rad etiladi; 5 marta xato — qayta login.
* Til — faqat **o'zbekcha**.

## 3. Baza tuzilmasi (asosiy jadvallar)

**Tashkilot va xodimlar**
| Jadval | Asosiy ustunlar |
|---|---|
| `fanlar` | id, nom (Matematika, Ingliz tili), id_harf (M, I) |
| `filiallar` | id, nom, manzil, telefon, faol |
| `xodimlar` | id, auth_id, login, ism, telefon, telegram_id, rol (superadmin / oqituvchi; kelajakda admin), faol, pin_xesh |
| `xodim_filial` | o'qituvchi qaysi filial(lar)da ishlaydi |
| `oqituvchi_ulush` | xodim_id, ulush_foiz, reestr_ulush_foiz, qaysi oydan (tarix saqlanadi) |
| `sozlamalar` | kalit → qiymat (PIN muddati, reestr narxi, yaxlitlash, bot soatlari…) |

**O'quv jarayoni**
| Jadval | Asosiy ustunlar |
|---|---|
| `guruhlar` | id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, vaqt, holat |
| `guruh_oqituvchi` | guruh o'qituvchilari tarixi (oy qaysi ustozga yozilishini aniqlaydi) |
| `oquvchilar` | id, fish, tugilgan_sana, ota_ona_tel, qo'shimcha tel — **shaxs** (bitta bola — bitta yozuv) |
| `yozilishlar` | oquvchi_id, fan_id, **kod** (M-1001 / I-1034 — hozirgi ID saqlanadi), reestr, oldingi qarz, qo'shilgan, holat — bolaning har bir fandagi "hisobi" |
| `azolik` | yozilish_id, guruh_id, **boshlanish**, **tugash** — hozirgi "Guruh tarixi" |
| `darslar` | id, guruh_id, sana, holat (rejada / bekor) — jadvaldan avtomatik yaratiladi; dars **o'sha kuni 07:00 da** ochiladi |
| `davomat` | dars_id, yozilish_id, **keldi**, **vazifa**, belgilagan, vaqt, manba (sayt / kelajak_edu) |
| `testlar` | id, guruh_id, sana, max_ball, nomi |
| `test_ballari` | test_id, yozilish_id, ball |

**Moliya**
| Jadval | Asosiy ustunlar |
|---|---|
| `narxlar` | oquvchi_id, oydan_boshlab, narx, chegirma_foiz |
| `oldingi_qarz` | oquvchi_id, summa (minus — avans) |
| `tolovlar` | id, oquvchi_id, sana, summa, usul (Naqd, Karta, Click, Payme, O'tkazma, Davlat, Zarar), izoh, qabul_qildi, bekor_qilingan |
| `oylik_hisob` *(avtomatik)* | oquvchi_id, oy, summa, guruh_id, oqituvchi_id, turi (oddiy / reestr), yopilgan |
| `tolov_taqsimot` *(avtomatik)* | tolov_id, oy, summa, oqituvchi_id, ulush, ulush_oyi |
| `oyliklar` | oqituvchi_id, sana, qaysi_oy, summa, izoh, xabar_holati |
| `oy_yopish` | oy, yopgan, vaqt (yopilgan oy summalari boshqa o'zgarmaydi — hozirgi "Arxiv") |

**Reestr va Kelajak edu**
| Jadval | Asosiy ustunlar |
|---|---|
| `reestr_malumot` | oquvchi_id, jshshir (PINFL), hujjat seriya/raqam, kelajak_edu_id, to'garak kodi, holat |
| `reestr_narx` | oydan, to'liq narx, **davlat ulushi %** (hozir 100), **ota-ona ulushi %** (hozir 0 — keyin o'zgartirsa bo'ladi) |
| `reestr_davomat_tashqi` | oquvchi_id, sana, keldi, manba, import_vaqti |

**Ota-onalar va bot**
| Jadval | Asosiy ustunlar |
|---|---|
| `ota_onalar` | id, telegram_id, telefon, ism, til, faol |
| `ota_ona_farzand` | ota_ona_id, oquvchi_id, holat (kutilmoqda / tasdiqlangan / rad), so'rov vaqti, tasdiqlagan |
| `bildirishnomalar` | saytdagi qo'ng'iroqcha: ota-ona so'rovi, muammolar |
| `bot_sozlama` | ota-ona qaysi xabarlarni olishni xohlaydi |
| `xabar_navbat` | kimga, turi, matn/rasm, holat, urinishlar |
| `amallar_jurnali` | kim, jadval, amal, eski, yangi, vaqt |

**Avtomatik hisob (bazadagi funksiyalar)** — o'quvchining narxi, guruh tarixi, to'lovi yoki reestr davomati o'zgarsa, faqat **o'sha o'quvchi** qayta hisoblanadi (millisekundlar):
1. `oylik_hisob`: butun oy faol — to'liq narx (chegirma yaxlitlanadi); oy o'rtasida kelgan/ketgan — darslar soniga mutanosib; ketgan oyi — narx × kelgan darslari ÷ oydagi darslar (2026-12 dan, oldingi oylar 0; 53-qism); reestr — narx × kelgan ÷ rejadagi darslar.
2. `tolov_taqsimot`: avval eski qarz, keyin eng eski oy (FIFO); ortgani — avans; o'qituvchi ulushi faqat tushgan puldan, o'sha oyni o'qitgan ustozga.
3. Ketgan o'quvchining to'lanmagan qarzi — qarzdorlardan chiqadi va «tasdiq kutmoqda» bo'lib turadi; admin tasdiqlagandagina zarar (53-qism).

> Bular hozirgi Moliya v11.0 qoidalari bilan **aynan bir xil** bo'lishi shart. Ko'chirishdan keyin har o'quvchi va o'qituvchi summasi solishtiriladi (6-bo'lim).

---

## 4. Sayt bo'limlari va hisobotlar

**Hozirgilar (saqlanadi, tezlashadi):**
bosh sahifa ("Diqqat talab qiladi" bilan), guruhlar, davomat jurnali (keldi / vazifa / test), o'quvchilar va o'quvchi kartasi, reestr (ishlangan / prognoz / maksimal, yo'qotilgan summa), to'lovlar, qarzdorlar, o'qituvchilar va oylik, xodimlar, sozlamalar, amallar jurnali, qidiruv (Ctrl K), tun/kun rejimi, telefon ko'rinishi.

**Yangi:**
* **Filiallar** — filial qo'shish; yuqorida filial tanlovi (superadmin uchun).
* **Bildirishnomalar** (qo'ng'iroqcha) — ota-ona ulanish so'rovlari: tasdiqlash / rad etish.
* **Oyni yopish** — oy summalarini muzlatish (tasdiq bilan); yopilgan oyni faqat superadmin ochadi.
* **To'lovni bekor qilish** — o'chirilmaydi, "bekor qilingan" deb belgilanadi (sababi bilan).
* **To'lov cheki** — ota-onaga Telegram orqali (avtomatik) va chop etish.
* **Ota-onalar** sahifasi — kim ulangan, kim kutilmoqda, kim ulanmagan; ommaviy xabar.
* **Excel'ga yuklab olish** — har jadval va hisobotdan.

**Hisobotlar ro'yxati:**
| Hisobot | Tavsif |
|---|---|
| Oylik moliya | O'qituvchilar bo'yicha: kutilma / to'landi / to'lanmadi / % ; kassa usullar bo'yicha; eski qarzdan tushgan; zarar |
| O'qituvchilar hisob-kitobi | Oldingi qoldiq + ulush (oddiy / reestr) − berildi = berishi kerak |
| Qarzdorlar | Guruh bo'yicha, oylar bo'yicha, qo'ng'iroq uchun telefon bilan |
| Kunlik / haftalik kassa | Kun, usul, qabul qilgan xodim bo'yicha |
| O'quvchi natijalari | Davomat %, vazifa %, test %, umumiy %, o'tgan oyga nisbatan o'sish |
| Guruh reytingi | Guruhlar o'rtasida o'rtacha natija va davomat |
| Reestr | Ishlangan, prognoz, maksimal, yo'qotilgan; davlatdan tushgan; ota-ona ulushi (agar bo'lsa) |
| Kelgan-ketganlar | Oy / hafta bo'yicha, ketganlar davomati va qarzi bilan |
| Dinamika | Oylar bo'yicha tushum, o'quvchi soni, davomat |
| Amallar jurnali | Kim nima o'zgartirdi (filtrlar bilan) |

---

## 5. Telegram bot va Mini App (serversiz)

**Hozirgi bot qayta sozlanadi.** Alohida server yo'q:

```
Telegram bot ──(menyu tugmasi)──► Mini App (GitHub Pages) ──► Supabase (RPC)
  ▲                                                              │
  └──────── xabarlar: Supabase o'zi yuboradi (pg_net + pg_cron) ◄┘
```

* **Mini App** — Telegram ichida ochiladigan sahifa (shu repoda). Har ochilishda Telegram foydalanuvchini imzolaydi,
  Supabase imzoni bot tokeni bilan tekshiradi — parol so'ralmaydi.
* **Bot tokeni** Supabase **Vault** da saqlanadi (siz o'zingiz qo'yasiz), saytda ham, GitHub'da ham yo'q.
* **Xabarlar** navbat orqali: Supabase har daqiqada navbatdagi xabarlarni Telegram'ga yuboradi.

### Ro'yxatdan o'tish (hamma uchun bitta yo'l)
1. Bot → **Mini App** ni ochish → **"📱 Telefon raqamni yuborish"** (Telegram raqamni o'zi tasdiqlaydi).
2. Tizim raqam bo'yicha qidiradi:
   * **xodim** (o'qituvchi / admin) telefoniga mos — "Falonchi o'qituvchi sifatida ulanmoqchi" so'rovi;
   * **ota-ona** telefoniga mos — "Falonchining ota-onasi ulanmoqchi" so'rovi (har bir farzand uchun);
   * hech narsa topilmasa — farzandining ismini yozadi, so'rov superadminga boradi.
3. **Superadmin** saytda (yoki Mini App'da) **Tasdiqlash / Rad etish** ni bosadi; so'rov kelganda unga Telegram xabar ham boradi.
4. Tasdiqlangandan keyin Mini App'da **o'z roli ochiladi**. Bir odam ham o'qituvchi, ham ota-ona bo'lsa — ikkala bo'lim ham chiqadi.
* Xodim login va parolini bilsa — Mini App'da bir marta kiritib, darhol ulanadi (tasdiq shart emas).
  Birinchi superadmin shu yo'l bilan ulanadi.

### Mini App'da rollar
| Rol | Mini App'da nima bor |
|---|---|
| **Superadmin** | Bosh sahifa (tushum, qarzdorlar, bugungi darslar), so'rovlarni tasdiqlash, o'quvchi qidirish, to'lov qabul qilish, istalgan guruh jurnali |
| **O'qituvchi** | Bugungi darslarim, davomat va vazifa belgilash, test ballari, guruhimdagi to'lov holati (summasiz), mening oyligim |
| **Ota-ona** | Farzandim (fan, guruh, ustoz, dars vaqti), davomat, natijalar, to'lov va qarz, sozlamalar (qaysi xabarlar kelsin) |

### Xabarlar
**Xodimlar uchun** (hozirgilar saqlanadi): kunlik xulosa, ketma-ket 2 dars qoldirganlar, qarz eslatmasi kunlari, haftalik hisobot,
o'qituvchiga "oylik berildi", yangi ro'yxatdan o'tish so'rovlari (superadminga).

**Ota-onalar uchun** (o'chirib qo'ysa bo'ladi): ❗ bugun kelmadi, 📝 test natijasi, 📈 oylik hisobot kartasi, ✅ to'lov qabul qilindi,
⏰ to'lov eslatmasi.

### Rasmli hisobotlar (eski skriptdagi kabi — surat ko'rinishida botga)
| Rasm | Qachon | Kimga |
|---|---|---|
| 📝 **Test natijasi** (guruh bo'yicha: o'rin, FISH, ball, foiz) | Ballar kiritilib **10 daqiqa** o'zgarmasa; keyin tuzatilsa — "(tuzatilgan)" bilan qayta | Superadmin + guruh o'qituvchisi |
| 📊 **Oylik hisobot** (har guruh: davomat %, vazifa %, test %, umumiy %, o'sish) | Oyning oxirgi kuni kechqurun | Superadmin + o'qituvchi |
| 💰 **Moliya yakuni** (o'qituvchilar bo'yicha kutilma / to'landi / ulush) | Yangi oyning 1-kuni ertalab | Superadmin |

* Rasmlarni **GitHub Actions** chizadi (shu repoda, bepul): har 10 daqiqada navbatni tekshiradi → HTML'dan PNG chizadi →
  Telegram'ga **surat** qilib yuboradi. Alohida server ham, Google Drive ham kerak emas.
* Rasmda markaz **logotipi va shiori** ("Bilim sari ishonchli qadam!") — hozirgi "Logolar" varag'idagi kabi rasm turi va fan bo'yicha.
* Bot tokeni va Supabase kaliti GitHub'ning yopiq **Secrets** bo'limida (siz o'zingiz qo'yasiz), kodda ham, loglarda ham ko'rinmaydi.
* GitHub rejali ishlari ba'zan bir necha daqiqa kechikadi — eski "10 daqiqa jimlik" qoidasiga yaqin.

## 6. Ma'lumotlarni ko'chirish

1. **O'qish**: 3 ta Google jadvaldan (Matematika, Ingliz tili, Moliya) — barcha ko'rinadigan va yashirin varaqlar:
   * o'quvchilar va guruh tarixi;
   * guruh varaqlaridagi har bir ☑ (davomat / vazifa), test ballari, Test jadvali;
   * narxlar oylar bo'yicha, chegirma, oldingi qarz;
   * barcha to'lovlar, berilgan oyliklar, o'qituvchi ulushlari;
   * Arxiv (yopilgan oylar summalari).
2. **Yozish**: Supabase'ga, ID lar saqlanadi (M-1001, I-1034).
3. **Solishtirish** (eng muhim qadam): har o'quvchining qarzi / avansi / zarari va har o'qituvchining "berishi kerak" summasi **Moliya bilan tiyinigacha** bir xil chiqishi kerak. Farq bo'lsa — ro'yxat chiqariladi va tuzatiladi.
4. **Ma'lum muammolar** ko'chirishda tuzatiladi: bo'sh guruhli tarix, narxi yo'q o'quvchilar, M-1038 sanasi va h.k. — ro'yxat sizga tasdiq uchun beriladi.

---

## 7. Kelajak edu (oxirgi bosqich)

**Maqsad**: reestr o'quvchilar davomatini Kelajak edu'dagi Face ID belgilaridan olish; o'z davomatimiz bilan farqlarni ko'rsatish.

**Bazada hozirdan tayyorlanadi**: `reestr_malumot` (JSHSHIR, hujjat, kelajak_edu_id) va `reestr_davomat_tashqi`; sozlamada manba: **sayt** yoki **Kelajak edu**.

**Ulash yo'llari** (imkon tartibida):
1. **Rasmiy API** — Kelajak edu'dan so'rash (xat yuborish kerak bo'lishi mumkin).
2. **Eksport fayl** (Excel / CSV) bo'lsa — saytga yuklash, o'zi taqsimlaydi.
3. **Brauzer qo'shimchasi** — admin o'z akkauntida Kelajak edu sahifasini ochganda davomatni o'qib, bizning bazaga yuboradi. Avval Kelajak edu foydalanish qoidalariga zid emasligini tekshirish kerak.
4. Hech biri bo'lmasa — reestr davomati saytda alohida belgilanadi (hozirgidek).

**Hisobot**: "Kelajak edu vs sayt farqlari" — bizda kelgan, u yerda kelmagan (yoki aksincha). Bu pul yo'qotishning oldini oladi.

---

## 8. Xavfsizlik va zaxira

* **RLS**: o'qituvchi bazadan ham faqat o'z guruhlarini oladi; ota-ona faqat o'z farzandini (bot server orqali); maxfiy kalitlar faqat Supabase'da (saytda va GitHub'da emas).
* **Parollar**: Supabase Auth; PIN xeshlangan; 5 marta xato — qayta login.
* **Zaxira**: bepul rejada avtomatik zaxira yo'q → har kecha to'liq eksport **alohida yopiq (private) repo**ga yoki Google Drive'ga; 30 kun saqlanadi.
* **Bepul reja**: 7 kun hech kim kirmasa loyiha pauzaga tushadi (kundalik ishlatishda muammo emas). Kerak bo'lsa keyin Pro ($25/oy) — kundalik zaxira bilan.

---

## 9. Bosqichlar

| # | Bosqich | Natija |
|---|---|---|
| 0 | Tayyorgarlik | Yangi GitHub akkaunt + repo, Supabase loyihasi (Frankfurt), maxfiy kalitlar xavfsiz forma orqali |
| 1 | Baza | Jadvallar, rollar va ruxsatlar, RLS, jurnal, hisob funksiyalari + testlar |
| 2 | Ko'chirish | Barcha ma'lumot Supabase'da, Moliya bilan solishtirish hisoboti |
| 3 | Sayt v2 | Hozirgi sahifalar Supabase'da + rollar, oyni yopish, to'lovni bekor qilish, Excel eksport |
| 4 | Bot va Mini App | Ro'yxatdan o'tish + tasdiq, uchala rol uchun Mini App, xabarlar navbati, rasmli hisobotlar (GitHub Actions) |
| 5 | Parallel ishlatish | 1–2 hafta: Google jadvallar faqat o'qish uchun; farqlar tekshiriladi; keyin to'liq o'tish |
| 6 | Kelajak edu | Yo'l aniqlangach (7-bo'lim) |
| 7 | Keyinchalik | Filiallar, rus tili, ota-ona uchun veb-sahifa, push-bildirishnomalar |

Har bosqich oxirida siz sinab ko'rasiz; keyingisiga tasdiqdan keyin o'tiladi.

---

## 10. Qabul qilingan qarorlar

1. **Faqat sayt.** Google Sheets'dan voz kechiladi; eski jadvallar faqat oldingi ma'lumotni ko'rish uchun (o'qish rejimida) qoladi.
2. **Dars kuni 07:00 da** ochiladi (darsdan oldin). Superadmin kerak bo'lsa qo'lda oldinroq ochadi.
3. **Reestr** — hozircha hammasini davlat to'laydi; keyinchalik ota-ona ulushi qo'shilishi mumkin (sozlamada %).
4. **Ota-ona** ko'radi: guruhi, davomat, o'zlashtirish (natijalar), oylik to'lov va qarz summasi. Ulanish — telefon raqam orqali, **har bir so'rovni superadmin saytda tasdiqlaydi**.
5. **Rollar**: superadmin va o'qituvchi (+ ota-ona botda). Alohida admin rollari hozircha kerak emas.
6. **Filiallar** rejada: superadmin barcha filiallarga kiradi, o'qituvchi faqat o'z guruhlariga.
7. Til — **faqat o'zbekcha**.
8. **Bot** — hozirgi bot qayta sozlanadi; ish **Mini App** orqali (GitHub Pages), alohida server yo'q.
9. **Mini App'da rollar**: superadmin, o'qituvchi, ota-ona — ro'yxatdan o'tib, tasdiqlangandan keyin o'z bo'limi ochiladi.
10. **Doston** — superadmin va o'z guruhlarida o'qituvchi (ikkala bo'lim ham ochiq).
11. **Rasmli hisobotlar** (test natijasi, oylik hisobot, moliya yakuni) saqlanadi — GitHub Actions chizib, botga surat qilib yuboradi.

## 11. Texnik qarorlar
* Bir bola bir nechta fanda o'qishi mumkin: **shaxs** (`oquvchilar`) bitta, fan bo'yicha **yozilish** (`yozilishlar`, kod M-1001 / I-1034) alohida. Ko'chirishda bir xil ism + ota-ona telefoni bo'yicha birlashtiriladi, shubhali juftlar sizga tasdiq uchun ro'yxat qilib beriladi.
* Saytdan bazaga yozish faqat **baza funksiyalari** (RPC) orqali: tekshiruv + jurnal bir joyda; jadvallarga to'g'ridan-to'g'ri yozish yopiq.
* Sahifalar uchun baza funksiyalari hozirgi API bilan **bir xil shakldagi** javob qaytaradi — hozirgi sayt sahifalari deyarli o'zgarmay ishlaydi.
* Xodim yaratish va parol tiklash — bazadagi funksiya orqali (alohida server yo'q).
* Mini App so'rovlari Telegram imzosi bilan; imzo bazada tekshiriladi (bot tokeni — Supabase Vault'da).
* Summalar bazada so'mda (butun son).
