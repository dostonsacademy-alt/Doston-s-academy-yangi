-- DOSTON ACADEMY — 28-qism: o'quvchi formasida JSHSHIR boshqa yozuvda bo'lsa — «bitta bola — birlashtirilsinmi?»
CREATE OR REPLACE FUNCTION public.jshshir_yoz(p_oquvchi integer, p_jsh text, p_reestr boolean, p_birlash boolean, p_xodim uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare j text := nullif(regexp_replace(coalesce(p_jsh, ''), '\D', '', 'g'), ''); boshqa text;
begin
  if j is not null then
    if length(j) <> 14 then perform public.xato_kod('JSHSHIR 14 ta raqamdan iborat bo''lishi kerak', 'JSHSHIR'); end if;
    select string_agg(o.fish, ', ') into boshqa from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id
     where r.jshshir = j and r.oquvchi_id <> p_oquvchi;
    if boshqa is not null then
      -- bitta bola ikki marta yozilgan: admin tasdiqlasa birlashtiriladi (JSHSHIR'li yozuv asosiy qoladi)
      if not coalesce(p_birlash, false) then
        perform public.xato_kod('Bu JSHSHIR boshqa o''quvchida yozilgan: ' || boshqa || '. Bitta bola bo''lsa — birlashtirilsinmi?', 'BIRLASHTIR');
      end if;
      perform public.oquvchi_birlashtir((select r.oquvchi_id from public.reestr_malumot r where r.jshshir = j and r.oquvchi_id <> p_oquvchi limit 1), p_oquvchi, p_xodim);
      return;
    end if;
    insert into public.reestr_malumot (oquvchi_id, jshshir) values (p_oquvchi, j)
    on conflict (oquvchi_id) do update set jshshir = excluded.jshshir;
  elsif p_reestr and not exists (select 1 from public.reestr_malumot where oquvchi_id = p_oquvchi and jshshir is not null) then
    perform public.xato_kod('Reestr o''quvchi uchun JSHSHIR (14 ta raqam) yozing — Kelajak edu davomati shu orqali topiladi', 'JSHSHIR');
  end if;
end $function$;

revoke execute on function public.jshshir_yoz(int, text, boolean, boolean, uuid) from public, anon, authenticated;
drop function public.jshshir_yoz(int, text, boolean);

CREATE OR REPLACE FUNCTION public.sayt_oquvchisaqla(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
    perform public.jshshir_yoz(oid, p ->> 'jshshir', y.reestr, coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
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
  perform public.jshshir_yoz(y.oquvchi_id, p ->> 'jshshir', coalesce((p ->> 'reestr')::boolean, false), coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
  return jsonb_build_object('id', y.kod, 'yangi', false, 'guruhVaraq', 'darhol');
end $function$;

