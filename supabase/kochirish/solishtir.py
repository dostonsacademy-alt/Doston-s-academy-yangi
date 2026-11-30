#!/usr/bin/env python3
"""Ko'chirilgan bazani Moliya → "Hisob-kitob" varag'i (eski hisob) bilan har o'quvchi bo'yicha solishtiradi.
  python3 -I supabase/kochirish/solishtir.py MOLIYA.xlsx"""
import json, os, subprocess, sys, openpyxl
wb = openpyxl.load_workbook(sys.argv[1], data_only=True)
ws = next(w for w in wb.worksheets if w.title.lower().replace("-", "").startswith("hisobkitob"))
rows = list(ws.iter_rows(values_only=True)); h = [str(x or "") for x in rows[0]]
i = {k: h.index(k) for k in h if k}
oy_nov = next(k for k in h if k.startswith("Noyabr")); oy_dek = next(k for k in h if k.startswith("Dekabr"))
eski = {}
for r in rows[1:]:
    if r[0]:
        f = lambda k: round(float(r[i[k]] or 0) * 1000)
        eski[str(r[0]).strip()] = {"nov": f(oy_nov), "dek": f(oy_dek), "jami": f("Jami"), "tolangan": f("To'langan"), "zarar": f("Zarar"), "qarz": f("QARZ"), "avans": f("Avans")}
sql = """select y.kod, coalesce(n.summa,0) nov, coalesce(d.summa,0) dek, b.hisob jami, b.tolangan, b.zarar, b.qarz, b.avans
 from yozilishlar y join balans b on b.yozilish_id = y.id
 left join oylik_hisob n on n.yozilish_id = y.id and n.oy = '2026-11-01' left join oylik_hisob d on d.yozilish_id = y.id and d.oy = '2026-12-01'"""
yol = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sql_yubor.py")
out = subprocess.run([sys.executable, yol, "-e", sql, "--toliq"], capture_output=True, text=True).stdout
yangi = {r["kod"]: r for r in json.loads(out.split(" ", 1)[1])}
farq, mos = [], 0
for kod, e in sorted(eski.items()):
    n = yangi.get(kod)
    if not n:
        farq.append(f"{kod}: yangi bazada yo'q"); continue
    d = [f"{k}: eski {e[k]:,} / yangi {int(n[k]):,}" for k in e if int(n[k]) != e[k]]
    if d: farq.append(f"{kod}: " + "; ".join(d))
    else: mos += 1
for kod in yangi:
    if kod not in eski: farq.append(f"{kod}: eski hisobda yo'q")
jam = lambda src, k: sum(int(v[k]) for v in src.values())
print(f"Mos: {mos} / {len(eski)}   Farq: {len(farq)}")
for k in ["nov", "dek", "jami", "tolangan", "zarar", "qarz", "avans"]:
    print(f"  {k:9} eski {jam(eski, k):>12,}   yangi {sum(int(yangi[x][k]) for x in yangi if x in eski):>12,}")
print("\n".join(farq[:60]))
