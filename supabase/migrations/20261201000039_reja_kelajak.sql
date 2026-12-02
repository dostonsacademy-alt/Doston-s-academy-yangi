-- =====================================================================
--  DOSTON ACADEMY — 39-qism: oylik reja va qo'shimcha darslar — faqat Kelajak edu bo'yicha
--   • asosiy grafik — Kelajak edu'dagi hafta kunlari (oyda deyarli har haftada bor kunlar: toq Du-Chor-Ju yoki juft Se-Pay-Sha);
--     bitta-ikkita qo'shimcha kun (masalan, toq grafikda juft kuni) asosiy grafikka kirmaydi
--   • oylik reja (umumiy) — faqat asosiy grafik kunlari (13 / 14); qo'shimcha kun rejani oshirmaydi
--   • qo'shimcha kunda kelsa — keldi soniga qo'shiladi va boshdagi «kelmadi» o'rnini to'ldiradi; keldi rejadan oshmaydi
--   • Kelajak edu har kuni dars qo'ysa (asosiy grafik haftada 3 kundan ko'p) — reja guruh dars kunlari bo'yicha (13 / 14)
--   • bola-fan moslash (kunlar bo'yicha) qo'shimcha kundan buzilmaydi
-- =====================================================================

-- Asosiy grafik: hafta kunlari (ISO 1 Du … 7 Ya), oyda eng ko'p uchraganidan ko'pi bilan 1 ta kam bo'lganlar
create or replace function public.kelajak_kunlar(h jsonb) returns text
language sql stable security definer set search_path = public as $$
  with c as (select extract(isodow from left(x ->> 'k', 10)::date)::int d, count(*) n
               from jsonb_array_elements(coalesce(h, '[]')) x where public.kelajak_h((x ->> 's')::int) is not null and x ? 'k' group by 1)
  select coalesce(string_agg(d::text, '' order by d), '') from c where n >= (select max(n) - 1 from c)
$$;

-- Bir qator: umumiy — asosiy grafik kunlari; keldi — hammasi; kelmadi — qo'shimcha kunda kelganlar soniga kamayadi
create or replace function public.kelajak_son(h jsonb)
returns table (umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with a as (select public.kelajak_kunlar(h) p),
       t as (select public.kelajak_h((x ->> 's')::int) hh, coalesce(position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in a.p) > 0, true) asos
               from jsonb_array_elements(coalesce(h, '[]')) x, a),
       c as (select count(*) filter (where hh is not null and asos) u, count(*) filter (where hh = 2) k,
                    greatest(count(*) filter (where hh = 1) - count(*) filter (where hh = 2 and not asos), 0) km from t)
  select u::int, least(k, u)::int, least(km, greatest(u - k, 0))::int, (least(k, u) + least(km, greatest(u - k, 0)))::int from c
$$;

-- Yozilish (bizdagi fan) bo'yicha — pul shu bo'yicha
create or replace function public.kelajak_yozilish(m date)
returns table (yozilish_id int, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       kl as (select jsonb_array_elements_text(j -> 'keldi')::int s from k),
       km as (select jsonb_array_elements_text(j -> 'kelmadi')::int s from k),
       r as (select km2.yozilish_id, km2.umumiy, km2.kunlar, d.holatlar from public.kelajak_moslik(m) km2
               join public.kelajak_davomat d on d.oy = m and d.pinfl = km2.pinfl and d.togarak_id = km2.togarak_id and d.kelajak_id = km2.kelajak_id
              where km2.yozilish_id is not null),
       e as (select r.yozilish_id, (x ->> 's')::int s, left(x ->> 'k', 10) kun, position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in r.kunlar) > 0 asos
               from r cross join lateral jsonb_array_elements(r.holatlar) x),
       -- har kun bir marta: kelgan bo'lsa — keldi; qo'shimcha (asosiy grafikdan tashqari) kunda kelgani boshdagi «kelmadi» o'rnini to'ldiradi
       kun as (select e.yozilish_id, e.kun, bool_or(e.s in (select s from kl)) kel, bool_or(e.s in (select s from km)) kelm, bool_or(e.asos) asos from e group by e.yozilish_id, e.kun),
       sv as (select kun.yozilish_id, count(*) filter (where kel) kel, count(*) filter (where kelm and not kel) kelm, count(*) filter (where kel and not asos) qosh from kun group by kun.yozilish_id),
       u as (select r.yozilish_id, case when bool_and(length(r.kunlar) <= 3) then max(r.umumiy)
                                        else coalesce(public.reestr_reja(r.yozilish_id, m), max(r.umumiy)) end umumiy from r group by 1),
       z as (select u.yozilish_id, u.umumiy, least(coalesce(sv.kel, 0), u.umumiy) kel, greatest(coalesce(sv.kelm, 0) - coalesce(sv.qosh, 0), 0) kelm
               from u left join sv on sv.yozilish_id = u.yozilish_id)
  select z.yozilish_id, z.umumiy::int, z.kel::int, least(z.kelm, z.umumiy - z.kel)::int, (z.kel + least(z.kelm, z.umumiy - z.kel))::int from z
$$;

-- Kelajak'dagi har fan (to'garak) bo'yicha — sahifadagi «1 / 14»
create or replace function public.kelajak_tg(m date)
returns table (pinfl text, togarak_id bigint, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       kl as (select jsonb_array_elements_text(j -> 'keldi')::int s from k),
       km as (select jsonb_array_elements_text(j -> 'kelmadi')::int s from k),
       d as (select d.pinfl, d.togarak_id, s.umumiy, public.kelajak_kunlar(d.holatlar) kunlar, d.holatlar
               from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.togarak_id, (x ->> 's')::int s, left(x ->> 'k', 10) kun, position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in d.kunlar) > 0 asos
               from d cross join lateral jsonb_array_elements(d.holatlar) x),
       -- har kun bir marta: kelgan bo'lsa — keldi; qo'shimcha (asosiy grafikdan tashqari) kunda kelgani boshdagi «kelmadi» o'rnini to'ldiradi
       kun as (select e.pinfl, e.togarak_id, e.kun, bool_or(e.s in (select s from kl)) kel, bool_or(e.s in (select s from km)) kelm, bool_or(e.asos) asos from e group by e.pinfl, e.togarak_id, e.kun),
       sv as (select kun.pinfl, kun.togarak_id, count(*) filter (where kel) kel, count(*) filter (where kelm and not kel) kelm, count(*) filter (where kel and not asos) qosh from kun group by kun.pinfl, kun.togarak_id),
       mm as (select k2.pinfl, k2.togarak_id, max(public.reestr_reja(k2.yozilish_id, m)) reja from public.kelajak_moslik(m) k2 where k2.yozilish_id is not null group by 1, 2),
       u as (select d.pinfl, d.togarak_id, case when bool_and(length(d.kunlar) <= 3) then max(d.umumiy) else coalesce(max(mm.reja), max(d.umumiy)) end umumiy
               from d left join mm on mm.pinfl = d.pinfl and mm.togarak_id = d.togarak_id group by 1, 2),
       z as (select u.pinfl, u.togarak_id, u.umumiy, least(coalesce(sv.kel, 0), u.umumiy) kel, greatest(coalesce(sv.kelm, 0) - coalesce(sv.qosh, 0), 0) kelm
               from u left join sv on sv.pinfl = u.pinfl and sv.togarak_id = u.togarak_id)
  select z.pinfl, z.togarak_id, z.umumiy::int, z.kel::int, least(z.kelm, z.umumiy - z.kel)::int from z
$$;

-- Reja — kelajak_yozilish bilan bir xil (pul va «Hisobga» shu son bo'yicha)
create or replace function public.reestr_holat(m date, b date)
returns table (yozilish_id int, pinfl text, reja int, keldi int, kelmadi int, qolgan int)
language sql stable security definer set search_path = public as $$
  with mm as (select * from public.kelajak_moslik(m) where yozilish_id is not null),
       ky as (select * from public.kelajak_yozilish(m)),
       e as (select mm.yozilish_id, d.pinfl, left(x ->> 'k', 10)::date kun, public.kelajak_h((x ->> 's')::int) h
               from public.kelajak_davomat d
               join mm on mm.pinfl = d.pinfl and mm.togarak_id = d.togarak_id and mm.kelajak_id = d.kelajak_id
               cross join lateral jsonb_array_elements(d.holatlar) x
              where d.oy = m),
       k as (select e.yozilish_id, min(e.pinfl) pinfl, e.kun, max(e.h) h from e where e.h is not null group by e.yozilish_id, e.kun)
  select k.yozilish_id, min(k.pinfl), coalesce(max(ky.umumiy), public.reestr_reja(k.yozilish_id, m), count(*))::int,
         count(*) filter (where k.h = 2)::int, count(*) filter (where k.h = 1)::int, count(*) filter (where k.h = 0 and k.kun > b)::int
    from k left join ky on ky.yozilish_id = k.yozilish_id group by k.yozilish_id
$$;

revoke execute on function public.kelajak_kunlar(jsonb), public.kelajak_son(jsonb), public.kelajak_yozilish(date), public.kelajak_tg(date),
  public.reestr_holat(date, date) from public, anon, authenticated;
