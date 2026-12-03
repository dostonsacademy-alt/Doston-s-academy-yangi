-- =====================================================================
--  DOSTON ACADEMY — 48-qism: admin o'zi ham o'qituvchi — alohida o'qituvchi logini bog'lanishi
--   • Xodimlar → login tahriri: rol «O'qituvchi» va «O'qituvchi (guruhlardagi ism)» da admin ismi tanlansa,
--     login o'sha admin guruhlariga bog'lanadi (oqt_uchun): kirganda faqat shu guruhlar, faqat o'qituvchi huquqi.
--     Oylik / ulush / tarix — asl xodimniki (hech narsa ko'chirilmaydi). Ismi «<ism> (o'qituvchi)» bo'ladi.
--     O'z ismi tanlansa yoki rol o'zgarsa — bog'lanish olinadi.
--   • Ism bo'yicha qidiruvlar (admin «o'qituvchi sifatida» ko'rinishi, guruh o'qituvchisi) bog'langan loginni olmaydi.
--   • Xodimlar ro'yxatida bog'langan login ko'rinadi.
-- =====================================================================

create or replace function public.sayt_ctx(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare x public.xodimlar; o public.xodimlar; s text := nullif(trim(coalesce(p ->> 'sifatida', '')), ''); tg text := nullif(current_setting('app.tg_xodim', true), '');
begin
  if auth.uid() is null and tg is not null then
    select * into x from public.xodimlar where id = tg::uuid and faol and ochirilgan_vaqt is null;
    if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  else
    select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
    if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
    if x.pin_xesh is null then perform public.xato_kod('Avval PIN kod o''rnating', 'PIN_ORNAT'); end if;
    if not public.pin_ok() then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  end if;
  if x.oqt_uchun is not null then
    -- alohida o'qituvchi logini (masalan admin o'zi ham o'qituvchi): asl xodimning guruhlari, faqat o'qituvchi huquqi
    select * into o from public.xodimlar where id = x.oqt_uchun and faol and ochirilgan_vaqt is null;
    if o.id is null then perform public.xato_kod('Bog''langan o''qituvchi topilmadi', 'KIRISH'); end if;
    return jsonb_build_object('xodim', x.id, 'admin', false, 'kassir', false, 'oqt', o.id, 'oqt_ism', o.ism, 'sifatida', null,
                              'rol', 'oqituvchi', 'login', x.login, 'ism', o.ism);
  end if;
  if x.rol = 'kassir' then
    -- guruhi yo'q (oqt — mavjud bo'lmagan id): o'qituvchi sahifalari bo'sh qaytadi
    return jsonb_build_object('xodim', x.id, 'admin', false, 'kassir', true, 'oqt', '00000000-0000-0000-0000-000000000000', 'oqt_ism', x.ism,
                              'sifatida', null, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
  end if;
  if x.rol = 'superadmin' and s is not null then
    select * into o from public.xodimlar where ism = s and faol and ochirilgan_vaqt is null and oqt_uchun is null order by (rol = 'oqituvchi') desc limit 1;
    if o.id is null then perform public.xato_kod('Bunday o''qituvchi yo''q: ' || s, 'RUXSAT'); end if;
    return jsonb_build_object('xodim', x.id, 'admin', false, 'kassir', false, 'oqt', o.id, 'oqt_ism', o.ism, 'sifatida', o.ism, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
  end if;
  return jsonb_build_object('xodim', x.id, 'admin', x.rol = 'superadmin', 'kassir', false, 'oqt', case when x.rol = 'superadmin' then null else x.id end,
                            'oqt_ism', x.ism, 'sifatida', null, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
end $$;


create or replace function public.sayt_guruhsaqla(p jsonb) returns jsonb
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
    select id into v_oqt from public.xodimlar where ism = trim(p ->> 'oqt') and faol and oqt_uchun is null order by (rol = 'oqituvchi') desc limit 1;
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


create or replace function public.sayt_foysaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; b public.xodimlar; v_login text := lower(trim(coalesce(p ->> 'login', ''))); v_parol text := coalesce(p ->> 'parol', '');
  v_rol text := case p ->> 'rol' when 'admin' then 'superadmin' when 'kassir' then 'kassir' else 'oqituvchi' end; v_faol boolean := coalesce((p ->> 'faol')::boolean, true);
begin
  perform public.sayt_admin(c);
  if v_login !~ '^[a-z0-9._-]{3,30}$' then perform public.xato('Login: 3–30 ta lotin harf / raqam'); end if;
  if coalesce((p ->> 'yangi')::boolean, false) then
    if v_rol = 'oqituvchi' then select * into x from public.xodimlar where ism = p ->> 'oqituvchi' and ochirilgan_vaqt is null order by (oqt_uchun is null) desc, (auth_id is not null) desc limit 1; end if;
    if x.id is not null and x.auth_id is not null then
      -- bu odamda login bor (masalan admin) — alohida o'qituvchi logini ochiladi, o'sha guruhlarga bog'lanadi
      if x.oqt_uchun is not null then perform public.xato('Bu allaqachon o''qituvchi logini: ' || x.login); end if;
      if exists (select 1 from public.xodimlar where oqt_uchun = x.id and faol and ochirilgan_vaqt is null) then
        perform public.xato(x.ism || ' uchun o''qituvchi logini allaqachon bor: ' || (select login from public.xodimlar where oqt_uchun = x.id and faol limit 1));
      end if;
      if exists (select 1 from public.xodimlar where login = v_login) then perform public.xato('Bunday login bor'); end if;
      if length(v_parol) < 6 then perform public.xato('Parol kamida 6 belgi bo''lsin'); end if;
      insert into public.xodimlar (login, ism, rol, oqt_uchun) values (v_login, x.ism || ' (o''qituvchi)', 'oqituvchi', x.id) returning * into x;
      update public.xodimlar set auth_id = public.auth_foydalanuvchi(x.login, v_parol, null) where id = x.id;
      return jsonb_build_object('xabar', 'Alohida o''qituvchi logini ochildi');
    end if;
    if exists (select 1 from public.xodimlar where login = v_login and id is distinct from x.id) then perform public.xato('Bunday login bor'); end if;
    if length(v_parol) < 6 then perform public.xato('Parol kamida 6 belgi bo''lsin'); end if;
    if x.id is null then
      insert into public.xodimlar (login, ism, rol, telefon) values (v_login, coalesce(nullif(trim(p ->> 'ism'), ''), nullif(trim(p ->> 'oqituvchi'), ''), v_login), v_rol,
                                                                     nullif(trim(coalesce(p ->> 'tel', '')), '')) returning * into x;
    else
      update public.xodimlar set login = v_login, rol = v_rol where id = x.id returning * into x;
    end if;
  else
    select * into x from public.xodimlar where login = v_login;
    if x.id is null then perform public.xato('Xodim topilmadi'); end if;
    if x.id = (c ->> 'xodim')::uuid and (v_rol <> 'superadmin' or not v_faol) then perform public.xato('O''zingizni admin rolidan chiqara olmaysiz'); end if;
    update public.xodimlar set rol = v_rol, faol = v_faol, ism = coalesce(nullif(trim(p ->> 'ism'), ''), ism),
           telefon = coalesce(nullif(trim(coalesce(p ->> 'tel', '')), ''), telefon) where id = x.id returning * into x;
    -- 48-qism: o'qituvchi loginini admin (o'zi ham dars beradigan) bilan bog'lash / ajratish.
    --   «O'qituvchi» tanlovida boshqa login egasining ismi tanlansa — shu login o'sha odamning guruhlarini o'qituvchi huquqi bilan ko'radi
    --   (oylik / ulush — asl xodimniki). O'z ismi yoki rol o'zgarsa — bog'lanish olinadi.
    if p ? 'oqituvchi' then
      select * into b from public.xodimlar where ism = nullif(trim(p ->> 'oqituvchi'), '') and id <> x.id and oqt_uchun is null
                                             and rol = 'superadmin' and auth_id is not null and ochirilgan_vaqt is null limit 1;
      if v_rol = 'oqituvchi' and b.id is not null then
        if b.id is distinct from x.oqt_uchun then
          if exists (select 1 from public.xodimlar where oqt_uchun = x.id) then perform public.xato('Bu loginga boshqa o''qituvchi logini bog''langan'); end if;
          if exists (select 1 from public.guruhlar where oqituvchi_id = x.id and holat = 'Faol') then
            perform public.xato(x.login || ' ning o''z guruhlari bor — avval guruhlarni ' || b.ism || ' ga o''tkazing (Guruhlar sahifasi)');
          end if;
          if exists (select 1 from public.xodimlar where oqt_uchun = b.id and id <> x.id and faol and ochirilgan_vaqt is null) then
            perform public.xato(b.ism || ' uchun o''qituvchi logini allaqachon bor: ' || (select login from public.xodimlar where oqt_uchun = b.id and id <> x.id and faol limit 1));
          end if;
          update public.xodimlar set oqt_uchun = b.id, ism = b.ism || ' (o''qituvchi)' where id = x.id returning * into x;
        end if;
      elsif x.oqt_uchun is not null and (v_rol <> 'oqituvchi' or nullif(trim(p ->> 'oqituvchi'), '') is null
                                         or trim(p ->> 'oqituvchi') = x.ism) then
        update public.xodimlar set oqt_uchun = null where id = x.id returning * into x;
      end if;
    elsif v_rol <> 'oqituvchi' and x.oqt_uchun is not null then
      update public.xodimlar set oqt_uchun = null where id = x.id returning * into x;
    end if;
  end if;
  if length(v_parol) > 0 then update public.xodimlar set auth_id = public.auth_foydalanuvchi(x.login, v_parol, x.auth_id) where id = x.id; end if;
  if coalesce((p ->> 'pinTozala')::boolean, false) then update public.xodimlar set pin_xesh = null where id = x.id; end if;
  if not v_faol and x.auth_id is not null then delete from auth.sessions where user_id = x.auth_id; end if;
  return '{}';
end $$;


create or replace function public.sayt_foydalanuvchilar(p jsonb default '{}'::jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object(
    'foy', coalesce((select jsonb_agg(jsonb_build_object('login', x.login, 'ism', x.ism,
              'rol', case x.rol when 'superadmin' then 'admin' when 'kassir' then 'kassir' else 'oqituvchi' end,
              'oqituvchi', coalesce(b.ism, x.ism), 'bogliq', b.login, 'faol', x.faol, 'pin', x.pin_xesh is not null, 'parol', x.auth_id is not null, 'telegram', x.telegram_id is not null,
              'oxirgi', (select last_sign_in_at from auth.users u where u.id = x.auth_id)) order by x.rol desc, x.ism)
            from public.xodimlar x left join public.xodimlar b on b.id = x.oqt_uchun where x.ochirilgan_vaqt is null), '[]'),
    'oqituvchilar', coalesce((select jsonb_agg(ism order by ism) from public.xodimlar where ochirilgan_vaqt is null and oqt_uchun is null), '[]'));
end $$;

revoke execute on function public.sayt_ctx(jsonb) from public, anon, authenticated;
