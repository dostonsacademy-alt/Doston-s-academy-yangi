-- =====================================================================
--  DOSTON ACADEMY — 19-qism: reestr o'quvchilar JSHSHIR (Kelajak edu bilan moslash shu orqali)
-- =====================================================================
create index if not exists reestr_malumot_jshshir on public.reestr_malumot (jshshir);

-- JSHSHIR yozish: berilsa — tekshiriladi va saqlanadi; reestr o'quvchida umuman yo'q bo'lsa — xato
create or replace function public.jshshir_yoz(p_oquvchi int, p_jsh text, p_reestr boolean) returns void
language plpgsql security definer set search_path = public as $$
declare j text := nullif(regexp_replace(coalesce(p_jsh, ''), '\D', '', 'g'), ''); boshqa text;
begin
  if j is not null then
    if length(j) <> 14 then perform public.xato_kod('JSHSHIR 14 ta raqamdan iborat bo''lishi kerak', 'JSHSHIR'); end if;
    select string_agg(o.fish, ', ') into boshqa from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id
     where r.jshshir = j and r.oquvchi_id <> p_oquvchi;
    if boshqa is not null then perform public.xato_kod('Bu JSHSHIR boshqa o''quvchida yozilgan: ' || boshqa || '. Bitta bola bo''lsa — adminga ayting (birlashtirish kerak).', 'JSHSHIR'); end if;
    insert into public.reestr_malumot (oquvchi_id, jshshir) values (p_oquvchi, j)
    on conflict (oquvchi_id) do update set jshshir = excluded.jshshir;
  elsif p_reestr and not exists (select 1 from public.reestr_malumot where oquvchi_id = p_oquvchi and jshshir is not null) then
    perform public.xato_kod('Reestr o''quvchi uchun JSHSHIR (14 ta raqam) yozing — Kelajak edu davomati shu orqali topiladi', 'JSHSHIR');
  end if;
end $$;
revoke execute on function public.jshshir_yoz(int, text, boolean) from public, anon, authenticated;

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
    perform public.jshshir_yoz(oid, p ->> 'jshshir', y.reestr);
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
  perform public.jshshir_yoz(y.oquvchi_id, p ->> 'jshshir', coalesce((p ->> 'reestr')::boolean, false));
  return jsonb_build_object('id', y.kod, 'yangi', false, 'guruhVaraq', 'darhol');
end $function$;

CREATE OR REPLACE FUNCTION public.talaba_json(t talaba_v, adm boolean, oy date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''), 'holat', t.holat, 'ketgan', t.ketgan,
           'ketganSana', coalesce(t.ketgan_sana::text, ''), 'tel', t.tel, 'reestr', t.reestr, 'qosh', t.qosh, 'tolov', t.tolov,
           'qOylar', to_jsonb(t.qoylar))
       || case when adm then jsonb_build_object('oqt', t.oqt, 'och', false, 'oldingi', t.oldingi, 'hisob', t.hisob, 'tol', t.tol, 'zarar', t.zarar,
           'qarz', t.qarz, 'avans', t.avans, 'qOld', t.qold, 'qJor', t.qjor,
           'jshshir', coalesce((select r.jshshir from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id), ''),
           'narx0', coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0),
           'cheg', coalesce((select n.chegirma_foiz from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0)) else '{}' end
$function$;

CREATE OR REPLACE FUNCTION public.sayt_bosh(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy()); b date := public.bugun(); v_tahlil jsonb; r jsonb; diq jsonb := '[]';
begin
  v_tahlil := public.oy_tahlil(v_oy, case when adm then null else gids end);
  -- belgilanmagan darslar
  select coalesce(jsonb_agg(jsonb_build_object('tur', 'davomat', 'sarl', format('%s · %s: %s ta dars belgilanmagan', v ->> 'guruh', v ->> 'fan', jsonb_array_length(v -> 'belgilanmagan')),
           'matn', 'Sanalar: ' || (select string_agg(to_char(x::date, 'DD.MM'), ', ') from jsonb_array_elements_text(v -> 'belgilanmagan') x) || '. Reestr o''quvchilari puli shu darslarga bog''liq.',
           'havola', '#/jurnal/' || (v ->> 'fan') || '/' || (v ->> 'guruh'))), '[]')
    into diq from jsonb_each(v_tahlil -> 'guruh') e(k, v) where jsonb_array_length(v -> 'belgilanmagan') > 0;
  if adm then
    diq := coalesce((select jsonb_agg(jsonb_build_object('tur', 'oy', 'sarl', public.oy_nomi(m::date) || ' oyi hali yopilmagan',
             'matn', 'Oy yopilsa — shu oy davomati, testlari, narxlari va guruh o''zgarishlari muzlatiladi, summalar boshqa o''zgarmaydi '
                     || '(kech kelgan to''lovlar baribir shu oy qarziga tushadi). Avval tekshiring, keyin yoping.',
             'havola', '#/oyyopish?oy=' || public.oy_matn(m::date)) order by m)
           from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') m
          where not exists (select 1 from public.oy_yopish y where y.oy = m::date)), '[]') || diq;
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'jshshir', 'sarl', count(*) || ' ta reestr o''quvchining JSHSHIR yozilmagan',
             'matn', 'Kelajak edu davomati JSHSHIR orqali topiladi: ' || string_agg(t.ism, ', '), 'havola', '#/oquvchilar?f=jshshirsiz'))
           from public.talaba_v t where t.reestr and not t.ketgan
            and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null) having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta ulanish so''rovi kutilmoqda', 'matn', 'O''qituvchi / ota-ona Mini App orqali ulanmoqchi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda') z having count(*) > 0), '[]');
  end if;
  with tl as (select * from public.talaba_v where adm or guruh_id = any (gids)),
       faol as (select * from tl where not ketgan)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'yopiq', public.oy_yopiqmi(v_oy), 'bugun', b, 'faol', (select count(*) from faol),
    'fanSoni', coalesce((select jsonb_object_agg(fan, n) from (select fan, count(*) n from faol group by fan) z), '{}'),
    'yangi', (select count(*) from tl where qosh >= v_oy and qosh > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)), 'ketdi', (select count(*) from tl where ketgan and ketgan_sana >= v_oy),
    'guruhSoni', (select count(*) from public.guruhlar where holat = 'Faol' and (adm or id = any (gids))),
    'bugungi', coalesce((select jsonb_agg(jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
                 'soni', (select count(*) from faol where faol.guruh_id = g.id),
                 'belgilandi', exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)) order by g.dars_vaqti)
               from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id left join public.xodimlar x on x.id = g.oqituvchi_id
              where d.sana = b and d.holat = 'rejada' and (adm or g.id = any (gids))), '[]'),
    'diqqat', diq, 'yangilandi', now())
  into r;
  if adm then
    r := r || jsonb_build_object('reestr', (v_tahlil -> 'R') || jsonb_build_object('oy', public.oy_matn(v_oy)));
    with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
         tq as (select t.*, tl.sana, tl.usul from public.tolov_taqsimot t join public.tolovlar tl on tl.id = t.tolov_id where not tl.bekor),
         kassa as (select sana, usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by 1, 2),
         qd as (select * from public.talaba_v where qarz > 0 and not reestr and not ketgan)
    select r || jsonb_build_object(
      'moliya', jsonb_build_object(
          'kutilma', (select coalesce(sum(summa - zarar), 0) from h),
          'tolandi', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
          'kassa', (select coalesce(sum(s), 0) from kassa),
          'eski', (select coalesce(sum(summa), 0) from tq where oy is null and not avans and sana between v_oy and public.oy_oxiri(v_oy)),
          'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy),
          'ulush', (select coalesce(sum(ulush), 0) from public.tolov_taqsimot where ulush_oyi = v_oy)),
      'qarzdor', jsonb_build_object('soni', (select count(*) from qd), 'summa', (select coalesce(sum(qarz), 0) from qd)),
      'bugunKassa', coalesce((select jsonb_object_agg(usul, s) from kassa where sana = b), '{}'),
      'kunlikKassa', (select jsonb_agg(coalesce((select sum(s) from kassa where kassa.sana = d::date), 0) order by d) from generate_series(v_oy, public.oy_oxiri(v_oy), interval '1 day') d),
      'haftaKassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between b - 6 and b),
      'oqtBerish', (select coalesce(sum((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint), 0) from public.xodimlar x
                     where exists (select 1 from public.tolov_taqsimot t where t.oqituvchi_id = x.id) or exists (select 1 from public.oyliklar o where o.oqituvchi_id = x.id)),
      'qarzGuruh', coalesce((select jsonb_agg(z order by (z ->> 'summa')::bigint desc) from (
                     select jsonb_build_object('fan', fan, 'guruh', guruh, 'oqt', oqt, 'soni', count(*), 'summa', sum(qarz)) z from qd group by fan, guruh, oqt order by sum(qarz) desc limit 6) q), '[]'))
    into r;
  else
    select r || jsonb_build_object(
      'reestr', jsonb_build_object('oy', public.oy_matn(v_oy), 'soni', jsonb_array_length(v_tahlil -> 'talaba'),
                 'foiz', (select round(avg((t ->> 'foiz')::numeric)) from jsonb_array_elements(v_tahlil -> 'talaba') t where t ->> 'foiz' is not null)),
      'oqtHisob', (select l from jsonb_array_elements(public.ledger((c ->> 'oqt')::uuid)) l where l ->> 'oy' = public.oy_matn(v_oy)),
      'qarzSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz > 0),
      'toladiSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz <= 0))
    into r;
  end if;
  return r;
end $function$;

