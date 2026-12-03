-- =====================================================================
--  DOSTON ACADEMY — 45-qism: ota-ona raqami o'zgarsa bot ulanishi uziladi; saytda «botga ulangan» belgisi
--   • O'quvchi tahririda telefon o'chirilsa — endi haqiqatan o'chadi (avval eski raqam qolib ketardi).
--     Noto'g'ri raqam yozilsa — xato.
--   • ota_ona_tekshir(): telefon orqali (yoki ariza orqali) ulangan ota-ona raqami o'quvchining
--     ota-ona / qo'shimcha raqamiga endi mos kelmasa — ulanish uziladi (holat 'rad', uzildi_vaqt),
--     ota-onaga Telegram'da xabar boradi, adminga bildirishnoma. Raqam o'zgarganda darhol (trigger)
--     va har kuni bir marta (46-qism, cron) ishlaydi.
--   • Uzilgan ulanish qayta tiklanishi mumkin: raqam yana mos kelsa, ota-ona botda farzandini qayta tanlaydi.
--   • sayt_oquvchilar / sayt_oquvchi: «bot» — o'quvchiga ulangan ota-onalar soni.
-- =====================================================================

alter table public.ota_ona_farzand add column if not exists uzildi_vaqt timestamptz;

-- ---------------------------------------------------------------- tekshiruv
create or replace function public.ota_ona_tekshir(p_oquvchi int default null) returns int
language plpgsql security definer set search_path = public as $$
declare r record; soni int := 0; mtel text := nullif(public.soz('MARKAZ_TELEFON') #>> '{}', '');
begin
  for r in select f.id, f.oquvchi_id, a.telegram_id, a.telefon, o.fish, a.ism
             from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id join public.oquvchilar o on o.id = f.oquvchi_id
            where f.holat in ('tasdiqlangan', 'kutilmoqda') and f.usul in ('telefon', 'ariza')
              and (p_oquvchi is null or f.oquvchi_id = p_oquvchi)
              and (a.telefon is null or a.telefon is distinct from public.tel_norm(o.ota_ona_tel) and a.telefon is distinct from public.tel_norm(o.qoshimcha_tel))
            for update of f loop
    update public.ota_ona_farzand set holat = 'rad', uzildi_vaqt = now() where id = r.id;
    perform public.xabar_qosh(r.telegram_id,
      format(E'ℹ️ %s bo''yicha bot ulanishi to''xtatildi: markazdagi ota-ona raqami o''zgardi.\n\nAgar bu xato bo''lsa, markazga murojaat qiling%s.',
             r.fish, coalesce(': ' || mtel, '')), 'bildirishnoma');
    insert into public.bildirishnomalar (kimga, turi, sarlavha, matn, manba_id)
    values (null, 'ota_ona_uzildi', format('%s ning ota-onasi botdan uzildi', r.fish),
            format('Raqam o''quvchi kartasidagi raqamga mos emas · Telegram: %s, tel: %s', coalesce(r.ism, '—'), coalesce('+' || r.telefon, '—')),
            r.oquvchi_id::text);
    soni := soni + 1;
  end loop;
  return soni;
end $$;
revoke execute on function public.ota_ona_tekshir(int) from public, anon, authenticated;

create or replace function public.oquvchi_tel_trigger() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.tel_norm(new.ota_ona_tel) is distinct from public.tel_norm(old.ota_ona_tel)
     or public.tel_norm(new.qoshimcha_tel) is distinct from public.tel_norm(old.qoshimcha_tel) then
    perform public.ota_ona_tekshir(new.id);
  end if;
  return null;
end $$;
revoke execute on function public.oquvchi_tel_trigger() from public, anon, authenticated;
drop trigger if exists ota_ona_tel on public.oquvchilar;
create trigger ota_ona_tel after update of ota_ona_tel, qoshimcha_tel on public.oquvchilar
  for each row execute function public.oquvchi_tel_trigger();

-- ---------------------------------------------------------------- uzilgan ulanish qayta nomzod bo'ladi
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
                                       where a.telegram_id = t.telegram_id and f.oquvchi_id = o.id and f.uzildi_vaqt is null)), '[]'::jsonb))
$$;
revoke execute on function public.mini_nomzod_(public.tg_foydalanuvchilar) from public, anon, authenticated;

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
    on conflict (ota_ona_id, oquvchi_id) do update   -- avval raqam o'zgargani uchun uzilgan bo'lsa — qayta ulanadi
      set usul = 'telefon', holat = excluded.holat, tasdiq_vaqt = excluded.tasdiq_vaqt, tasdiqladi = null, uzildi_vaqt = null, sorov_vaqt = now()
      where public.ota_ona_farzand.uzildi_vaqt is not null;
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

-- ---------------------------------------------------------------- saytda belgi
create or replace function public.talaba_json(t public.talaba_v, adm boolean, oy date) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''), 'holat', t.holat, 'ketgan', t.ketgan,
           'ketganSana', coalesce(t.ketgan_sana::text, ''), 'tel', t.tel, 'reestr', t.reestr, 'qosh', t.qosh, 'tolov', t.tolov,
           'qOylar', to_jsonb(t.qoylar),
           'bot', (select count(*) from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
                    where f.oquvchi_id = t.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol))
       || case when adm then jsonb_build_object('oqt', t.oqt, 'och', false, 'oldingi', t.oldingi, 'hisob', t.hisob, 'tol', t.tol, 'zarar', t.zarar,
           'qarz', t.qarz, 'avans', t.avans, 'qOld', t.qold, 'qJor', t.qjor,
           'narx0', coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0),
           'cheg', coalesce((select n.chegirma_foiz from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0)) else '{}' end
$$;

-- ---------------------------------------------------------------- telefon o'chirilsa — o'chadi
create or replace function public.sayt_oquvchisaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); f public.fanlar; g public.guruhlar; y public.yozilishlar; oid int; v_kod text;
  v_fish text := regexp_replace(trim(coalesce(p ->> 'fish', '')), '\s+', ' ', 'g'); v_tel text := public.tel_norm(p ->> 'tel');
  v_holat text := case when p ->> 'holat' = 'Ketgan' then 'Ketgan' else 'Faol' end;
  v_qosh date := coalesce(nullif(p ->> 'qosh', '')::date, public.bugun()); v_otish date := coalesce(nullif(p ->> 'otishSana', '')::date, public.bugun());
  v_ket date := coalesce(nullif(p ->> 'ketgan', '')::date, public.bugun()); v_narx numeric := nullif(p ->> 'narx', '')::numeric; joriy_az public.azolik; v_takror text;
begin
  perform public.sayt_admin(c);
  if v_tel is null and trim(coalesce(p ->> 'tel', '')) <> '' then perform public.xato('Telefon raqami noto''g''ri: 9 xonali yoki +998 bilan yozing'); end if;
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
    perform public.jshshir_yoz(oid, p ->> 'jshshir', y.reestr, coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
    return jsonb_build_object('id', v_kod, 'yangi', true, 'guruhVaraq', 'darhol');
  end if;

  -- ---------- tahrir
  select * into y from public.yozilishlar where kod = p ->> 'id' and fan_id = f.id for update;
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  update public.oquvchilar set fish = v_fish, ota_ona_tel = case when p ? 'tel' then v_tel else ota_ona_tel end where id = y.oquvchi_id;   -- 45-qism: bo'sh — o'chiriladi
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
  perform public.jshshir_yoz(y.oquvchi_id, p ->> 'jshshir', coalesce((p ->> 'reestr')::boolean, false), coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
  return jsonb_build_object('id', y.kod, 'yangi', false, 'guruhVaraq', 'darhol');
end $$;
