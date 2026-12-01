#!/usr/bin/env python3
"""0031: Kelajak edu — bola bo'yicha har to'garak (Kelajak'dagi fan) qaysi bizdagi fanga: kelajak_fan_bir (pinfl, to'garak → yozilish).
   Ustuvorlik: to'garak bo'yicha qo'lda → dars kunlari bo'yicha qo'lda → avtomatik (dars kunlari). Bir nechta to'garak bitta fanga bo'lishi mumkin.
   python3 supabase/kochirish/yamoq_0031.py FUNKSIYALAR.sql > supabase/migrations/20261201000031_kelajak_togarak_fan.sql"""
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
BOSH = """-- =====================================================================
--  DOSTON ACADEMY — 31-qism: Kelajak edu — bola bo'yicha har to'garak qaysi bizdagi fanga (ism ustiga bosib tanlanadi).
--  Kelajak'dagi alohida fanlar bizda bitta fan ham, alohida fanlar ham bo'lishi mumkin; bizda yo'q bo'lsa — guruhga qo'shiladi.
--  Yasalgan: supabase/kochirish/yamoq_0031.py
-- =====================================================================
create table public.kelajak_fan_bir (
  pinfl       text   not null,
  togarak_id  bigint not null references public.kelajak_togarak (id),
  yozilish_id int    not null references public.yozilishlar (id),
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  primary key (pinfl, togarak_id)
);
alter table public.kelajak_fan_bir enable row level security;
revoke all on public.kelajak_fan_bir from anon, authenticated;

-- Bola + to'garak bo'yicha (hamma kunlari): umumiy — qatorlarning eng kattasi, kelgan / kelmagan — turli kunlar
create or replace function public.kelajak_tg(m date)
returns table (pinfl text, togarak_id bigint, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, d.togarak_id, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.togarak_id, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2, 3),
       kelm as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2, 3 except select * from kel),
       u as (select d.pinfl, d.togarak_id, max(d.umumiy) umumiy from d group by 1, 2)
  select u.pinfl, u.togarak_id, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl and kelm.togarak_id = u.togarak_id),
               u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_tg(date) from public, anon, authenticated;
"""
out = [
yamoq("kelajak_moslik", [
    ("         coalesce((select b.yozilish_id from public.kelajak_bir_kun b",
     "         coalesce((select f.yozilish_id from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id and f.yozilish_id in (select ry.id from ry)),\n"
     "                  (select b.yozilish_id from public.kelajak_bir_kun b"),
    ("         exists (select 1 from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar),",
     "         exists (select 1 from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id)\n"
     "           or exists (select 1 from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar),"),
]),
yamoq("sayt_kelajakbir", [
    ("  if coalesce(p ->> 'kod', '') = '' then\n    delete from public.kelajak_bir_kun where pinfl = j and kunlar = kn;",
     "  if coalesce(p ->> 'togarak', '') <> '' then   -- to'garak bo'yicha (bola dialogi)\n"
     "    if coalesce(p ->> 'kod', '') = '' then\n"
     "      delete from public.kelajak_fan_bir where pinfl = j and togarak_id = (p ->> 'togarak')::bigint;\n"
     "    else\n"
     "      select y2.* into yz from public.yozilishlar y2 join public.reestr_malumot r on r.oquvchi_id = y2.oquvchi_id where y2.kod = p ->> 'kod' and r.jshshir = j and y2.reestr;\n"
     "      if yz.id is null then perform public.xato('Bu o''quvchida bunday reestr fani yo''q'); end if;\n"
     "      insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id, kim) values (j, (p ->> 'togarak')::bigint, yz.id, (c ->> 'xodim')::uuid)\n"
     "      on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();\n"
     "    end if;\n"
     "  elsif coalesce(p ->> 'kod', '') = '' then\n    delete from public.kelajak_bir_kun where pinfl = j and kunlar = kn;"),
]),
yamoq("sayt_kelajakqosh", [
    ("                     where d.oy = v_oy and d.pinfl = j and public.kelajak_kunlar(d.holatlar) = kn and (x ->> 's')::int in (0, 1, 2, 3)),",
     "                     where d.oy = v_oy and d.pinfl = j and (x ->> 's')::int in (0, 1, 2, 3)\n"
     "                       and (case when coalesce(p ->> 'togarak', '') <> '' then d.togarak_id = (p ->> 'togarak')::bigint else public.kelajak_kunlar(d.holatlar) = kn end)),"),
    ("  if kn <> '' then\n    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, y.id, (c ->> 'xodim')::uuid)",
     "  if coalesce(p ->> 'togarak', '') <> '' then   -- bola dialogi: shu to'garak yangi fanga\n"
     "    insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id, kim) values (j, (p ->> 'togarak')::bigint, y.id, (c ->> 'xodim')::uuid)\n"
     "    on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();\n"
     "  elsif kn <> '' then\n    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, y.id, (c ->> 'xodim')::uuid)"),
]),
yamoq("sayt_kelajak", [
    ("                     'kg', (select jsonb_build_object(",
     "                     'tg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_tg(v_oy) g where g.pinfl = d.pinfl and g.togarak_id = d.togarak_id),\n"
     "                     'tgQolda', (select f.yozilish_id is not null from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id),\n"
     "                     'kg', (select jsonb_build_object("),
]),
]
print(BOSH + "\n" + "\n".join(out) + """
-- (sayt_kelajakbir / sayt_kelajakqosh / sayt_kelajak ruxsatlari o'zgarmaydi)
""")
