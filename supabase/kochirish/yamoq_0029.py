#!/usr/bin/env python3
"""0029: Kelajak edu — fan DARS KUNLARI bo'yicha aniqlanadi (to'garak nomi emas).
   Bir bolaning qatorlari dars kunlari (Du-Chor-Ju / Se-Pay-Sha ...) bo'yicha guruhlanadi — har biri alohida fan;
   bizdagi guruhi shu kunlarda bo'lgan reestr fani bilan o'zi moslanadi, aks holda admin tanlaydi (sayt_kelajakbir / sayt_kelajakulash).
   python3 supabase/kochirish/yamoq_0029.py FUNKSIYALAR.sql > supabase/migrations/20261201000029_kelajak_kunlar.sql"""
import re, sys
fn = {}
for q in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", open(sys.argv[1], encoding="utf-8").read()):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", q)
    if m: fn[m.group(1)] = q.strip()
def yamoq(nom, juftlar):
    t = fn[nom]
    for e, y in juftlar:
        if t.count(e) != 1: sys.exit(f"{nom}: «{e[:70]}» {t.count(e)} marta")
        t = t.replace(e, y)
    return t + ";\n"
BOSH = r"""-- =====================================================================
--  DOSTON ACADEMY — 29-qism: Kelajak edu — fan dars kunlari bo'yicha (to'garak nomi muhim emas).
--  Kelajak edu bir fanni 2–3 to'garak qatorida yuritadi, bir kunni ikki to'garakda yozadi; lekin har fanning o'z dars kunlari bor
--  (masalan ingliz tili Du-Chor-Ju, matematika Se-Pay-Sha). Shuning uchun moslash: bola (JSHSHIR) + dars kunlari → bizdagi reestr fani.
--  Yasalgan: supabase/kochirish/yamoq_0029.py
-- =====================================================================
-- Kelajak qatorining dars kunlari (ISO: 1 Du … 7 Ya), masalan '135'
create or replace function public.kelajak_kunlar(h jsonb) returns text
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j)
  select coalesce(string_agg(distinct extract(isodow from (x ->> 'k')::date)::text, '' order by extract(isodow from (x ->> 'k')::date)::text), '')
    from jsonb_array_elements(coalesce(h, '[]')) x, k
   where (x ->> 's')::int in (select jsonb_array_elements_text(j -> 'keldi')::int union select jsonb_array_elements_text(j -> 'kelmadi')::int
                              union select jsonb_array_elements_text(j -> 'rejada')::int)
$$;
-- guruh dars kunlari (0 Ya … 6 Sha) → ISO matn ('135')
create or replace function public.kunlar_iso(k smallint[]) returns text
language sql immutable set search_path = public as $$
  select coalesce(string_agg(distinct (case when x = 0 then 7 else x end)::text, '' order by (case when x = 0 then 7 else x end)::text), '') from unnest(k) x
$$;

-- Qo'lda: bola + dars kunlari → bizdagi reestr yozilish
create table public.kelajak_bir_kun (
  pinfl       text not null,
  kunlar      text not null,
  yozilish_id int  not null references public.yozilishlar (id),
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  primary key (pinfl, kunlar)
);
alter table public.kelajak_bir_kun enable row level security;
revoke all on public.kelajak_bir_kun from anon, authenticated;

-- Moslash: 1) qo'lda (bola + kunlar); 2) bolaning guruhi shu kunlarda dars qiladigan yagona reestr fani;
--          3) bolaning bitta reestr fani va Kelajak'da bitta kunlar to'plami bo'lsa — o'sha
drop function public.kelajak_moslik(date);
create function public.kelajak_moslik(m date)
returns table (pinfl text, togarak_id bigint, kelajak_id bigint, kunlar text, yozilish_id int, qolda boolean, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with d as (select d.*, s.*, public.kelajak_kunlar(d.holatlar) kunlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, r.jshshir,
                     public.kunlar_iso((select g.dars_kunlari from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                         where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)
                                         order by a.boshlanish desc, a.id desc limit 1)) gk
                from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
               where y.reestr and r.jshshir is not null
                 and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id, d.kelajak_id, d.kunlar,
         coalesce((select b.yozilish_id from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar and b.yozilish_id in (select ry.id from ry)),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl and ry.gk = d.kunlar having count(*) = 1),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1
                      and (select count(distinct d2.kunlar) from d d2 where d2.pinfl = d.pinfl and d2.kunlar <> '') = 1)),
         exists (select 1 from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar),
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d where d.kunlar <> ''
$$;
revoke execute on function public.kelajak_moslik(date) from public, anon, authenticated;

-- Bola + dars kunlari bo'yicha: umumiy (qatorlarning eng kattasi), kelgan / kelmagan (turli kunlar)
create or replace function public.kelajak_guruh(m date)
returns table (pinfl text, kunlar text, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, public.kelajak_kunlar(d.holatlar) kunlar, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.kunlar, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.kunlar, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2, 3),
       kelm as (select e.pinfl, e.kunlar, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2, 3 except select * from kel),
       u as (select d.pinfl, d.kunlar, max(d.umumiy) umumiy from d where d.kunlar <> '' group by 1, 2)
  select u.pinfl, u.kunlar, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl and kel.kunlar = u.kunlar), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl and kelm.kunlar = u.kunlar),
               u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl and kel.kunlar = u.kunlar), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_guruh(date) from public, anon, authenticated;

-- Qo'lda tanlash: bola (JSHSHIR) + dars kunlari → bizdagi reestr fani (kod bo'sh — avtomatik)
create or replace function public.sayt_kelajakbir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); j text := p ->> 'pinfl'; kn text := coalesce(p ->> 'kunlar', ''); yz public.yozilishlar; y int;
begin
  perform public.sayt_admin(c);
  if coalesce(p ->> 'kod', '') = '' then
    delete from public.kelajak_bir_kun where pinfl = j and kunlar = kn;
  else
    select y2.* into yz from public.yozilishlar y2 join public.reestr_malumot r on r.oquvchi_id = y2.oquvchi_id
     where y2.kod = p ->> 'kod' and r.jshshir = j and y2.reestr;
    if yz.id is null then perform public.xato('Bu o''quvchida bunday reestr fani yo''q'); end if;
    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, yz.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_bir_kun', 'Kelajak fani tanlandi', kn, jsonb_build_object('kod', p ->> 'kod'));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $$;
"""
out = [yamoq("sayt_kelajakulash", [
    ("  if (select count(*) from public.yozilishlar where oquvchi_id = yz.oquvchi_id and reestr) > 1 or coalesce((p ->> 'hammasi')::boolean, true) then\n"
     "    for t in select distinct togarak_id from public.kelajak_davomat where pinfl = j loop\n"
     "      insert into public.kelajak_biriktirish (pinfl, togarak_id, yozilish_id, kim) values (j, t, yz.id, (c ->> 'xodim')::uuid)\n"
     "      on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();\n"
     "    end loop;\n  end if;\n",
     "  -- faqat shu dars kunlaridagi fan (bolaning boshqa kunlardagi fani — alohida tanlanadi)\n"
     "  if coalesce(p ->> 'kunlar', '') <> '' then\n"
     "    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, p ->> 'kunlar', yz.id, (c ->> 'xodim')::uuid)\n"
     "    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();\n"
     "  end if;\n"),
]), yamoq("sayt_kelajak", [
    ("'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda,",
     "'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda, 'kunlar', k.kunlar,\n"
     "                     'kg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_guruh(v_oy) g where g.pinfl = d.pinfl and g.kunlar = k.kunlar),"),
    ("'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom) order by f2.tartib), '[]')",
     "'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom,\n"
     "                                     'guruh', (select g2.nom || ' · ' || public.kunlar_matn(g2.dars_kunlari) from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id\n"
     "                                                where a2.yozilish_id = y2.id and a2.tugash is null order by a2.boshlanish desc limit 1)) order by f2.tartib), '[]')"),
])]
print(BOSH + "\n" + "\n".join(out) + """
revoke execute on function public.sayt_kelajakbir(jsonb) from public, anon;
grant execute on function public.sayt_kelajakbir(jsonb) to authenticated;
""")
