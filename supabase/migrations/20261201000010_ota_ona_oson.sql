-- =====================================================================
--  DOSTON ACADEMY — BAZA, 10-qism: ota-onani oson ulash
--  Telegram tasdiqlagan telefon raqami o'quvchining ota-ona raqamiga mos kelsa — admin kutilmaydi, darhol ulanadi.
--  Sozlama OTA_ONA_AVTO_TASDIQ (sukut: ha). Yo'q qilinsa — avvalgidek admin tasdiqlaydi.
--  Raqami topilmaganlar (farzandini o'zi yozgan) va xodimlar — har doim admin tasdig'i bilan.
-- =====================================================================
insert into public.sozlamalar (kalit, qiymat, izoh) values ('OTA_ONA_AVTO_TASDIQ', 'true', 'Ota-ona telefoni bazadagiga mos kelsa — darhol ulanadi')
on conflict (kalit) do nothing;

create or replace function public.mini_telefon(p_init text, p_kontakt text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  t public.tg_foydalanuvchilar := public.tg_foyd(p_init); k jsonb; c jsonb; tel text; x record; o record; oo uuid; topildi int := 0;
  avto boolean := coalesce((public.soz('OTA_ONA_AVTO_TASDIQ') #>> '{}')::boolean, true);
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
      if avto then
        -- Telegram tasdiqlagan raqam bazadagi raqam bilan bir xil — darhol ulanadi (sozlama: OTA_ONA_AVTO_TASDIQ)
        insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, usul, holat, tasdiq_vaqt) values (oo, o.id, 'telefon', 'tasdiqlangan', now())
        on conflict (ota_ona_id, oquvchi_id) do update set holat = 'tasdiqlangan', tasdiq_vaqt = now() where public.ota_ona_farzand.holat = 'kutilmoqda';
        if found then
          insert into public.bildirishnomalar (kimga, turi, sarlavha, matn, manba_id)
          values (null, 'ota_ona_ulandi', format('%s ning ota-onasi botga ulandi', o.fish),
                  format('%s · Telegram: %s, tel: +%s', coalesce(o.guruh, '—'), coalesce(t.ism, '—'), tel), o.id::text);
        end if;
      else
        insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, usul) values (oo, o.id, 'telefon') on conflict (ota_ona_id, oquvchi_id) do nothing;
        if found then
          perform public.superadminga('ota_ona_sorov', format('%s ning ota-onasi ulanmoqchi', o.fish),
                                      format('%s · Telegram: %s, tel: +%s', coalesce(o.guruh, '—'), coalesce(t.ism, '—'), tel), '#/sorovlar', o.id::text);
        end if;
      end if;
      topildi := topildi + 1;
    end loop;
  end if;
  return public.mini_men(p_init) || jsonb_build_object('topildi', topildi);
end $$;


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
      'KUNLIK_SOAT', public.soz('BOT_KUNLIK_SOAT') #>> '{}', 'CHEGIRMA_YAXLITLASH', public.soz('CHEGIRMA_YAXLITLASH') #>> '{}',
      'OTA_ONA_AVTO_TASDIQ', coalesce(public.soz('OTA_ONA_AVTO_TASDIQ') #>> '{}', 'true')),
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
      when 'OTA_ONA_AVTO_TASDIQ' then
        if v not in ('true', 'false') then perform public.xato('Ha yoki yo''q'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::boolean), 'Ota-ona telefoni bazadagiga mos kelsa — darhol ulanadi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'MARKAZ_NOMI', 'MARKAZ_TELEFON' then update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      else perform public.xato('Bu sozlamani o''zgartirib bo''lmaydi: ' || k);
    end case;
  end loop;
  return '{}';
end $$;

