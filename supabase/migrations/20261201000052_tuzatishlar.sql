-- DOSTON ACADEMY — 52-qism: tekshiruvda topilgan xatolar (sinov: tests/14_tuzatishlar.sql)
--  1) Kelajak edu bo'sh javob bersa — oy davomati va reestr puli o'chib ketmaydi
--  2) Aralash guruh (oddiy + reestr): Kelajak edu'dan tushgan belgi darsni «o'tilgan» qilib qo'ymaydi —
--     o'qituvchi belgilamagan kuni ota-onalarga yolg'on «bugun kelmadi» ketardi, dars «belgilanmagan» ro'yxatidan tushib qolardi
--  3) Reestr bolaga vazifa belgilansa davomati «kelmadi» bo'lib qolmaydi; Kelajak belgisi kelgusi darslarga yozilmaydi
--  4) Guruh dars kunlari oy o'rtasida o'zgarsa — o'tgan kunlarga soxta darslar yaratilmaydi
--  5) O'quvchilar ro'yxatidagi davomat %: belgilanmagan (kelmagan) darslar ham hisobga kiradi
--  6) Takror so'rov (internet uzilib qayta bosilganda) — to'lov / oylik / xarajat / davlat to'lovi bir marta yoziladi
--  7) PIN: xesh saytdan o'qilmaydi; 5 xatodan keyin sessiya ochilmaydi
--  8) Kelgusi sanali to'lov yo'q; «oldingi qarz» bo'sh (null) kelsa o'chmaydi; o'qituvchisiz guruh puli hisobot jamisida
--  9) Kelajak edu chala javob bersa (masalan 44 qator o'rniga 16) — to'liq ro'yxat almashtirilmaydi
-- 10) Markaz telefoni: raqamlar soni tekshiriladi; jurnalga PIN xeshi yozilmaydi

-- ---------------------------------------------------------------- Dars o'tilganmi (yagona qoida)
-- O'tilgan: saytda kimdir «keldi» deb belgilangan; yoki Kelajak edu'dan «keldi» bor va guruhda oddiy bola yo'q
-- yoki o'qituvchi shu darsga tegib bo'lgan (belgi / vazifa)
create or replace function public.dars_otildi(p_dars int) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.davomat v where v.dars_id = p_dars and v.keldi and v.manba <> 'kelajak_edu')
      or (exists (select 1 from public.davomat v where v.dars_id = p_dars and v.keldi)
          and (exists (select 1 from public.davomat v where v.dars_id = p_dars and (v.manba <> 'kelajak_edu' or v.vazifa))
               or not exists (select 1 from public.darslar d join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                                join public.yozilishlar y on y.id = a.yozilish_id and not y.reestr and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
                               where d.id = p_dars)))
$$;
revoke execute on function public.dars_otildi(int) from public, anon, authenticated;

-- ---------------------------------------------------------------- Kelajak edu: bo'sh javob rad etiladi
create table public.kelajak_kam (oy date primary key, soni int not null, dan timestamptz not null default now(), oxirgi timestamptz not null default now());   -- chala javob qachondan beri kelyapti
alter table public.kelajak_kam enable row level security;
revoke all on public.kelajak_kam from anon, authenticated;

CREATE OR REPLACE FUNCTION public.kelajak_yukla(p_kalit text, p_oy text, p_items jsonb, p_token_tugash timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m date := public.oy_sana(p_oy); n int := 0; eski int; kam timestamptz;
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if not exists (select 1 from public.kelajak_kalit where faol and xesh = encode(extensions.digest(coalesce(p_kalit, ''), 'sha256'), 'hex')) then
    perform public.xato_kod('Kalit noto''g''ri yoki eskirgan — saytdagi «Kelajak edu» sahifasidan yangi kalit oling', 'KALIT');
  end if;
  if m is null or m < coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()) or m > public.joriy_oy() then
    return jsonb_build_object('oy', p_oy, 'otkazildi', 'bu oy kerak emas');
  end if;
  if public.oy_yopiqmi(m) then return jsonb_build_object('oy', public.oy_matn(m), 'otkazildi', 'oy yopilgan — o''zgarmaydi'); end if;
  if jsonb_typeof(p_items) is distinct from 'array' then perform public.xato('Ma''lumot noto''g''ri'); end if;

  -- 52-qism: bo'sh ro'yxat (sessiya uzilgan, Kelajak edu xatosi) oldingi ma'lumotni o'chirmaydi
  if not exists (select 1 from jsonb_array_elements(p_items) i where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null)
     and exists (select 1 from public.kelajak_davomat where oy = m) then
    return jsonb_build_object('oy', public.oy_matn(m), 'otkazildi', 'Kelajak edu bo''sh javob berdi — oldingi ma''lumot saqlandi');
  end if;

  -- 52-qism: chala ro'yxat (oldingisining 70% idan kam) — sahifa endi ochilganda Kelajak edu ba'zan shunday beradi, bir necha daqiqada to'liqlanadi.
  -- Oldingi ma'lumot qoladi; kamayish 2 soat uzluksiz takrorlansa — haqiqiy deb qabul qilinadi
  select count(*) into eski from public.kelajak_davomat where oy = m;
  select count(*) into n from jsonb_array_elements(p_items) i where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  if eski >= 10 and n < eski * 0.7 then
    insert into public.kelajak_kam as k (oy, soni) values (m, n) on conflict (oy) do update
      set soni = excluded.soni, dan = case when k.oxirgi > now() - interval '30 minutes' then k.dan else now() end, oxirgi = now() returning k.dan into kam;
    if kam > now() - interval '2 hours' then
      return jsonb_build_object('oy', public.oy_matn(m), 'otkazildi', format('Kelajak edu chala javob berdi (%s ta qator, oldin %s) — oldingi ma''lumot saqlandi', n, eski));
    end if;
  end if;
  delete from public.kelajak_kam where oy = m;

  insert into public.kelajak_togarak as t (id, nom, yonalish, turi)
  select distinct on ((i ->> 'extraActivityId')::bigint) (i ->> 'extraActivityId')::bigint, coalesce(i ->> 'extraActivityName', '?'), i ->> 'spStudyFieldName', i ->> 'spExtraActivityName'
    from jsonb_array_elements(p_items) i where i ->> 'extraActivityId' is not null
  on conflict (id) do update set nom = excluded.nom, yonalish = excluded.yonalish, turi = excluded.turi, oxirgi = now();

  delete from public.kelajak_davomat where oy = m;
  insert into public.kelajak_davomat (oy, pinfl, togarak_id, kelajak_id, fish, holatlar)
  -- har qator alohida: items[].id — o'quvchi raqami (bir o'quvchining hamma qatorida bir xil), shuning uchun kalit — qator tartibi
  select m, regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint, tartib, i ->> 'fullName',
         coalesce((select jsonb_agg(jsonb_build_object('s', (x ->> 'attendanceStatus')::int, 'k', left(x ->> 'markedAt', 10)) order by x ->> 'markedAt')
                     from jsonb_array_elements(coalesce(i -> 'dayAttendanceDTOs', '[]')) x), '[]')
    from jsonb_array_elements(p_items) with ordinality q(i, tartib)
   where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  get diagnostics n = row_count;

  -- 49-qism: pul qayta hisobi bu yerda emas (anon so'rovi 3 soniyada uziladi) — kelajak_hisobla() har daqiqada (pg_cron)
  insert into public.kelajak_sinx (oy, soni, token_tugash, hisoblandi) values (m, n, p_token_tugash, case when m < pul then now() end);
  return jsonb_build_object('oy', public.oy_matn(m), 'soni', n, 'pul', m >= pul,
                            'moslandi', (select count(*) from public.kelajak_moslik(m) k where k.yozilish_id is not null));
end $function$;

-- Kelajak belgilari faqat bugungacha bo'lgan guruh darslariga tushadi
CREATE OR REPLACE FUNCTION public.kelajak_davomatga(m date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  kp date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
  ox date := public.oy_oxiri(m); eski text := coalesce(current_setting('app.kochirish', true), '');
  y record; seq boolean[]; ds int[]; i int; otgan int; q int; n int := 0; v public.davomat;
begin
  if m < kp or public.oy_yopiqmi(m) then return 0; end if;
  perform set_config('app.kochirish', 'on', true);   -- har yozuvda hisob / jurnal qayta ishlamasin (pul davomatga bog'liq emas)
  for y in
    with km as (select * from public.kelajak_moslik(m) where yozilish_id is not null),
         ky as (select * from public.kelajak_yozilish(m)),
         e as (select km.yozilish_id yid, left(x ->> 'k', 10)::date kun, public.kelajak_h((x ->> 's')::int) h,
                      position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in km.kunlar) > 0 asos
                 from km join public.kelajak_davomat d on d.oy = m and d.pinfl = km.pinfl and d.togarak_id = km.togarak_id and d.kelajak_id = km.kelajak_id
                 cross join lateral jsonb_array_elements(d.holatlar) x),
         k as (select e.yid, e.kun, max(e.h) h, bool_or(e.asos) asos from e where e.h in (1, 2) group by e.yid, e.kun)
    select k.yid, array_agg(k.h = 2 order by k.kun) filter (where k.asos) seq, count(*) filter (where not k.asos and k.h = 2) qosh,
           max(ky.umumiy) reja, z.holat, z.ketgan_sana
      from k join public.yozilishlar z on z.id = k.yid and z.reestr left join ky on ky.yozilish_id = k.yid
     group by k.yid, z.holat, z.ketgan_sana
  loop
    seq := coalesce(y.seq, '{}');
    -- qo'shimcha kunda kelganlar: avval boshdagi «kelmadi» lar o'rniga, ortgani — oxiriga
    q := y.qosh;
    for i in 1 .. coalesce(array_length(seq, 1), 0) loop
      exit when q = 0;
      if not seq[i] then seq[i] := true; q := q - 1; end if;
    end loop;
    while q > 0 loop seq := seq || true; q := q - 1; end loop;
    if y.reja is not null and coalesce(array_length(seq, 1), 0) > y.reja then seq := seq[1:y.reja]; end if;
    -- guruh darslari (bola o'sha kuni guruhda bo'lgan), sana tartibida
    ds := array(select d.id from public.darslar d
                  join public.azolik a on a.guruh_id = d.guruh_id and a.yozilish_id = y.yid
                                       and d.sana between greatest(m, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
                 where d.holat = 'rejada' and d.sana between m and ox and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)
                 group by d.id, d.sana order by d.sana, d.id);
    -- 52-qism: ortiqcha belgilar kelgusi (hali o'tilmagan) darslarga yozilmaydi
    select count(*) into otgan from public.darslar d where d.id = any (ds) and d.sana <= public.bugun();
    seq := seq[1:otgan];
    for i in 1 .. coalesce(array_length(ds, 1), 0) loop
      select * into v from public.davomat where dars_id = ds[i] and yozilish_id = y.yid;
      if i <= coalesce(array_length(seq, 1), 0) then
        if v.dars_id is null then
          insert into public.davomat (dars_id, yozilish_id, keldi, manba) values (ds[i], y.yid, seq[i], 'kelajak_edu'); n := n + 1;
        elsif v.keldi is distinct from seq[i] or v.manba <> 'kelajak_edu' then
          update public.davomat set keldi = seq[i], manba = 'kelajak_edu', vaqt = now() where dars_id = ds[i] and yozilish_id = y.yid; n := n + 1;
        end if;
      elsif v.dars_id is not null and v.manba = 'kelajak_edu' then
        -- avval tushgan, endi ketma-ketlikdan tashqarida (Kelajak'da o'zgargan)
        if v.vazifa then update public.davomat set keldi = false, manba = 'sayt', vaqt = now() where dars_id = ds[i] and yozilish_id = y.yid;
        else delete from public.davomat where dars_id = ds[i] and yozilish_id = y.yid; end if;
        n := n + 1;
      end if;
    end loop;
  end loop;
  perform set_config('app.kochirish', eski, true);
  return n;
end $function$;

-- Vazifa belgisi Kelajak edu belgisining manbasini o'zgartirmaydi
CREATE OR REPLACE FUNCTION public.sayt_belgila(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh');
  o jsonb; yid int; col bigint; d public.darslar; t public.testlar; soni int := 0; ychk record; kim uuid := (c ->> 'xodim')::uuid;
begin
  for o in select * from jsonb_array_elements(coalesce(p -> 'ozg', '[]')) loop
    select id, holat, ketgan_sana, reestr into ychk from public.yozilishlar where kod = o ->> 'id';
    yid := ychk.id;
    if yid is null then perform public.xato('O''quvchi topilmadi: ' || (o ->> 'id')); end if;
    col := (o ->> 'c')::bigint;
    if col > 0 then
      select * into d from public.darslar where id = col / 2 and guruh_id = g.id;
      if d.id is null then perform public.xato('Dars topilmadi'); end if;
      if not public.dars_ochiq(d) then perform public.xato('Bu dars hali ochilmagan — dars kuni soat 07:00 da ochiladi'); end if;
      if not exists (select 1 from public.azolik a where a.yozilish_id = yid and a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))
         and not exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = yid) then
        perform public.xato('O''quvchi o''sha kuni bu guruhda emas');
      end if;
      if col % 2 = 0 and ychk.reestr and d.sana >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then
        perform public.xato('Reestr o''quvchi davomati Kelajak edu''dan olinadi — saytda belgilanmaydi');
      end if;
      if col % 2 = 0 then
        insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = kim, vaqt = now(), manba = 'sayt';
      else
        insert into public.davomat (dars_id, yozilish_id, vazifa, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set vazifa = excluded.vazifa, belgilagan = kim, vaqt = now();
      end if;
    else
      select * into t from public.testlar where id = -col and guruh_id = g.id and not bekor;
      if t.id is null then perform public.xato('Test topilmadi'); end if;
      if t.sana > public.bugun() then perform public.xato('Test kuni hali kelmagan'); end if;
      if coalesce(o ->> 'v', '') = '' then
        delete from public.test_ballari where test_id = t.id and yozilish_id = yid;
      else
        if (o ->> 'v')::numeric < 0 or (o ->> 'v')::numeric > t.max_ball then perform public.xato(format('Ball 0 dan %s gacha bo''lsin', t.max_ball)); end if;
        insert into public.test_ballari (test_id, yozilish_id, ball, belgilagan) values (t.id, yid, (o ->> 'v')::numeric, kim)
        on conflict (test_id, yozilish_id) do update set ball = excluded.ball, belgilagan = kim, vaqt = now();
      end if;
    end if;
    soni := soni + 1;
  end loop;
  return jsonb_build_object('soni', soni);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_jurnal(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); oy date; ox date; b date := public.bugun();
  vz jsonb := coalesce(public.soz('VAZN'), '{"davomat":1,"vazifa":1,"test":1}'); r jsonb; kp boolean;
begin
  oy := coalesce(public.oy_sana(p ->> 'oy'),
                 (select max(public.oy_boshi(sana)) from public.darslar where guruh_id = g.id and sana <= b),
                 public.joriy_oy());
  ox := public.oy_oxiri(oy);
  kp := oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');   -- reestr davomati Kelajak edu'dan
  with km as (select k.yozilish_id, k.keldi kel, k.umumiy jami from public.kelajak_yozilish(oy) k where kp),
       dars as (select d.*, public.dars_ochiq(d) ochiq, public.dars_otildi(d.id) otdi
                  from public.darslar d where d.guruh_id = g.id and d.holat = 'rejada' and d.sana between oy and ox),
       tst as (select * from public.testlar where guruh_id = g.id and not bekor and sana between oy and ox),
       yz as (select distinct y.id, y.kod, o.fish, y.reestr, y.holat, y.ketgan_sana
                from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id
               where exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = g.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= oy))
                  or exists (select 1 from public.davomat v join dars d on d.id = v.dars_id where v.yozilish_id = y.id)),
       hujayra as (
         select yz.id yid, d.id did, d.sana, d.ochiq, d.otdi, case when kp and yz.reestr and v.manba <> 'kelajak_edu' then null else v.keldi end keldi, v.vazifa,
                exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.boshlanish <= d.sana
                         and (a.tugash is null or a.tugash >= d.sana) and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)) azo
           from yz cross join dars d left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id),
       nat as (
         select yz.id yid,
                case when yz.reestr and kp then (select km.kel::numeric / nullif(km.jami, 0) from km where km.yozilish_id = yz.id)
                     when yz.reestr then (select count(*) filter (where keldi)::numeric / nullif((select count(*) from dars), 0) from hujayra h where h.yid = yz.id)
                     else (select count(*) filter (where keldi)::numeric / nullif(count(*) filter (where otdi and (azo or keldi is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) end dav,
                (select count(*) filter (where vazifa)::numeric / nullif(count(*) filter (where otdi and (azo or vazifa is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) vaz,
                (select sum(tb.ball) / nullif(sum(t.max_ball), 0) from tst t join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id) tes
           from yz),
       nat2 as (select n.*, (coalesce(dav * (vz ->> 'davomat')::numeric, 0) + coalesce(vaz * (vz ->> 'vazifa')::numeric, 0) + coalesce(tes * (vz ->> 'test')::numeric, 0))
                    / nullif((case when dav is null then 0 else (vz ->> 'davomat')::numeric end) + (case when vaz is null then 0 else (vz ->> 'vazifa')::numeric end)
                           + (case when tes is null then 0 else (vz ->> 'test')::numeric end), 0) um from nat n)
  select jsonb_build_object(
    'fan', p ->> 'fan', 'guruh', g.nom, 'oqt', coalesce((select ism from public.xodimlar where id = g.oqituvchi_id), ''),
    'kunlar', (select string_agg((array['Yak','Du','Se','Chor','Pay','Ju','Sha'])[k + 1], ', ' order by (k + 6) % 7) from unnest(g.dars_kunlari) k),
    'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
    'oylar', (select coalesce(jsonb_agg(m order by m), '[]') from (select distinct public.oy_matn(sana) m from public.darslar where guruh_id = g.id and holat = 'rejada') z),
    'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy), 'kelajak', kp,
    'darslar', coalesce((select jsonb_agg(jsonb_build_object('d', id * 2, 'v', id * 2 + 1, 'sana', sana, 'ochiq', ochiq, 'otdi', otdi) order by sana) from dars), '[]'),
    'testlar', coalesce((select jsonb_agg(jsonb_build_object('c', -id, 'nom', coalesce(nom, 'T'), 'max', max_ball, 'izoh', to_char(sana, 'DD.MM.YYYY') || ' — ' || trim_scale(max_ball) || ' ta savol',
                 'ochiq', sana <= b) order by sana, id) from tst), '[]'),
    'natija', '[{"c":1,"nom":"Davomat %"},{"c":2,"nom":"Vazifa %"},{"c":3,"nom":"Test %"},{"c":4,"nom":"Umumiy %"},{"c":5,"nom":"O''sish"}]'::jsonb,
    'qatorlar', coalesce((select jsonb_agg(jsonb_build_object(
        'id', yz.kod, 'ism', yz.fish, 'reestr', yz.reestr,
        'faol', yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null),
        'belgi', case when yz.holat = 'Ketgan' then 'ketgan · ' || to_char(yz.ketgan_sana, 'DD.MM.YYYY')
                      when not exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null) then
                        coalesce((select 'o''tdi → ' || g2.nom || ' (' || to_char(a2.boshlanish, 'DD.MM.YYYY') || ')' from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                   where a2.yozilish_id = yz.id and a2.tugash is null order by a2.boshlanish desc limit 1), 'guruhdan chiqqan')
                      else '' end,
        -- 41-qism: reestr (Kelajak edu oylari) — faqat Kelajak'dan tushgan belgi (yo'q bo'lsa — null)
        'D', (select jsonb_agg(case when kp and yz.reestr then (case when h.keldi then 1 when h.keldi = false then 0 end)
                                    when h.ochiq and (h.azo or h.keldi is not null) then (case when coalesce(h.keldi, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'V', (select jsonb_agg(case when h.ochiq and (h.azo or h.vazifa is not null) then (case when coalesce(h.vazifa, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'T', (select coalesce(jsonb_agg(coalesce(to_jsonb(tb.ball), '""'::jsonb) order by t.sana, t.id), '[]') from tst t left join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id),
        'K', case when kp and yz.reestr then coalesce((select jsonb_build_array(km.kel, km.jami) from km where km.yozilish_id = yz.id), '[null,null]'::jsonb) end,
        'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))
      -- hozir shu guruhda o'qiyotganlar tepada, boshqa guruhga o'tgan / ketganlar oxirida (shu oy tugaguncha)
      order by (yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null)) desc, yz.fish)
      from yz join nat2 n on n.yid = yz.id), '[]'))
  into r;
  return r;
end $function$;

-- Bosh sahifa, tahlil, oy yopish: «belgilandi» — dars_otildi bo'yicha
CREATE OR REPLACE FUNCTION public.sayt_bosh(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy()); b date := public.bugun(); v_tahlil jsonb; r jsonb; diq jsonb := '[]';
begin
  v_tahlil := public.oy_tahlil(v_oy, case when adm then null else gids end);
  -- belgilanmagan darslar
  select coalesce(jsonb_agg(jsonb_build_object('tur', 'davomat', 'sarl', format('%s · %s: %s ta dars belgilanmagan', v ->> 'guruh', v ->> 'fan', jsonb_array_length(v -> 'belgilanmagan')),
           'matn', 'Sanalar: ' || (select string_agg(to_char(x::date, 'DD.MM'), ', ') from jsonb_array_elements_text(v -> 'belgilanmagan') x) || '. Reestr o''quvchilari puli shu darslarga bog''liq.',
           'havola', '#/jurnal/' || (v ->> 'fan') || '/' || (v ->> 'guruh'))), '[]')
    into diq from jsonb_each(v_tahlil -> 'guruh') e(k, v) where jsonb_array_length(v -> 'belgilanmagan') > 0;
  if adm then
    diq := coalesce((select jsonb_agg(jsonb_build_object('tur', 'oy', 'sarl', public.oy_nomi(m::date) || ' oyi hali yopilmagan',
             'matn', 'Oy yopilsa — shu oy davomati, testlari, narxlari va guruh o''zgarishlari muzlatiladi, summalar boshqa o''zgarmaydi '
                     || '(kech kelgan to''lovlar baribir shu oy qarziga tushadi). Avval tekshiring, keyin yoping.',
             'havola', '#/oyyopish?oy=' || public.oy_matn(m::date)) order by m)
           from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') m
          where not exists (select 1 from public.oy_yopish y where y.oy = m::date)), '[]') || diq;
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'jshshir', 'sarl', count(*) || ' ta reestr o''quvchining JSHSHIR yozilmagan',
             'matn', 'Kelajak edu davomati JSHSHIR orqali topiladi: ' || string_agg(t.ism, ', '), 'havola', '#/oquvchilar?f=jshshirsiz'))
           from public.talaba_v t where t.reestr and not t.ketgan
            and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null) having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'kelajak',
             'sarl', case when s.v is null then 'Kelajak edu hali yangilanmagan' else 'Kelajak edu ' || (public.bugun() - (s.v at time zone 'Asia/Tashkent')::date) || ' kundan beri yangilanmagan' end,
             'matn', 'Reestr davomati va puli Kelajak edu''dan olinadi. Kompyuterda kelajak.uzedu.uz ga kiring — kengaytma o''zi yangilaydi.', 'havola', '#/kelajak'))
           from (select max(vaqt) v from public.kelajak_sinx) s
          where exists (select 1 from public.kelajak_kalit where faol) and (s.v is null or s.v < now() - interval '3 days')), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta so''rov kutilmoqda', 'matn', 'Botga ulanish yoki kursga yozilish arizasi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda'
                                    union all select id from public.kurs_ariza where holat = 'kutilmoqda') z having count(*) > 0), '[]');
  end if;
  with tl as (select * from public.talaba_v where adm or guruh_id = any (gids)),
       faol as (select * from tl where not ketgan)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'yopiq', public.oy_yopiqmi(v_oy), 'bugun', b, 'faol', (select count(*) from faol),
    'fanSoni', coalesce((select jsonb_object_agg(fan, n) from (select fan, count(*) n from faol group by fan) z), '{}'),
    'yangi', (select count(*) from tl where qosh >= v_oy and qosh > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)), 'ketdi', (select count(*) from tl where ketgan and ketgan_sana >= v_oy),
    'guruhSoni', (select count(*) from public.guruhlar where holat = 'Faol' and (adm or id = any (gids))),
    'bugungi', coalesce((select jsonb_agg(jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
                 'soni', (select count(*) from faol where faol.guruh_id = g.id),
                 'belgilandi', public.dars_otildi(d.id)) order by g.dars_vaqti)
               from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id left join public.xodimlar x on x.id = g.oqituvchi_id
              where d.sana = b and d.holat = 'rejada' and (adm or g.id = any (gids))), '[]'),
    'diqqat', diq, 'yangilandi', now())
  into r;
  if adm then
    r := r || jsonb_build_object('reestr', (v_tahlil -> 'R') || jsonb_build_object('oy', public.oy_matn(v_oy)));
    with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
         tq as (select t.*, tl.sana, tl.usul from public.tolov_taqsimot t join public.tolovlar tl on tl.id = t.tolov_id where not tl.bekor),
         kassa as (select sana, usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by 1, 2),
         qd as (select * from public.talaba_v where qarz > 0 and not reestr and not ketgan)
    select r || jsonb_build_object(
      'moliya', jsonb_build_object(
          'kutilma', (select coalesce(sum(summa - zarar), 0) from h),
          'tolandi', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
          'kassa', (select coalesce(sum(s), 0) from kassa),
          'eski', (select coalesce(sum(summa), 0) from tq where oy is null and not avans and sana between v_oy and public.oy_oxiri(v_oy)),
          'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy),
          'ulush', (select coalesce(sum(ulush), 0) from public.tolov_taqsimot where ulush_oyi = v_oy)),
      'qarzdor', jsonb_build_object('soni', (select count(*) from qd), 'summa', (select coalesce(sum(qarz), 0) from qd)),
      'bugunKassa', coalesce((select jsonb_object_agg(usul, s) from kassa where sana = b), '{}'),
      'kunlikKassa', (select jsonb_agg(coalesce((select sum(s) from kassa where kassa.sana = d::date), 0) order by d) from generate_series(v_oy, public.oy_oxiri(v_oy), interval '1 day') d),
      'haftaKassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between b - 6 and b),
      'oqtBerish', (select coalesce(sum((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint), 0) from public.xodimlar x
                     where exists (select 1 from public.tolov_taqsimot t where t.oqituvchi_id = x.id) or exists (select 1 from public.oyliklar o where o.oqituvchi_id = x.id)),
      'qarzGuruh', coalesce((select jsonb_agg(z order by (z ->> 'summa')::bigint desc) from (
                     select jsonb_build_object('fan', fan, 'guruh', guruh, 'oqt', oqt, 'soni', count(*), 'summa', sum(qarz)) z from qd group by fan, guruh, oqt order by sum(qarz) desc limit 6) q), '[]'))
    into r;
  else
    select r || jsonb_build_object(
      'reestr', jsonb_build_object('oy', public.oy_matn(v_oy), 'soni', jsonb_array_length(v_tahlil -> 'talaba'),
                 'foiz', (select round(avg((t ->> 'foiz')::numeric)) from jsonb_array_elements(v_tahlil -> 'talaba') t where t ->> 'foiz' is not null)),
      'oqtHisob', (select l from jsonb_array_elements(public.ledger((c ->> 'oqt')::uuid)) l where l ->> 'oy' = public.oy_matn(v_oy)),
      'qarzSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz > 0),
      'toladiSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz <= 0))
    into r;
  end if;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.oy_tahlil(p_oy date, p_guruhlar integer[] DEFAULT NULL::integer[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  ox date := public.oy_oxiri(p_oy); b date := public.bugun(); narx bigint; res jsonb; seriya jsonb; rN int := public.reestr_dars_soni(p_oy); kp boolean := p_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  select r.narx into narx from public.reestr_narx r where r.oydan <= p_oy order by r.oydan desc limit 1;
  narx := coalesce(narx, 0);
  with km as (   -- Kelajak edu (KELAJAK_PUL_OYI dan): yozilish bo'yicha umumiy / kelgan / kelmagan / o'tilgan
    select k.yozilish_id, k.umumiy jami, k.keldi kel, k.kelmadi yoq, k.otilgan from public.kelajak_yozilish(p_oy) k where kp),
  dars as (
    select d.*, public.dars_otildi(d.id) otdi
      from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  gr as (
    select g.id, f.nom fan, g.nom guruh, g.oqituvchi_id,
           count(d.id) jami, count(d.id) filter (where d.otdi) otilgan,
           coalesce(array_agg(public.oy_matn(d.sana) || '-' || to_char(d.sana, 'DD') order by d.sana) filter (where d.otdi), '{}') belgilangan,
           coalesce(array_agg(to_char(d.sana, 'YYYY-MM-DD') order by d.sana) filter (where not d.otdi and d.sana < b
                     and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                                and (not kp or not exists (select 1 from public.yozilishlar yy where yy.id = a.yozilish_id and yy.reestr)))), '{}') belgilanmagan
      from public.guruhlar g join public.fanlar f on f.id = g.fan_id join dars d on d.guruh_id = g.id group by g.id, f.nom, g.nom),
  -- reestr o'quvchilar: har dars bo'yicha holat
  rd as (
    select y.id yid, d.guruh_id, d.sana, d.otdi, gr.jami, v.keldi,
           exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana
                    and (a.tugash is null or a.tugash >= d.sana) and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)) azo
      from public.yozilishlar y
      join public.azolik a0 on a0.yozilish_id = y.id and a0.boshlanish <= ox and (a0.tugash is null or a0.tugash >= p_oy)
      join dars d on d.guruh_id = a0.guruh_id
      join gr on gr.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where y.reestr),
  rt as (
    select yid, guruh_id, max(jami) jami,
           count(*) filter (where keldi) kel,
           count(*) filter (where otdi and azo and not coalesce(keldi, false)) yoq,
           count(*) filter (where not otdi and azo and sana >= b) kelgusi, rN n
      from (select distinct on (yid, guruh_id, sana) * from rd) x where not kp or yid not in (select yozilish_id from km) group by yid, guruh_id
    union all
    select km.yozilish_id, (select a.guruh_id from public.azolik a where a.yozilish_id = km.yozilish_id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= p_oy)
                             order by a.boshlanish desc, a.id desc limit 1),
           km.jami, km.kel, least(km.yoq, km.jami - km.kel), greatest(km.jami - km.otilgan, 0), km.jami from km),
  rs as (
    select rt.*, y.kod, o.fish ism, gr.fan, gr.guruh, coalesce(xx.ism, '') oqt,
           coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.n, 0) w,
           case when rt.kel + rt.yoq > 0 then rt.kel::numeric / (rt.kel + rt.yoq) else 1 end rate
      from rt join public.yozilishlar y on y.id = rt.yid join public.oquvchilar o on o.id = y.oquvchi_id
      join gr on gr.id = rt.guruh_id left join public.xodimlar xx on xx.id = gr.oqituvchi_id
     where rt.kel + rt.yoq + rt.kelgusi > 0),
  rs2 as (select *, round(w * least(kel, n)) ish, round(w * (least(kel + yoq + kelgusi, n) - least(kel + kelgusi, n))) yoqs,
         round(w * least(kel + yoq + kelgusi, n)) maks, round(w * least(kel + kelgusi * rate, n)) prog from rs)
  select jsonb_build_object(
    'guruh', coalesce((select jsonb_object_agg(gr.fan || '|' || gr.guruh, jsonb_build_object('fan', gr.fan, 'guruh', gr.guruh, 'jami', gr.jami, 'otilgan', gr.otilgan,
               'belgilangan', to_jsonb(gr.belgilangan), 'belgilanmagan', to_jsonb(gr.belgilanmagan),
               'r', jsonb_build_object('soni', (select count(*) from rs2 where rs2.guruh_id = gr.id), 'ish', (select coalesce(sum(ish), 0) from rs2 where rs2.guruh_id = gr.id),
                     'yoq', (select coalesce(sum(yoqs), 0) from rs2 where rs2.guruh_id = gr.id), 'maks', (select coalesce(sum(maks), 0) from rs2 where rs2.guruh_id = gr.id),
                     'prog', (select coalesce(sum(prog), 0) from rs2 where rs2.guruh_id = gr.id)))) from gr), '{}'),
    'talaba', coalesce((select jsonb_agg(jsonb_build_object('id', kod, 'ism', ism, 'fan', fan, 'guruh', guruh, 'oqt', oqt, 'kel', least(kel, n), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', n, 'kelajak', kp and yid in (select yozilish_id from km), 'darslar', jami,
               'ish', ish, 'yoqS', yoqs, 'maks', maks, 'prog', prog, 'foiz', case when kel + yoq > 0 then round(rate * 100) end) order by ism) from rs2), '[]'),
    'R', jsonb_build_object('soni', (select count(*) from rs2), 'ish', (select coalesce(sum(ish), 0) from rs2), 'yoq', (select coalesce(sum(yoqs), 0) from rs2),
                            'maks', (select coalesce(sum(maks), 0) from rs2), 'prog', (select coalesce(sum(prog), 0) from rs2)))
  into res;
  -- kunlik chiziq: ishlangan, prognoz (o'sha kungi holat bo'yicha), maksimal
  with rd as (
    select d.sana, d.guruh_id, v.keldi, (select count(*) from public.darslar d2 where d2.guruh_id = d.guruh_id and d2.holat = 'rejada' and d2.sana between p_oy and ox) jami,
           exists (select 1 from public.davomat v2 where v2.dars_id = d.id and v2.keldi) otdi, y.id yid, coalesce(y.reestr_tarif, narx) tn
      from public.darslar d join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and y.reestr and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  k as (select sana, sum(tn::numeric / rN) filter (where keldi) e, sum(tn::numeric / rN) filter (where otdi and not coalesce(keldi, false)) qq,
               sum(tn::numeric / rN) p from rd group by sana),
  c as (select sana, sum(coalesce(e, 0)) over w e, sum(coalesce(qq, 0)) over w qq, (select sum(p) from k) jp from k window w as (order by sana))
  select coalesce(jsonb_agg(jsonb_build_object('kun', extract(day from sana)::int, 'ish', round(e), 'maks', round(jp),
           'prog', round(e + (jp - e - qq) * case when e + qq > 0 then e / (e + qq) else 1 end)) order by sana), '[]')
    into seriya from c where sana <= b;
  return res || jsonb_build_object('oy', public.oy_matn(p_oy), 'kelajak', kp, 'seriya', case when kp then '[]'::jsonb else seriya end, 'kunlar', extract(day from ox)::int, 'narx', narx);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyyopish(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); b date := public.bugun();
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('joriy', public.oy_matn(public.joriy_oy()), 'oylar', coalesce((
    select jsonb_agg(jsonb_build_object(
      'oy', public.oy_matn(m), 'nom', public.oy_nomi(m), 'joriy', m = public.joriy_oy(),
      'yopiq', y.oy is not null, 'yopdi', coalesce(x.ism, case when y.oy is not null then 'avtomatik' end), 'vaqt', y.vaqt,
      'hisob', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.oy = m),
      'zarar', (select coalesce(sum(h.zarar + h.eski_zarar), 0) from public.oylik_hisob h where h.oy = m),
      'tushgan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.oy = m and t.tolov_id is not null),
      'belgilanmagan', coalesce((select jsonb_agg(jsonb_build_object('fan', z.fan, 'guruh', z.guruh, 'soni', z.n) order by z.fan, z.guruh) from (
          select f.nom fan, g.nom guruh, count(*) n
            from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
           where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m) and d.sana < b
             and not public.dars_otildi(d.id)
             and exists (select 1 from public.azolik a where a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                          and (m < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') or not exists (select 1 from public.yozilishlar yy where yy.id = a.yozilish_id and yy.reestr)))
           group by f.nom, g.nom) z), '[]'),
      'kelajakSinx', (select max(s.vaqt) from public.kelajak_sinx s where s.oy = m),
      'narxsiz', (select count(*) from public.oylik_hisob h join public.yozilishlar yz on yz.id = h.yozilish_id
                   where h.oy = m and h.guruh_id is not null and not yz.reestr
                     and not exists (select 1 from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= m and n.narx > 0)))
      order by m desc)
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') g(mm)
    cross join lateral (select g.mm::date m) mm
    left join public.oy_yopish y on y.oy = mm.m
    left join public.xodimlar x on x.id = y.yopdi), '[]'));
end $function$;

-- Bot: kechki xabarlar
CREATE OR REPLACE FUNCTION public.bot_kechki(p_kun date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  b date := coalesce(p_kun, public.bugun()); r record; x record; m text; n int := 0; qism text;
  kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'kechki') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'kechki');

  -- bugungi o'tilgan darslar va har bolaning holati (a'zo bo'lgan, reestr Kelajak edu oylaridan tashqari)
  create temp table _bk on commit drop as
    select d.id dars_id, d.guruh_id, g.nom guruh, g.oqituvchi_id, f.nom fan, y.id yid, y.oquvchi_id, o.fish, y.reestr,
           exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = y.id and v.keldi) keldi,
           public.dars_otildi(d.id) otdi
      from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
      join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
      join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
     where d.sana = b and d.holat = 'rejada' and not (y.reestr and b >= kpul);

  -- 1) ota-onaga: bugun kelmadi
  for r in select distinct oo.telegram_id, k.fish, k.fan, k.guruh from _bk k
             join public.ota_ona_farzand ff on ff.oquvchi_id = k.oquvchi_id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where k.otdi and not k.keldi and coalesce((oo.obuna ->> 'kelmadi')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'❗ %s bugun (%s) %s darsiga kelmadi.\nGuruh: %s', r.fish, to_char(b, 'DD.MM'), r.fan, r.guruh), 'kelmadi');
    n := n + 1;
  end loop;

  -- 2) ota-onaga: bugungi test natijasi
  for r in select oo.telegram_id, o.fish, f.nom fan, t.max_ball, tb.ball,
                  (select count(*) + 1 from public.test_ballari t2 where t2.test_id = t.id and t2.ball > tb.ball) orin,
                  (select count(*) from public.test_ballari t2 where t2.test_id = t.id) jami
             from public.testlar t join public.test_ballari tb on tb.test_id = t.id
             join public.yozilishlar y on y.id = tb.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
             join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where t.sana = b and not t.bekor and coalesce((oo.obuna ->> 'test')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'📝 %s — %s testi (%s)\nNatija: %s / %s ball (%s%%)\nGuruhda: %s-o''rin (%s ta o''quvchi)',
      r.fish, r.fan, to_char(b, 'DD.MM'), trim_scale(r.ball), trim_scale(r.max_ball), round(r.ball * 100 / nullif(r.max_ball, 0)), r.orin, r.jami), 'test');
    n := n + 1;
  end loop;

  -- 3) o'qituvchiga: o'z guruhlari
  for x in select xo.id, xo.telegram_id from public.xodimlar xo
            where xo.faol and xo.ochirilgan_vaqt is null and xo.telegram_id is not null
              and exists (select 1 from _bk where _bk.oqituvchi_id = xo.id) loop
    m := format(E'📋 Bugungi darslar (%s)', to_char(b, 'DD.MM'));
    for r in select guruh, fan, bool_or(otdi) otdi, count(*) filter (where keldi) kel, count(*) jami,
                    string_agg(fish, ', ' order by fish) filter (where not keldi) yoq
               from _bk where oqituvchi_id = x.id group by guruh, fan order by guruh loop
      m := m || E'\n\n' || case when r.otdi then format(E'✅ %s · %s — keldi %s / %s', r.guruh, r.fan, r.kel, r.jami)
                                   || coalesce(E'\n   Kelmadi: ' || r.yoq, '')
                               else format('❗ %s · %s — dars belgilanmagan', r.guruh, r.fan) end;
    end loop;
    -- ketma-ket 2 dars qoldirganlar (o'z guruhlari, oxirgi 2 ta o'tilgan dars)
    select string_agg(z.fish || ' (' || z.guruh || ')', ', ' order by z.fish) into qism from (
      select distinct o.fish, g.nom guruh from public.guruhlar g
        join public.azolik a on a.guruh_id = g.id and a.tugash is null
        join public.yozilishlar y on y.id = a.yozilish_id and y.holat = 'Faol' and not (y.reestr and b >= kpul)
        join public.oquvchilar o on o.id = y.oquvchi_id
       where g.oqituvchi_id = x.id and g.holat = 'Faol'
         and (select count(*) from (select d.id from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
                                     and public.dars_otildi(d.id) order by d.sana desc limit 2) l
               where not exists (select 1 from public.davomat v where v.dars_id = l.id and v.yozilish_id = y.id and v.keldi)) = 2
         and (select count(*) from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
               and public.dars_otildi(d.id)) >= 2) z;
    if qism is not null then m := m || E'\n\n⚠️ Ketma-ket 2 dars qoldirgan: ' || qism; end if;
    perform public.xabar_qosh(x.telegram_id, m, 'oqt_kunlik');
    n := n + 1;
  end loop;

  -- 4) adminga: kun xulosasi
  m := format(E'📊 Kun xulosasi — %s', to_char(b, 'DD.MM.YYYY'));
  select E'\n\n💵 Tushum: ' || public.som_m(sum(s)) || ' so''m' || E'\n   ' || string_agg(usul || ': ' || public.som_m(s), ' · ' order by usul) into qism
    from (select usul, sum(summa) s from public.tolovlar where sana = b and not bekor and usul <> 'Zarar' group by usul) t;
  m := m || coalesce(qism, E'\n\n💵 Bugun to''lov yo''q');
  select E'\n\n📚 Darslar: ' || count(*) || ' ta, belgilangan ' || count(*) filter (where otdi)
         || coalesce(E'\n   ❗ Belgilanmagan: ' || string_agg(guruh, ', ' order by guruh) filter (where not otdi), '')
         || E'\n   Kelmaganlar: ' || coalesce(sum(yoq) filter (where otdi), 0) || ' ta' into qism
    from (select dars_id, guruh, bool_or(otdi) otdi, count(*) filter (where not keldi) yoq from _bk group by dars_id, guruh) z having count(*) > 0;
  m := m || coalesce(qism, '');
  select E'\n\n👥 Bugun qo''shildi: ' || (select count(*) from public.yozilishlar where qoshilgan = b)
         || ' · ketdi: ' || (select count(*) from public.yozilishlar where ketgan_sana = b) into qism;
  m := m || qism;
  select E'\n🔔 Kutilayotgan so''rovlar: ' || n2 into qism from (select (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
         + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
         + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') n2) z where n2 > 0;
  m := m || coalesce(qism, '');
  if exists (select 1 from public.kelajak_kalit where faol) and coalesce((select max(vaqt) from public.kelajak_sinx), '-infinity') < now() - interval '3 days' then
    m := m || E'\n🏛 Kelajak edu 3 kundan beri yangilanmagan — kompyuterda kelajak.uzedu.uz ga kiring';
  end if;
  select E'\n🔒 Yopilmagan oy: ' || string_agg(public.oy_nomi(mm::date), ', ') into qism
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') mm
   where not exists (select 1 from public.oy_yopish y where y.oy = mm::date);
  m := m || coalesce(qism, '');
  for x in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null loop
    perform public.xabar_qosh(x.telegram_id, m, 'admin_kunlik');
    n := n + 1;
  end loop;
  return n;
end $function$;

CREATE OR REPLACE FUNCTION public.bot_ertalab(p_kun date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare b date := coalesce(p_kun, public.bugun()); r record; n int := 0; m date := (public.oy_boshi(coalesce(p_kun, public.bugun())) - interval '1 month')::date;
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'ertalab') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'ertalab');

  -- 1) qarz eslatmasi (BOT_QARZ_KUNLARI, masalan 10, 20, 30)
  if extract(day from b)::int in (select jsonb_array_elements_text(coalesce(public.soz('BOT_QARZ_KUNLARI'), '[10,20,30]'))::int) then
    for r in select oo.telegram_id, o.fish, f.nom fan, bl.qarz, bl.qarz_oylar
               from public.balans bl join public.yozilishlar y on y.id = bl.yozilish_id and y.holat = 'Faol' and not y.reestr
               join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
               join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
               join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
              where bl.qarz > 0 and coalesce((oo.obuna ->> 'qarz')::boolean, true) loop
      perform public.xabar_qosh(r.telegram_id, format(E'⏰ To''lov eslatmasi\n\n%s — %s\nQarz: %s so''m%s\n\nTo''lov uchun: %s',
        r.fish, r.fan, public.som_m(r.qarz),
        coalesce(E'\nOylar: ' || (select string_agg(case when q = 'ESKI' then 'oldingi qarz' else public.oy_nomi((q || '-01')::date) end, ', ') from unnest(r.qarz_oylar) q), ''),
        coalesce(public.soz('MARKAZ_TELEFON') #>> '{}', 'markaz')), 'qarz');
      n := n + 1;
    end loop;
  end if;

  -- 2) oy boshida — o'tgan oy hisoboti (davomat, vazifa, test, to'lov)
  if extract(day from b)::int = 1 then
    for r in select oo.telegram_id, o.fish, f.nom fan, y.reestr,
                    (select count(*) filter (where v.keldi) from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = y.id and d.sana between m and public.oy_oxiri(m)) kel,
                    (select count(*) from public.darslar d where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m)
                        and case when y.reestr and m >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01')
                                 then exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = y.id and v.manba = 'kelajak_edu') else public.dars_otildi(d.id) end
                        and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))) otdi,
                    (select count(*) filter (where v.vazifa) from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = y.id and d.sana between m and public.oy_oxiri(m)) vaz,
                    (select round(sum(tb.ball) * 100 / nullif(sum(t.max_ball), 0)) from public.test_ballari tb join public.testlar t on t.id = tb.test_id
                      where tb.yozilish_id = y.id and not t.bekor and t.sana between m and public.oy_oxiri(m)) test,
                    (select summa from public.oylik_hisob h where h.yozilish_id = y.id and h.oy = m) hisob,
                    (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = m and t.tolov_id is not null) tolandi
               from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
               join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
               join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
              where coalesce((oo.obuna ->> 'oylik')::boolean, true)
                and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)) loop
      perform public.xabar_qosh(r.telegram_id, format(E'📈 %s — %s hisoboti\n📚 %s\n\nDavomat: %s\nVazifa: %s\nTest: %s%s',
        r.fish, public.oy_nomi(m), r.fan,
        case when r.otdi > 0 then r.kel || ' / ' || r.otdi || ' (' || round(r.kel * 100.0 / r.otdi) || '%)' else '—' end,
        case when r.otdi > 0 then round(r.vaz * 100.0 / r.otdi) || '%' else '—' end,
        coalesce(r.test || '%', '—'),
        case when r.reestr then E'\n\n🏛 Reestr — davlat hisobidan'
             else E'\n\n💳 Hisob: ' || public.som_m(r.hisob) || ' so''m · to''landi: ' || public.som_m(r.tolandi) || ' so''m'
                  || case when coalesce(r.hisob, 0) > r.tolandi then E'\n❗ Qoldi: ' || public.som_m(r.hisob - r.tolandi) || ' so''m' else E'\n✅ To''langan' end end), 'oylik');
      n := n + 1;
    end loop;
  end if;
  return n;
end $function$;

-- Ota-ona sahifasi: reestr bolaning Kelajak edu'da hali yo'q darsi «kelmadi» emas
CREATE OR REPLACE FUNCTION public.mini_farzand(p_init text, p_oquvchi integer, p_oy text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  oo public.ota_onalar := public.mini_ota_ona_(p_init); o public.oquvchilar; b date := public.bugun();
  v_oy date := coalesce(public.oy_sana(p_oy), public.joriy_oy()); ox date; boshi date; fanlar jsonb;
begin
  if not exists (select 1 from public.ota_ona_farzand where ota_ona_id = oo.id and oquvchi_id = p_oquvchi and holat = 'tasdiqlangan') then
    perform public.xato('Bu o''quvchi sizga biriktirilmagan (yoki hali tasdiqlanmagan)');
  end if;
  select * into o from public.oquvchilar where id = p_oquvchi and ochirilgan_vaqt is null;
  if o.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  boshi := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy);
  if v_oy < boshi or v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  ox := public.oy_oxiri(v_oy);

  with yz as (
    select y.*, f.nom fan from public.yozilishlar y join public.fanlar f on f.id = y.fan_id
     where y.oquvchi_id = o.id and (y.holat = 'Faol' or y.ketgan_sana >= v_oy)
       and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox)),
  -- oydagi darslar (a'zo bo'lgan kunlari), faqat bugungacha va o'tilganlari (kimdir belgilangan)
  dr as (
    select yz.id yid, d.id dars_id, d.sana, g.nom guruh, case when kel.k and v.manba <> 'kelajak_edu' then null else v.keldi end keldi, v.vazifa,
           case when kel.k then coalesce(v.manba = 'kelajak_edu', false) else public.dars_otildi(d.id) end otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada' and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox), b)
      join public.guruhlar g on g.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id
      cross join lateral (select yz.reestr and v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') k) kel),
  ts as (
    select yz.id yid, tt.id, tt.sana, coalesce(tt.nom, 'Test') nom, tt.max_ball, tb.ball,
           (select round(avg(tb2.ball / tt.max_ball) * 100) from public.test_ballari tb2 where tb2.test_id = tt.id) guruh_foiz,
           (select count(*) + 1 from public.test_ballari tb3 where tb3.test_id = tt.id and tb3.ball > tb.ball) orin,
           (select count(*) from public.test_ballari tb4 where tb4.test_id = tt.id) soni
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.testlar tt on tt.guruh_id = a.guruh_id and not tt.bekor and tt.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
      left join public.test_ballari tb on tb.test_id = tt.id and tb.yozilish_id = yz.id)
  select coalesce(jsonb_agg(jsonb_build_object(
      'kod', yz.kod, 'fan', yz.fan, 'reestr', yz.reestr, 'holat', yz.holat, 'ketganSana', yz.ketgan_sana,
      'guruh', g.nom, 'oqituvchi', coalesce(x.ism, ''), 'kunlar', coalesce(public.kunlar_matn(g.dars_kunlari), ''), 'vaqt', to_char(g.dars_vaqti, 'HH24:MI'),
      'darslar', coalesce((select jsonb_agg(jsonb_build_object('sana', dr.sana, 'keldi', dr.keldi, 'vazifa', dr.vazifa, 'otildi', dr.otildi) order by dr.sana)
                             from (select distinct on (dars_id) * from dr where dr.yid = yz.id) dr), '[]'),
      'kel', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi),
      'otilgan', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.otildi),
      'vazifa', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.vazifa),
      'testlar', coalesce((select jsonb_agg(jsonb_build_object('sana', ts.sana, 'nom', ts.nom, 'max', ts.max_ball, 'ball', ts.ball,
                             'foiz', case when ts.ball is not null then round(ts.ball / ts.max_ball * 100) end, 'guruhFoiz', ts.guruh_foiz,
                             'orin', case when ts.ball is not null then ts.orin end, 'soni', ts.soni) order by ts.sana, ts.id)
                             from ts where ts.yid = yz.id), '[]'),
      'ozlashtirish', (select round(avg(ts.ball / ts.max_ball) * 100) from ts where ts.yid = yz.id and ts.ball is not null),
      'tolov', case when yz.reestr then jsonb_build_object('reestr', true) else jsonb_build_object(
          'narx', (select n.narx from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= v_oy order by n.oydan desc limit 1),
          'cheg', (select n.chegirma_foiz from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= v_oy order by n.oydan desc limit 1),
          'hisob', (select h.summa from public.oylik_hisob h where h.yozilish_id = yz.id and h.oy = v_oy),
          'tolandi', coalesce((select sum(tq.summa) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                                where tq.yozilish_id = yz.id and tq.oy = v_oy and not tl.bekor and tl.usul <> 'Zarar'), 0),
          'qarz', coalesce(bl.qarz, 0), 'avans', coalesce(bl.avans, 0), 'qarzOylar', to_jsonb(coalesce(bl.qarz_oylar, '{}')),
          'oxirgi', coalesce((select jsonb_agg(jsonb_build_object('sana', tl.sana, 'summa', tl.summa, 'usul', tl.usul) order by tl.sana desc, tl.id desc)
                               from (select * from public.tolovlar tl where tl.yozilish_id = yz.id and not tl.bekor and tl.usul <> 'Zarar'
                                      order by tl.sana desc, tl.id desc limit 5) tl), '[]')) end
    ) order by yz.fan), '[]')
    into fanlar
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.balans bl on bl.yozilish_id = yz.id;

  return jsonb_build_object('id', o.id, 'fish', o.fish, 'oy', public.oy_matn(v_oy), 'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select jsonb_agg(public.oy_matn(m::date) order by m desc) from generate_series(boshi, public.joriy_oy(), interval '1 month') m),
    'fanlar', fanlar, 'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'markazTel', coalesce(public.soz('MARKAZ_TELEFON') #>> '{}', ''));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrjadval(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); ox date; narx bigint; q jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  ox := public.oy_oxiri(v_oy);
  select r.narx into narx from public.reestr_narx r where r.oydan <= v_oy order by r.oydan desc limit 1;
  with yz as (
    select y.id, y.kod, o.fish, y.holat, y.ketgan_sana, f.nom fan, f.tartib, y.reestr_tarif
      from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
      join public.fanlar f on f.id = y.fan_id
     where y.reestr and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
                                  and (adm or a.guruh_id = any (gids)))),
  -- o'quvchi a'zo bo'lgan kunlardagi darslar
  dr as (
    select yz.id yid, d.id dars_id, d.sana, d.guruh_id,
           case when v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') and v.manba <> 'kelajak_edu' then null else v.keldi end keldi,
           exists (select 1 from public.davomat w where w.dars_id = d.id and w.keldi) otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada'
                           and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
                           and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id)
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', yz.kod, 'ism', yz.fish, 'fan', yz.fan, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'ketgan', yz.holat = 'Ketgan',
      -- kun raqami → [keldi (true/false/null), dars o'tilganmi]
      'k', coalesce((select jsonb_object_agg(extract(day from z.sana)::int::text, jsonb_build_array(z.keldi, z.otildi))
                       from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z), '{}'),
      'kel', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi),
      'jami', coalesce(h.dav_jami, (select count(distinct dars_id) from dr where dr.yid = yz.id)),
      'summa', case when adm then h.summa end, 'tarif', case when adm then coalesce(yz.reestr_tarif, narx) end, 'oz', yz.reestr_tarif is not null) order by yz.tartib, g.nom, yz.fish), '[]')
    into q
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.oylik_hisob h on h.yozilish_id = yz.id and h.oy = v_oy;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', adm, 'bugun', public.bugun(),
    'kunlar', extract(day from ox)::int, 'narx', case when adm then narx end, 'yangiTarif', case when adm then public.soz_son('REESTR_NARX_YANGI', 560000) end,
    'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'kelajak', v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'), 'qatorlar', q);
end $function$;

-- Davomat % (ro'yxat, o'quvchi kartasi): o'tilgan darsda bola guruhda bo'lsa-yu belgilanmagan bo'lsa — kelmagan (jurnaldagi kabi)
create or replace function public.dav_oy(p_oy date) returns table (yozilish_id integer, foiz numeric)
language sql stable security definer set search_path = public as $$
  with otilgan as materialized (
    select d.id, d.guruh_id, d.sana from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and public.oy_oxiri(p_oy) and public.dars_otildi(d.id)),
  qator as (
    select a.yozilish_id yid, o.id from otilgan o join public.azolik a on a.guruh_id = o.guruh_id and a.boshlanish <= o.sana and (a.tugash is null or a.tugash >= o.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and not y.reestr and (y.holat <> 'Ketgan' or o.sana <= y.ketgan_sana)
    union
    select v.yozilish_id, o.id from otilgan o join public.davomat v on v.dars_id = o.id join public.yozilishlar y on y.id = v.yozilish_id and not y.reestr)
  select q.yid, round(count(*) filter (where v.keldi)::numeric / nullif(count(*), 0), 4)
    from qator q left join public.davomat v on v.dars_id = q.id and v.yozilish_id = q.yid group by q.yid
  union all
  select h.yozilish_id, round(h.dav_kel::numeric / nullif(h.dav_jami, 0), 4) from public.oylik_hisob h
   join public.yozilishlar y on y.id = h.yozilish_id and y.reestr where h.oy = p_oy and h.dav_jami > 0
$$;

-- ---------------------------------------------------------------- Dars jadvali o'zgarganda o'tgan kunlarga dars yaratilmaydi
CREATE OR REPLACE FUNCTION public.guruh_darslari(p_guruh integer, p_dan date DEFAULT NULL::date, p_gacha date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare g public.guruhlar; dan date; gacha date; n int;
begin
  select * into g from public.guruhlar where id = p_guruh;
  if g.id is null then return 0; end if;
  -- 52-qism: guruhda shu oyning o'tgan kunlarida darslar bo'lsa — faqat bugundan; yangi guruhga — oy boshidan
  dan := coalesce(p_dan, case when exists (select 1 from public.darslar x where x.guruh_id = g.id and x.sana >= public.joriy_oy() and x.sana < public.bugun())
                              then public.bugun() else public.joriy_oy() end);
  gacha := coalesce(p_gacha, public.oy_oxiri((public.joriy_oy() + interval '1 month')::date));
  -- jadvalga mos kelmay qolgan kelgusi darslar (belgisi yo'q) — bekor
  update public.darslar d set holat = 'bekor', izoh = 'jadval o''zgardi'
   where d.guruh_id = g.id and d.sana >= public.bugun() and d.holat = 'rejada'
     and not (extract(dow from d.sana)::smallint = any (g.dars_kunlari) and g.holat = 'Faol')
     and not exists (select 1 from public.davomat v where v.dars_id = d.id);
  -- jadvalga qayta mos kelganlar — tiklanadi
  update public.darslar d set holat = 'rejada', izoh = null
   where d.guruh_id = g.id and d.sana >= public.bugun() and d.holat = 'bekor' and d.izoh = 'jadval o''zgardi'
     and extract(dow from d.sana)::smallint = any (g.dars_kunlari) and g.holat = 'Faol';
  if g.holat <> 'Faol' then return 0; end if;
  insert into public.darslar (guruh_id, sana)
  select g.id, k::date from generate_series(dan, gacha, interval '1 day') k
   where extract(dow from k)::smallint = any (g.dars_kunlari)
  on conflict (guruh_id, sana) do nothing;
  get diagnostics n = row_count;
  return n;
end $function$;

-- ---------------------------------------------------------------- Bir marta yozish: sayt har oynaga bitta kalit (amalKalit) beradi
create table public.amal_kalitlari (
  kalit     text primary key,
  amal      text not null,
  xodim_id  uuid not null references public.xodimlar (id),
  natija    jsonb not null,
  vaqt      timestamptz not null default now()
);
alter table public.amal_kalitlari enable row level security;
revoke all on public.amal_kalitlari from anon, authenticated;

alter function public.sayt_tolovqosh(jsonb) rename to tolovqosh_;
alter function public.sayt_davlattolov(jsonb) rename to davlattolov_;
alter function public.sayt_oylikber(jsonb) rename to oylikber_;
alter function public.sayt_xarajatqosh(jsonb) rename to xarajatqosh_;

CREATE OR REPLACE FUNCTION public.tolovqosh_(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_usul text := coalesce(nullif(p ->> 'usul', ''), 'Naqd'); s bigint := round(nullif(p ->> 'summa', '')::numeric);
  tid bigint; b public.balans; oo record; v_fish text; kassir boolean := coalesce((c ->> 'kassir')::boolean, false); v_sana date;
begin
  perform public.sayt_kassa(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if v_usul not in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar') then perform public.xato('To''lov usuli noto''g''ri'); end if;
  if kassir and v_usul in ('Davlat', 'Zarar') then perform public.xato_kod('«' || v_usul || '» ni faqat admin yozadi', 'RUXSAT'); end if;
  v_sana := case when kassir then public.bugun() else coalesce(nullif(p ->> 'sana', '')::date, public.bugun()) end;
  if v_sana > public.bugun() then perform public.xato('Sana kelajakda bo''lmasin'); end if;
  if v_usul = 'Zarar' and s is null then select qarz into s from public.balans where yozilish_id = y.id; end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  if s > 100000000 then perform public.xato('Summa juda katta'); end if;
  insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi)
  values (y.id, v_sana, s, v_usul, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid) returning id into tid;
  -- ota-onaga chek (tasdiqlangan va Mini App'da "To'lov cheki"ni o'chirmagan bo'lsa)
  if v_usul <> 'Zarar' then
    select * into b from public.balans where yozilish_id = y.id;
    select fish into v_fish from public.oquvchilar where id = y.oquvchi_id;
    for oo in select a.telegram_id from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
               where f.oquvchi_id = y.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol loop   -- chek har doim boradi
      perform public.xabar_qosh(oo.telegram_id, format(E'🧾 To''lov cheki — %s\n\n👤 %s\n📚 %s\n💵 Summa: %s so''m (%s)\n📅 Sana: %s%s\n\n%s',
        coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'), v_fish, (select nom from public.fanlar where id = y.fan_id),
        replace(to_char(s, 'FM999G999G999'), ',', ' '), v_usul, to_char(v_sana, 'DD.MM.YYYY'),
        coalesce(E'\n🗂 ' || (select string_agg(case when t.avans then 'avans' when t.oy is null then 'eski qarz' else to_char(t.oy, 'MM.YYYY') || ' uchun' end
                                              || ': ' || replace(to_char(t.summa, 'FM999G999G999'), ',', ' '), ', ' order by t.id) from public.tolov_taqsimot t where t.tolov_id = tid), ''),
        case when coalesce(b.qarz, 0) > 0 then '❗ Qolgan qarz: ' || replace(to_char(b.qarz, 'FM999G999G999'), ',', ' ') || ' so''m' else '✅ Qarz yo''q. Rahmat!' end), 'tolov');
    end loop;
  end if;
  return jsonb_build_object('qator', tid, 'summa', s,
    'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tid), ''),
    'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                     from public.tolov_taqsimot t where t.tolov_id = tid), ''));
end $function$;

create or replace function public.bir_marta(p_amal text, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); k text := nullif(trim(coalesce(p ->> 'amalKalit', '')), ''); kim uuid := (c ->> 'xodim')::uuid; r jsonb;
begin
  if k is not null then
    perform pg_advisory_xact_lock(hashtext('amal_' || k));   -- birinchi so'rov hali tugamagan bo'lsa — kutadi
    select natija into r from public.amal_kalitlari where kalit = k and amal = p_amal and xodim_id = kim;
    if found then return r; end if;
  end if;
  r := case p_amal when 'tolovqosh' then public.tolovqosh_(p) when 'davlattolov' then public.davlattolov_(p)
                   when 'oylikber' then public.oylikber_(p) when 'xarajatqosh' then public.xarajatqosh_(p) end;
  if k is not null then insert into public.amal_kalitlari (kalit, amal, xodim_id, natija) values (k, p_amal, kim, r); end if;
  return r;
end $$;
create or replace function public.sayt_tolovqosh(p jsonb) returns jsonb language sql security definer set search_path = public as $$ select public.bir_marta('tolovqosh', p) $$;
create or replace function public.sayt_davlattolov(p jsonb) returns jsonb language sql security definer set search_path = public as $$ select public.bir_marta('davlattolov', p) $$;
create or replace function public.sayt_oylikber(p jsonb) returns jsonb language sql security definer set search_path = public as $$ select public.bir_marta('oylikber', p) $$;
create or replace function public.sayt_xarajatqosh(p jsonb) returns jsonb language sql security definer set search_path = public as $$ select public.bir_marta('xarajatqosh', p) $$;
revoke execute on function public.tolovqosh_(jsonb), public.davlattolov_(jsonb), public.oylikber_(jsonb), public.xarajatqosh_(jsonb), public.bir_marta(text, jsonb)
  from public, anon, authenticated;
revoke execute on function public.sayt_tolovqosh(jsonb), public.sayt_davlattolov(jsonb), public.sayt_oylikber(jsonb), public.sayt_xarajatqosh(jsonb) from public, anon;
grant execute on function public.sayt_tolovqosh(jsonb), public.sayt_davlattolov(jsonb), public.sayt_oylikber(jsonb), public.sayt_xarajatqosh(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.kunlik_ish()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m date; d int; n int := 0;
begin
  d := public.hamma_darslar();
  -- oy avtomatik yopilmaydi: admin «Oyni yopish» sahifasida tasdiqlaydi
  perform public.hammasini_hisobla();
  delete from public.amal_kalitlari where vaqt < now() - interval '30 days';
  return jsonb_build_object('darslar', d, 'yopildi', n);
end $function$;

-- ---------------------------------------------------------------- Moliya: «oldingi qarz» null — o'zgarmaydi
CREATE OR REPLACE FUNCTION public.sayt_moliyasaqla(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
  v_narx numeric := nullif(p ->> 'narx', '')::numeric; v_cheg numeric := coalesce(nullif(p ->> 'cheg', '')::numeric, 0);
begin
  perform public.sayt_admin(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if jsonb_typeof(p -> 'oldingi') in ('number', 'string') then update public.yozilishlar set oldingi_qarz = coalesce(round(nullif(p ->> 'oldingi', '')::numeric), 0) where id = y.id; end if;
  if not y.reestr and (v_narx is not null or p ? 'cheg') then
    if v_cheg < 0 or v_cheg > 100 then perform public.xato('Chegirma 0–100 %'); end if;
    v_narx := coalesce(v_narx, (select n.narx from public.narxlar n where n.yozilish_id = y.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0);
    delete from public.narxlar where yozilish_id = y.id and oydan > v_oy;
    insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) values (y.id, v_oy, round(v_narx), v_cheg)
    on conflict (yozilish_id, oydan) do update set narx = excluded.narx, chegirma_foiz = excluded.chegirma_foiz;
  end if;
  return '{}';
end $function$;

-- Hisobotlar: o'qituvchisi yo'q guruhlar puli ham jamida (bosh sahifadagi bilan bir xil)
CREATE OR REPLACE FUNCTION public.sayt_statistika(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); r jsonb;
begin
  perform public.sayt_admin(c);
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
       t as (select t.* from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
       oq as (select x.id, x.ism, (select coalesce(sum(summa - zarar), 0) from h where h.oqituvchi_id = x.id) k, (select coalesce(sum(summa), 0) from t where t.oqituvchi_id = x.id) tl
                from public.xodimlar x where exists (select 1 from public.oylik_hisob hh where hh.oqituvchi_id = x.id) or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
              union all
              select null, '(o''qituvchisiz)', k, tl from (select (select coalesce(sum(summa - zarar), 0) from h where h.oqituvchi_id is null) k,
                                                                  (select coalesce(sum(summa), 0) from t where t.oqituvchi_id is null) tl) z where k <> 0 or tl <> 0),
       kassa as (select usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by usul)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(),
    'oqt', coalesce((select jsonb_agg(jsonb_build_object('nm', ism, 'kutilma', k, 'tolandi', tl, 'tolanmadi', greatest(k - tl, 0), 'foiz', case when k > 0 then round(tl * 100.0 / k) end) order by ism) from oq), '[]'),
    'jami', (select jsonb_build_object('nm', 'UMUMIY', 'kutilma', sum(k), 'tolandi', sum(tl), 'tolanmadi', greatest(sum(k) - sum(tl), 0), 'foiz', case when sum(k) > 0 then round(sum(tl) * 100.0 / sum(k)) end) from oq),
    'J', jsonb_build_object('eski', (select coalesce(sum(tq.summa), 0) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                                     where tq.oy is null and not tq.avans and not tl.bekor and tl.sana between v_oy and public.oy_oxiri(v_oy)),
                            'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy), 'kassa', (select coalesce(sum(s), 0) from kassa)),
    'ledger', coalesce((select jsonb_agg((select l from jsonb_array_elements(public.ledger(oq.id)) l where l ->> 'oy' = public.oy_matn(v_oy)) || jsonb_build_object('nm', oq.ism) order by oq.ism) from oq where oq.id is not null), '[]'),
    'usul', coalesce((select jsonb_object_agg(usul, s) from kassa), '{}'),
    'fanlar', (select jsonb_agg(jsonb_build_object('fan', f.nom,
                 'faol', (select count(*) from public.talaba_v v where v.fan_id = f.id and not v.ketgan),
                 'reestr', (select count(*) from public.talaba_v v where v.fan_id = f.id and not v.ketgan and v.reestr),
                 'yangi', (select count(*) from public.yozilishlar y where y.fan_id = f.id and y.qoshilgan between v_oy and public.oy_oxiri(v_oy) and y.qoshilgan > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)),
                 'ketdi', (select count(*) from public.yozilishlar y where y.fan_id = f.id and y.ketgan_sana between v_oy and public.oy_oxiri(v_oy))) order by f.tartib) from public.fanlar f where f.faol),
    'dinamika', (select jsonb_agg(jsonb_build_object('oy', public.oy_matn(m::date),
                   'kutilma', (select coalesce(sum(h.summa - h.zarar), 0) from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m::date and not y.reestr),
                   'tolandi', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = m::date and not y.reestr and t.tolov_id is not null),
                   'kassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between m::date and public.oy_oxiri(m::date)),
                   'reestr', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m::date and y.reestr)) order by m)
                 from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy), public.joriy_oy(), interval '1 month') m),
    'rUlush', public.soz_son('REESTR_ULUSH', 30))
  into r;
  return r;
end $function$;

-- ---------------------------------------------------------------- PIN himoyasi
revoke select on public.xodimlar from authenticated;
grant select (id, auth_id, login, ism, telefon, telegram_id, rol, faol, yaratilgan, ochirilgan_vaqt, oqt_uchun) on public.xodimlar to authenticated;   -- pin_xesh — yo'q

CREATE OR REPLACE FUNCTION public.pin_tekshir(p_pin text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare
  x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; xs int;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if x.pin_xesh is null then return jsonb_build_object('ok', false, 'kod', 'PIN_ORNAT'); end if;
  -- 52-qism: 5 xatodan keyin sessiya yopilgan — token muddati tugaguncha ham PIN qabul qilinmaydi
  if exists (select 1 from public.pin_tasdiq where session_id = s and xato >= 5) then
    return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'PIN 5 marta noto''g''ri. Login va parol bilan qayta kiring.');
  end if;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  if extensions.crypt(p_pin, x.pin_xesh) = x.pin_xesh then
    insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi, xato) values (s, x.id, now() + make_interval(mins => daq), 0)
    on conflict (session_id) do update set amal_qiladi = excluded.amal_qiladi, xato = 0, xodim_id = excluded.xodim_id;
    return jsonb_build_object('ok', true, 'pinDaqiqa', daq);
  end if;
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi, xato) values (s, x.id, now() - interval '1 second', 1)
  on conflict (session_id) do update set xato = public.pin_tasdiq.xato + 1, amal_qiladi = least(public.pin_tasdiq.amal_qiladi, now())
  returning xato into xs;
  if xs >= 5 then
    delete from auth.sessions where id = s;           -- 5 marta xato — sessiya yopiladi, qayta login
    return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'PIN 5 marta noto''g''ri. Login va parol bilan qayta kiring.');
  end if;
  return jsonb_build_object('ok', false, 'kod', 'PIN_XATO', 'xato', format('PIN noto''g''ri (%s ta urinish qoldi)', 5 - xs));
end $function$;

-- ---------------------------------------------------------------- Jurnal: PIN xeshi yozilmaydi
CREATE OR REPLACE FUNCTION public.jurnal_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare k text;
begin
  if current_setting('app.kochirish', true) = 'on' then return coalesce(new, old); end if;
  k := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end ->> coalesce(tg_argv[0], 'id');
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values (public.joriy_xodim_id(), tg_table_name, tg_op, k,
          case when tg_op <> 'INSERT' then to_jsonb(old) - 'pin_xesh' end,
          case when tg_op <> 'DELETE' then to_jsonb(new) - 'pin_xesh' end);
  return coalesce(new, old);
end $function$;

-- ---------------------------------------------------------------- Sozlamalar: markaz telefoni tekshiriladi
CREATE OR REPLACE FUNCTION public.sayt_sozsaqla(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); k text; v text;
begin
  perform public.sayt_admin(c);
  for k, v in select key, value from jsonb_each_text(coalesce(p -> 'soz', '{}')) loop
    if k ~ '^KURS_NARX_\d+$' then
      if not exists (select 1 from public.fanlar where id = substr(k, 11)::int) then perform public.xato('Fan topilmadi'); end if;
      if v !~ '^\d+$' or v::bigint not between 10000 and 10000000 then perform public.xato('Kurs narxi: so''mda, masalan 200000'); end if;
      insert into public.sozlamalar (kalit, qiymat, izoh) values ('KURS_NARX', jsonb_build_object(substr(k, 11), v::bigint), 'Bot orqali kursga yozilish narxi')
      on conflict (kalit) do update set qiymat = coalesce(public.sozlamalar.qiymat, '{}') || jsonb_build_object(substr(k, 11), v::bigint);
      continue;
    end if;
    case k
      when 'SAYT_PIN_DAQIQA' then
        if v !~ '^\d+$' or v::int not between 5 and 1440 then perform public.xato('PIN muddati 5 daqiqadan 24 soatgacha'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = k;
      when 'DARS_OCHILISH_SOATI' then
        if v !~ '^\d{1,2}:\d{2}$' then perform public.xato('Vaqtni 07:00 ko''rinishida yozing'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      when 'REESTR_NARX' then
        insert into public.reestr_narx (oydan, narx) values (public.joriy_oy(), round(v::numeric)) on conflict (oydan) do update set narx = excluded.narx;
      when 'REESTR_ULUSH', 'CHEGIRMA_YAXLITLASH' then update public.sozlamalar set qiymat = to_jsonb(v::numeric) where kalit = k;
      when 'KUNLIK_SOAT' then update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = 'BOT_KUNLIK_SOAT';
      when 'QARZ_ESLATMA_KUNLARI' then
        update public.sozlamalar set qiymat = (select coalesce(jsonb_agg(x::int order by x::int), '[]') from regexp_split_to_table(v, '[^0-9]+') x where x <> '' and x::int between 1 and 31)
         where kalit = 'BOT_QARZ_KUNLARI';
      when 'REESTR_NARX_YANGI' then
        if v !~ '^\d+$' or v::bigint not between 10000 and 10000000 then perform public.xato('Yangi reestr tarifi: so''mda, masalan 560000'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::bigint), 'Yangi qo''shilgan reestr o''quvchilarning oylik tarifi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'OTA_ONA_AVTO_TASDIQ' then
        if v not in ('true', 'false') then perform public.xato('Ha yoki yo''q'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::boolean), 'Ota-ona telefoni bazadagiga mos kelsa — darhol ulanadi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'MARKAZ_TELEFON' then
        -- 52-qism: ortiqcha yoki kam raqam ota-onaga boradigan xabarlarda ishlamaydigan telefon bo'lib qolardi
        if coalesce(trim(v), '') <> '' then
          if coalesce(public.tel_norm(v), '') !~ '^998\d{9}$' then perform public.xato('Telefon noto''g''ri: +998 va 9 ta raqam bo''lsin, masalan +998 90 123 45 67'); end if;
          v := public.tel_chiroy(public.tel_norm(v));
        end if;
        update public.sozlamalar set qiymat = to_jsonb(coalesce(trim(v), '')) where kalit = k;
      when 'MARKAZ_NOMI' then update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      else perform public.xato('Bu sozlamani o''zgartirib bo''lmaydi: ' || k);
    end case;
  end loop;
  return '{}';
end $function$;

-- ---------------------------------------------------------------- Mavjud ma'lumot: Kelajak belgilari yangi qoida bilan qayta tushadi (yopilgan oylarga tegilmaydi)
do $$ declare m date; begin
  for m in select g::date from generate_series(coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'), public.joriy_oy(), interval '1 month') g loop
    perform public.kelajak_davomatga(m);
  end loop;
end $$;
