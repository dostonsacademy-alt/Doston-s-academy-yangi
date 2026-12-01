#!/usr/bin/env python3
"""0025: Kelajak edu — bir o'quvchi + bir fan bo'yicha kelgan kunlar BIR MARTADAN sanaladi.
   Kelajak edu bir kunni bir nechta to'garakda (masalan «Yosh matematiklar» va «Rus tili kursi») bir vaqtda yozadi —
   qatorlar bo'yicha qo'shilsa ikki barobar chiqadi. Umumiy darslar — qatorlarning eng kattasi (odatda 13).
   python3 supabase/kochirish/yamoq_0025.py FUNKSIYALAR.sql > supabase/migrations/20261201000025_kelajak_turli_kun.sql"""
import re, sys
fn = {}
for q in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", open(sys.argv[1], encoding="utf-8").read()):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", q)
    if m: fn[m.group(1)] = q.strip()
def yamoq(nom, juftlar):
    t = fn[nom]
    for eski, yangi in juftlar:
        if t.count(eski) != 1: sys.exit(f"{nom}: «{eski[:70]}» {t.count(eski)} marta")
        t = t.replace(eski, yangi)
    return t + ";\n"
BOSH = """-- =====================================================================
--  DOSTON ACADEMY — 25-qism: Kelajak edu — kelgan kunlar o'quvchi + fan bo'yicha bir martadan (turli sanalar).
--  Kelajak edu bir kunni ikki to'garakda bir vaqtda yozadi (noyabr: 183 ta kelgan kunning 159 tasi takror) —
--  qatorlar qo'shilsa ikki barobar chiqardi. Yasalgan: supabase/kochirish/yamoq_0025.py
-- =====================================================================
create or replace function public.kelajak_yozilish(m date)
returns table (yozilish_id int, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       r as (select km.yozilish_id, km.umumiy, d.holatlar from public.kelajak_moslik(m) km
               join public.kelajak_davomat d on d.oy = m and d.pinfl = km.pinfl and d.togarak_id = km.togarak_id and d.kelajak_id = km.kelajak_id
              where km.yozilish_id is not null),
       e as (select r.yozilish_id, (x ->> 's')::int s, x ->> 'k' kun from r cross join lateral jsonb_array_elements(r.holatlar) x),
       kun as (select e.yozilish_id,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)) kel,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k)
                                                      and not exists (select 1 from e e2 where e2.yozilish_id = e.yozilish_id and e2.kun = e.kun
                                                                       and e2.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k))) kelm
                 from e group by 1),
       u as (select r.yozilish_id, max(r.umumiy) umumiy from r group by 1)
  select u.yozilish_id, u.umumiy, least(coalesce(kun.kel, 0), u.umumiy)::int,
         least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy))::int,
         (least(coalesce(kun.kel, 0), u.umumiy) + least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy)))::int
    from u left join kun on kun.yozilish_id = u.yozilish_id
$$;
revoke execute on function public.kelajak_yozilish(date) from public, anon, authenticated;
"""
out = [yamoq("hisobla", [
    ("select least(sum(km.keldi), max(km.umumiy)), max(km.umumiy) into ke, kj from public.kelajak_moslik(m) km where km.yozilish_id = p_y;",
     "select ky.keldi, ky.umumiy into ke, kj from public.kelajak_yozilish(m) ky where ky.yozilish_id = p_y;   -- turli kunlar bir martadan"),
]), yamoq("oy_tahlil", [
    ("    select k.yozilish_id, max(k.umumiy) jami, least(sum(k.keldi), max(k.umumiy)) kel, sum(k.kelmadi) yoq, least(sum(k.otilgan), max(k.umumiy)) otilgan\n"
     "      from public.kelajak_moslik(p_oy) k where kp and k.yozilish_id is not null group by 1),",
     "    select k.yozilish_id, k.umumiy jami, k.keldi kel, k.kelmadi yoq, k.otilgan from public.kelajak_yozilish(p_oy) k where kp),"),
]), yamoq("sayt_jurnal", [
    ("  with km as (select k.yozilish_id, least(sum(k.keldi), max(k.umumiy)) kel, max(k.umumiy) jami\n"
     "                from public.kelajak_moslik(oy) k where kp and k.yozilish_id is not null group by 1),",
     "  with km as (select k.yozilish_id, k.keldi kel, k.umumiy jami from public.kelajak_yozilish(oy) k where kp),"),
]), yamoq("sayt_kelajak", [
    ("'kelajakSumma', (select case when y.id is null or max(k2.umumiy) = 0 then null when least(sum(k2.keldi), max(k2.umumiy)) >= max(k2.umumiy) then coalesce(y.reestr_tarif, tarif)\n"
     "                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * least(sum(k2.keldi), max(k2.umumiy)) / max(k2.umumiy), public.soz_son('REESTR_YAXLITLASH', 1000)) end\n"
     "                                       from public.kelajak_moslik(v_oy) k2 where k2.yozilish_id = y.id),",
     "'kelajakSumma', (select case when k2.umumiy = 0 then null when k2.keldi >= k2.umumiy then coalesce(y.reestr_tarif, tarif)\n"
     "                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k2.keldi / k2.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end\n"
     "                                       from public.kelajak_yozilish(v_oy) k2 where k2.yozilish_id = y.id),\n"
     "                     -- yozilish bo'yicha (turli kunlar bir martadan): birlashgan qator uchun\n"
     "                     'yoz', (select jsonb_build_object('umumiy', k3.umumiy, 'keldi', k3.keldi, 'kelmadi', k3.kelmadi) from public.kelajak_yozilish(v_oy) k3 where k3.yozilish_id = y.id),"),
])]
print(BOSH + "\n" + "\n".join(out))
