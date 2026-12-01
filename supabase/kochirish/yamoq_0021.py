#!/usr/bin/env python3
"""0021: Kelajak edu — to'garak fanga biriktiriladi (guruhga emas), istisno — o'quvchi bo'yicha qo'lda;
   bir o'quvchining bir to'garakdagi bir nechta qatori saqlanadi; holat 0 ham umumiy darslarga kiradi.
   python3 supabase/kochirish/yamoq_0021.py HISOBLA.sql > supabase/migrations/20261201000021_kelajak_fan.sql
   HISOBLA.sql — bazadagi hisobla() matni (pg_get_functiondef). kelajak_yukla / sayt_kelajak — 0020_oxir.sql dan olinadi."""
import re, sys
d = __file__.replace("yamoq_0021.py", "")
def ol(matn, nom):
    i = matn.index(f"create or replace function public.{nom}("); j = matn.index("end $$;", i) + len("end $$;")
    return matn[i:j]
def yamoq(t, nom, juftlar):
    for eski, yangi, *n in juftlar:
        k = t.count(eski)
        if k != (n[0] if n else 1): sys.exit(f"{nom}: «{eski[:60]}» {k} marta")
        t = t.replace(eski, yangi)
    return t
oxir20 = open(d + "0020_oxir.sql", encoding="utf-8").read()
hisobla = open(sys.argv[1], encoding="utf-8").read().strip() + ";"
qism = []
qism.append(yamoq(hisobla, "hisobla", [
    # bir fanga bir nechta qator (masalan ikki to'garak / guruh almashgan): umumiy — eng kattasi, kelgan — yig'indisi (umumiydan oshmaydi)
    ("select sum(km.keldi), sum(km.umumiy) into ke, kj from public.kelajak_moslik(m) km where km.yozilish_id = p_y;",
     "select least(sum(km.keldi), max(km.umumiy)), max(km.umumiy) into ke, kj from public.kelajak_moslik(m) km where km.yozilish_id = p_y;"),
]))
qism.append(yamoq(ol(oxir20, "kelajak_yukla"), "kelajak_yukla", [
    ("select distinct on (regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint)",
     "select distinct on (regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, coalesce((i ->> 'id')::bigint, 0))"),
    ("m, regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, (i ->> 'id')::bigint, i ->> 'fullName',",
     "m, regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, coalesce((i ->> 'id')::bigint, 0), i ->> 'fullName',"),
]))
qism.append(yamoq(ol(oxir20, "sayt_kelajak"), "sayt_kelajak", [
    ("'guruhlar', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom || ' · ' || f.nom) order by f.tartib, g.nom), '[]')\n"
     "                   from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.holat = 'Faol'),",
     "'fanlar', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom) order by f.tartib, f.id), '[]') from public.fanlar f where f.faol),"),
    ("'turi', coalesce(t.turi, ''), 'guruh', t.guruh_id,", "'turi', coalesce(t.turi, ''), 'fan', t.fan_id,"),
    ("'fish', d.fish, 'togarak', t.nom, 'togarakId', t.id,", "'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda,\n"
     "                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom) order by f2.tartib), '[]')\n"
     "                                   from public.reestr_malumot r2 join public.yozilishlar y2 on y2.oquvchi_id = r2.oquvchi_id and y2.reestr and y2.holat = 'Faol'\n"
     "                                   join public.fanlar f2 on f2.id = y2.fan_id where r2.jshshir = d.pinfl),"),
    ("'kod', y.kod, 'ism', o.fish,", "'kod', y.kod, 'ism', o.fish, 'fan', (select nom from public.fanlar where id = y.fan_id),"),
    # summa — yozilish bo'yicha (bir fanga bir nechta qator bo'lsa — birgalikda)
    ("'kelajakSumma', case when y.id is null or k.umumiy = 0 then null when k.keldi >= k.umumiy then coalesce(y.reestr_tarif, tarif)\n"
     "                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k.keldi / k.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end,",
     "'kelajakSumma', (select case when y.id is null or max(k2.umumiy) = 0 then null when least(sum(k2.keldi), max(k2.umumiy)) >= max(k2.umumiy) then coalesce(y.reestr_tarif, tarif)\n"
     "                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * least(sum(k2.keldi), max(k2.umumiy)) / max(k2.umumiy), public.soz_son('REESTR_YAXLITLASH', 1000)) end\n"
     "                                       from public.kelajak_moslik(v_oy) k2 where k2.yozilish_id = y.id),"),
    ("join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id",
     "join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id and k.kelajak_id = d.kelajak_id"),
    ("'holat', case when y.id is not null then 'ok'\n                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'togarak' end)",
     "'holat', case when y.id is not null then 'ok'\n                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'fan' end)"),
]))
print(open(d + "0021_bosh.sql", encoding="utf-8").read() + "\n" + "\n\n".join(qism) + "\n\n" + open(d + "0021_oxir.sql", encoding="utf-8").read())
