-- =====================================================================
--  DOSTON ACADEMY — 40-qism: Kelajak edu sahifasi tezligi (8 soniyalik chegaradan oshib ketardi)
--   • kelajak_h, kelajak_kunlar, kelajak_son — oddiy (inline bo'ladigan) funksiyalar, sozlama har chaqiruvda o'qilmaydi
--   • sayt_kelajak: og'ir hisoblar (kelajak_tg, kelajak_yozilish, …) har qator uchun emas — bir marta
-- =====================================================================
-- Kelajak edu holati → 2 keldi, 1 kelmadi, 0 dars bor (rejada / belgilanmagan), null — dars yo'q (4)
create or replace function public.kelajak_h(s int) returns int
language sql immutable as $$ select case s when 2 then 2 when 1 then 1 when 0 then 0 when 3 then 0 end $$;

create or replace function public.kelajak_kunlar(h jsonb) returns text
language sql immutable as $$
  with c as (select extract(isodow from left(x ->> 'k', 10)::date)::int d, count(*) n
               from jsonb_array_elements(coalesce(h, '[]')) x where public.kelajak_h((x ->> 's')::int) is not null and x ? 'k' group by 1)
  select coalesce(string_agg(d::text, '' order by d), '') from c where n >= (select max(n) - 1 from c)
$$;

create or replace function public.kelajak_son(h jsonb)
returns table (umumiy int, keldi int, kelmadi int, otilgan int)
language sql immutable as $$
  with a as (select public.kelajak_kunlar(h) p),
       t as (select public.kelajak_h((x ->> 's')::int) hh, coalesce(position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in a.p) > 0, true) asos
               from jsonb_array_elements(coalesce(h, '[]')) x, a),
       c as (select count(*) filter (where hh is not null and asos) u, count(*) filter (where hh = 2) k,
                    greatest(count(*) filter (where hh = 1) - count(*) filter (where hh = 2 and not asos), 0) km from t)
  select u::int, least(k, u)::int, least(km, greatest(u - k, 0))::int, (least(k, u) + least(km, greatest(u - k, 0)))::int from c
$$;

CREATE OR REPLACE FUNCTION public.sayt_kelajak(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
        tarif bigint := (select narx from public.reestr_narx where oydan <= v_oy order by oydan desc limit 1);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy),
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'fanlar', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom) order by f.tartib, f.id), '[]') from public.fanlar f where f.faol),
    -- «Fanga qo'shish» uchun: faol guruhlar (fan, dars kunlari ISO)
    'guruhlarK', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom, 'fan', g.fan_id, 'kunlar', public.kunlar_iso(g.dars_kunlari),
                   'oqt', coalesce((select x.ism from public.xodimlar x where x.id = g.oqituvchi_id), '')) order by g.nom), '[]') from public.guruhlar g where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'fan', t.fan_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (with tg as materialized (select * from public.kelajak_tg(v_oy)), kg as materialized (select * from public.kelajak_guruh(v_oy)),
                      kp as materialized (select * from public.kelajak_pinfl(v_oy)), ky as materialized (select * from public.kelajak_yozilish(v_oy)),
                      km as materialized (select * from public.kelajak_moslik(v_oy))
                 select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda, 'kunlar', k.kunlar,
                     'tg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from tg g where g.pinfl = d.pinfl and g.togarak_id = d.togarak_id),
                     'tgQolda', (select f.yozilish_id is not null from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id),
                     'kg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from kg g where g.pinfl = d.pinfl and g.kunlar = k.kunlar),
                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom,
                                     'guruh', (select g2.nom || ' · ' || public.kunlar_matn(g2.dars_kunlari) from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                                where a2.yozilish_id = y2.id and a2.tugash is null order by a2.boshlanish desc limit 1)) order by f2.tartib), '[]')
                                   from public.reestr_malumot r2 join public.yozilishlar y2 on y2.oquvchi_id = r2.oquvchi_id and y2.reestr and y2.holat = 'Faol'
                                   join public.fanlar f2 on f2.id = y2.fan_id where r2.jshshir = d.pinfl), 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'fan', (select nom from public.fanlar where id = y.fan_id), 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     -- 37-qism: shu qatordagi dars kunlari va holati: [kun, holat] (4 — dars yo'q — kirmaydi)
                     'hl', (select coalesce(jsonb_agg(jsonb_build_array(left(x ->> 'k', 10), (x ->> 's')::int) order by x ->> 'k'), '[]') from jsonb_array_elements(d.holatlar) x
                             where (x ->> 's')::int in (select jsonb_array_elements_text(j)::int from jsonb_each(coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}')) e(n, j))),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', (select case when k2.umumiy = 0 then null when k2.keldi >= k2.umumiy then coalesce(y.reestr_tarif, tarif)
                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k2.keldi / k2.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end
                                       from ky k2 where k2.yozilish_id = y.id),
                     -- yozilish bo'yicha (turli kunlar bir martadan): birlashgan qator uchun
                     'shaxs', (select jsonb_build_object('umumiy', s.umumiy, 'keldi', s.keldi, 'kelmadi', s.kelmadi) from kp s where s.pinfl = d.pinfl),
                     'yoz', (select jsonb_build_object('umumiy', k3.umumiy, 'keldi', k3.keldi, 'kelmadi', k3.kelmadi) from ky k3 where k3.yozilish_id = y.id),
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'fan' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join km k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id and k.kelajak_id = d.kelajak_id
                   left join public.yozilishlar y on y.id = k.yozilish_id left join public.oquvchilar o on o.id = y.oquvchi_id
                   left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = v_oy
                  where d.oy = v_oy),
    -- bizda reestr, lekin Kelajak edu'da topilmadi
    -- biriktirish uchun: bizdagi faol reestr o'quvchilar
    'nomzodlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                   from public.talaba_v t where t.reestr and not t.ketgan),
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and t.id not in (select k.yozilish_id from public.kelajak_moslik(v_oy) k where k.yozilish_id is not null)));
end $function$;

revoke execute on function public.kelajak_h(int), public.kelajak_kunlar(jsonb), public.kelajak_son(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_kelajak(jsonb) to authenticated;
