-- 62-qism: Kelajak edu hisobidagi ikki yordamchi funksiya tezlashtirildi. Hisob qoidasi o'zgarmagan.
-- Sabab: SQL tilidagi funksiya har chaqirilganda so'rovni qaytadan rejalaydi (bir qatorga ~2 ms). Bosh sahifa, Guruhlar, Reestr va
-- Foyda bir ochilishda uni ~100 marta, Kelajak edu sahifasi ~500 marta chaqiradi. plpgsql rejani bir marta tuzib, qayta ishlatadi.
-- Natija eskisi bilan bir xilligi: tests/23_kelajak_tez_son.sql

create or replace function public.kelajak_kunlar(h jsonb) returns text
language plpgsql immutable as $$
declare r text;
begin
  with c as (select extract(isodow from left(x ->> 'k', 10)::date)::int d, count(*) n
               from jsonb_array_elements(coalesce(h, '[]')) x where public.kelajak_h((x ->> 's')::int) is not null and x ? 'k' group by 1)
  select coalesce(string_agg(d::text, '' order by d), '') into r from c where n >= (select max(n) - 1 from c);
  return r;
end $$;

create or replace function public.kelajak_son(h jsonb) returns table (umumiy int, keldi int, kelmadi int, otilgan int)
language plpgsql immutable rows 1 as $$
declare p text := public.kelajak_kunlar(h); u bigint; k bigint; km bigint;
begin
  select count(*) filter (where t.hh is not null and t.asos), count(*) filter (where t.hh = 2),
         greatest(count(*) filter (where t.hh = 1) - count(*) filter (where t.hh = 2 and not t.asos), 0)
    into u, k, km
    from (select public.kelajak_h((x ->> 's')::int) hh, coalesce(position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in p) > 0, true) asos
            from jsonb_array_elements(coalesce(h, '[]')) x) t;
  umumiy := u; keldi := least(k, u); kelmadi := least(km, greatest(u - k, 0)); otilgan := least(k, u) + least(km, greatest(u - k, 0));
  return next;
end $$;
