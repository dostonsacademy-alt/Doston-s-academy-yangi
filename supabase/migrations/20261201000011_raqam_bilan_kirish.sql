-- =====================================================================
--  DOSTON ACADEMY — BAZA, 11-qism: botga faqat telefon raqami bilan kirish
--  1) Raqam yuboriladi (Telegram tasdiqlagan) — hech narsa avtomatik ulanmaydi, faqat nomzodlar topiladi.
--  2) Raqam xodimniki bo'lsa — saytdagi PAROLI bilan qo'shimcha tasdiqlaydi (login so'ralmaydi).
--  3) Raqam ota-onaniki bo'lsa — farzand(lar) ismi ko'rsatiladi; "Ha" desa ulanadi
--     (OTA_ONA_AVTO_TASDIQ = ha bo'lsa darhol, aks holda admin tasdiqlaydi). "Yo'q" deganlari qayta so'ralmaydi.
-- =====================================================================

-- Raqam bo'yicha nomzodlar: ulanmagan xodim va hali bog'lanmagan farzandlar
create or replace function public.mini_nomzod_(t public.tg_foydalanuvchilar) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'xodimNomzod', (select jsonb_build_object('ism', x.ism, 'rol', x.rol) from public.xodimlar x
                     where t.telefon is not null and public.tel_norm(x.telefon) = t.telefon and x.faol and x.ochirilgan_vaqt is null
                       and x.telegram_id is distinct from t.telegram_id and x.auth_id is not null order by x.yaratilgan limit 1),
    'nomzodlar', coalesce((select jsonb_agg(jsonb_build_object('oquvchi_id', o.id, 'fish', o.fish,
                     'fanlar', (select coalesce(jsonb_agg(fn.nom || coalesce(' (' || g.nom || ')', '') order by fn.tartib), '[]')
                                  from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                                  left join public.azolik a on a.yozilish_id = y.id and a.tugash is null left join public.guruhlar g on g.id = a.guruh_id
                                 where y.oquvchi_id = o.id and y.holat = 'Faol')) order by o.fish)
                     from public.oquvchilar o
                    where t.telefon is not null and o.ochirilgan_vaqt is null
                      and (public.tel_norm(o.ota_ona_tel) = t.telefon or public.tel_norm(o.qoshimcha_tel) = t.telefon)
                      and exists (select 1 from public.yozilishlar y where y.oquvchi_id = o.id and y.holat = 'Faol')
                      and not exists (select 1 from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
                                       where a.telegram_id = t.telegram_id and f.oquvchi_id = o.id)), '[]'::jsonb))
$$;
revoke execute on function public.mini_nomzod_(public.tg_foydalanuvchilar) from public, anon, authenticated;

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
    'kutilmoqda', (select count(*) from public.ota_ona_farzand where ota_ona_id = oo.id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_matn_sorov where ota_ona_id = oo.id and holat = 'kutilmoqda'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'telefon_kerak', t.telefon is null) || public.mini_nomzod_(t);
end $$;

-- Telefon yuborildi: faqat raqam saqlanadi va nomzodlar qaytadi (ulash — keyingi qadamda, tasdiq bilan)
create or replace function public.mini_telefon(p_init text, p_kontakt text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); k jsonb; c jsonb; tel text;
begin
  k := public.tg_imzo(p_kontakt, 1);
  c := (k ->> 'contact')::jsonb;
  if c is null or (c ->> 'user_id')::bigint is distinct from t.telegram_id then perform public.xato('Faqat o''zingizning raqamingizni yuboring'); end if;
  tel := public.tel_norm(c ->> 'phone_number');
  if tel is null then perform public.xato('Telefon raqami noto''g''ri'); end if;
  update public.tg_foydalanuvchilar set telefon = tel, telefon_vaqt = now() where telegram_id = t.telegram_id;
  return public.mini_men(p_init);
end $$;

-- Xodim: raqami mos + saytdagi paroli to'g'ri → Telegram ulanadi
create or replace function public.mini_xodim_tasdiq(p_init text, p_parol text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; pw text; xs int;
begin
  if t.telefon is null then perform public.xato('Avval telefon raqamingizni yuboring'); end if;
  select count(*) into xs from public.amallar_jurnali where jadval = 'mini_kirish_xato' and yozuv_id = t.telegram_id::text and vaqt > now() - interval '15 minutes';
  if xs >= 5 then perform public.xato('Ko''p marta noto''g''ri kiritildi. 15 daqiqadan keyin urinib ko''ring.'); end if;
  select * into x from public.xodimlar where public.tel_norm(telefon) = t.telefon and faol and ochirilgan_vaqt is null and auth_id is not null order by yaratilgan limit 1;
  if x.id is null then perform public.xato('Bu raqam xodimlar ro''yxatida yo''q'); end if;
  select encrypted_password into pw from auth.users where id = x.auth_id;
  if pw is null or extensions.crypt(coalesce(p_parol, ''), pw) <> pw then
    insert into public.amallar_jurnali (jadval, amal, yozuv_id) values ('mini_kirish_xato', 'xato', t.telegram_id::text);
    return jsonb_build_object('xato', 'Parol noto''g''ri (saytga kiradigan parolingiz)');
  end if;
  update public.xodimlar set telegram_id = null where telegram_id = t.telegram_id and id <> x.id;
  update public.xodimlar set telegram_id = t.telegram_id where id = x.id;
  insert into public.bildirishnomalar (kimga, turi, sarlavha, matn) values (null, 'xodim_ulandi', format('%s botga ulandi', x.ism), format('Telegram: %s, tel: +%s', coalesce(t.ism, '—'), t.telefon));
  return public.mini_men(p_init);
end $$;

-- Ota-ona: ko'rsatilgan farzandlardan tanlaganlari ("Ha") ulanadi, qolganlari ("Yo'q") qayta so'ralmaydi
create or replace function public.mini_farzand_tasdiq(p_init text, p_oquvchilar jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  t public.tg_foydalanuvchilar := public.tg_foyd(p_init); nz jsonb; n jsonb; oid int; oo uuid; ha boolean;
  avto boolean := coalesce((public.soz('OTA_ONA_AVTO_TASDIQ') #>> '{}')::boolean, true); gur text;
begin
  if t.telefon is null then perform public.xato('Avval telefon raqamingizni yuboring'); end if;
  nz := public.mini_nomzod_(t) -> 'nomzodlar';
  if jsonb_array_length(nz) = 0 then return public.mini_men(p_init); end if;
  insert into public.ota_onalar (telegram_id, telefon, ism) values (t.telegram_id, t.telefon, t.ism)
  on conflict (telegram_id) do update set telefon = excluded.telefon returning id into oo;
  for n in select * from jsonb_array_elements(nz) loop
    oid := (n ->> 'oquvchi_id')::int;
    ha := coalesce(p_oquvchilar, '[]'::jsonb) @> to_jsonb(oid);   -- [901, 902]
    select string_agg(x, ', ') into gur from jsonb_array_elements_text(n -> 'fanlar') x;
    insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, usul, holat, tasdiq_vaqt)
    values (oo, oid, 'telefon', case when not ha then 'rad' when avto then 'tasdiqlangan' else 'kutilmoqda' end, case when ha and avto then now() end)
    on conflict (ota_ona_id, oquvchi_id) do nothing;
    if ha and avto then
      insert into public.bildirishnomalar (kimga, turi, sarlavha, matn, manba_id)
      values (null, 'ota_ona_ulandi', format('%s ning ota-onasi botga ulandi', n ->> 'fish'),
              format('%s · Telegram: %s, tel: +%s', coalesce(gur, '—'), coalesce(t.ism, '—'), t.telefon), oid::text);
    elsif ha then
      perform public.superadminga('ota_ona_sorov', format('%s ning ota-onasi ulanmoqchi', n ->> 'fish'),
                                  format('%s · Telegram: %s, tel: +%s', coalesce(gur, '—'), coalesce(t.ism, '—'), t.telefon), '#/sorovlar', oid::text);
    end if;
  end loop;
  return public.mini_men(p_init);
end $$;

grant execute on function public.mini_xodim_tasdiq(text, text), public.mini_farzand_tasdiq(text, jsonb) to anon, authenticated;
-- Eski "login + parol" bilan kirish endi ishlatilmaydi — yopiladi
revoke execute on function public.mini_xodim_kirish(text, text, text) from public, anon, authenticated;
