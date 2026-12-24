-- 59-qism: oyni yopish, to'lovni bekor qilish (davlat partiyasi ham) va zararni tasdiqlash — har safar xodimning o'z PIN kodi bilan.
-- PIN shu amalning ichida tekshiriladi (amal_pin): noto'g'ri bo'lsa hech narsa yozilmaydi.

CREATE OR REPLACE FUNCTION public.sayt_tolovbekor(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); px jsonb;
begin
  perform public.sayt_admin(c);
  if length(trim(coalesce(p ->> 'sabab', ''))) < 3 then perform public.xato('Bekor qilish sababini yozing'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;   -- 59-qism: har safar PIN
  update public.tolovlar set bekor = true, bekor_sabab = trim(p ->> 'sabab'), bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where id = (p ->> 'q')::bigint and not bekor;
  if not found then perform public.xato('To''lov topilmadi yoki allaqachon bekor qilingan'); end if;
  return '{}';
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_davlatbekor(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); d public.davlat_tushum; sabab text := trim(coalesce(p ->> 'sabab', '')); px jsonb;
begin
  perform public.sayt_admin(c);
  select * into d from public.davlat_tushum where id = (p ->> 'id')::bigint and not bekor;
  if d.id is null then perform public.xato('Topilmadi'); end if;
  if length(sabab) < 3 then perform public.xato('Sababini yozing'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;   -- 59-qism: har safar PIN
  update public.tolovlar set bekor = true, bekor_sabab = 'Davlat partiyasi bekor: ' || sabab, bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where davlat_tushum_id = d.id and not bekor;
  update public.davlat_tushum set bekor = true, bekor_sabab = sabab, bekor_vaqt = now() where id = d.id;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_zarartasdiq(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); r record; y public.yozilishlar; k bigint; n int := 0; jami bigint := 0; v_oy date; px jsonb;
begin
  perform public.sayt_admin(c);
  if jsonb_typeof(p -> 'royxat') is distinct from 'array' or jsonb_array_length(p -> 'royxat') = 0 then perform public.xato('O''quvchi tanlanmagan'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;   -- 59-qism: har safar PIN
  for r in select distinct on (q ->> 'id') q ->> 'id' kod, (q ->> 'summa')::bigint summa from jsonb_array_elements(p -> 'royxat') q order by q ->> 'id' loop
    select * into y from public.yozilishlar where kod = r.kod for update;
    if y.id is null then perform public.xato('O''quvchi topilmadi: ' || coalesce(r.kod, '')); end if;
    perform public.hisobla(y.id);
    select avto_zarar into k from public.balans where yozilish_id = y.id;
    if coalesce(k, 0) = 0 then perform public.xato_kod(r.kod || ': tasdiq kutayotgan qarz yo''q (to''langan, tasdiqlangan yoki o''quvchi qaytgan). Sahifani yangilang', 'ESKIRGAN'); end if;
    if k is distinct from r.summa then perform public.xato_kod(format('%s: summa o''zgargan — hozir %s so''m. Sahifani yangilab, qayta tasdiqlang', r.kod, public.som_m(k)), 'ESKIRGAN'); end if;
    select max(oy) into v_oy from public.oylik_hisob where yozilish_id = y.id and (kut_zarar > 0 or kut_eski > 0);
    insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi, zarar_oy)
    values (y.id, public.bugun(), k, 'Zarar', 'Ketgan o''quvchi qarzi: zarar tasdiqlandi', (c ->> 'xodim')::uuid, v_oy);
    n := n + 1; jami := jami + k;
  end loop;
  return jsonb_build_object('soni', n, 'summa', jami);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyyop(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); n int; px jsonb;
begin
  perform public.sayt_admin(c);
  if v_oy is null then perform public.xato('Oy tanlanmagan'); end if;
  if v_oy >= public.joriy_oy() then perform public.xato('Faqat tugagan oyni yopish mumkin'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato(public.oy_nomi(v_oy) || ' allaqachon yopilgan'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;   -- 59-qism: har safar PIN
  if coalesce((p ->> 'qism')::boolean, false) then
    -- avval hamma qayta hisoblanadi (bo'lib-bo'lib), tugagach oy muzlatiladi; chala qolsa — oy ochiqligicha turadi
    if not coalesce((p ->> 'davom')::boolean, false) then perform public.hisob_navbatga(); end if;
    n := public.hisob_navbat_ishla(1500);
    if n > 0 then return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'yopildi', false, 'jami', (select count(*) from public.yozilishlar), 'qoldi', n); end if;
    n := public.oyni_muzlat(v_oy, (c ->> 'xodim')::uuid);
  else n := public.oyni_yop(v_oy, (c ->> 'xodim')::uuid); end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'qator', n, 'yopildi', true, 'qoldi', 0);
end $function$;

CREATE OR REPLACE FUNCTION public.tolovqosh_(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_usul text := coalesce(nullif(p ->> 'usul', ''), 'Naqd'); s bigint := round(nullif(p ->> 'summa', '')::numeric);
  tid bigint; b public.balans; oo record; v_fish text; kassir boolean := coalesce((c ->> 'kassir')::boolean, false); v_sana date; v_zoy date; px jsonb;
begin
  perform public.sayt_kassa(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if v_usul not in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar') then perform public.xato('To''lov usuli noto''g''ri'); end if;
  if kassir and v_usul in ('Davlat', 'Zarar') then perform public.xato_kod('«' || v_usul || '» ni faqat admin yozadi', 'RUXSAT'); end if;
  v_sana := case when kassir then public.bugun() else coalesce(nullif(p ->> 'sana', '')::date, public.bugun()) end;
  if v_sana > public.bugun() then perform public.xato('Sana kelajakda bo''lmasin'); end if;
  if v_usul = 'Zarar' then
    select * into b from public.balans where yozilish_id = y.id;
    s := coalesce(s, nullif(b.qarz, 0), b.avto_zarar);
    if coalesce(b.avto_zarar, 0) > 0 then select max(oy) into v_zoy from public.oylik_hisob where yozilish_id = y.id and (kut_zarar > 0 or kut_eski > 0); end if;
  end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  if s > 100000000 then perform public.xato('Summa juda katta'); end if;
  if v_usul = 'Zarar' then px := public.amal_pin(p); if px is not null then return px; end if; end if;   -- 59-qism: zararga chiqarish — PIN bilan
  insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi, zarar_oy)
  values (y.id, v_sana, s, v_usul, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid, v_zoy) returning id into tid;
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
        case when coalesce(b.qarz, 0) + coalesce(b.avto_zarar, 0) > 0 then '❗ Qolgan qarz: ' || replace(to_char(b.qarz + b.avto_zarar, 'FM999G999G999'), ',', ' ') || ' so''m' else '✅ Qarz yo''q. Rahmat!' end), 'tolov');
    end loop;
  end if;
  return jsonb_build_object('qator', tid, 'summa', s,
    'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tid), ''),
    'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                     from public.tolov_taqsimot t where t.tolov_id = tid), ''));
end $function$;

CREATE OR REPLACE FUNCTION public.bir_marta(p_amal text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); k text := nullif(trim(coalesce(p ->> 'amalKalit', '')), ''); kim uuid := (c ->> 'xodim')::uuid; r jsonb;
begin
  if k is not null then
    perform pg_advisory_xact_lock(hashtext('amal_' || k));   -- birinchi so'rov hali tugamagan bo'lsa — kutadi
    select natija into r from public.amal_kalitlari where kalit = k and amal = p_amal and xodim_id = kim;
    if found then return r; end if;
  end if;
  r := case p_amal when 'tolovqosh' then public.tolovqosh_(p) when 'davlattolov' then public.davlattolov_(p)
                   when 'oylikber' then public.oylikber_(p) when 'xarajatqosh' then public.xarajatqosh_(p) end;
  if k is not null and not coalesce(r ? 'pinXato', false) then insert into public.amal_kalitlari (kalit, amal, xodim_id, natija) values (k, p_amal, kim, r); end if;
  return r;
end $function$;
