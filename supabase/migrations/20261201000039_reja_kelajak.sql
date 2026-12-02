-- =====================================================================
--  DOSTON ACADEMY — 39-qism: oylik reja — Kelajak edu odatdagi grafik qo'ygan bo'lsa (haftada ≤ 3 kun) uning soni olinadi
--  (bizdagi guruh kunlari boshqacha bo'lsa ham pul o'zgarmaydi); har kuni / tartibsiz bo'lsa — guruh dars kunlari bo'yicha.
-- =====================================================================
CREATE OR REPLACE FUNCTION public.kelajak_yozilish(m date)
 RETURNS TABLE(yozilish_id integer, umumiy integer, keldi integer, kelmadi integer, otilgan integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       r as (select km.yozilish_id, km.umumiy, km.kunlar, d.holatlar from public.kelajak_moslik(m) km
               join public.kelajak_davomat d on d.oy = m and d.pinfl = km.pinfl and d.togarak_id = km.togarak_id and d.kelajak_id = km.kelajak_id
              where km.yozilish_id is not null),
       e as (select r.yozilish_id, (x ->> 's')::int s, x ->> 'k' kun from r cross join lateral jsonb_array_elements(r.holatlar) x),
       kun as (select e.yozilish_id,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)) kel,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k)
                                                      and not exists (select 1 from e e2 where e2.yozilish_id = e.yozilish_id and e2.kun = e.kun
                                                                       and e2.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k))) kelm
                 from e group by 1),
       -- 39-qism: umumiy — oylik reja. Kelajak edu odatdagi grafik (haftada ≤ 3 kun: toq / juft) — uning soni;
       -- har kuni / tartibsiz dars qo'ygan bo'lsa — bizdagi guruh dars kunlari bo'yicha (13 / 14), kelganlar shundan oshmaydi
       u as (select r.yozilish_id, case when bool_and(length(r.kunlar) <= 3) then max(r.umumiy)
                                        else coalesce(public.reestr_reja(r.yozilish_id, m), max(r.umumiy)) end umumiy from r group by 1)
  select u.yozilish_id, u.umumiy, least(coalesce(kun.kel, 0), u.umumiy)::int,
         least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy))::int,
         (least(coalesce(kun.kel, 0), u.umumiy) + least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy)))::int
    from u left join kun on kun.yozilish_id = u.yozilish_id
$function$;

CREATE OR REPLACE FUNCTION public.kelajak_tg(m date)
 RETURNS TABLE(pinfl text, togarak_id bigint, umumiy integer, keldi integer, kelmadi integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, d.togarak_id, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.togarak_id, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2, 3),
       kelm as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2, 3 except select * from kel),
       -- 39-qism: biriktirilgan bo'lsa — bizdagi fanning oylik rejasi
       mm as (select km.pinfl, km.togarak_id, max(public.reestr_reja(km.yozilish_id, m)) reja from public.kelajak_moslik(m) km where km.yozilish_id is not null group by 1, 2),
       u as (select d.pinfl, d.togarak_id, case when bool_and(length(public.kelajak_kunlar(d.holatlar)) <= 3) then max(d.umumiy) else coalesce(max(mm.reja), max(d.umumiy)) end umumiy
               from d left join mm on mm.pinfl = d.pinfl and mm.togarak_id = d.togarak_id group by 1, 2)
  select u.pinfl, u.togarak_id, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl and kelm.togarak_id = u.togarak_id),
               u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy))::int
    from u
$function$;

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

revoke execute on function public.kelajak_yozilish(date), public.kelajak_tg(date), public.reestr_holat(date, date) from public, anon, authenticated;
