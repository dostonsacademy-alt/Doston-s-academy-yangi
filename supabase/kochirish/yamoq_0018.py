#!/usr/bin/env python3
"""0018: o'qituvchi ulushi to'lov qaysi oy uchun bo'lsa o'sha oyga; reestr — har oy uchun «davlat necha dars uchun to'laydi» (reestr_oy.dars_soni, bo'lmasa REESTR_DARS_SONI = 13).
   summa = tarif × min(keldi, N) ÷ N. Oyda 12 ta dars bo'lsa ham N = 13 bo'lsa — 12/13 (kam).
   python3 supabase/kochirish/yamoq_0018.py FUNKSIYALAR.sql > supabase/migrations/20261201000018_reestr_oy_dars.sql"""
import re, sys
fn = {}
for q in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", open(sys.argv[1], encoding="utf-8").read()):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", q)
    if m: fn[m.group(1)] = q.strip()
def yamoq(nom, juftlar):
    t = fn[nom]
    for eski, yangi, *n in juftlar:
        k = t.count(eski)
        if k != (n[0] if n else 1): sys.exit(f"{nom}: «{eski[:60]}» {k} marta")
        t = t.replace(eski, yangi)
    return t + ";\n"
out = [yamoq("hisobla", [
    ("\n  rN int := greatest(public.soz_son('REESTR_DARS_SONI', 13)::int, 1);", "\n  rN int;"),
    ("          jami := least(jami, rN); kel := least(kel, jami);",
     "          if jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi"),
    # o'qituvchi ulushi — to'lov QAYSI OY UCHUN bo'lsa, o'sha oy hisobiga (kech to'lansa ham)
    ("s, case when ulushli then kOy end);", "s, case when ulushli then b_oy[i] end);"),
]), yamoq("oy_tahlil", [
    ("rN int := greatest(public.soz_son('REESTR_DARS_SONI', 13)::int, 1);", "rN int := public.reestr_dars_soni(p_oy);"),
    ("/ nullif(least(rt.jami, rN), 0) w,", "/ rN w,"),
    ("'jami', least(jami, rN), 'darslar', jami,", "'jami', rN, 'darslar', jami,"),
    ("tn::numeric / least(jami, rN)", "tn::numeric / rN", 3),
]), yamoq("sayt_reestr", [
    ("'narx', tt -> 'narx', 'ulush',", "'narx', tt -> 'narx', 'darsSoni', public.reestr_dars_soni(v_oy), 'darsSoniOz', exists (select 1 from public.reestr_oy where oy = v_oy),\n    'yopiq', public.oy_yopiqmi(v_oy), 'ulush',"),
])]
print(open(__file__.replace("yamoq_0018.py", "0018_bosh.sql"), encoding="utf-8").read() + "\n" + "\n".join(out) + "\n" + open(__file__.replace("yamoq_0018.py", "0018_oxir.sql"), encoding="utf-8").read())
