#!/usr/bin/env python3
"""0020: Kelajak edu davomati — reestr puli KELAJAK_PUL_OYI dan boshlab Kelajak edu'dagi «kelgan ÷ umumiy darslar» bo'yicha.
   python3 supabase/kochirish/yamoq_0020.py FUNKSIYALAR.sql > supabase/migrations/20261201000020_kelajak_edu.sql"""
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
    ("\n  rN int;", "\n  rN int; kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); ke int; kj int;"),
    ("          if jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi",
     "          select sum(km.keldi), sum(km.umumiy) into ke, kj from public.kelajak_moslik(m) km where km.yozilish_id = p_y;\n"
     "          if m >= kpul and coalesce(kj, 0) > 0 then\n"
     "            kel := least(ke, kj); jami := kj;   -- Kelajak edu: kelgan ÷ umumiy darslar (sanalarga qaralmaydi)\n"
     "          elsif jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi"),
])]
d = __file__.replace("yamoq_0020.py", "")
print(open(d + "0020_bosh.sql", encoding="utf-8").read() + "\n" + "\n".join(out) + "\n" + open(d + "0020_oxir.sql", encoding="utf-8").read())
