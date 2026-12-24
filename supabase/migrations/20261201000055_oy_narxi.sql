-- 55-qism (foydalanuvchi so'rovi, 24.12.2026): oy ochilmasa ham o'quvchining oylik narxini tuzatish, faqat PIN so'raladi
--   • yopiq oy yopiqligicha qoladi, faqat tanlangan o'quvchilar qayta hisoblanadi; saqlashdan oldin hisob, qarz, avans va ustoz ulushi farqi ko'rinadi
--   • bir nechta o'quvchi birdan; har biri amallar jurnaliga eski va yangi qiymati bilan yoziladi
-- Muhim amal oldidan PIN qayta so'raladi (sessiyaning 60 daqiqasi o'tmagan bo'lsa ham). Serverda, amalning o'z so'rovi ichida tekshiriladi.
-- To'g'ri bo'lsa null. Xato bo'lsa javob qaytadi (exception emas — aks holda urinishlar hisobi bekor bo'lib ketadi); 5 xatodan keyin sessiya yopiladi.
create or replace function public.amal_pin(p jsonb) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); v text := coalesce(p ->> 'pin', ''); xs int;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  if v = '' then perform public.xato_kod('Bu amal uchun PIN kod kerak. Sahifani yangilab, qayta urinib ko''ring', 'PIN_AMAL'); end if;
  select xato into xs from public.pin_tasdiq where session_id = s for update;   -- navbat bilan: bir vaqtda ko'p urinib bo'lmaydi
  if xs is null or x.pin_xesh is null then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  if xs < 5 and extensions.crypt(v, x.pin_xesh) = x.pin_xesh then
    update public.pin_tasdiq set xato = 0 where session_id = s and xato > 0;
    return null;
  end if;
  update public.pin_tasdiq set xato = least(xato + 1, 5) where session_id = s returning xato into xs;
  if xs >= 5 then
    delete from auth.sessions where id = s;
    return jsonb_build_object('pinXato', 'PIN 5 marta noto''g''ri. Login va parol bilan qayta kiring.', 'kod', 'KIRISH');
  end if;
  return jsonb_build_object('pinXato', format('PIN noto''g''ri (%s ta urinish qoldi)', 5 - xs), 'kod', 'PIN_XATO');
end $$;

-- Tuzatishdan oldingi va keyingi hisob (oynada ko'rsatish uchun)
create or replace function public.hisob_surati(p_y int) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('oylar', (select coalesce(jsonb_object_agg(public.oy_matn(h.oy), jsonb_build_object('hisob', h.summa, 'yopiq', h.yopilgan,
             'ulush', (select coalesce(sum(t.ulush), 0) from public.tolov_taqsimot t where t.yozilish_id = p_y and t.oy = h.oy))), '{}')
           from public.oylik_hisob h where h.yozilish_id = p_y and h.oy <= public.joriy_oy()),
         'qarz', b.qarz, 'avans', b.avans, 'kut', b.avto_zarar, 'zarar', b.zarar) from public.balans b where b.yozilish_id = p_y $$;

-- Bir oyning narxlari (tuzatish ro'yxati uchun): reestr bo'lmagan, shu oyda guruhda bo'lgan o'quvchilar
create or replace function public.sayt_oynarx(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_oy date := public.oy_sana(p ->> 'oy');
begin
  perform public.sayt_admin(public.sayt_ctx(p));
  if v_oy is null or v_oy > public.joriy_oy() then perform public.xato('Oy noto''g''ri'); end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'yopiq', public.oy_yopiqmi(v_oy), 'joriy', public.oy_matn(public.joriy_oy()),
    'royxat', (select coalesce(jsonb_agg(jsonb_build_object('id', y.kod, 'ism', o.fish, 'fan', f.nom, 'guruh', g.nom, 'ketgan', y.holat = 'Ketgan',
        'narx', n.narx, 'cheg', coalesce(n.chegirma_foiz, 0), 'hozir', nj.narx, 'hozirCheg', coalesce(nj.chegirma_foiz, 0), 'hisob', h.summa,
        'tol', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = v_oy and not t.avans), 'qarz', b.qarz, 'avans', b.avans, 'kut', b.avto_zarar)
        order by f.nom, g.nom, o.fish), '[]')
      from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id and not y.reestr join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
      join public.fanlar f on f.id = y.fan_id join public.guruhlar g on g.id = h.guruh_id left join public.balans b on b.yozilish_id = y.id
      left join lateral (select narx, chegirma_foiz from public.narxlar where yozilish_id = y.id and oydan <= v_oy order by oydan desc limit 1) n on true
      left join lateral (select narx, chegirma_foiz from public.narxlar where yozilish_id = y.id and oydan <= public.joriy_oy() order by oydan desc limit 1) nj on true
     where h.oy = v_oy));
end $$;

-- Oy narxini tuzatish: bitta yoki bir nechta o'quvchi birdan. Oy yopilgan bo'lsa yopiqligicha qoladi, faqat ro'yxatdagilar qayta hisoblanadi (PIN shart, izoh ixtiyoriy)
--   p = { oy, royxat: [{ id, narx, cheg }], faqat: true — faqat shu oyga | false — shu oydan boshlab hamma oylarga, sabab, tekshir, pin }
create or replace function public.sayt_oynarxsaqla(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_oy date := public.oy_sana(p ->> 'oy'); keyingi date; tek boolean := coalesce((p ->> 'tekshir')::boolean, false);
  v_narx numeric; v_cheg numeric; faqat boolean := coalesce((p ->> 'faqat')::boolean, true); sabab text := trim(coalesce(p ->> 'sabab', '')); px jsonb; e public.narxlar;
  q jsonb; oldin jsonb; keyin jsonb; natija jsonb := '[]'; yopiqmi boolean;
begin
  perform public.sayt_admin(c);
  if v_oy is null or v_oy > public.joriy_oy() then perform public.xato('Oy noto''g''ri'); end if;
  yopiqmi := public.oy_yopiqmi(v_oy);
  if yopiqmi and not tek then
    px := public.amal_pin(p); if px is not null then return px; end if;
  end if;
  if jsonb_typeof(p -> 'royxat') is distinct from 'array' or jsonb_array_length(p -> 'royxat') = 0 then perform public.xato('O''zgarish yo''q'); end if;
  if jsonb_array_length(p -> 'royxat') > 60 then perform public.xato('Bir martada 60 tagacha o''quvchi'); end if;
  keyingi := (v_oy + interval '1 month')::date;
  begin
    for q in select distinct on (z ->> 'id') z from jsonb_array_elements(p -> 'royxat') z order by z ->> 'id' loop
      select * into y from public.yozilishlar where kod = q ->> 'id' for update;
      if y.id is null then perform public.xato('O''quvchi topilmadi: ' || coalesce(q ->> 'id', '')); end if;
      if y.reestr then perform public.xato(y.kod || ': reestr o''quvchining summasi davomatdan hisoblanadi, narx bilan tuzatilmaydi'); end if;
      v_narx := round(nullif(q ->> 'narx', '')::numeric); v_cheg := coalesce(nullif(q ->> 'cheg', '')::numeric, 0);
      if v_narx is null or v_narx < 0 or v_narx > 10000000 then perform public.xato(y.kod || ': narxni so''mda yozing'); end if;
      if v_cheg < 0 or v_cheg > 100 then perform public.xato(y.kod || ': chegirma 0–100 %'); end if;
      oldin := public.hisob_surati(y.id);
      perform set_config('app.yopiq_tuzat', 'on', true);
      if faqat then   -- keyingi oylar avvalgi narxida qoladi
        select * into e from public.narxlar where yozilish_id = y.id and oydan <= keyingi order by oydan desc limit 1;
        if e.id is null then insert into public.narxlar (yozilish_id, oydan, narx) values (y.id, keyingi, 0);
        elsif e.oydan <= v_oy then insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) values (y.id, keyingi, e.narx, e.chegirma_foiz); end if;
      else delete from public.narxlar where yozilish_id = y.id and oydan > v_oy; end if;
      insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) values (y.id, v_oy, v_narx, v_cheg)
      on conflict (yozilish_id, oydan) do update set narx = excluded.narx, chegirma_foiz = excluded.chegirma_foiz;
      perform set_config('app.yopiq_tuzat', '', true);
      -- hisobla() yopiq oylarni yana yopiq qilib yozadi
      update public.oylik_hisob set yopilgan = false where yozilish_id = y.id and yopilgan and (oy = v_oy or not faqat and oy > v_oy);
      perform public.hisobla(y.id);
      keyin := public.hisob_surati(y.id);
      natija := natija || jsonb_build_array(jsonb_build_object('id', y.kod, 'ism', (select fish from public.oquvchilar where id = y.oquvchi_id), 'oldin', oldin, 'keyin', keyin));
      if not tek then
        insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
        values ((c ->> 'xodim')::uuid, 'narxlar', case when yopiqmi then 'Yopilgan oy narxi tuzatildi' else 'Oy narxi tuzatildi' end, y.kod, oldin,
                keyin || jsonb_build_object('oy', public.oy_matn(v_oy), 'narx', v_narx, 'cheg', v_cheg, 'faqat', faqat, 'sabab', nullif(sabab, '')));
      end if;
    end loop;
    if tek then raise exception using errcode = 'TKSHR'; end if;
  exception when sqlstate 'TKSHR' then return jsonb_build_object('tekshir', true, 'yopiq', yopiqmi, 'natija', natija);
  end;
  return jsonb_build_object('saqlandi', true, 'natija', natija);
end $$;

revoke execute on function public.amal_pin(jsonb), public.hisob_surati(int), public.sayt_oynarx(jsonb), public.sayt_oynarxsaqla(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_oynarx(jsonb), public.sayt_oynarxsaqla(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.oy_qulf()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare s date[] := '{}'; d date;
begin
  if current_setting('app.kochirish', true) = 'on' then return coalesce(new, old); end if;
  if tg_table_name in ('narxlar', 'azolik', 'yozilishlar') and current_setting('app.yopiq_tuzat', true) = 'on' then return coalesce(new, old); end if;   -- 57-qism: bitta o'quvchini PIN bilan tuzatish
  case tg_table_name
    when 'davomat' then
      s := array[(select sana from public.darslar where id = case when tg_op = 'DELETE' then old.dars_id else new.dars_id end)];
    when 'test_ballari' then
      s := array[(select sana from public.testlar where id = case when tg_op = 'DELETE' then old.test_id else new.test_id end)];
    when 'testlar', 'darslar', 'tolovlar' then
      if tg_op <> 'INSERT' then s := s || old.sana; end if;
      if tg_op <> 'DELETE' then s := s || new.sana; end if;
    when 'xarajatlar' then
      if tg_op <> 'INSERT' then s := s || old.oy; end if;
      if tg_op <> 'DELETE' then s := s || new.oy; end if;
    when 'narxlar' then
      if tg_op <> 'INSERT' then s := s || old.oydan; end if;
      if tg_op <> 'DELETE' then s := s || new.oydan; end if;
    when 'azolik' then
      if tg_op = 'INSERT' then s := array[new.boshlanish, new.tugash];
      else
        if new.boshlanish is distinct from old.boshlanish then s := s || old.boshlanish || new.boshlanish; end if;
        if new.tugash is distinct from old.tugash then s := s || old.tugash || new.tugash; end if;
        if new.guruh_id <> old.guruh_id or new.yozilish_id <> old.yozilish_id then s := s || old.boshlanish || old.tugash; end if;
      end if;
    when 'yozilishlar' then
      if tg_op = 'INSERT' then s := array[new.qoshilgan];
      else
        if new.qoshilgan is distinct from old.qoshilgan then s := s || old.qoshilgan || new.qoshilgan; end if;
        if new.ketgan_sana is distinct from old.ketgan_sana then s := s || old.ketgan_sana || new.ketgan_sana; end if;
      end if;
  end case;
  foreach d in array s loop
    if public.oy_yopiqmi(d) then
      perform public.xato_kod(public.oy_nomi(d) || ' yopilgan — bu oyga tegishli ma''lumotni o''zgartirib bo''lmaydi. '
                              || 'Zarur bo''lsa admin «Oyni yopish» sahifasida oyni qayta ochadi.', 'OY_YOPIQ');
    end if;
  end loop;
  return coalesce(new, old);
end $function$;

