-- =====================================================================
--  DOSTON ACADEMY — BAZA, 9-qism: Mini App bo'limlari
--  • Xodim (o'qituvchi / superadmin) Mini App'da saytdagi barcha sahifalarni ochadi:
--    mini_soro(initData, amal, p) → imzo tekshiriladi → sayt_<amal>(p). PIN so'ralmaydi (Telegram'ning o'zi himoya).
--  • Ota-ona: mini_farzand — tasdiqlangan farzandi bo'yicha guruh, davomat, vazifa, testlar, oylik to'lov va qarz.
--  • Xabar sozlamalari: mini_obuna (qaysi xabarlarni olish).
-- =====================================================================

alter table public.ota_onalar add column if not exists obuna jsonb not null
  default '{"kelmadi": true, "test": true, "oylik": true, "qarz": true, "tolov": true}'::jsonb;

-- Kim amal qildi (jurnal uchun): sayt — Supabase Auth; Mini App — mini_soro qo'ygan tranzaksiya sozlamasi.
-- app.tg_xodim faqat mini_soro ichida (imzo tekshirilgach) qo'yiladi va faqat anon (auth.uid() yo'q) chaqiruvda hisobga olinadi.
create or replace function public.joriy_xodim_id() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select id from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null),
    (select id from public.xodimlar where auth.uid() is null and faol and ochirilgan_vaqt is null
        and id = nullif(current_setting('app.tg_xodim', true), '')::uuid))
$$;

create or replace function public.sayt_ctx(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare x public.xodimlar; o public.xodimlar; s text := nullif(trim(coalesce(p ->> 'sifatida', '')), ''); tg text := nullif(current_setting('app.tg_xodim', true), '');
begin
  if auth.uid() is null and tg is not null then
    -- Mini App: imzo mini_soro'da tekshirilgan
    select * into x from public.xodimlar where id = tg::uuid and faol and ochirilgan_vaqt is null;
    if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  else
    select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
    if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
    if x.pin_xesh is null then perform public.xato_kod('Avval PIN kod o''rnating', 'PIN_ORNAT'); end if;
    if not public.pin_ok() then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  end if;
  if x.rol = 'superadmin' and s is not null then
    select * into o from public.xodimlar where ism = s and faol and ochirilgan_vaqt is null order by (rol = 'oqituvchi') desc limit 1;
    if o.id is null then perform public.xato_kod('Bunday o''qituvchi yo''q: ' || s, 'RUXSAT'); end if;
    return jsonb_build_object('xodim', x.id, 'admin', false, 'oqt', o.id, 'oqt_ism', o.ism, 'sifatida', o.ism, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
  end if;
  return jsonb_build_object('xodim', x.id, 'admin', x.rol = 'superadmin', 'oqt', case when x.rol = 'superadmin' then null else x.id end,
                            'oqt_ism', x.ism, 'sifatida', null, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
end $$;
revoke execute on function public.sayt_ctx(jsonb) from public, anon, authenticated;

-- Mini App'dagi xodim: saytdagi sahifa funksiyalari (parol / login / sozlamalarni o'zgartirish — faqat saytda)
create or replace function public.mini_soro(p_init text, p_amal text, p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; a text := lower(coalesce(p_amal, '')); r jsonb;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato_kod('Siz xodim sifatida ulanmagansiz', 'KIRISH'); end if;
  if a <> all (array['men', 'bosh', 'guruhlar', 'jurnal', 'belgila', 'oquvchilar', 'oquvchi', 'qarzdorlar', 'oquvchisaqla', 'moliyasaqla',
                     'guruhsaqla', 'testlar', 'testqosh', 'tolovlar', 'tolovqosh', 'tolovbekor', 'statistika', 'reestr', 'oqituvchilar',
                     'oqituvchisaqla', 'oylikber', 'oyligim', 'foydalanuvchilar', 'sozlamalar', 'jurnallog', 'sorovlar', 'sorovhal',
                     'bildirishnomalar', 'yangila']) then
    perform public.xato_kod('Bu amal Mini App''da yo''q — saytdan foydalaning', 'RUXSAT');
  end if;
  perform set_config('app.tg_xodim', x.id::text, true);
  execute format('select public.%I($1)', 'sayt_' || a) into r using coalesce(p, '{}'::jsonb) - '_tg';
  perform set_config('app.tg_xodim', '', true);
  return r;
end $$;

-- ---------------------------------------------------------------- Ota-ona
create or replace function public.mini_ota_ona_(p_init text) returns public.ota_onalar
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); oo public.ota_onalar;
begin
  select * into oo from public.ota_onalar where telegram_id = t.telegram_id and faol;
  if oo.id is null then perform public.xato('Siz ota-ona sifatida ro''yxatdan o''tmagansiz'); end if;
  return oo;
end $$;
revoke execute on function public.mini_ota_ona_(text) from public, anon, authenticated;

-- Farzand bo'yicha bitta oy: har fan (yozilish) uchun guruh, darslar, testlar, to'lov
create or replace function public.mini_farzand(p_init text, p_oquvchi int, p_oy text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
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
    select yz.id yid, d.id dars_id, d.sana, g.nom guruh, v.keldi, v.vazifa,
           exists (select 1 from public.davomat w where w.dars_id = d.id and w.keldi) otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada' and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox), b)
      join public.guruhlar g on g.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id),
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
end $$;

-- Xabar sozlamalari (ota-ona): turi — kelmadi | test | oylik | qarz | tolov
create or replace function public.mini_obuna(p_init text, p_turi text, p_yoq boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare oo public.ota_onalar := public.mini_ota_ona_(p_init);
begin
  if p_turi not in ('kelmadi', 'test', 'oylik', 'qarz', 'tolov') then perform public.xato('Noma''lum xabar turi'); end if;
  update public.ota_onalar set obuna = obuna || jsonb_build_object(p_turi, coalesce(p_yoq, true)) where id = oo.id returning obuna into oo.obuna;
  return oo.obuna;
end $$;

-- Kim kirdi: endi xabar sozlamalari va farzandlarning fanlari ham
create or replace function public.mini_men(p_init text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; oo public.ota_onalar;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  select * into oo from public.ota_onalar where telegram_id = t.telegram_id and faol;
  return jsonb_build_object(
    'tg', jsonb_build_object('id', t.telegram_id, 'ism', t.ism, 'telefon', t.telefon),
    'xodim', case when x.id is not null then jsonb_build_object('id', x.id, 'ism', x.ism, 'rol', x.rol, 'login', x.login) end,
    'farzandlar', coalesce((select jsonb_agg(jsonb_build_object('oquvchi_id', o.id, 'fish', o.fish, 'holat', f.holat,
                              'fanlar', (select coalesce(jsonb_agg(fn.nom order by fn.tartib), '[]') from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                                          where y.oquvchi_id = o.id and y.holat = 'Faol')) order by o.fish)
                              from public.ota_ona_farzand f join public.oquvchilar o on o.id = f.oquvchi_id
                             where f.ota_ona_id = oo.id and f.holat <> 'rad' and o.ochirilgan_vaqt is null), '[]'::jsonb),
    'matnSorov', coalesce((select jsonb_agg(jsonb_build_object('matn', s.matn, 'holat', s.holat, 'vaqt', s.vaqt) order by s.id desc)
                             from public.ota_ona_matn_sorov s where s.ota_ona_id = oo.id and s.vaqt > now() - interval '30 days'), '[]'::jsonb),
    'obuna', oo.obuna,
    'kutilmoqda', (select count(*) from public.xodim_ulanish where telegram_id = t.telegram_id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_farzand where ota_ona_id = oo.id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_matn_sorov where ota_ona_id = oo.id and holat = 'kutilmoqda'),
    'xodimKutilmoqda', exists (select 1 from public.xodim_ulanish where telegram_id = t.telegram_id and holat = 'kutilmoqda'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'telefon_kerak', t.telefon is null);
end $$;

-- =====================================================================
--  RUXSATLAR (xavfsizlik): Supabase sukut bo'yicha har yangi funksiyani anon'ga ham ochadi.
--  Endi: hammasi yopiladi, keyin faqat kerakli ro'yxat ochiladi.
--    anon (Mini App)        — faqat mini_* (ular Telegram imzosini o'zi tekshiradi)
--    authenticated (sayt)   — sahifa funksiyalari sayt_*, PIN, va RLS qoidalaridagi yordamchilar
--  Ichki funksiyalar (hisobla, oyni_yop, ledger, oy_tahlil ...) faqat baza ichidan (pg_cron, boshqa funksiyalar).
-- =====================================================================
do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e') loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('mini_men', 'mini_telefon', 'mini_farzand_yoz', 'mini_xodim_kirish', 'mini_sorovlar',
                                                         'mini_sorov_hal', 'mini_soro', 'mini_farzand', 'mini_obuna') loop
    execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and (p.proname in ('pin_kirishda', 'pin_tekshir', 'pin_ornat', 'sorovlar', 'sorov_hal',
                                                          'joriy_xodim_id', 'joriy_rol', 'joriy_sessiya', 'pin_ok', 'men_superadmin', 'mening_guruhim',
                                                          'mening_oquvchim', 'soz', 'dars_ochiq', 'bugun', 'joriy_oy', 'oy_boshi', 'oy_oxiri')
                                            or p.proname = any (array['sayt_men', 'sayt_bosh', 'sayt_guruhlar', 'sayt_jurnal', 'sayt_belgila', 'sayt_oquvchilar',
                                                 'sayt_oquvchi', 'sayt_qarzdorlar', 'sayt_oquvchisaqla', 'sayt_moliyasaqla', 'sayt_guruhsaqla', 'sayt_testlar',
                                                 'sayt_testqosh', 'sayt_tolovlar', 'sayt_tolovqosh', 'sayt_tolovbekor', 'sayt_statistika', 'sayt_reestr',
                                                 'sayt_oqituvchilar', 'sayt_oqituvchisaqla', 'sayt_oylikber', 'sayt_oyligim', 'sayt_foydalanuvchilar',
                                                 'sayt_foysaqla', 'sayt_parolozgartir', 'sayt_sozlamalar', 'sayt_sozsaqla', 'sayt_jurnallog', 'sayt_sorovlar',
                                                 'sayt_sorovhal', 'sayt_bildirishnomalar', 'sayt_yangila'])) loop
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
-- Bundan keyin yaratiladigan funksiyalar ham o'z-o'zidan ochiq bo'lmasin
alter default privileges in schema public revoke execute on functions from public;
do $$ begin
  execute 'alter default privileges for role postgres in schema public revoke execute on functions from public, anon, authenticated';
exception when others then raise notice 'default privileges: %', sqlerrm; end $$;
