-- =====================================================================
--  DOSTON ACADEMY — 16-qism: oyni yopish (admin tasdig'i bilan), yopilgan oy qulfi,
--  ketib-qaytgan o'quvchilar hisobi, zarar ustma-ust qo'shilishi tuzatildi, reestr — oyda 13 dars.
--  Fayl supabase/kochirish/yamoq_0016.py bilan yasalgan (bosh + yangilangan funksiyalar + oxir).
-- =====================================================================

-- Reestr: davlat oyiga shuncha dars bo'yicha to'laydi (14 ta dars bo'lsa ham 13 tasi hisobga olinadi)
insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('REESTR_DARS_SONI', '13', 'Reestr: oyda hisobga olinadigan darslar soni (summa = tarif × keldi ÷ shu son)')
on conflict (kalit) do nothing;

create or replace function public.oy_nomi(d date) returns text
language sql immutable set search_path = public as $$
  select (array['Yanvar','Fevral','Mart','Aprel','May','Iyun','Iyul','Avgust','Sentabr','Oktabr','Noyabr','Dekabr'])[extract(month from d)::int]
         || ' ' || extract(year from d)::int
$$;

create or replace function public.oy_yopiqmi(d date) returns boolean
language sql stable security definer set search_path = public as $$
  select d is not null and exists (select 1 from public.oy_yopish where oy = public.oy_boshi(d))
$$;
