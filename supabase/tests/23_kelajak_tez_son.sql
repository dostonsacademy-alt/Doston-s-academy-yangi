-- Sinov (62-qism): tezlashtirilgan kelajak_kunlar / kelajak_son eskisi bilan bir xil javob beradi. Eski (40-qism) SQL ko'rinishi shu yerda nusxa qilingan.
begin;
create function pg_temp.kunlar_eski(h jsonb) returns text language sql immutable as $$
  with c as (select extract(isodow from left(x ->> 'k', 10)::date)::int d, count(*) n
               from jsonb_array_elements(coalesce(h, '[]')) x where public.kelajak_h((x ->> 's')::int) is not null and x ? 'k' group by 1)
  select coalesce(string_agg(d::text, '' order by d), '') from c where n >= (select max(n) - 1 from c) $$;
create function pg_temp.son_eski(h jsonb) returns table (umumiy int, keldi int, kelmadi int, otilgan int) language sql immutable as $$
  with a as (select pg_temp.kunlar_eski(h) p),
       t as (select public.kelajak_h((x ->> 's')::int) hh, coalesce(position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in a.p) > 0, true) asos
               from jsonb_array_elements(coalesce(h, '[]')) x, a),
       c as (select count(*) filter (where hh is not null and asos) u, count(*) filter (where hh = 2) k,
                    greatest(count(*) filter (where hh = 1) - count(*) filter (where hh = 2 and not asos), 0) km from t)
  select u::int, least(k, u)::int, least(km, greatest(u - k, 0))::int, (least(k, u) + least(km, greatest(u - k, 0)))::int from c $$;
create temp table h as select null::jsonb j union all select '[]' union all select '[{"s":2}]' union all select '[{"k":null,"s":1}]' union all select '[{"k":"2026-12-01T00:00:00","s":2},{"k":"2026-12-02"}]' union all select '[{"k":"2026-12-01","s":9}]';
select setseed(0.62) \g /dev/null
-- 3000 ta tasodifiy oy: har xil grafik, qo'shimcha kunlar, takror kun, sanasiz va noma'lum holatlar
insert into h select (select jsonb_agg(case when random() < .02 then jsonb_build_object('s', 2) else jsonb_build_object('k', to_char(date '2026-12-01' + (random() * 30)::int, 'YYYY-MM-DD') || case when random() < .3 then 'T00:00:00+05:00' else '' end,
    's', case when i % 7 = any (case g % 4 when 0 then array[1,3,5] when 1 then array[2,4,6] when 2 then array[1,2,3,4,5,6] else array[0,2] end) then (random() * 3)::int else 4 end) end) from generate_series(1, 5 + g % 40) i) from generate_series(1, 3000) g;
select case when count(*) = 3006 and count(*) filter (where pg_temp.kunlar_eski(j) is distinct from public.kelajak_kunlar(j)) = 0 then 'PASS' else 'FAIL' end || '  dars kunlari eskisi bilan bir xil' from h;
select case when count(*) = 3006 and count(*) filter (where (e.*) is distinct from (y.*)) = 0 then 'PASS' else 'FAIL' end || '  umumiy / keldi / kelmadi / o''tilgan eskisi bilan bir xil' from h, lateral pg_temp.son_eski(j) e, lateral public.kelajak_son(j) y;
select case when count(distinct (y.*)::text) > 100 then 'PASS' else 'FAIL' end || '  sinov ma''lumoti har xil' from h, lateral public.kelajak_son(j) y;
select case when bool_and(provolatile = 'i') and not has_function_privilege('anon', 'public.kelajak_son(jsonb)', 'execute') and not has_function_privilege('authenticated', 'public.kelajak_kunlar(jsonb)', 'execute') then 'PASS' else 'FAIL' end || '  huquqlar o''zgarmagan'
  from pg_proc where oid in ('public.kelajak_son(jsonb)'::regprocedure, 'public.kelajak_kunlar(jsonb)'::regprocedure);
rollback;
