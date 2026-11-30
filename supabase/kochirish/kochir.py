#!/usr/bin/env python3
"""Google Sheets (Excel eksporti) → Supabase: barcha ma'lumotni tarixi bilan ko'chiradi.

  python3 -I supabase/kochirish/kochir.py MATEMATIKA.xlsx INGLIZ.xlsx MOLIYA.xlsx [--yubor]

Qayta-qayta ishga tushirsa bo'ladi: avval eski ko'chirilgan ma'lumot tozalanadi
(xodimlar, foydalanuvchilar va sozlamalar qoladi), keyin hammasi qaytadan yoziladi.
--yubor bo'lmasa — faqat SQL fayl va hisobot yaratiladi (bazaga tegmaydi).
"""
import collections, datetime as dt, json, os, re, subprocess, sys, uuid
import openpyxl

FAYLLAR = [a for a in sys.argv[1:] if not a.startswith("--")]
YUBOR = "--yubor" in sys.argv
CHIQ = os.environ.get("KOCHIRISH_CHIQ") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "chiqish")   # shaxsiy ma'lumot — repoga qo'shilmaydi
os.makedirs(CHIQ, exist_ok=True)
NS = uuid.UUID("6f1d3b8e-2c4a-4f7e-9a51-0d0a5ca5e001")
OYLAR = ["yanvar", "fevral", "mart", "aprel", "may", "iyun", "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"]
hisobot = []          # foydalanuvchiga ko'rsatiladigan eslatmalar


def ogoh(matn):
    hisobot.append(matn)


def q(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int,)):
        return str(v)
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, (dt.date, dt.datetime)):
        return "'" + v.strftime("%Y-%m-%d") + "'"
    return "'" + str(v).replace("'", "''") + "'"


def sana(v):
    if isinstance(v, dt.datetime):
        return v.date()
    if isinstance(v, dt.date):
        return v
    s = str(v or "").strip()
    m = re.match(r"^(\d{4})-(\d{1,2})-(\d{1,2})", s) or None
    if m:
        return dt.date(int(m[1]), int(m[2]), int(m[3]))
    m = re.match(r"^(\d{1,2})[./](\d{1,2})[./](\d{4})", s)
    if m:
        return dt.date(int(m[3]), int(m[2]), int(m[1]))
    return None


def oy_kalit(nom):
    s = re.sub(r"[ʻʼ'`‘’]", "", str(nom or "")).strip().lower()
    m = re.match(r"^([a-z]+)\s+(\d{4})$", s)
    if not m or m[1] not in OYLAR:
        return None
    return dt.date(int(m[2]), OYLAR.index(m[1]) + 1, 1)


def norm_ism(s):
    return " ".join(sorted(re.sub(r"[ʻʼ'`‘’\"]", "", str(s or "")).lower().split()))


def tel_norm(t):
    d = re.sub(r"\D", "", str(t or "").split(".")[0])
    if len(d) == 9:
        return "998" + d
    return d if len(d) >= 10 else None


def login_slug(ism):
    s = re.sub(r"[ʻʼ'`‘’]", "", ism).lower()
    s = s.replace("sh", "sh").replace("ch", "ch").replace("o'", "o").replace("g'", "g")
    return re.sub(r"[^a-z0-9]", "", s)[:30] or "xodim"


def dars_kunlari(matn):
    mp = [("ya", 0), ("du", 1), ("se", 2), ("ch", 3), ("pa", 4), ("ju", 5), ("sh", 6)]
    k = set()
    for t in re.split(r"[,;\s/]+", re.sub(r"[ʻʼ'`‘’]", "", str(matn or "").lower())):
        for p, n in mp:
            if t and t.startswith(p):
                k.add(n)
                break
    return sorted(k)


def varaq(wb, nom):
    for ws in wb.worksheets:
        if re.sub(r"[^a-z|]", "", ws.title.lower()) == re.sub(r"[^a-z|]", "", nom.lower()):
            return ws
    raise SystemExit(f"Varaq topilmadi: {nom}")


def jadval(ws):
    it = ws.iter_rows(values_only=True)
    sarl = [str(x).strip() if x is not None else "" for x in next(it)]
    out = []
    for r in it:
        if any(v not in (None, "") for v in r):
            out.append({sarl[i]: r[i] for i in range(min(len(sarl), len(r))) if sarl[i]})
    return out


# ------------------------------------------------------------------ O'qish
kitoblar = [openpyxl.load_workbook(f, data_only=True) for f in FAYLLAR]
fan_kitob, moliya = [], None
for wb in kitoblar:
    nomlar = [re.sub(r"[^a-z]", "", ws.title.lower()) for ws in wb.worksheets]
    if "tolovlar" in nomlar:
        moliya = wb
    else:
        fan_kitob.append(wb)
if not moliya or len(fan_kitob) < 1:
    raise SystemExit("Moliya va fan fayllari kerak")

soz_m = {str(r[0]).strip(): r[1] for r in varaq(moliya, "Sozlamalar").iter_rows(min_row=2, values_only=True) if r[0]}
BOSH = sana(str(soz_m.get("BOSHLANISH_OYI") or "2026-11") + "-01")
REESTR_NARX = round(float(soz_m.get("REESTR_NARX") or 0) * 1000)
REESTR_ULUSH = float(soz_m.get("REESTR_ULUSH") or 30)
YC = round(float(soz_m.get("CHEGIRMA_YAXLITLASH") or 10) * 1000)
YP = round(float(soz_m.get("PROPORSIYA_YAXLITLASH") or 10) * 1000)

# O'qituvchilar (Moliya) — ulush, telefon, Telegram, berilgan oyliklar
oqt_m = {}
oyliklar = []
for r in varaq(moliya, "Oqituvchilar").iter_rows(min_row=2, values_only=True):
    if r[0]:
        ul = r[2]
        try:
            ul = float(ul) if ul not in (None, "") else None
        except ValueError:
            ul = None
        if ul is not None and 0 < ul < 1:
            ul *= 100
        oqt_m[str(r[0]).strip()] = {"ulush": ul, "tel": tel_norm(r[3]), "tg": int(float(r[4])) if r[4] not in (None, "") and str(r[4]).strip().replace(".0", "").isdigit() else None}
    if len(r) > 10 and r[8] and r[10]:
        oyliklar.append({"sana": sana(r[7]) or dt.date.today(), "ism": str(r[8]).strip(), "oy": oy_kalit(r[9]) or (sana(r[9]) and sana(r[9]).replace(day=1)) or (sana(r[7]) or dt.date.today()).replace(day=1),
                         "summa": round(float(r[10]) * 1000), "izoh": r[11] or None, "xabar": r[12] if len(r) > 12 else None})

# ------------------------------------------------------------------ Fanlar, guruhlar, o'quvchilar
fanlar, guruhlar, yoz = [], [], []        # yoz — yozilishlar (kod bo'yicha)
oqituvchilar = {}                           # ism → login
gid = 0
for fi, wb in enumerate(fan_kitob, start=1):
    soz = {str(r[0]).strip(): r[1] for r in varaq(wb, "Sozlamalar").iter_rows(min_row=2, values_only=True) if r[0]}
    fan = {"id": fi, "nom": str(soz["FAN"]).strip(), "harf": str(soz["ID_HARF"]).strip().upper(), "qisqa": str(soz.get("QISQA") or "").strip(), "wb": wb}
    fanlar.append(fan)
    for g in jadval(varaq(wb, "Guruhlar")):
        nom = str(g.get("Guruh") or "").strip()
        if not nom:
            continue
        gid += 1
        oqt = str(g.get("O'qituvchi") or "").strip()
        if oqt:
            oqituvchilar.setdefault(oqt, login_slug(oqt))
        vaqt = g.get("Dars vaqti")
        vaqt = vaqt.strftime("%H:%M") if isinstance(vaqt, (dt.time, dt.datetime)) else (str(vaqt).strip() or None if vaqt else None)
        guruhlar.append({"id": gid, "fan": fi, "nom": nom, "oqt": oqt, "kunlar": dars_kunlari(g.get("Dars kunlari")), "vaqt": vaqt})
    for o in jadval(varaq(wb, "Oquvchilar")):
        kod = str(o.get("ID") or "").strip()
        if not kod:
            continue
        yoz.append({"kod": kod, "fan": fi, "fish": re.sub(r"\s+", " ", str(o.get("FISH") or "")).strip(), "guruh": str(o.get("Guruh") or "").strip(),
                    "tel": tel_norm(o.get("Ota-ona telefoni")), "narx0": o.get("Oylik narx (ming so'm)"), "holat": str(o.get("Holat") or "Faol").strip() or "Faol",
                    "qosh": sana(o.get("Qo'shilgan sana")), "ket": sana(o.get("Ketgan sana")), "tarix": str(o.get("Guruh tarixi") or ""), "reestr": o.get("Reestr") is True})
for ism in oqt_m:
    oqituvchilar.setdefault(ism, login_slug(ism))
gmap = {(g["fan"], g["nom"]): g for g in guruhlar}
ymap = {y["kod"]: y for y in yoz}

# Shaxslar: bir xil ism + bir xil ota-ona telefoni — bitta bola (bir nechta fanda)
shaxs, sid = {}, 0
for y in sorted(yoz, key=lambda y: (y["fan"], y["kod"])):
    k = (norm_ism(y["fish"]), y["tel"]) if y["tel"] else ("_", y["kod"])
    if k not in shaxs:
        sid += 1
        shaxs[k] = {"id": sid, "fish": y["fish"], "tel": y["tel"], "kodlar": []}
    shaxs[k]["kodlar"].append(y["kod"])
    y["oquvchi"] = shaxs[k]["id"]
# Ismi bir xil, telefoni boshqa yoki yo'q, lekin HAR XIL fanlarda — bitta bola (raqamda xato / boshqa ota-ona raqami).
# Ikkinchi raqam qo'shimcha telefon bo'ladi. Bitta fanda bir xil ism — alohida qoldiriladi.
tur = collections.defaultdict(list)
for s_ in list(shaxs.values()):
    tur[norm_ism(s_["fish"])].append(s_)
for v in tur.values():
    if len(v) < 2:
        continue
    asos = v[0]
    for b in v[1:]:
        fan_a = {ymap[k]["fan"] for k in asos["kodlar"]}
        fan_b = {ymap[k]["fan"] for k in b["kodlar"]}
        if fan_a & fan_b:
            continue
        asos["kodlar"] += b["kodlar"]
        if b["tel"] and b["tel"] != asos["tel"]:
            if asos["tel"]:
                asos["tel2"] = b["tel"]
            else:
                asos["tel"] = b["tel"]
        for k in b["kodlar"]:
            ymap[k]["oquvchi"] = asos["id"]
        ogoh(f"Birlashtirildi: {asos['fish']} — {', '.join(asos['kodlar'])} (tel: {asos['tel'] or '—'}{', ' + asos['tel2'] if asos.get('tel2') else ''})")
        shaxs = {kk: vv for kk, vv in shaxs.items() if vv is not b}
birlashgan = [s for s in shaxs.values() if len(s["kodlar"]) > 1]
ism_bir = collections.defaultdict(list)
for s in shaxs.values():
    ism_bir[norm_ism(s["fish"])].append(s)
shubhali = [v for v in ism_bir.values() if len(v) > 1]

# Moliya → O'quvchilar: narxlar (oylar ustunlari), chegirma, oldingi qarz
mol = {}
ws = varaq(moliya, "Oquvchilar")
sarl = [c.value for c in ws[1]]
oy_ust = [(i, oy_kalit(h)) for i, h in enumerate(sarl) if oy_kalit(h)]
for r in ws.iter_rows(min_row=2, values_only=True):
    kod = str(r[0] or "").strip()
    if not kod:
        continue
    narx, ox = {}, None
    for i, oy in oy_ust:
        v = r[i] if i < len(r) else None
        if v not in (None, "") and str(v).strip() != "Reestr":
            try:
                ox = float(v)
            except ValueError:
                pass
        narx[oy] = ox
    mol[kod] = {"cheg": float(r[8]) if r[8] not in (None, "") else 0, "oldingi": round(float(r[9]) * 1000) if r[9] not in (None, "") else 0, "narx": narx,
                "holat": str(r[5] or "")}

# ------------------------------------------------------------------ Guruh tarixi → a'zolik
azolik = []
for y in yoz:
    ent = []
    for p in y["tarix"].split(";"):
        m = re.match(r"^\s*(\d{4}-\d{2}-\d{2})\s+(.*?)\s*(Faol|Muzlatilgan|Ketgan)\s*$", p)
        if m:
            ent.append((sana(m[1]), m[2].strip(), "Faol" if m[3] == "Faol" else "Ketgan"))
    ent.sort(key=lambda e: e[0])
    if not ent:
        ent = [(y["qosh"] or BOSH, y["guruh"], "Faol")]
        if y["holat"] != "Faol":
            ent.append((y["ket"] or dt.date.today(), y["guruh"], "Ketgan"))
    # Guruhsiz yozuv (guruh tanlanmasdan yozilgan) — keyingi guruhning boshlanishi hisoblanadi (eski hisob ham shunday edi)
    toza, kutish = [], None
    for d, g, h in ent:
        if not g:
            if h == "Faol":
                kutish = kutish or d
            continue
        if h == "Faol" and kutish:
            # Eski hisobda guruhsiz kunlar ham "faol" edi: pul hisobi mos kelishi uchun boshlanish tizim boshlanishigacha suriladi,
            # undan oldingi oylar (davomat tarixi) buzilmasin — tizimdan oldin bo'lsa o'z sanasi qoladi
            yangi_d = min(d, max(kutish, BOSH))
            if yangi_d != d:
                ogoh(f"{y['kod']} {y['fish']}: guruhsiz yozuv — {g} ga {d} o'rniga {yangi_d} dan qo'shildi")
            d = yangi_d
        kutish = None
        toza.append((d, g, h))
    joriy = None
    for d, g, h in toza:
        if h == "Faol":
            if joriy and joriy["guruh"] == g and joriy["tugash"] is None:
                continue
            if joriy and joriy["tugash"] is None:
                joriy["tugash"] = max(joriy["boshlanish"], d - dt.timedelta(days=1))
                joriy["sabab"] = "otdi"
            gg = gmap.get((y["fan"], g))
            if not gg:
                ogoh(f"{y['kod']} {y['fish']}: tarixdagi '{g}' guruhi topilmadi — o'tkazib yuborildi")
                joriy = None
                continue
            joriy = {"kod": y["kod"], "guruh": gg["id"], "guruh_nom": g, "boshlanish": d, "tugash": None, "sabab": None}
            azolik.append(joriy)
        else:
            if joriy and joriy["tugash"] is None:
                joriy["tugash"] = max(joriy["boshlanish"], d)
                joriy["sabab"] = "ketdi"
            y["ket_tarix"] = d
            joriy = None
    if y["holat"] != "Faol":
        y["holat"] = "Ketgan"
        y["ket"] = y["ket"] or y.get("ket_tarix") or dt.date.today()
        for a in azolik:
            if a["kod"] == y["kod"] and a["tugash"] is None:
                a["tugash"], a["sabab"] = max(a["boshlanish"], y["ket"]), "ketdi"
    else:
        y["ket"] = None
        if not any(a["kod"] == y["kod"] and a["tugash"] is None for a in azolik):
            ogoh(f"{y['kod']} {y['fish']}: holati Faol, lekin guruh tarixi bo'yicha hozir hech qaysi guruhda emas")

# ------------------------------------------------------------------ Guruh varaqlari: darslar, davomat, testlar
darslar, davomat, testlar, ballar = [], [], [], []
test_jad = collections.defaultdict(dict)        # (fan, guruh, oy) → {T-index: sana}
for fan in fanlar:
    for r in varaq(fan["wb"], "Test jadvali").iter_rows(min_row=2, values_only=True):
        s, g, h = sana(r[0]), str(r[1] or "").strip(), str(r[3] or "")
        m = re.search(r"T(\d+)", h)
        if s and g and m:
            test_jad[(fan["id"], g, s.replace(day=1))][int(m[1])] = s
dars_id = test_id = 0
for fan in fanlar:
    for ws in fan["wb"].worksheets:
        if "|" not in ws.title:
            continue
        gnom = ws.title.split("|")[0].strip()
        g = gmap.get((fan["id"], gnom))
        if not g:
            ogoh(f"{ws.title}: guruh 'Guruhlar' varag'ida yo'q — o'tkazib yuborildi")
            continue
        rows = list(ws.iter_rows(values_only=True))
        izoh = {c.column - 1: c.comment.text.strip() for c in ws[2] if c.comment}
        r1, r2, r3 = rows[0], rows[1], rows[2]
        bloklar, joriy_oy = [], None
        for c in range(3, len(r1)):
            o = oy_kalit(r1[c])
            if o:
                bloklar.append([o, c, len(r1) - 1])
                if len(bloklar) > 1:
                    bloklar[-2][2] = c - 1
        talabalar = [(r[2], r) for r in rows[3:] if r and len(r) > 2 and r[2]]
        for oy, c0, c1 in bloklar:
            ti = 0
            for c in range(c0, c1 + 1):
                if r3[c] == "D" and isinstance(r2[c], (dt.datetime, dt.date)):
                    dars_id += 1
                    d = sana(r2[c])
                    darslar.append({"id": dars_id, "guruh": g["id"], "sana": d})
                    for kod, r in talabalar:
                        D = r[c] if c < len(r) else None
                        Vv = r[c + 1] if c + 1 < len(r) else None
                        if isinstance(D, bool) or isinstance(Vv, bool):
                            if str(kod).strip() not in ymap:
                                continue
                            davomat.append((dars_id, str(kod).strip(), D is True, Vv is True))
                elif isinstance(r2[c], str) and re.match(r"^T\d+$", r2[c]):
                    ti = int(r2[c][1:])
                    mx = r3[c]
                    if not isinstance(mx, (int, float)) or mx <= 0:
                        continue
                    ts = sana(izoh.get(c, "")) or test_jad[(fan["id"], gnom, oy)].get(ti)
                    if not ts:
                        ogoh(f"{ws.title} {oy:%Y-%m} T{ti}: test sanasi topilmadi — oyning 1-kuni qo'yildi")
                        ts = oy
                    test_id += 1
                    testlar.append({"id": test_id, "guruh": g["id"], "sana": ts, "max": float(mx), "nom": f"T{ti}"})
                    for kod, r in talabalar:
                        v = r[c] if c < len(r) else None
                        if isinstance(v, (int, float)) and not isinstance(v, bool) and str(kod).strip() in ymap:
                            ballar.append((test_id, str(kod).strip(), float(v)))

# ------------------------------------------------------------------ To'lovlar
tolovlar = []
for t in jadval(varaq(moliya, "Tolovlar")):
    kod = str(t.get("ID") or "").strip()
    s = t.get("Summa (ming)")
    if not kod:
        if t.get("O'quvchi"):
            ogoh("To'lov o'quvchisi aniqlanmagan, ko'chirilmadi: %s %s %s" % (t.get("Sana"), t.get("O'quvchi"), s))
        continue
    if kod not in ymap:
        ogoh(f"To'lov: {kod} fan jadvalida yo'q — ko'chirilmadi ({s} ming)")
        continue
    if s in (None, "") or float(s) <= 0:
        continue
    usul = str(t.get("Usul") or "Naqd").strip()
    if usul not in ("Naqd", "Karta", "Click", "Payme", "O'tkazma", "Davlat", "Zarar"):
        ogoh(f"To'lov usuli noma'lum '{usul}' → Naqd ({kod})")
        usul = "Naqd"
    tolovlar.append({"kod": kod, "sana": sana(t.get("Sana")), "summa": round(float(s) * 1000), "usul": usul, "izoh": t.get("Izoh") or None})

# ------------------------------------------------------------------ SQL
L = ["begin;", "set local app.kochirish = 'on';", "select public.kochirish_tozala();"]
L.append(f"update public.sozlamalar set qiymat = to_jsonb({q(BOSH.isoformat())}::text) where kalit = 'BOSHLANISH_OYI';")
L.append(f"update public.sozlamalar set qiymat = '{YC}' where kalit = 'CHEGIRMA_YAXLITLASH';")
L.append(f"update public.sozlamalar set qiymat = '{YP}' where kalit = 'PROPORSIYA_YAXLITLASH';")
L.append(f"update public.sozlamalar set qiymat = '{REESTR_ULUSH:g}' where kalit = 'REESTR_ULUSH';")
L.append("insert into public.filiallar (id, nom) values (1, 'Markaziy') on conflict (id) do nothing;")
for f in fanlar:
    L.append(f"insert into public.fanlar (id, nom, id_harf, tartib) values ({f['id']}, {q(f['nom'])}, {q(f['harf'])}, {f['id']}) on conflict (id) do update set nom = excluded.nom, id_harf = excluded.id_harf;")
for ism, login in oqituvchilar.items():
    m = oqt_m.get(ism, {})
    rol = "superadmin" if ism == "Doston" else "oqituvchi"
    L.append(f"insert into public.xodimlar (id, login, ism, rol, telefon, telegram_id) values ({q(str(uuid.uuid5(NS, login)))}, {q(login)}, {q(ism)}, {q(rol)}, {q(m.get('tel'))}, null) "
             f"on conflict (login) do update set ism = excluded.ism, telefon = coalesce(public.xodimlar.telefon, excluded.telefon);")
    if m.get("tg"):
        L.append(f"update public.xodimlar set telegram_id = {m['tg']} where login = {q(login)} and telegram_id is null and not exists (select 1 from public.xodimlar x where x.telegram_id = {m['tg']});")
    if m.get("ulush") is not None:
        L.append(f"insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) select id, {q(BOSH)}, {m['ulush']:g} from public.xodimlar where login = {q(login)};")
X = lambda ism: f"(select id from public.xodimlar where login = {q(oqituvchilar[ism])})" if ism else "null"
for g in guruhlar:
    L.append(f"insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, dars_vaqti) values ({g['id']}, 1, {g['fan']}, {q(g['nom'])}, {X(g['oqt'])}, "
             f"'{{{','.join(map(str, g['kunlar']))}}}', {q(g['vaqt'])});")
    if g["oqt"]:
        L.append(f"insert into public.guruh_oqituvchi (guruh_id, oqituvchi_id, boshlanish) values ({g['id']}, {X(g['oqt'])}, '2026-10-01');")
for s in shaxs.values():
    L.append(f"insert into public.oquvchilar (id, fish, ota_ona_tel, qoshimcha_tel) values ({s['id']}, {q(s['fish'])}, {q(s['tel'])}, {q(s.get('tel2'))});")
for i, y in enumerate(yoz, start=1):
    y["id"] = i
    m = mol.get(y["kod"], {})
    L.append(f"insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, reestr, oldingi_qarz, qoshilgan, holat, ketgan_sana) values ({i}, {y['oquvchi']}, {y['fan']}, {q(y['kod'])}, "
             f"{q(y['reestr'])}, {m.get('oldingi', 0)}, {q(y['qosh'] or BOSH)}, {q(y['holat'])}, {q(y['ket'])});")
    if not y["reestr"]:
        oldin, cheg = None, m.get("cheg", 0) or 0
        narx0 = float(y["narx0"]) if y["narx0"] not in (None, "") else None
        for oy in sorted(set(list(m.get("narx", {}).keys()) + [BOSH])):
            if oy < BOSH:
                continue
            v = m.get("narx", {}).get(oy)
            v = v if v is not None else narx0
            if v is None:
                continue
            if v != oldin:
                L.append(f"insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) values ({i}, {q(oy)}, {round(v * 1000)}, {cheg:g});")
                oldin = v
        if oldin is None:
            ogoh(f"{y['kod']} {y['fish']}: oylik narx yozilmagan — 0 hisoblanadi")
    if y["kod"] not in mol:
        ogoh(f"{y['kod']} {y['fish']}: Moliya ro'yxatida yo'q (yangi) — narx fan jadvalidan")
for a in azolik:
    L.append(f"insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) values ({ymap[a['kod']]['id']}, {a['guruh']}, {q(a['boshlanish'])}, {q(a['tugash'])}, {q(a['sabab'])});")
if REESTR_NARX:
    L.append(f"insert into public.reestr_narx (oydan, narx) values ({q(BOSH)}, {REESTR_NARX}) on conflict (oydan) do update set narx = excluded.narx;")
for d in darslar:
    L.append(f"insert into public.darslar (id, guruh_id, sana) values ({d['id']}, {d['guruh']}, {q(d['sana'])}) on conflict (guruh_id, sana) do nothing;")
for i in range(0, len(davomat), 500):
    qism = davomat[i:i + 500]
    L.append("insert into public.davomat (dars_id, yozilish_id, keldi, vazifa, manba) values " +
             ", ".join(f"({d}, {ymap[k]['id']}, {q(a)}, {q(b)}, 'kochirish')" for d, k, a, b in qism) + " on conflict do nothing;")
for t in testlar:
    L.append(f"insert into public.testlar (id, guruh_id, sana, max_ball, nom) values ({t['id']}, {t['guruh']}, {q(t['sana'])}, {t['max']:g}, {q(t['nom'])});")
for i in range(0, len(ballar), 500):
    L.append("insert into public.test_ballari (test_id, yozilish_id, ball) values " +
             ", ".join(f"({t}, {ymap[k]['id']}, {b:g})" for t, k, b in ballar[i:i + 500]) + " on conflict do nothing;")
for t in tolovlar:
    L.append(f"insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh) values ({ymap[t['kod']]['id']}, {q(t['sana'])}, {t['summa']}, {q(t['usul'])}, {q(t['izoh'])});")
for o in oyliklar:
    if o["ism"] in oqituvchilar:
        L.append(f"insert into public.oyliklar (oqituvchi_id, sana, oy, summa, izoh, xabar_holati) values ({X(o['ism'])}, {q(o['sana'])}, {q(o['oy'])}, {o['summa']}, {q(o['izoh'])}, {q(o['xabar'])});")
for tbl in ["guruhlar", "oquvchilar", "yozilishlar", "darslar", "testlar"]:
    L.append(f"select setval(pg_get_serial_sequence('public.{tbl}', 'id'), coalesce((select max(id) from public.{tbl}), 1));")
L += ["set local app.kochirish = 'off';", "select public.hamma_darslar();", "select public.hammasini_hisobla();", "commit;"]

sql = "\n".join(L)
open(os.path.join(CHIQ, "kochirish.sql"), "w", encoding="utf-8").write(sql)
xulosa = {"fanlar": len(fanlar), "guruhlar": len(guruhlar), "oqituvchilar": len(oqituvchilar), "shaxslar": len(shaxs), "yozilishlar": len(yoz),
          "birlashgan_shaxslar": len(birlashgan), "azolik": len(azolik), "darslar": len(darslar), "davomat": len(davomat), "testlar": len(testlar),
          "test_ballari": len(ballar), "tolovlar": len(tolovlar), "oyliklar": len(oyliklar), "sql_hajmi_kb": len(sql) // 1024}
print(json.dumps(xulosa, ensure_ascii=False))
with open(os.path.join(CHIQ, "hisobot.txt"), "w", encoding="utf-8") as f:
    f.write("KO'CHIRISH HISOBOTI\n" + json.dumps(xulosa, ensure_ascii=False, indent=1) + "\n\n")
    f.write(f"Bir nechta fanda o'qiydigan (birlashtirilgan) bolalar: {len(birlashgan)}\n")
    for s in birlashgan:
        f.write(f"  {s['fish']} — {', '.join(s['kodlar'])}\n")
    f.write(f"\nIsmi bir xil, lekin telefoni boshqa (alohida qoldirildi — tekshiring): {len(shubhali)}\n")
    for v in shubhali:
        f.write("  " + " | ".join(f"{s['fish']} ({', '.join(s['kodlar'])}, tel {s['tel'] or '—'})" for s in v) + "\n")
    f.write(f"\nEslatmalar: {len(hisobot)}\n" + "\n".join("  " + h for h in hisobot) + "\n")
print(f"Eslatmalar: {len(hisobot)}, birlashgan: {len(birlashgan)}, shubhali: {len(shubhali)}")

if YUBOR:
    yol = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sql_yubor.py")
    r = subprocess.run([sys.executable, yol, os.path.join(CHIQ, "kochirish.sql")], capture_output=True, text=True)
    print(r.stdout[-2000:], r.stderr[-2000:])
