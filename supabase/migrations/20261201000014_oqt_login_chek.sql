-- =====================================================================
--  DOSTON ACADEMY — BAZA, 14-qism
--  1) Alohida o'qituvchi logini: admin (masalan Doston) o'zi ham dars beradi — xodimlar → yangi xodim → O'qituvchi → Doston.
--     Yangi login asl xodimning guruhlariga bog'lanadi (oqt_uchun), faqat o'qituvchi huquqi bilan. Oylik / ulush — asl xodimniki.
--  2) To'lov cheki ota-onaga har doim boradi (o'chirib bo'lmaydi), qaysi oy uchunligi bilan.
-- =====================================================================
alter table public.xodimlar add column if not exists oqt_uchun uuid references public.xodimlar (id);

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
    select * into o from public.xodimlar where ism = s and faol and ochirilgan_vaqt is null order by (rol = 'oqituvchi') desc limit 1;
    if o.id is null then perform public.xato_kod('Bunday o''qituvchi yo''q: ' || s, 'RUXSAT'); end if;
    return jsonb_build_object('xodim', x.id, 'admin', false, 'kassir', false, 'oqt', o.id, 'oqt_ism', o.ism, 'sifatida', o.ism, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
  end if;
  return jsonb_build_object('xodim', x.id, 'admin', x.rol = 'superadmin', 'kassir', false, 'oqt', case when x.rol = 'superadmin' then null else x.id end,
                            'oqt_ism', x.ism, 'sifatida', null, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
end $$;
revoke execute on function public.sayt_ctx(jsonb) from public, anon, authenticated;

create or replace function public.sayt_foySaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; v_login text := lower(trim(coalesce(p ->> 'login', ''))); v_parol text := coalesce(p ->> 'parol', '');
  v_rol text := case p ->> 'rol' when 'admin' then 'superadmin' when 'kassir' then 'kassir' else 'oqituvchi' end; v_faol boolean := coalesce((p ->> 'faol')::boolean, true);
begin
  perform public.sayt_admin(c);
  if v_login !~ '^[a-z0-9._-]{3,30}$' then perform public.xato('Login: 3–30 ta lotin harf / raqam'); end if;
  if coalesce((p ->> 'yangi')::boolean, false) then
    if v_rol = 'oqituvchi' then select * into x from public.xodimlar where ism = p ->> 'oqituvchi' and ochirilgan_vaqt is null limit 1; end if;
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
  end if;
  if length(v_parol) > 0 then update public.xodimlar set auth_id = public.auth_foydalanuvchi(x.login, v_parol, x.auth_id) where id = x.id; end if;
  if coalesce((p ->> 'pinTozala')::boolean, false) then update public.xodimlar set pin_xesh = null where id = x.id; end if;
  if not v_faol and x.auth_id is not null then delete from auth.sessions where user_id = x.auth_id; end if;
  return '{}';
end $$;

create or replace function public.sayt_tolovQosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_usul text := coalesce(nullif(p ->> 'usul', ''), 'Naqd'); s bigint := round(nullif(p ->> 'summa', '')::numeric);
  tid bigint; b public.balans; oo record; v_fish text; kassir boolean := coalesce((c ->> 'kassir')::boolean, false); v_sana date;
begin
  perform public.sayt_kassa(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if v_usul not in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar') then perform public.xato('To''lov usuli noto''g''ri'); end if;
  if kassir and v_usul in ('Davlat', 'Zarar') then perform public.xato_kod('«' || v_usul || '» ni faqat admin yozadi', 'RUXSAT'); end if;
  v_sana := case when kassir then public.bugun() else coalesce(nullif(p ->> 'sana', '')::date, public.bugun()) end;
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
end $$;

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
            from public.xodimlar x where x.faol and x.ochirilgan_vaqt is null and x.oqt_uchun is null
              and (x.rol = 'oqituvchi' or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id))), '[]'),
    'oyliklar', coalesce((select jsonb_agg(jsonb_build_object('q', o.id, 'sana', o.sana, 'ism', x.ism, 'oy', public.oy_matn(o.oy), 'summa', o.summa, 'izoh', coalesce(o.izoh, ''),
              'xabar', coalesce(o.xabar_holati, '')) order by o.sana desc, o.id desc) from public.oyliklar o join public.xodimlar x on x.id = o.oqituvchi_id where not o.bekor), '[]'));
end $$;
