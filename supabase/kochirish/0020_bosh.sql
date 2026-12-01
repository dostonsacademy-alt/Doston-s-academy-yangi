-- =====================================================================
--  DOSTON ACADEMY — 20-qism: Kelajak edu davomati (Chrome kengaytmasi orqali)
--  • Kengaytma kelajak.uzedu.uz sahifasi ochiq bo'lganda GetAllStudentAttendances javobini shu yerga yuboradi (kelajak_yukla).
--  • Moslash: o'quvchi — JSHSHIR (reestr_malumot), to'garak — admin bizdagi guruhga biriktiradi (kelajak_togarak.guruh_id).
--  • Sanalarga qaralmaydi: oy bo'yicha umumiy darslar va kelganlar soni olinadi.
--  • Pul: KELAJAK_PUL_OYI (2026-12) dan boshlab reestr summasi = tarif × kelgan ÷ Kelajak edu'dagi umumiy darslar.
--    Undan oldingi oylar (noyabr) — faqat hisobot / solishtirish uchun.
--  Yasalgan: supabase/kochirish/yamoq_0020.py
-- =====================================================================
insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('KELAJAK_PUL_OYI', '"2026-12-01"', 'Shu oydan boshlab reestr puli Kelajak edu davomati bo''yicha (oldingilari — faqat hisobot)'),
  ('KELAJAK_HOLAT', '{"keldi":[2],"kelmadi":[1],"rejada":[3]}', 'Kelajak edu attendanceStatus kodlari: keldi / kelmadi / dars bor, hali o''tilmagan (qolganlari — dars yo''q)')
on conflict (kalit) do nothing;

create table public.kelajak_togarak (
  id         bigint primary key,                  -- extraActivityId
  nom        text not null,
  yonalish   text,
  turi       text,
  guruh_id   int references public.guruhlar (id), -- bizdagi qaysi guruh (admin biriktiradi)
  oxirgi     timestamptz not null default now()
);
create table public.kelajak_davomat (
  oy          date   not null,
  pinfl       text   not null,
  togarak_id  bigint not null references public.kelajak_togarak (id),
  kelajak_id  bigint,
  fish        text,
  holatlar    jsonb  not null default '[]',        -- [{s: attendanceStatus, k: kun}]
  yangilangan timestamptz not null default now(),
  primary key (oy, pinfl, togarak_id)
);
create table public.kelajak_kalit (
  id      serial primary key,
  xesh    text not null,
  yaratdi uuid references public.xodimlar (id),
  vaqt    timestamptz not null default now(),
  faol    boolean not null default true
);
create table public.kelajak_sinx (
  id            bigserial primary key,
  vaqt          timestamptz not null default now(),
  oy            date,
  soni          int,
  token_tugash  timestamptz,
  izoh          text
);
do $$ declare t text; begin
  foreach t in array array['kelajak_togarak', 'kelajak_davomat', 'kelajak_kalit', 'kelajak_sinx'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- Kunlik holatlardan sonlar (kodlar KELAJAK_HOLAT sozlamasidan — keyin o'zgarsa, qayta yuklash shart emas)
create or replace function public.kelajak_son(h jsonb) returns table (umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[3]}') j),
       s as (select (e ->> 's')::int s from jsonb_array_elements(coalesce(h, '[]')) e)
  select count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'rejada')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k))::int
    from s
$$;

-- Moslash: Kelajak edu qatori → bizdagi reestr yozilish (JSHSHIR + to'garak → guruh; to'garak biriktirilmagan bo'lsa —
-- o'quvchining shu oyda bitta reestr yozilishi bo'lsa, o'sha)
create or replace function public.kelajak_moslik(m date)
returns table (pinfl text, togarak_id bigint, yozilish_id int, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with d as (select d.*, t.guruh_id, s.* from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
             cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, y.oquvchi_id, r.jshshir from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
              where y.reestr and r.jshshir is not null
                and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id,
         case when d.guruh_id is not null then
                (select ry.id from ry where ry.jshshir = d.pinfl and exists (select 1 from public.azolik a where a.yozilish_id = ry.id and a.guruh_id = d.guruh_id
                   and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)) limit 1)
              else (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1) end,
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d
$$;
revoke execute on function public.kelajak_son(jsonb) from public, anon, authenticated;
revoke execute on function public.kelajak_moslik(date) from public, anon, authenticated;
