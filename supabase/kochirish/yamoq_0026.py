#!/usr/bin/env python3
"""0026: Kelajak edu — har qator alohida saqlanadi (items[].id — o'quvchi raqami, qator emas: oldin 89 dan 45 tasi qolardi);
   JSHSHIRsiz qatorni bizdagi o'quvchi + fanga biriktirish (sayt_kelajakulash); shaxs bo'yicha (JSHSHIR) turli kunlar soni.
   python3 supabase/kochirish/yamoq_0026.py FUNKSIYALAR.sql > supabase/migrations/20261201000026_kelajak_ulash.sql"""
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
--  DOSTON ACADEMY — 26-qism: Kelajak edu — har qator alohida (tartib raqami bilan); JSHSHIRsiz qatorni bizdagi o'quvchiga biriktirish.
--  Yasalgan: supabase/kochirish/yamoq_0026.py
-- =====================================================================
-- Shaxs (JSHSHIR) bo'yicha: umumiy — qatorlarning eng kattasi, kelgan / kelmagan — turli kunlar
create or replace function public.kelajak_pinfl(m date)
returns table (pinfl text, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2),
       kelm as (select e.pinfl, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2
                except select * from kel),
       u as (select d.pinfl, max(d.umumiy) umumiy from d group by 1)
  select u.pinfl, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl), u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_pinfl(date) from public, anon, authenticated;

-- Kelajak edu'dagi bolani (JSHSHIR) bizdagi reestr o'quvchi + fanga biriktirish: JSHSHIR yoziladi; bolaning bizda ikki reestr fani bo'lsa —
-- uning hamma to'garaklari tanlangan fanga (Kelajak edu bir kunni ikki to'garakda yozadi — bizda bitta fan bo'lishi mumkin)
create or replace function public.sayt_kelajakulash(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); j text := regexp_replace(coalesce(p ->> 'pinfl', ''), '\\D', '', 'g'); yz public.yozilishlar; eski text; boshqa text; t bigint; y int;
begin
  perform public.sayt_admin(c);
  if length(j) <> 14 then perform public.xato('JSHSHIR noto''g''ri'); end if;
  select * into yz from public.yozilishlar where kod = p ->> 'kod';
  if yz.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if not yz.reestr then perform public.xato('Bu o''quvchi bizda reestr emas — avval o''quvchi kartasida «Reestr» ni belgilang'); end if;
  select string_agg(o.fish, ', ') into boshqa from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id where r.jshshir = j and r.oquvchi_id <> yz.oquvchi_id;
  if boshqa is not null then perform public.xato('Bu JSHSHIR boshqa o''quvchiga yozilgan: ' || boshqa); end if;
  select jshshir into eski from public.reestr_malumot where oquvchi_id = yz.oquvchi_id;
  if eski is not null and eski <> j and not coalesce((p ->> 'majbur')::boolean, false) then
    perform public.xato_kod('Bu o''quvchida boshqa JSHSHIR yozilgan (' || eski || '). Almashtirilsinmi?', 'JSHSHIR_BOR');
  end if;
  insert into public.reestr_malumot (oquvchi_id, jshshir) values (yz.oquvchi_id, j) on conflict (oquvchi_id) do update set jshshir = excluded.jshshir;
  if (select count(*) from public.yozilishlar where oquvchi_id = yz.oquvchi_id and reestr) > 1 or coalesce((p ->> 'hammasi')::boolean, true) then
    for t in select distinct togarak_id from public.kelajak_davomat where pinfl = j loop
      insert into public.kelajak_biriktirish (pinfl, togarak_id, yozilish_id, kim) values (j, t, yz.id, (c ->> 'xodim')::uuid)
      on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
    end loop;
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_biriktirish', 'Kelajak edu bolasi biriktirildi', yz.kod, jsonb_build_object('kod', yz.kod));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true, 'kod', yz.kod);
end $$;
revoke execute on function public.sayt_kelajakulash(jsonb) from public, anon;
grant execute on function public.sayt_kelajakulash(jsonb) to authenticated;
"""
out = [yamoq("kelajak_yukla", [
    ("  select distinct on (regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, coalesce((i ->> 'id')::bigint, 0))\n"
     "         m, regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, coalesce((i ->> 'id')::bigint, 0), i ->> 'fullName',",
     "  -- har qator alohida: items[].id — o'quvchi raqami (bir o'quvchining hamma qatorida bir xil), shuning uchun kalit — qator tartibi\n"
     "  select m, regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), (i ->> 'extraActivityId')::bigint, tartib, i ->> 'fullName',"),
    ("    from jsonb_array_elements(p_items) i\n   where coalesce(regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), '') <> ''",
     "    from jsonb_array_elements(p_items) with ordinality q(i, tartib)\n   where coalesce(regexp_replace(i ->> 'pinfl', '\\D', '', 'g'), '') <> ''"),
]), yamoq("sayt_kelajak", [
    ("                     'yoz', (select jsonb_build_object(",
     "                     'shaxs', (select jsonb_build_object('umumiy', s.umumiy, 'keldi', s.keldi, 'kelmadi', s.kelmadi) from public.kelajak_pinfl(v_oy) s where s.pinfl = d.pinfl),\n"
     "                     'yoz', (select jsonb_build_object("),
    ("    'yoqlar', (select coalesce(jsonb_agg(",
     "    -- biriktirish uchun: bizdagi faol reestr o'quvchilar\n"
     "    'nomzodlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),\n"
     "                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')\n"
     "                   from public.talaba_v t where t.reestr and not t.ketgan),\n"
     "    'yoqlar', (select coalesce(jsonb_agg("),
])]
print(BOSH + "\n" + "\n".join(out))
