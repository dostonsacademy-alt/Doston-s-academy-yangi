-- =====================================================================
--  DOSTON ACADEMY — BAZA, 4-qism: Telegram Mini App (serversiz)
--  • Mini App har so'rovda Telegram imzosini (initData) yuboradi — baza uni bot tokeni bilan tekshiradi.
--    Bot tokeni Supabase Vault'da: nomi "telegram_bot_token" (siz o'zingiz qo'yasiz).
--  • Ro'yxatdan o'tish: telefon (Telegram tasdiqlagan) → xodim / ota-ona topiladi → superadmin tasdiqlaydi.
--  • Xodim login + parolini bilsa — darhol ulanadi.
--  • Xabarlar navbat orqali: navbat_yubor() har daqiqada (pg_cron) Telegram'ga yuboradi (pg_net).
-- =====================================================================

create table public.tg_foydalanuvchilar (
  telegram_id   bigint primary key,
  ism           text,
  username      text,
  telefon       text,                         -- Telegram tasdiqlagan raqam (998901234567)
  telefon_vaqt  timestamptz,
  yaratilgan    timestamptz not null default now(),
  oxirgi        timestamptz
);

-- Xodim (o'qituvchi / admin) Telegram'ini ulash so'rovi
create table public.xodim_ulanish (
  id           serial primary key,
  telegram_id  bigint not null references public.tg_foydalanuvchilar (telegram_id),
  xodim_id     uuid   not null references public.xodimlar (id),
  holat        text   not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'tasdiqlangan', 'rad')),
  sorov_vaqt   timestamptz not null default now(),
  tasdiqladi   uuid references public.xodimlar (id),
  tasdiq_vaqt  timestamptz,
  unique (telegram_id, xodim_id)
);

-- Raqam bo'yicha topilmagan ota-ona yozgan so'rov ("farzandim: ...")
create table public.ota_ona_matn_sorov (
  id           serial primary key,
  ota_ona_id   uuid not null references public.ota_onalar (id),
  matn         text not null,
  holat        text not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'hal_qilindi', 'rad')),
  vaqt         timestamptz not null default now(),
  hal_qildi    uuid references public.xodimlar (id)
);

alter table public.xabar_navbat add column so_rov_id bigint;   -- pg_net so'rov raqami

do $$
declare t text;
begin
  foreach t in array array['tg_foydalanuvchilar', 'xodim_ulanish', 'ota_ona_matn_sorov'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy superadmin_oqish on public.%I for select to authenticated using (public.men_superadmin())', t);
  end loop;
end $$;
create trigger jurnal after insert or update on public.xodim_ulanish for each row execute function public.jurnal_trigger('id');
create trigger jurnal after insert or update on public.ota_ona_matn_sorov for each row execute function public.jurnal_trigger('id');

-- ---------------------------------------------------------------- Yordamchilar
-- Telefon: faqat raqamlar, 9 xonali bo'lsa 998 qo'shiladi
create or replace function public.tel_norm(t text) returns text language sql immutable as $$
  select case when length(d) = 9 then '998' || d when length(d) >= 10 then d end
    from (select regexp_replace(coalesce(t, ''), '\D', '', 'g') d) x
$$;

create or replace function public.url_decode(s text) returns text language plpgsql immutable as $$
declare r bytea := ''::bytea; i int := 1; n int := length(s); c text;
begin
  while i <= n loop
    c := substr(s, i, 1);
    if c = '%' and i + 2 <= n then r := r || decode(substr(s, i + 1, 2), 'hex'); i := i + 3;
    elsif c = '+' then r := r || convert_to(' ', 'UTF8'); i := i + 1;
    else r := r || convert_to(c, 'UTF8'); i := i + 1; end if;
  end loop;
  return convert_from(r, 'UTF8');
end $$;

create or replace function public.tg_bot_token() returns text
language sql stable security definer set search_path = public as $$
  select decrypted_secret from vault.decrypted_secrets where name = 'telegram_bot_token' limit 1
$$;
revoke execute on function public.tg_bot_token() from public, anon, authenticated;

-- Telegram imzosini tekshiradi (Mini App initData yoki requestContact javobi). Maydonlarni jsonb qilib qaytaradi.
create or replace function public.tg_imzo(p_data text, p_max_soat int default 24) returns jsonb
language plpgsql stable security definer set search_path = public, extensions as $$
declare
  token text := public.tg_bot_token(); kalit bytea; maydon jsonb := '{}'::jsonb; juft text; k text; v text; xesh text;
  chek1 text; chek2 text; ad bigint;
begin
  if token is null then perform public.xato('Bot hali sozlanmagan (Vault: telegram_bot_token)'); end if;
  if coalesce(p_data, '') = '' then perform public.xato('Telegram ma''lumoti yo''q — sahifani Telegram ichida oching'); end if;
  foreach juft in array string_to_array(p_data, '&') loop
    k := public.url_decode(split_part(juft, '=', 1));
    v := public.url_decode(substr(juft, length(split_part(juft, '=', 1)) + 2));
    if k = 'hash' then xesh := v; else maydon := maydon || jsonb_build_object(k, v); end if;
  end loop;
  kalit := extensions.hmac(convert_to(token, 'UTF8'), convert_to('WebAppData', 'UTF8'), 'sha256');
  select string_agg(key || '=' || value, E'\n' order by key collate "C") into chek1 from jsonb_each_text(maydon);
  select string_agg(key || '=' || value, E'\n' order by key collate "C") into chek2 from jsonb_each_text(maydon) where key <> 'signature';
  if xesh is null or (encode(extensions.hmac(convert_to(chek1, 'UTF8'), kalit, 'sha256'), 'hex') <> xesh
                      and encode(extensions.hmac(convert_to(coalesce(chek2, ''), 'UTF8'), kalit, 'sha256'), 'hex') <> xesh) then
    perform public.xato('Telegram imzosi noto''g''ri');
  end if;
  ad := (maydon ->> 'auth_date')::bigint;
  if ad is null or extract(epoch from now()) - ad > p_max_soat * 3600 then
    perform public.xato('Telegram sessiyasi eskirgan — Mini App''ni qayta oching');
  end if;
  return maydon;
end $$;
revoke execute on function public.tg_imzo(text, int) from public, anon, authenticated;

-- Mini App foydalanuvchisi: imzoni tekshirib, telegram foydalanuvchisini qaytaradi (va yozib qo'yadi)
create or replace function public.tg_foyd(p_init text) returns public.tg_foydalanuvchilar
language plpgsql security definer set search_path = public as $$
declare d jsonb := public.tg_imzo(p_init); u jsonb; r public.tg_foydalanuvchilar;
begin
  u := (d ->> 'user')::jsonb;
  if u is null or u ->> 'id' is null then perform public.xato('Telegram foydalanuvchisi aniqlanmadi'); end if;
  insert into public.tg_foydalanuvchilar as t (telegram_id, ism, username, oxirgi)
  values ((u ->> 'id')::bigint, trim(coalesce(u ->> 'first_name', '') || ' ' || coalesce(u ->> 'last_name', '')), u ->> 'username', now())
  on conflict (telegram_id) do update set ism = excluded.ism, username = excluded.username, oxirgi = now()
  returning * into r;
  return r;
end $$;
revoke execute on function public.tg_foyd(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- Xabarlar navbati
create or replace function public.xabar_qosh(p_chat bigint, p_matn text, p_turi text default 'xabar') returns void
language sql security definer set search_path = public as $$
  insert into public.xabar_navbat (chat_id, turi, matn) select p_chat, p_turi, p_matn where p_chat is not null and coalesce(p_matn, '') <> ''
$$;
revoke execute on function public.xabar_qosh(bigint, text, text) from public, anon, authenticated;

-- Barcha superadminlarga (Telegram ulangan bo'lsa) + saytdagi qo'ng'iroqchaga
create or replace function public.superadminga(p_turi text, p_sarlavha text, p_matn text, p_havola text default null, p_manba text default null) returns void
language plpgsql security definer set search_path = public as $$
declare s bigint;
begin
  insert into public.bildirishnomalar (kimga, turi, sarlavha, matn, havola, manba_id) values (null, p_turi, p_sarlavha, p_matn, p_havola, p_manba);
  for s in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and telegram_id is not null loop
    perform public.xabar_qosh(s, '🔔 ' || p_sarlavha || coalesce(E'\n' || p_matn, ''), p_turi);
  end loop;
end $$;
revoke execute on function public.superadminga(text, text, text, text, text) from public, anon, authenticated;

-- Navbatdagi xabarlarni Telegram'ga yuborish (pg_cron har daqiqada). pg_net — Supabase'da.
create or replace function public.navbat_yubor(p_soni int default 25) returns int
language plpgsql security definer set search_path = public as $$
declare token text := public.tg_bot_token(); x public.xabar_navbat; n int := 0; rid bigint;
begin
  if token is null then return 0; end if;
  for x in select * from public.xabar_navbat where holat = 'kutilmoqda' and urinish < 5 order by id limit p_soni for update skip locked loop
    begin
      select net.http_post(
        url := 'https://api.telegram.org/bot' || token || '/sendMessage',
        body := jsonb_build_object('chat_id', x.chat_id, 'text', x.matn, 'disable_web_page_preview', true),
        headers := '{"Content-Type": "application/json"}'::jsonb) into rid;
      update public.xabar_navbat set holat = 'yuborildi', yuborilgan = now(), urinish = urinish + 1, so_rov_id = rid where id = x.id;
      n := n + 1;
    exception when others then
      update public.xabar_navbat set urinish = urinish + 1, xato = sqlerrm where id = x.id;
    end;
  end loop;
  return n;
end $$;
revoke execute on function public.navbat_yubor(int) from public, anon, authenticated;

-- =====================================================================
--  MINI APP: kirish, ro'yxatdan o'tish
-- =====================================================================
-- Kim kirdi va qaysi rollar ochiq
create or replace function public.mini_men(p_init text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; oo public.ota_onalar;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  select * into oo from public.ota_onalar where telegram_id = t.telegram_id and faol;
  return jsonb_build_object(
    'tg', jsonb_build_object('id', t.telegram_id, 'ism', t.ism, 'telefon', t.telefon),
    'xodim', case when x.id is not null then jsonb_build_object('id', x.id, 'ism', x.ism, 'rol', x.rol) end,
    'farzandlar', coalesce((select jsonb_agg(jsonb_build_object('oquvchi_id', o.id, 'fish', o.fish, 'holat', f.holat) order by o.fish)
                              from public.ota_ona_farzand f join public.oquvchilar o on o.id = f.oquvchi_id
                             where f.ota_ona_id = oo.id and f.holat <> 'rad'), '[]'::jsonb),
    'kutilmoqda', (select count(*) from public.xodim_ulanish where telegram_id = t.telegram_id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_farzand where ota_ona_id = oo.id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_matn_sorov where ota_ona_id = oo.id and holat = 'kutilmoqda'),
    'telefon_kerak', t.telefon is null);
end $$;

-- Telefon yuborildi (Telegram requestContact javobi, imzolangan): xodim / farzandlar qidiriladi, so'rovlar yaratiladi
create or replace function public.mini_telefon(p_init text, p_kontakt text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  t public.tg_foydalanuvchilar := public.tg_foyd(p_init); k jsonb; c jsonb; tel text; x record; o record; oo uuid; topildi int := 0;
begin
  k := public.tg_imzo(p_kontakt, 1);
  c := (k ->> 'contact')::jsonb;
  if c is null or (c ->> 'user_id')::bigint is distinct from t.telegram_id then perform public.xato('Faqat o''zingizning raqamingizni yuboring'); end if;
  tel := public.tel_norm(c ->> 'phone_number');
  if tel is null then perform public.xato('Telefon raqami noto''g''ri'); end if;
  update public.tg_foydalanuvchilar set telefon = tel, telefon_vaqt = now() where telegram_id = t.telegram_id;

  -- xodim
  for x in select * from public.xodimlar where public.tel_norm(telefon) = tel and faol and ochirilgan_vaqt is null
                                         and telegram_id is distinct from t.telegram_id loop
    insert into public.xodim_ulanish (telegram_id, xodim_id) values (t.telegram_id, x.id) on conflict (telegram_id, xodim_id) do nothing;
    if found then
      perform public.superadminga('xodim_sorov', format('%s (%s) Mini App''ga ulanmoqchi', x.ism, case x.rol when 'oqituvchi' then 'o''qituvchi' else x.rol end),
                                  format('Telegram: %s, tel: +%s', coalesce(t.ism, '—'), tel), '#/sorovlar', x.id::text);
    end if;
    topildi := topildi + 1;
  end loop;

  -- ota-ona
  if exists (select 1 from public.oquvchilar where ochirilgan_vaqt is null and (public.tel_norm(ota_ona_tel) = tel or public.tel_norm(qoshimcha_tel) = tel)) then
    insert into public.ota_onalar (telegram_id, telefon, ism) values (t.telegram_id, tel, t.ism)
    on conflict (telegram_id) do update set telefon = excluded.telefon returning id into oo;
    for o in select oq.id, oq.fish,
                    (select string_agg(fn.nom || coalesce(', ' || g.nom, ''), '; ')
                       from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                       left join public.azolik a on a.yozilish_id = y.id and a.tugash is null left join public.guruhlar g on g.id = a.guruh_id
                      where y.oquvchi_id = oq.id and y.holat = 'Faol') guruh
               from public.oquvchilar oq
              where oq.ochirilgan_vaqt is null and (public.tel_norm(oq.ota_ona_tel) = tel or public.tel_norm(oq.qoshimcha_tel) = tel) loop
      insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, usul) values (oo, o.id, 'telefon') on conflict (ota_ona_id, oquvchi_id) do nothing;
      if found then
        perform public.superadminga('ota_ona_sorov', format('%s ning ota-onasi ulanmoqchi', o.fish),
                                    format('%s · Telegram: %s, tel: +%s', coalesce(o.guruh, '—'), coalesce(t.ism, '—'), tel), '#/sorovlar', o.id::text);
      end if;
      topildi := topildi + 1;
    end loop;
  end if;
  return public.mini_men(p_init) || jsonb_build_object('topildi', topildi);
end $$;

-- Raqam bo'yicha topilmadi — ota-ona farzandining ismini yozadi
create or replace function public.mini_farzand_yoz(p_init text, p_matn text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); oo uuid;
begin
  if t.telefon is null then perform public.xato('Avval telefon raqamingizni yuboring'); end if;
  if length(trim(coalesce(p_matn, ''))) < 3 then perform public.xato('Farzandingizning familiyasi va ismini yozing'); end if;
  if (select count(*) from public.ota_ona_matn_sorov s join public.ota_onalar a on a.id = s.ota_ona_id
       where a.telegram_id = t.telegram_id and s.vaqt > now() - interval '1 day') >= 5 then
    perform public.xato('Bir kunda ko''pi bilan 5 ta so''rov');
  end if;
  insert into public.ota_onalar (telegram_id, telefon, ism) values (t.telegram_id, t.telefon, t.ism)
  on conflict (telegram_id) do update set telefon = excluded.telefon returning id into oo;
  insert into public.ota_ona_matn_sorov (ota_ona_id, matn) values (oo, left(trim(p_matn), 200));
  perform public.superadminga('ota_ona_matn', 'Ota-ona farzandini qidiryapti', format('"%s" · Telegram: %s, tel: +%s', left(trim(p_matn), 200), coalesce(t.ism, '—'), t.telefon), '#/sorovlar');
  return public.mini_men(p_init);
end $$;

-- Xodim login + parol bilan darhol ulanadi (birinchi superadmin ham shunday)
create or replace function public.mini_xodim_kirish(p_init text, p_login text, p_parol text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; pw text; xs int;
begin
  select count(*) into xs from public.amallar_jurnali where jadval = 'mini_kirish_xato' and yozuv_id = t.telegram_id::text and vaqt > now() - interval '15 minutes';
  if xs >= 5 then perform public.xato('Ko''p marta noto''g''ri kiritildi. 15 daqiqadan keyin urinib ko''ring.'); end if;
  select * into x from public.xodimlar where login = lower(trim(p_login)) and faol and ochirilgan_vaqt is null;
  select encrypted_password into pw from auth.users where id = x.auth_id;
  if x.id is null or pw is null or extensions.crypt(p_parol, pw) <> pw then
    -- xato qaytariladi (exception emas), shunda urinish yozuvi saqlanib qoladi
    insert into public.amallar_jurnali (jadval, amal, yozuv_id) values ('mini_kirish_xato', 'xato', t.telegram_id::text);
    return jsonb_build_object('xato', 'Login yoki parol noto''g''ri');
  end if;
  if exists (select 1 from public.xodimlar where telegram_id = t.telegram_id and id <> x.id) then
    perform public.xato('Bu Telegram boshqa xodimga ulangan');
  end if;
  update public.xodimlar set telegram_id = t.telegram_id where id = x.id;
  update public.xodim_ulanish set holat = 'tasdiqlangan', tasdiq_vaqt = now(), tasdiqladi = x.id where telegram_id = t.telegram_id and xodim_id = x.id and holat = 'kutilmoqda';
  return public.mini_men(p_init);
end $$;

-- =====================================================================
--  SO'ROVLARNI TASDIQLASH (superadmin: saytda yoki Mini App'da)
-- =====================================================================
create or replace function public.sorovlar_royxati() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'xodim', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'xodim', x.ism, 'rol', x.rol, 'tg_ism', t.ism, 'telefon', t.telefon, 'vaqt', s.sorov_vaqt) order by s.id)
               from public.xodim_ulanish s join public.xodimlar x on x.id = s.xodim_id join public.tg_foydalanuvchilar t on t.telegram_id = s.telegram_id
              where s.holat = 'kutilmoqda'), '[]'::jsonb),
    'ota_ona', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'oquvchi_id', o.id, 'fish', o.fish, 'ota_ona_tel', o.ota_ona_tel, 'tg_ism', a.ism, 'telefon', a.telefon, 'vaqt', f.sorov_vaqt,
                 'guruh', (select string_agg(fn.nom || coalesce(', ' || g.nom, ''), '; ') from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                            left join public.azolik az on az.yozilish_id = y.id and az.tugash is null left join public.guruhlar g on g.id = az.guruh_id
                           where y.oquvchi_id = o.id and y.holat = 'Faol')) order by f.id)
               from public.ota_ona_farzand f join public.oquvchilar o on o.id = f.oquvchi_id join public.ota_onalar a on a.id = f.ota_ona_id
              where f.holat = 'kutilmoqda'), '[]'::jsonb),
    'matn', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'matn', s.matn, 'tg_ism', a.ism, 'telefon', a.telefon, 'vaqt', s.vaqt) order by s.id)
               from public.ota_ona_matn_sorov s join public.ota_onalar a on a.id = s.ota_ona_id where s.holat = 'kutilmoqda'), '[]'::jsonb))
$$;
revoke execute on function public.sorovlar_royxati() from public, anon, authenticated;

-- p_turi: 'xodim' | 'ota_ona' | 'matn' (matn uchun p_oquvchi — qaysi o'quvchiga bog'lash)
create or replace function public.sorov_hal_(p_kim uuid, p_turi text, p_id int, p_ha boolean, p_oquvchi int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s record; tg bigint; nom text;
begin
  if p_turi = 'xodim' then
    select * into s from public.xodim_ulanish where id = p_id and holat = 'kutilmoqda' for update;
    if s.id is null then perform public.xato('So''rov topilmadi yoki allaqachon hal qilingan'); end if;
    update public.xodim_ulanish set holat = case when p_ha then 'tasdiqlangan' else 'rad' end, tasdiqladi = p_kim, tasdiq_vaqt = now() where id = p_id;
    if p_ha then
      update public.xodimlar set telegram_id = null where telegram_id = s.telegram_id and id <> s.xodim_id;
      update public.xodimlar set telegram_id = s.telegram_id where id = s.xodim_id;
    end if;
    perform public.xabar_qosh(s.telegram_id, case when p_ha then '✅ Siz tasdiqlandingiz. Mini App''ni qayta oching — xodim bo''limi ochildi.' else '❌ Ulanish so''rovingiz rad etildi.' end, 'sorov_javob');
  elsif p_turi = 'ota_ona' then
    select f.*, a.telegram_id tg, o.fish into s from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id join public.oquvchilar o on o.id = f.oquvchi_id
     where f.id = p_id and f.holat = 'kutilmoqda' for update of f;
    if s.id is null then perform public.xato('So''rov topilmadi yoki allaqachon hal qilingan'); end if;
    update public.ota_ona_farzand set holat = case when p_ha then 'tasdiqlangan' else 'rad' end, tasdiqladi = p_kim, tasdiq_vaqt = now() where id = p_id;
    perform public.xabar_qosh(s.tg, case when p_ha then format('✅ Tasdiqlandi: %s. Endi Mini App''da farzandingiz ma''lumotlarini ko''rasiz.', s.fish) else format('❌ %s bo''yicha so''rov rad etildi. Savol bo''lsa markazga murojaat qiling.', s.fish) end, 'sorov_javob');
  elsif p_turi = 'matn' then
    select m.*, a.telegram_id tg into s from public.ota_ona_matn_sorov m join public.ota_onalar a on a.id = m.ota_ona_id where m.id = p_id and m.holat = 'kutilmoqda' for update of m;
    if s.id is null then perform public.xato('So''rov topilmadi yoki allaqachon hal qilingan'); end if;
    if p_ha and p_oquvchi is null then perform public.xato('Qaysi o''quvchiga bog''lashni tanlang'); end if;
    update public.ota_ona_matn_sorov set holat = case when p_ha then 'hal_qilindi' else 'rad' end, hal_qildi = p_kim where id = p_id;
    if p_ha then
      insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat, usul, tasdiqladi, tasdiq_vaqt) values (s.ota_ona_id, p_oquvchi, 'tasdiqlangan', 'ism', p_kim, now())
      on conflict (ota_ona_id, oquvchi_id) do update set holat = 'tasdiqlangan', tasdiqladi = p_kim, tasdiq_vaqt = now();
      select fish into nom from public.oquvchilar where id = p_oquvchi;
    end if;
    perform public.xabar_qosh(s.tg, case when p_ha then format('✅ Tasdiqlandi: %s. Endi Mini App''da farzandingiz ma''lumotlarini ko''rasiz.', nom) else '❌ So''rovingiz bo''yicha o''quvchi topilmadi. Markazga murojaat qiling.' end, 'sorov_javob');
  else perform public.xato('Noma''lum so''rov turi');
  end if;
  update public.bildirishnomalar set oqildi = true where not oqildi and turi in ('xodim_sorov', 'ota_ona_sorov', 'ota_ona_matn')
     and not exists (select 1 from public.xodim_ulanish where holat = 'kutilmoqda') and not exists (select 1 from public.ota_ona_farzand where holat = 'kutilmoqda')
     and not exists (select 1 from public.ota_ona_matn_sorov where holat = 'kutilmoqda');
  return public.sorovlar_royxati();
end $$;
revoke execute on function public.sorov_hal_(uuid, text, int, boolean, int) from public, anon, authenticated;

-- Saytdan (Supabase Auth + PIN)
create or replace function public.sorovlar() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.men_superadmin() then perform public.xato('Faqat superadmin'); end if;
  return public.sorovlar_royxati();
end $$;
create or replace function public.sorov_hal(p_turi text, p_id int, p_ha boolean, p_oquvchi int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.men_superadmin() then perform public.xato('Faqat superadmin'); end if;
  return public.sorov_hal_(public.joriy_xodim_id(), p_turi, p_id, p_ha, p_oquvchi);
end $$;

-- Mini App'dan (superadmin Telegram'i ulangan bo'lsa)
create or replace function public.mini_xodim_(p_init text, p_rol text default null) returns public.xodimlar
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato('Siz xodim sifatida ulanmagansiz'); end if;
  if p_rol is not null and x.rol <> p_rol then perform public.xato('Bu bo''lim siz uchun emas'); end if;
  return x;
end $$;
revoke execute on function public.mini_xodim_(text, text) from public, anon, authenticated;

create or replace function public.mini_sorovlar(p_init text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin perform public.mini_xodim_(p_init, 'superadmin'); return public.sorovlar_royxati(); end $$;
create or replace function public.mini_sorov_hal(p_init text, p_turi text, p_id int, p_ha boolean, p_oquvchi int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x public.xodimlar := public.mini_xodim_(p_init, 'superadmin');
begin return public.sorov_hal_(x.id, p_turi, p_id, p_ha, p_oquvchi); end $$;

-- Ruxsatlar: Mini App (anon kalit) faqat mini_* funksiyalarni chaqiradi — ular imzoni o'zi tekshiradi
grant execute on function public.mini_men(text), public.mini_telefon(text, text), public.mini_farzand_yoz(text, text),
  public.mini_xodim_kirish(text, text, text), public.mini_sorovlar(text), public.mini_sorov_hal(text, text, int, boolean, int) to anon, authenticated;
grant execute on function public.sorovlar(), public.sorov_hal(text, int, boolean, int) to authenticated;
