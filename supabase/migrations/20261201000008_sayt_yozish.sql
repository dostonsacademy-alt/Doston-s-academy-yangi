-- =====================================================================
--  DOSTON ACADEMY — BAZA, 8-qism: sayt — yozish amallari, hisobotlar, xodimlar, sozlamalar
--  Summalar SO'MDA. Hech narsa o'chirilmaydi: o'quvchi "Ketgan", to'lov "bekor" qilinadi.
-- =====================================================================

-- ---------------------------------------------------------------- Kirish (Supabase Auth) foydalanuvchisi
-- Login → email: login@doston.local (haqiqiy pochta ishlatilmaydi)
create or replace function public.auth_foydalanuvchi(p_login text, p_parol text, p_auth uuid default null) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid; em text := lower(p_login) || '@doston.local';
begin
  if length(coalesce(p_parol, '')) < 6 then perform public.xato('Parol kamida 6 belgi bo''lsin'); end if;
  if p_auth is not null and exists (select 1 from auth.users where id = p_auth) then
    update auth.users set encrypted_password = extensions.crypt(p_parol, extensions.gen_salt('bf', 10)), email = em, updated_at = now() where id = p_auth;
    update auth.identities set identity_data = jsonb_build_object('sub', p_auth::text, 'email', em, 'email_verified', true), updated_at = now()
     where user_id = p_auth and provider = 'email';
    delete from auth.sessions where user_id = p_auth;          -- eski sessiyalar yopiladi
    return p_auth;
  end if;
  if exists (select 1 from auth.users where email = em) then perform public.xato('Bu login band'); end if;
  uid := gen_random_uuid();
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                          created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', em, extensions.crypt(p_parol, extensions.gen_salt('bf', 10)), now(),
          '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), uid, uid::text, jsonb_build_object('sub', uid::text, 'email', em, 'email_verified', true), 'email', now(), now(), now());
  return uid;
end $$;
revoke execute on function public.auth_foydalanuvchi(text, text, uuid) from public, anon, authenticated;

-- Superadmin o'z parolini o'rnatishi uchun (Supabase → SQL Editor'da bir marta):  select public.xodim_parol('doston', 'YangiParol');
create or replace function public.xodim_parol(p_login text, p_parol text) returns text
language plpgsql security definer set search_path = public as $$
declare x public.xodimlar;
begin
  select * into x from public.xodimlar where login = lower(trim(p_login));
  if x.id is null then perform public.xato('Xodim topilmadi: ' || p_login); end if;
  update public.xodimlar set auth_id = public.auth_foydalanuvchi(x.login, p_parol, x.auth_id), faol = true where id = x.id;
  return 'Tayyor: ' || x.ism || ' (' || x.login || ') — saytga shu login va parol bilan kiring';
end $$;
revoke execute on function public.xodim_parol(text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- Yordamchilar
create or replace function public.oylar_ruyxati(p_kelgusi boolean default false) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]')
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()),
                         public.joriy_oy() + case when p_kelgusi then interval '1 month' else interval '0' end, interval '1 month') m
$$;
create or replace function public.ism_norm(s text) returns text language sql immutable as $$
  select array_to_string(array(select w from unnest(string_to_array(lower(regexp_replace(regexp_replace(coalesce(s, ''), '[ʻʼ''`‘’"]', '', 'g'), '\s+', ' ', 'g')), ' ')) w
                               where w <> '' order by w), ' ')
$$;
create or replace function public.kunlar_matn(k smallint[]) returns text language sql immutable as $$
  select string_agg((array['Yak','Du','Se','Chor','Pay','Ju','Sha'])[x + 1], ', ' order by (x + 6) % 7) from unnest(k) x
$$;
create or replace function public.kunlar_parse(t text) returns smallint[] language sql immutable as $$
  select coalesce(array_agg(distinct n order by n), '{}') from (
    select case when w like 'ya%' then 0 when w like 'du%' then 1 when w like 'se%' then 2 when w like 'ch%' then 3
                when w like 'pa%' then 4 when w like 'ju%' then 5 when w like 'sh%' then 6 end::smallint n
      from regexp_split_to_table(lower(regexp_replace(coalesce(t, ''), '[ʻʼ''`‘’]', '', 'g')), '[,;\s/]+') w) z where n is not null
$$;
create or replace function public.hisob_matni(q bigint) returns text language sql immutable as $$
  select case when q > 0 then format('💼 Markaz sizga yana %s so''m berishi kerak.', to_char(q, 'FM999G999G999'))
              when q < 0 then format('⚠️ Sizga ulushingizdan %s so''m ORTIQCHA berilgan (avans). Bu summa keyingi oylardagi ulushingizdan ushlab qolinadi.', to_char(-q, 'FM999G999G999'))
              else '✅ Hisob-kitob yopildi — qarz ham, ortiqcha ham yo''q.' end
$$;

-- =====================================================================
--  O'QUVCHI: qo'shish / tahrirlash / ketgan qilish / guruhini almashtirish
-- =====================================================================
create or replace function public.sayt_oquvchiSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); f public.fanlar; g public.guruhlar; y public.yozilishlar; oid int; v_kod text;
  v_fish text := regexp_replace(trim(coalesce(p ->> 'fish', '')), '\s+', ' ', 'g'); v_tel text := public.tel_norm(p ->> 'tel');
  v_holat text := case when p ->> 'holat' = 'Ketgan' then 'Ketgan' else 'Faol' end;
  v_qosh date := coalesce(nullif(p ->> 'qosh', '')::date, public.bugun()); v_otish date := coalesce(nullif(p ->> 'otishSana', '')::date, public.bugun());
  v_ket date := coalesce(nullif(p ->> 'ketgan', '')::date, public.bugun()); v_narx numeric := nullif(p ->> 'narx', '')::numeric; joriy_az public.azolik; v_takror text;
begin
  perform public.sayt_admin(c);
  select * into f from public.fanlar where nom = p ->> 'fan';
  if f.id is null then perform public.xato('Fan topilmadi'); end if;
  if length(v_fish) < 3 then perform public.xato('FISH to''liq yozilmagan'); end if;
  select * into g from public.guruhlar where fan_id = f.id and nom = p ->> 'guruh' and holat = 'Faol';
  if g.id is null then perform public.xato('Guruh tanlanmagan'); end if;

  if coalesce(p ->> 'id', '') = '' then
    -- ---------- yangi
    select string_agg(t.guruh || ' (' || t.kod || ')', ', ') into v_takror from public.talaba_v t
     where t.fan_id = f.id and not t.ketgan and public.ism_norm(t.ism) = public.ism_norm(v_fish);
    if v_takror is not null and not coalesce((p ->> 'majbur')::boolean, false) then
      perform public.xato_kod(format('%s da shu ismli faol o''quvchi bor: %s. Baribir qo''shilsinmi?', f.nom, v_takror), 'TAKROR');
    end if;
    -- bola boshqa fanda bor bo'lsa (ism + telefon) — o'sha shaxs
    select o.id into oid from public.oquvchilar o where public.ism_norm(o.fish) = public.ism_norm(v_fish) and v_tel is not null
       and (public.tel_norm(o.ota_ona_tel) = v_tel or public.tel_norm(o.qoshimcha_tel) = v_tel)
       and not exists (select 1 from public.yozilishlar z where z.oquvchi_id = o.id and z.fan_id = f.id and z.holat = 'Faol') limit 1;
    if oid is null then insert into public.oquvchilar (fish, ota_ona_tel) values (v_fish, v_tel) returning id into oid; end if;
    perform pg_advisory_xact_lock(hashtext('kod_' || f.id));
    select f.id_harf || '-' || (coalesce(max(nullif(regexp_replace(kod, '\D', '', 'g'), '')::int), 1000) + 1) into v_kod from public.yozilishlar where fan_id = f.id;
    insert into public.yozilishlar (oquvchi_id, fan_id, kod, reestr, qoshilgan) values (oid, f.id, v_kod, coalesce((p ->> 'reestr')::boolean, false), v_qosh) returning * into y;
    if not y.reestr and v_narx is not null then
      insert into public.narxlar (yozilish_id, oydan, narx) values (y.id, greatest(public.oy_boshi(v_qosh), coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.oy_boshi(v_qosh))), round(v_narx));
    end if;
    insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, v_qosh);
    return jsonb_build_object('id', v_kod, 'yangi', true, 'guruhVaraq', 'darhol');
  end if;

  -- ---------- tahrir
  select * into y from public.yozilishlar where kod = p ->> 'id' and fan_id = f.id for update;
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  update public.oquvchilar set fish = v_fish, ota_ona_tel = coalesce(v_tel, ota_ona_tel) where id = y.oquvchi_id;
  if v_qosh <> y.qoshilgan then
    update public.yozilishlar set qoshilgan = v_qosh where id = y.id;
    update public.azolik set boshlanish = v_qosh where id = (select id from public.azolik where yozilish_id = y.id order by boshlanish, id limit 1)
       and (tugash is null or tugash >= v_qosh);
  end if;
  if coalesce((p ->> 'reestr')::boolean, false) <> y.reestr then update public.yozilishlar set reestr = not y.reestr where id = y.id; end if;
  select * into joriy_az from public.azolik where yozilish_id = y.id and tugash is null order by boshlanish desc limit 1;

  if v_holat = 'Ketgan' then
    if y.holat <> 'Ketgan' or y.ketgan_sana is distinct from v_ket then
      update public.azolik set tugash = greatest(boshlanish, v_ket), sabab = 'ketdi' where yozilish_id = y.id and (tugash is null or sabab = 'ketdi' and tugash = y.ketgan_sana);
      update public.yozilishlar set holat = 'Ketgan', ketgan_sana = v_ket where id = y.id;
    end if;
  else
    if y.holat = 'Ketgan' then   -- qaytib keldi
      update public.yozilishlar set holat = 'Faol', ketgan_sana = null where id = y.id;
      insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, greatest(v_otish, y.ketgan_sana + 1));
    elsif joriy_az.id is null or joriy_az.guruh_id <> g.id then   -- guruh almashdi
      if joriy_az.id is not null then
        if v_otish <= joriy_az.boshlanish then perform public.xato('Guruhga o''tgan sana eski guruhga qo''shilgan sanadan keyin bo''lsin'); end if;
        update public.azolik set tugash = v_otish - 1, sabab = 'otdi' where id = joriy_az.id;
      end if;
      insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, v_otish);
    end if;
  end if;
  return jsonb_build_object('id', y.kod, 'yangi', false, 'guruhVaraq', 'darhol');
end $$;

-- Moliya: v_narx (shu oydan boshlab), chegirma, oldingi qarz — summalar so'mda
create or replace function public.sayt_moliyaSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
  v_narx numeric := nullif(p ->> 'narx', '')::numeric; v_cheg numeric := coalesce(nullif(p ->> 'cheg', '')::numeric, 0);
begin
  perform public.sayt_admin(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if p ? 'oldingi' then update public.yozilishlar set oldingi_qarz = coalesce(round(nullif(p ->> 'oldingi', '')::numeric), 0) where id = y.id; end if;
  if not y.reestr and (v_narx is not null or p ? 'cheg') then
    if v_cheg < 0 or v_cheg > 100 then perform public.xato('Chegirma 0–100 %'); end if;
    v_narx := coalesce(v_narx, (select n.narx from public.narxlar n where n.yozilish_id = y.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0);
    delete from public.narxlar where yozilish_id = y.id and oydan > v_oy;
    insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) values (y.id, v_oy, round(v_narx), v_cheg)
    on conflict (yozilish_id, oydan) do update set narx = excluded.narx, chegirma_foiz = excluded.chegirma_foiz;
  end if;
  return '{}';
end $$;

-- =====================================================================
--  GURUHLAR, TESTLAR
-- =====================================================================
create or replace function public.sayt_guruhSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); f public.fanlar; g public.guruhlar; v_oqt uuid; v_kun smallint[] := public.kunlar_parse(p ->> 'kunlar'); v_nom text := trim(coalesce(p ->> 'guruh', ''));
  v_vaqt time := nullif(trim(coalesce(p ->> 'vaqt', '')), '')::time;
begin
  perform public.sayt_admin(c);
  select * into f from public.fanlar where nom = p ->> 'fan';
  if f.id is null then perform public.xato('Fan topilmadi'); end if;
  if v_nom = '' or v_nom ~ '[|]' then perform public.xato('Guruh nomini to''g''ri yozing'); end if;
  if coalesce(array_length(v_kun, 1), 0) = 0 then perform public.xato('Dars kunlarini tanlang'); end if;
  if coalesce(trim(p ->> 'oqt'), '') <> '' then
    select id into v_oqt from public.xodimlar where ism = trim(p ->> 'oqt') and faol order by (rol = 'oqituvchi') desc limit 1;
    if v_oqt is null then
      insert into public.xodimlar (login, ism, rol) values (left(regexp_replace(lower(regexp_replace(trim(p ->> 'oqt'), '[ʻʼ''`‘’]', '', 'g')), '[^a-z0-9]', '', 'g'), 24) || '_' || floor(random() * 900 + 100)::int,
                                                           trim(p ->> 'oqt'), 'oqituvchi') returning id into v_oqt;
    end if;
  end if;
  if coalesce((p ->> 'yangi')::boolean, false) then
    if exists (select 1 from public.guruhlar where fan_id = f.id and nom = v_nom) then perform public.xato('Bunday guruh bor: ' || v_nom); end if;
    insert into public.guruhlar (filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, dars_vaqti)
    values (coalesce(nullif(p ->> 'filial', '')::int, (select min(id) from public.filiallar where faol)), f.id, v_nom, v_oqt, v_kun, v_vaqt);
  else
    select * into g from public.guruhlar where fan_id = f.id and nom = v_nom;
    if g.id is null then perform public.xato('Guruh topilmadi'); end if;
    update public.guruhlar set oqituvchi_id = v_oqt, dars_kunlari = v_kun, dars_vaqti = v_vaqt where id = g.id;
  end if;
  return jsonb_build_object('guruhVaraq', 'darhol');
end $$;

create or replace function public.sayt_testlar(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh');
begin
  return jsonb_build_object('testlar', coalesce((select jsonb_agg(jsonb_build_object('sana', t.sana, 'savol', trim_scale(t.max_ball), 'nom', t.nom,
           'holat', case when t.sana > public.bugun() then 'kutilmoqda' else (select count(*) from public.test_ballari b where b.test_id = t.id) || ' ta ball' end) order by t.sana desc)
         from public.testlar t where t.guruh_id = g.id and not t.bekor), '[]'));
end $$;

create or replace function public.sayt_testQosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); s date := nullif(p ->> 'sana', '')::date;
  mx numeric := nullif(p ->> 'savol', '')::numeric; n int;
begin
  if s is null then perform public.xato('Test sanasini tanlang'); end if;
  if mx is null or mx <= 0 or mx > 500 then perform public.xato('Savollar sonini yozing'); end if;
  if exists (select 1 from public.testlar where guruh_id = g.id and sana = s and not bekor) then perform public.xato('Shu kuni bu guruhga test allaqachon yozilgan'); end if;
  select count(*) + 1 into n from public.testlar where guruh_id = g.id and not bekor and public.oy_boshi(sana) = public.oy_boshi(s);
  insert into public.testlar (guruh_id, sana, max_ball, nom, yaratdi) values (g.id, s, mx, 'T' || n, (c ->> 'xodim')::uuid);
  return jsonb_build_object('guruhVaraq', 'darhol');
end $$;

-- =====================================================================
--  TO'LOVLAR
-- =====================================================================
create or replace function public.sayt_tolovlar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object(
    'tolovlar', coalesce((select jsonb_agg(jsonb_build_object('q', tl.id, 'sana', tl.sana, 'oq', y.kod || ' — ' || o.fish || ' (' || f.nom || ')', 'summa', tl.summa, 'usul', tl.usul,
          'izoh', coalesce(tl.izoh, '') || case when tl.bekor then ' [BEKOR: ' || coalesce(tl.bekor_sabab, '') || ']' else '' end, 'id', y.kod, 'bekor', tl.bekor,
          'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tl.id), ''),
          'qabul', coalesce((select ism from public.xodimlar where id = tl.qabul_qildi), ''),
          'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                             from public.tolov_taqsimot t where t.tolov_id = tl.id), '')) order by tl.sana desc, tl.id desc)
        from (select * from public.tolovlar order by sana desc, id desc limit coalesce((p ->> 'soni')::int, 500)) tl
        join public.yozilishlar y on y.id = tl.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id), '[]'),
    'usullar', '["Naqd","Karta","Click","Payme","O''tkazma","Davlat","Zarar"]'::jsonb,
    'kassa', coalesce((select jsonb_object_agg(sana, u) from (select sana, jsonb_object_agg(usul, s) u from (
                 select sana, usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' group by 1, 2) z group by sana) k), '{}'),
    'oylar', public.oylar_ruyxati(), 'joriy', public.oy_matn(public.joriy_oy()));
end $$;

create or replace function public.sayt_tolovQosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_usul text := coalesce(nullif(p ->> 'usul', ''), 'Naqd'); s bigint := round(nullif(p ->> 'summa', '')::numeric);
  tid bigint; b public.balans; oo record; v_fish text;
begin
  perform public.sayt_admin(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if v_usul not in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar') then perform public.xato('To''lov usuli noto''g''ri'); end if;
  if v_usul = 'Zarar' and s is null then select qarz into s from public.balans where yozilish_id = y.id; end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  if s > 100000000 then perform public.xato('Summa juda katta'); end if;
  insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi)
  values (y.id, coalesce(nullif(p ->> 'sana', '')::date, public.bugun()), s, v_usul, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid) returning id into tid;
  -- ota-onaga chek (tasdiqlangan va xabarni o'chirmagan bo'lsa)
  if v_usul <> 'Zarar' then
    select * into b from public.balans where yozilish_id = y.id;
    select fish into v_fish from public.oquvchilar where id = y.oquvchi_id;
    for oo in select a.telegram_id from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
               where f.oquvchi_id = y.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol
                 and coalesce((select yoqilgan from public.bot_obuna where ota_ona_id = a.id and turi = 'tolov'), true) loop
      perform public.xabar_qosh(oo.telegram_id, format(E'✅ To''lov qabul qilindi\n%s — %s\nSumma: %s so''m (%s)\n%s', v_fish, (select nom from public.fanlar where id = y.fan_id),
        to_char(s, 'FM999G999G999'), v_usul, case when coalesce(b.qarz, 0) > 0 then 'Qolgan qarz: ' || to_char(b.qarz, 'FM999G999G999') || ' so''m' else 'Qarz yo''q. Rahmat!' end), 'tolov');
    end loop;
  end if;
  return jsonb_build_object('qator', tid, 'summa', s,
    'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tid), ''),
    'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                     from public.tolov_taqsimot t where t.tolov_id = tid), ''));
end $$;

-- To'lovni bekor qilish (o'chirilmaydi)
create or replace function public.sayt_tolovBekor(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  if length(trim(coalesce(p ->> 'sabab', ''))) < 3 then perform public.xato('Bekor qilish sababini yozing'); end if;
  update public.tolovlar set bekor = true, bekor_sabab = trim(p ->> 'sabab'), bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where id = (p ->> 'q')::bigint and not bekor;
  if not found then perform public.xato('To''lov topilmadi yoki allaqachon bekor qilingan'); end if;
  return '{}';
end $$;

-- =====================================================================
--  HISOBOTLAR (statistika), REESTR
-- =====================================================================
create or replace function public.sayt_statistika(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); r jsonb;
begin
  perform public.sayt_admin(c);
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
       t as (select t.* from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
       oq as (select x.id, x.ism, (select coalesce(sum(summa - zarar), 0) from h where h.oqituvchi_id = x.id) k, (select coalesce(sum(summa), 0) from t where t.oqituvchi_id = x.id) tl
                from public.xodimlar x where exists (select 1 from public.oylik_hisob hh where hh.oqituvchi_id = x.id) or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)),
       kassa as (select usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by usul)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(),
    'oqt', coalesce((select jsonb_agg(jsonb_build_object('nm', ism, 'kutilma', k, 'tolandi', tl, 'tolanmadi', greatest(k - tl, 0), 'foiz', case when k > 0 then round(tl * 100.0 / k) end) order by ism) from oq), '[]'),
    'jami', (select jsonb_build_object('nm', 'UMUMIY', 'kutilma', sum(k), 'tolandi', sum(tl), 'tolanmadi', greatest(sum(k) - sum(tl), 0), 'foiz', case when sum(k) > 0 then round(sum(tl) * 100.0 / sum(k)) end) from oq),
    'J', jsonb_build_object('eski', (select coalesce(sum(tq.summa), 0) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                                     where tq.oy is null and not tq.avans and not tl.bekor and tl.sana between v_oy and public.oy_oxiri(v_oy)),
                            'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy), 'kassa', (select coalesce(sum(s), 0) from kassa)),
    'ledger', coalesce((select jsonb_agg((select l from jsonb_array_elements(public.ledger(oq.id)) l where l ->> 'oy' = public.oy_matn(v_oy)) || jsonb_build_object('nm', oq.ism) order by oq.ism) from oq), '[]'),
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
end $$;

create or replace function public.sayt_reestr(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); tt jsonb; gl jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  tt := public.oy_tahlil(v_oy, case when adm then null else public.sayt_guruh_ids(c) end);
  select coalesce(jsonb_agg(v order by (v -> 'r' ->> 'yoq')::numeric desc), '[]') into gl from jsonb_each(tt -> 'guruh') e(k, v) where (v -> 'r' ->> 'soni')::int > 0;
  if not adm then
    return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', false, 'guruh', gl,
      'talaba', coalesce((select jsonb_agg(t - 'ish' - 'yoqS' - 'maks' - 'prog') from jsonb_array_elements(tt -> 'talaba') t), '[]'));
  end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', true, 'guruh', gl, 'talaba', tt -> 'talaba', 'R', tt -> 'R',
    'seriya', tt -> 'seriya', 'kunlar', tt -> 'kunlar', 'narx', tt -> 'narx', 'ulush', public.soz_son('REESTR_ULUSH', 30),
    'davlat', (select jsonb_build_object('kutilgan', coalesce(sum(h.summa), 0),
                 'tolangan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and y.reestr and t.tolov_id is not null),
                 'zarar', coalesce(sum(h.zarar), 0))
               from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and y.reestr));
end $$;

-- =====================================================================
--  O'QITUVCHILAR VA OYLIKLAR
-- =====================================================================
create or replace function public.sayt_oqituvchilar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('joriy', public.oy_matn(public.joriy_oy()), 'oylar', public.oylar_ruyxati(),
    'oqt', coalesce((select jsonb_agg(jsonb_build_object('ism', x.ism, 'login', case when x.auth_id is not null then x.login else '' end, 'rol', x.rol,
              'fan', coalesce((select string_agg(distinct f.nom, ', ') from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id = x.id), ''),
              'ulush', coalesce((select ulush_foiz from public.oqituvchi_ulush u where u.xodim_id = x.id and u.oydan <= public.joriy_oy() order by oydan desc limit 1), 0),
              'ulushYoz', exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id),
              'tel', coalesce(x.telefon, ''), 'tg', x.telegram_id is not null,
              'guruhlar', coalesce((select jsonb_agg(g.nom || ' (' || f.nom || ')' order by f.tartib, g.nom) from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id = x.id and g.holat = 'Faol'), '[]'),
              'ledger', public.ledger(x.id), 'qoldiq', coalesce((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint, 0)) order by x.ism)
            from public.xodimlar x where x.faol and x.ochirilgan_vaqt is null
              and (x.rol = 'oqituvchi' or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id))), '[]'),
    'oyliklar', coalesce((select jsonb_agg(jsonb_build_object('q', o.id, 'sana', o.sana, 'ism', x.ism, 'oy', public.oy_matn(o.oy), 'summa', o.summa, 'izoh', coalesce(o.izoh, ''),
              'xabar', coalesce(o.xabar_holati, '')) order by o.sana desc, o.id desc) from public.oyliklar o join public.xodimlar x on x.id = o.oqituvchi_id where not o.bekor), '[]'));
end $$;

create or replace function public.sayt_oqituvchiSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; ul numeric := nullif(p ->> 'ulush', '')::numeric;
begin
  perform public.sayt_admin(c);
  select * into x from public.xodimlar where ism = p ->> 'ism' and faol order by (rol = 'oqituvchi') desc limit 1;
  if x.id is null then perform public.xato('O''qituvchi topilmadi'); end if;
  update public.xodimlar set telefon = nullif(trim(coalesce(p ->> 'tel', '')), ''),
         telegram_id = coalesce(nullif(regexp_replace(coalesce(p ->> 'tg', ''), '\D', '', 'g'), '')::bigint, telegram_id) where id = x.id;
  if ul is not null then
    if ul < 0 or ul > 100 then perform public.xato('Ulush 0–100 %'); end if;
    insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values (x.id, public.joriy_oy(), ul)
    on conflict (xodim_id, oydan) do update set ulush_foiz = excluded.ulush_foiz;
  end if;
  return '{}';
end $$;

create or replace function public.sayt_oylikBer(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; s bigint := round(nullif(p ->> 'summa', '')::numeric); v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
  oid bigint; q bigint; v_holat text;
begin
  perform public.sayt_admin(c);
  select * into x from public.xodimlar where ism = p ->> 'ism' and faol order by (rol = 'oqituvchi') desc limit 1;
  if x.id is null then perform public.xato('O''qituvchini tanlang'); end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  insert into public.oyliklar (oqituvchi_id, oy, summa, izoh, berdi) values (x.id, v_oy, s, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid) returning id into oid;
  q := coalesce((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint, 0);
  if x.telegram_id is not null then
    perform public.xabar_qosh(x.telegram_id, format(E'💸 Sizga %s uchun %s so''m oylik berildi.\n\n%s', to_char(v_oy, 'MM.YYYY'), to_char(s, 'FM999G999G999'), public.hisob_matni(q)), 'oylik');
    v_holat := '✅ Telegram''ga yuborildi';
  else v_holat := 'Telegram ulanmagan'; end if;
  update public.oyliklar set xabar_holati = v_holat where id = oid;
  return jsonb_build_object('xabar', v_holat);
end $$;

create or replace function public.sayt_oyligim(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); oid uuid := coalesce((c ->> 'oqt')::uuid, (c ->> 'xodim')::uuid);
begin
  return jsonb_build_object('ism', (select ism from public.xodimlar where id = oid),
    'ulush', coalesce((select ulush_foiz from public.oqituvchi_ulush where xodim_id = oid and oydan <= public.joriy_oy() order by oydan desc limit 1), 0),
    'rUlush', public.soz_son('REESTR_ULUSH', 30), 'ledger', public.ledger(oid),
    'oyliklar', coalesce((select jsonb_agg(jsonb_build_object('sana', sana, 'oy', public.oy_matn(oy), 'summa', summa, 'izoh', coalesce(izoh, '')) order by sana desc)
                 from public.oyliklar where oqituvchi_id = oid and not bekor), '[]'));
end $$;

-- =====================================================================
--  XODIMLAR (loginlar), PROFIL
-- =====================================================================
create or replace function public.sayt_foydalanuvchilar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object(
    'foy', coalesce((select jsonb_agg(jsonb_build_object('login', x.login, 'ism', x.ism, 'rol', case when x.rol = 'superadmin' then 'admin' else 'oqituvchi' end,
              'oqituvchi', x.ism, 'faol', x.faol, 'pin', x.pin_xesh is not null, 'parol', x.auth_id is not null, 'telegram', x.telegram_id is not null,
              'oxirgi', (select last_sign_in_at from auth.users u where u.id = x.auth_id)) order by x.rol desc, x.ism)
            from public.xodimlar x where x.ochirilgan_vaqt is null), '[]'),
    'oqituvchilar', coalesce((select jsonb_agg(ism order by ism) from public.xodimlar where ochirilgan_vaqt is null), '[]'));
end $$;

-- Xodimga login / parol berish, rol, faollik, PIN ni tozalash
create or replace function public.sayt_foySaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; v_login text := lower(trim(coalesce(p ->> 'login', ''))); v_parol text := coalesce(p ->> 'parol', '');
  v_rol text := case when p ->> 'rol' = 'admin' then 'superadmin' else 'oqituvchi' end; v_faol boolean := coalesce((p ->> 'faol')::boolean, true);
begin
  perform public.sayt_admin(c);
  if v_login !~ '^[a-z0-9._-]{3,30}$' then perform public.xato('Login: 3–30 ta lotin harf / raqam'); end if;
  if coalesce((p ->> 'yangi')::boolean, false) then
    if v_rol = 'oqituvchi' then select * into x from public.xodimlar where ism = p ->> 'oqituvchi' and ochirilgan_vaqt is null limit 1; end if;
    if x.id is not null and x.auth_id is not null then perform public.xato(x.ism || ' da v_login allaqachon bor: ' || x.login); end if;
    if exists (select 1 from public.xodimlar where login = v_login and id is distinct from x.id) then perform public.xato('Bunday login bor'); end if;
    if length(v_parol) < 6 then perform public.xato('Parol kamida 6 belgi bo''lsin'); end if;
    if x.id is null then
      insert into public.xodimlar (login, ism, rol) values (v_login, coalesce(nullif(trim(p ->> 'ism'), ''), nullif(trim(p ->> 'oqituvchi'), ''), v_login), v_rol) returning * into x;
    else
      update public.xodimlar set login = v_login, rol = v_rol where id = x.id returning * into x;
    end if;
  else
    select * into x from public.xodimlar where login = v_login;
    if x.id is null then perform public.xato('Xodim topilmadi'); end if;
    if x.id = (c ->> 'xodim')::uuid and (v_rol <> 'superadmin' or not v_faol) then perform public.xato('O''zingizni admin rolidan chiqara olmaysiz'); end if;
    update public.xodimlar set rol = v_rol, faol = v_faol, ism = coalesce(nullif(trim(p ->> 'ism'), ''), ism) where id = x.id returning * into x;
  end if;
  if length(v_parol) > 0 then update public.xodimlar set auth_id = public.auth_foydalanuvchi(x.login, v_parol, x.auth_id) where id = x.id; end if;
  if coalesce((p ->> 'pinTozala')::boolean, false) then update public.xodimlar set pin_xesh = null where id = x.id; end if;
  if not v_faol and x.auth_id is not null then delete from auth.sessions where user_id = x.auth_id; end if;
  return '{}';
end $$;

create or replace function public.sayt_parolOzgartir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare x public.xodimlar; pw text;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol;
  if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  if not public.pin_ok() then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  select encrypted_password into pw from auth.users where id = x.auth_id;
  if extensions.crypt(coalesce(p ->> 'eski', ''), pw) <> pw then perform public.xato('Joriy parol noto''g''ri'); end if;
  if length(coalesce(p ->> 'yangi', '')) < 6 then perform public.xato('Yangi parol kamida 6 belgi bo''lsin'); end if;
  update auth.users set encrypted_password = extensions.crypt(p ->> 'yangi', extensions.gen_salt('bf', 10)), updated_at = now() where id = x.auth_id;
  delete from auth.sessions where user_id = x.auth_id and id <> public.joriy_sessiya();   -- boshqa qurilmalardan chiqariladi
  return jsonb_build_object('pinOrnat', false);
end $$;

-- =====================================================================
--  SOZLAMALAR, JURNAL, SO'ROVLAR, YANGILASH
-- =====================================================================
create or replace function public.sayt_sozlamalar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('versiya', '2.0', 'fanHolat', '[]'::jsonb,
    'soz', jsonb_build_object(
      'SAYT_PIN_DAQIQA', public.soz('SAYT_PIN_DAQIQA') #>> '{}', 'DARS_OCHILISH_SOATI', public.soz('DARS_OCHILISH_SOATI') #>> '{}',
      'REESTR_NARX', (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1),
      'REESTR_ULUSH', public.soz('REESTR_ULUSH') #>> '{}', 'MARKAZ_NOMI', public.soz('MARKAZ_NOMI') #>> '{}', 'MARKAZ_TELEFON', public.soz('MARKAZ_TELEFON') #>> '{}',
      'QARZ_ESLATMA_KUNLARI', (select string_agg(x, ', ') from jsonb_array_elements_text(public.soz('BOT_QARZ_KUNLARI')) x),
      'KUNLIK_SOAT', public.soz('BOT_KUNLIK_SOAT') #>> '{}', 'CHEGIRMA_YAXLITLASH', public.soz('CHEGIRMA_YAXLITLASH') #>> '{}'),
    'fanlar', (select jsonb_agg(jsonb_build_object('fan', nom, 'harf', id_harf, 'sayt', true) order by tartib) from public.fanlar where faol),
    'filiallar', (select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'faol', faol) order by id) from public.filiallar));
end $$;

create or replace function public.sayt_sozSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); k text; v text;
begin
  perform public.sayt_admin(c);
  for k, v in select key, value from jsonb_each_text(coalesce(p -> 'soz', '{}')) loop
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
      when 'MARKAZ_NOMI', 'MARKAZ_TELEFON' then update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      else perform public.xato('Bu sozlamani o''zgartirib bo''lmaydi: ' || k);
    end case;
  end loop;
  return '{}';
end $$;

create or replace function public.sayt_jurnalLog(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('qatorlar', coalesce((select jsonb_agg(jsonb_build_array(j.vaqt, coalesce(x.login, '—'), j.jadval || ' · ' || j.amal,
            left(coalesce(case when j.amal = 'UPDATE' then (select string_agg(n.key || ': ' || coalesce(e.value::text, '—') || ' → ' || coalesce(n.value::text, '—'), '; ')
                                                             from jsonb_each(j.yangi) n left join jsonb_each(j.eski) e on e.key = n.key where n.value is distinct from e.value)
                               else coalesce(j.yangi, j.eski)::text end, ''), 400)) order by j.id desc)
          from (select * from public.amallar_jurnali where jadval not in ('mini_kirish_xato') order by id desc limit least(coalesce((p ->> 'soni')::int, 300), 1000)) j
          left join public.xodimlar x on x.id = j.xodim_id), '[]'));
end $$;

create or replace function public.sayt_sorovlar(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin perform public.sayt_admin(c); return public.sorovlar_royxati(); end $$;

create or replace function public.sayt_sorovHal(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return public.sorov_hal_((c ->> 'xodim')::uuid, p ->> 'turi', (p ->> 'id')::int, (p ->> 'ha')::boolean,
                          coalesce(nullif(p ->> 'oquvchi', '')::int, (select oquvchi_id from public.yozilishlar where kod = p ->> 'oquvchiKod')));
end $$;

create or replace function public.sayt_bildirishnomalar(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  if coalesce((p ->> 'oqildi')::boolean, false) then update public.bildirishnomalar set oqildi = true where not oqildi; end if;
  return jsonb_build_object('royxat', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'turi', turi, 'sarlavha', sarlavha, 'matn', coalesce(matn, ''), 'havola', coalesce(havola, ''),
           'oqildi', oqildi, 'vaqt', vaqt) order by id desc) from (select * from public.bildirishnomalar order by id desc limit 50) b), '[]'));
end $$;

create or replace function public.sayt_yangila(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  perform public.hamma_darslar();
  return jsonb_build_object('hisoblandi', public.hammasini_hisobla());
end $$;

grant execute on function public.sayt_oquvchiSaqla(jsonb), public.sayt_moliyaSaqla(jsonb), public.sayt_guruhSaqla(jsonb), public.sayt_testlar(jsonb),
  public.sayt_testQosh(jsonb), public.sayt_tolovlar(jsonb), public.sayt_tolovQosh(jsonb), public.sayt_tolovBekor(jsonb), public.sayt_statistika(jsonb),
  public.sayt_reestr(jsonb), public.sayt_oqituvchilar(jsonb), public.sayt_oqituvchiSaqla(jsonb), public.sayt_oylikBer(jsonb), public.sayt_oyligim(jsonb),
  public.sayt_foydalanuvchilar(jsonb), public.sayt_foySaqla(jsonb), public.sayt_parolOzgartir(jsonb), public.sayt_sozlamalar(jsonb), public.sayt_sozSaqla(jsonb),
  public.sayt_jurnalLog(jsonb), public.sayt_sorovlar(jsonb), public.sayt_sorovHal(jsonb), public.sayt_bildirishnomalar(jsonb), public.sayt_yangila(jsonb) to authenticated;
