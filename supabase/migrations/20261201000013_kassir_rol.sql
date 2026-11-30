-- =====================================================================
--  DOSTON ACADEMY — BAZA, 13-qism: Kassir roli, admin-o'qituvchi almashtirgichi
--  • kassir — faqat to'lov qabul qiladi: To'lovlar ro'yxati, o'quvchi qidirish (ism, guruh, qarz), yangi to'lov.
--    Bekor qilish, "Zarar", "Davlat" va o'tgan sanaga yozish — faqat admin.
--    Kassirning guruhi yo'q: o'qituvchi sahifalari unga bo'sh (guruhlar ro'yxati bo'sh) qaytadi.
--  • sayt_men: 'menOqt' — superadminning o'z guruhlari bormi (Admin / O'qituvchi almashtirgichi uchun).
--  • To'lov cheki ota-onaning Mini App'dagi sozlamasiga qaraydi (ota_onalar.obuna ->> 'tolov').
-- =====================================================================
alter table public.xodimlar drop constraint if exists xodimlar_rol_check;
alter table public.xodimlar add constraint xodimlar_rol_check check (rol in ('superadmin', 'admin', 'oqituvchi', 'kassir'));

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

-- Kassa: admin yoki kassir
create or replace function public.sayt_kassa(c jsonb) returns void language plpgsql as $$
begin
  if not ((c ->> 'admin')::boolean or coalesce((c ->> 'kassir')::boolean, false)) then perform public.xato_kod('Bu amal faqat admin yoki kassir uchun', 'RUXSAT'); end if;
end $$;
revoke execute on function public.sayt_kassa(jsonb) from public, anon, authenticated;

create or replace function public.sayt_men(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  return jsonb_build_object(
    'foy', jsonb_build_object('login', c ->> 'login', 'ism', c ->> 'ism',
                              'rol', case c ->> 'rol' when 'superadmin' then 'admin' when 'kassir' then 'kassir' else 'oqituvchi' end, 'oqituvchi', c ->> 'ism'),
    'sifatida', c ->> 'sifatida', 'admin', (c ->> 'admin')::boolean, 'kassir', coalesce((c ->> 'kassir')::boolean, false), 'oqt', c ->> 'oqt_ism',
    -- superadmin o'zi ham o'qituvchimi (o'z guruhlari bor) — Admin / O'qituvchi almashtirgichi
    'menOqt', c ->> 'rol' = 'superadmin' and exists (select 1 from public.guruhlar g where g.oqituvchi_id = (c ->> 'xodim')::uuid and g.holat = 'Faol'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'oqituvchilar', case when c ->> 'rol' = 'superadmin' then
        coalesce((select jsonb_agg(ism order by ism) from (select distinct x.ism from public.xodimlar x join public.guruhlar g on g.oqituvchi_id = x.id where x.faol) z), '[]') else '[]' end,
    'fanlar', (select coalesce(jsonb_agg(nom order by tartib, id), '[]') from public.fanlar where faol),
    'filiallar', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nom', nom) order by id), '[]') from public.filiallar where faol),
    'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $$;

-- To'lovlar ro'yxati: admin va kassir
create or replace function public.sayt_tolovlar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_kassa(c);
  return jsonb_build_object('kassir', coalesce((c ->> 'kassir')::boolean, false),
    'tolovlar', coalesce((select jsonb_agg(jsonb_build_object('q', tl.id, 'sana', tl.sana, 'oq', y.kod || ' — ' || o.fish || ' (' || f.nom || ')', 'summa', tl.summa, 'usul', tl.usul,
          'izoh', coalesce(tl.izoh, '') || case when tl.bekor then ' [BEKOR: ' || coalesce(tl.bekor_sabab, '') || ']' else '' end, 'id', y.kod, 'bekor', tl.bekor,
          'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tl.id), ''),
          'qabul', coalesce((select ism from public.xodimlar where id = tl.qabul_qildi), ''),
          'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                             from public.tolov_taqsimot t where t.tolov_id = tl.id), '')) order by tl.sana desc, tl.id desc)
        from (select * from public.tolovlar order by sana desc, id desc limit coalesce((p ->> 'soni')::int, 500)) tl
        join public.yozilishlar y on y.id = tl.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id), '[]'),
    'usullar', case when coalesce((c ->> 'kassir')::boolean, false) then '["Naqd","Karta","Click","Payme","O''tkazma"]'::jsonb
                    else '["Naqd","Karta","Click","Payme","O''tkazma","Davlat","Zarar"]'::jsonb end,
    'kassa', coalesce((select jsonb_object_agg(sana, u) from (select sana, jsonb_object_agg(usul, s) u from (
                 select sana, usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' group by 1, 2) z group by sana) k), '{}'),
    'oylar', public.oylar_ruyxati(), 'joriy', public.oy_matn(public.joriy_oy()));
end $$;

-- To'lov qabul qilish: admin va kassir (kassir — faqat bugungi sana va oddiy usullar)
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
               where f.oquvchi_id = y.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol and coalesce((a.obuna ->> 'tolov')::boolean, true) loop
      perform public.xabar_qosh(oo.telegram_id, format(E'✅ To''lov qabul qilindi\n%s — %s\nSumma: %s so''m (%s)\n%s', v_fish, (select nom from public.fanlar where id = y.fan_id),
        to_char(s, 'FM999G999G999'), v_usul, case when coalesce(b.qarz, 0) > 0 then 'Qolgan qarz: ' || to_char(b.qarz, 'FM999G999G999') || ' so''m' else 'Qarz yo''q. Rahmat!' end), 'tolov');
    end loop;
  end if;
  return jsonb_build_object('qator', tid, 'summa', s,
    'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tid), ''),
    'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                     from public.tolov_taqsimot t where t.tolov_id = tid), ''));
end $$;

-- Kassa uchun o'quvchi qidirish: faqat ism, fan, guruh, qarz / avans
create or replace function public.sayt_kassaOquvchilar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_kassa(c);
  return jsonb_build_object('tal', coalesce((select jsonb_agg(jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),
             'ketgan', t.ketgan, 'reestr', t.reestr, 'qarz', t.qarz, 'avans', t.avans, 'tolov', t.tolov) order by t.ketgan, t.ism)
           from public.talaba_v t), '[]'));
end $$;

-- Xodimlar: kassir roli
create or replace function public.sayt_foydalanuvchilar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object(
    'foy', coalesce((select jsonb_agg(jsonb_build_object('login', x.login, 'ism', x.ism,
              'rol', case x.rol when 'superadmin' then 'admin' when 'kassir' then 'kassir' else 'oqituvchi' end,
              'oqituvchi', x.ism, 'faol', x.faol, 'pin', x.pin_xesh is not null, 'parol', x.auth_id is not null, 'telegram', x.telegram_id is not null,
              'oxirgi', (select last_sign_in_at from auth.users u where u.id = x.auth_id)) order by x.rol desc, x.ism)
            from public.xodimlar x where x.ochirilgan_vaqt is null), '[]'),
    'oqituvchilar', coalesce((select jsonb_agg(ism order by ism) from public.xodimlar where ochirilgan_vaqt is null), '[]'));
end $$;

create or replace function public.sayt_foySaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; v_login text := lower(trim(coalesce(p ->> 'login', ''))); v_parol text := coalesce(p ->> 'parol', '');
  v_rol text := case p ->> 'rol' when 'admin' then 'superadmin' when 'kassir' then 'kassir' else 'oqituvchi' end; v_faol boolean := coalesce((p ->> 'faol')::boolean, true);
begin
  perform public.sayt_admin(c);
  if v_login !~ '^[a-z0-9._-]{3,30}$' then perform public.xato('Login: 3–30 ta lotin harf / raqam'); end if;
  if coalesce((p ->> 'yangi')::boolean, false) then
    if v_rol = 'oqituvchi' then select * into x from public.xodimlar where ism = p ->> 'oqituvchi' and ochirilgan_vaqt is null limit 1; end if;
    if x.id is not null and x.auth_id is not null then perform public.xato(x.ism || ' da login allaqachon bor: ' || x.login); end if;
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

-- Mini App: kassa funksiyasi ham
create or replace function public.mini_soro(p_init text, p_amal text, p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; a text := lower(coalesce(p_amal, '')); r jsonb;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato_kod('Siz xodim sifatida ulanmagansiz', 'KIRISH'); end if;
  if a <> all (array['men', 'bosh', 'guruhlar', 'jurnal', 'belgila', 'oquvchilar', 'oquvchi', 'qarzdorlar', 'oquvchisaqla', 'moliyasaqla',
                     'guruhsaqla', 'testlar', 'testqosh', 'tolovlar', 'tolovqosh', 'tolovbekor', 'statistika', 'reestr', 'oqituvchilar',
                     'oqituvchisaqla', 'oylikber', 'oyligim', 'foydalanuvchilar', 'sozlamalar', 'jurnallog', 'sorovlar', 'sorovhal',
                     'bildirishnomalar', 'yangila', 'reestrjadval', 'reestrbelgila', 'ulushtafsil', 'kassaoquvchilar']) then
    perform public.xato_kod('Bu amal Mini App''da yo''q — saytdan foydalaning', 'RUXSAT');
  end if;
  perform set_config('app.tg_xodim', x.id::text, true);
  execute format('select public.%I($1)', 'sayt_' || a) into r using coalesce(p, '{}'::jsonb) - '_tg';
  perform set_config('app.tg_xodim', '', true);
  return r;
end $$;

grant execute on function public.sayt_kassaOquvchilar(jsonb) to authenticated;
revoke execute on function public.sayt_kassaOquvchilar(jsonb) from public, anon;
