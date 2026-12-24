-- 58-qism (foydalanuvchi so'rovi, 24.12.2026): xato kiritilgan guruh tarixini tuzatish; shu tuzatish va oyni qayta ochishda har safar PIN
--   • ketgan / qaytgan / guruh almashgan sana tuzatiladi, xato qator olib tashlanadi; saqlashdan oldin summalar farqi ko'rinadi
--   • yopiq oyga tegsa ham oy yopiqligicha qoladi, faqat shu o'quvchi qayta hisoblanadi
create or replace function public.azolik_json(p_y int) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'g', g.nom, 'b', a.boshlanish, 't', a.tugash, 's', a.sabab) order by a.boshlanish, a.id), '[]')
    from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = p_y $$;

-- Guruh tarixini tuzatish: p = { id: kod, belgi: ochilgandagi holat (azolik), qator: [{ id?, g, b, t }], izoh, tekshir, pin }
--   tekshir = true — hech narsa saqlanmaydi, faqat summalar qanday o'zgarishi qaytadi. Ro'yxatda yo'q qator o'chiriladi (jurnalda qoladi).
create or replace function public.sayt_tarixsaqla(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); y public.yozilishlar; tek boolean := coalesce((p ->> 'tekshir')::boolean, false); px jsonb; eski jsonb; yangi jsonb; oldin jsonb; keyin jsonb;
  q jsonb; r record; n int; i int := 0; ob date; ot date; og int; v_b date; v_t date; v_g int; bosh1 date; m date; belgi int; javob jsonb; xb date := public.bugun() + 60;
  ids int[] := '{}'; b_ date[] := '{}'; t_ date[] := '{}'; g_ int[] := '{}'; nomlar text[] := '{}'; bosliq jsonb := '[]'; yopiq date[] := '{}'; matn text; izoh text := trim(coalesce(p ->> 'izoh', ''));
begin
  perform public.sayt_admin(c);
  if not tek then px := public.amal_pin(p); if px is not null then return px; end if; end if;
  select * into y from public.yozilishlar where kod = p ->> 'id' for update;
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  eski := public.azolik_json(y.id);
  if eski is distinct from p -> 'belgi' then perform public.xato_kod('Guruh tarixi shu orada o''zgargan. Oynani yopib, qayta oching', 'ESKIRGAN'); end if;
  if jsonb_typeof(p -> 'qator') is distinct from 'array' or jsonb_array_length(p -> 'qator') = 0 then perform public.xato('Kamida bitta qator qolsin'); end if;
  n := jsonb_array_length(p -> 'qator');
  if n > 30 then perform public.xato('Qatorlar juda ko''p'); end if;

  -- 1) Qatorlarni tekshirish (sana tartibida)
  for q in select e from jsonb_array_elements(p -> 'qator') e order by nullif(e ->> 'b', '') nulls first loop
    i := i + 1; v_b := nullif(q ->> 'b', '')::date; v_t := nullif(q ->> 't', '')::date;
    select id into v_g from public.guruhlar where fan_id = y.fan_id and nom = q ->> 'g' order by (holat = 'Faol') desc, id limit 1;
    if v_g is null then perform public.xato(format('%s-qator: guruh tanlanmagan', i)); end if;
    if v_b is null then perform public.xato(format('%s-qator: qaysi kundan ekanini yozing', i)); end if;
    if v_b < date '2020-01-01' or v_b > xb or v_t > xb then perform public.xato(format('%s-qator: sana noto''g''ri (%s)', i, to_char(case when v_t > xb then v_t else v_b end, 'DD.MM.YYYY'))); end if;
    if v_t < v_b then perform public.xato(format('%s-qator: tugagan kun (%s) boshlangan kundan (%s) oldin', i, to_char(v_t, 'DD.MM.YYYY'), to_char(v_b, 'DD.MM.YYYY'))); end if;
    if i > 1 then
      if ot is null then perform public.xato(format('%s-qator tugamagan, lekin undan keyin yana qator bor. Tugagan kunini yozing', i - 1)); end if;
      if v_b <= ot then perform public.xato(format('Sanalar ustma-ust tushgan: %s-qator %s gacha, %s-qator %s dan. Keyingisi %s yoki undan keyin boshlansin',
        i - 1, to_char(ot, 'DD.MM.YYYY'), i, to_char(v_b, 'DD.MM.YYYY'), to_char(ot + 1, 'DD.MM.YYYY'))); end if;
      if v_b > ot + 1 then bosliq := bosliq || jsonb_build_array(jsonb_build_object('b', ot + 1, 't', v_b - 1)); end if;
    end if;
    ot := v_t;
    ids := ids || case when exists (select 1 from public.azolik where id = nullif(q ->> 'id', '')::int and yozilish_id = y.id) and not nullif(q ->> 'id', '')::int = any (ids) then (q ->> 'id')::int else 0 end;
    b_ := b_ || v_b; t_ := t_ || v_t; g_ := g_ || v_g;
  end loop;
  if v_t is not null and v_t > public.bugun() then perform public.xato('Ketgan sana kelajakda bo''lmaydi. Hali o''qiyotgan bo''lsa, oxirgi qatorning tugagan kunini bo''sh qoldiring'); end if;

  -- 2) Yopilgan oylardan qaysilariga tegadi (oy yopiqligicha qoladi, faqat shu o'quvchining o'sha oyi qayta hisoblanadi)
  for m in select oy from public.oy_yopish order by oy loop
    if exists (select 1 from generate_series(m, public.oy_oxiri(m), interval '1 day') k
                where (select a.guruh_id from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= k::date and (a.tugash is null or a.tugash >= k::date) order by a.boshlanish desc, a.id desc limit 1)
                      is distinct from (select g_[j] from generate_subscripts(g_, 1) j where b_[j] <= k::date and (t_[j] is null or t_[j] >= k::date) limit 1)) then
yopiq := yopiq || m;
    end if;
  end loop;

  begin
    oldin := public.hisob_surati(y.id);
    perform set_config('app.tarix_tahrir', 'on', true), set_config('app.yopiq_tuzat', 'on', true);
    delete from public.azolik where yozilish_id = y.id and not id = any (ids);
    select min((e ->> 'b')::date) into bosh1 from jsonb_array_elements(eski) e;
    for i in 1 .. n loop
      -- tugash sababi: keyingi kuni boshqa guruhda davom etsa — «o'tdi», aks holda — «ketdi»
      matn := case when t_[i] is null then null when i < n and b_[i + 1] = t_[i] + 1 and g_[i + 1] <> g_[i] then 'otdi' else 'ketdi' end;
      if ids[i] > 0 then
        update public.azolik set guruh_id = g_[i], boshlanish = b_[i], tugash = t_[i], sabab = matn
         where id = ids[i] and (guruh_id, boshlanish, tugash, sabab) is distinct from (g_[i], b_[i], t_[i], case when tugash is not distinct from t_[i] and i = n then sabab else matn end);
      else insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) values (y.id, g_[i], b_[i], t_[i], matn); end if;
    end loop;
    update public.yozilishlar set holat = case when t_[n] is null then 'Faol' else 'Ketgan' end, ketgan_sana = t_[n],
           qoshilgan = case when qoshilgan = bosh1 then b_[1] else qoshilgan end
     where id = y.id and (holat, ketgan_sana, qoshilgan) is distinct from (case when t_[n] is null then 'Faol' else 'Ketgan' end, t_[n], case when qoshilgan = bosh1 then b_[1] else qoshilgan end);
    perform set_config('app.tarix_tahrir', '', true), set_config('app.yopiq_tuzat', '', true);
    update public.oylik_hisob set yopilgan = false where yozilish_id = y.id and oy = any (yopiq);   -- hisobla() ularni yana yopiq qilib yozadi
    perform public.hisobla(y.id);
    yangi := public.azolik_json(y.id); keyin := public.hisob_surati(y.id);
    if (select jsonb_agg(e - 'id') from jsonb_array_elements(yangi) e) is not distinct from (select jsonb_agg(e - 'id') from jsonb_array_elements(eski) e) then perform public.xato('O''zgarish yo''q'); end if;
    -- shu guruhda bo'lmagan kunlarga qo'yilgan «Keldi» belgilari — sana xato bo'lishi mumkin
    select count(*) into belgi from public.davomat v join public.darslar d on d.id = v.dars_id
     where v.yozilish_id = y.id and v.keldi and d.holat = 'rejada'
       and not exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana));
    javob := jsonb_build_object('oldin', oldin, 'keyin', keyin, 'bosliq', bosliq, 'belgi', belgi, 'ketgan', t_[n], 'yopiq', (select coalesce(jsonb_agg(public.oy_matn(o)), '[]') from unnest(yopiq) o));
    if tek then raise exception using errcode = 'TKSHR'; end if;   -- faqat ko'rish: shu blokdagi hamma o'zgarish bekor bo'ladi
  exception when sqlstate 'TKSHR' then return javob || '{"tekshir": true}';
  end;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'azolik', 'Guruh tarixi tuzatildi', y.kod, jsonb_build_object('tarix', eski, 'hisob', oldin),
          jsonb_build_object('tarix', yangi, 'hisob', keyin, 'izoh', nullif(izoh, '')));
  return javob || '{"saqlandi": true}';
end $$;

revoke execute on function public.azolik_json(int), public.sayt_tarixsaqla(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_tarixsaqla(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.ochirish_taqiq()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if tg_table_name = 'azolik' and tg_op = 'DELETE' and current_setting('app.tarix_tahrir', true) = 'on' then return old; end if;   -- 58-qism: faqat sayt_tarixsaqla (jurnalda qoladi)
  raise exception 'O''chirish taqiqlangan (%): yozuvni bekor qiling yoki "Ketgan" qiling', tg_table_name; end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyoch(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); sabab text := trim(coalesce(p ->> 'sabab', '')); n int; px jsonb;
begin
  perform public.sayt_admin(c);
  if not public.oy_yopiqmi(v_oy) then perform public.xato('Bu oy yopilmagan'); end if;
  if length(sabab) < 3 then perform public.xato('Nima uchun ochilayotganini yozing'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;   -- 58-qism: har safar PIN
  delete from public.oy_yopish where oy = v_oy;
  update public.oylik_hisob set yopilgan = false where oy = v_oy;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'oy_yopish', 'Oy qayta ochildi', public.oy_matn(v_oy), null, jsonb_build_object('sabab', sabab));
  n := public.hisob_navbatga();
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'jami', n, 'qoldi', public.hisob_navbat_ishla(1500));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oquvchi(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; t public.talaba_v; oy date := public.joriy_oy(); oylar date[];
begin
  select * into t from public.talaba_v where kod = p ->> 'id';
  if t.id is null or not (adm or t.guruh_id = any (public.sayt_guruh_ids(c))) then perform public.xato('O''quvchi topilmadi'); end if;
  select array_agg(m::date order by m) into oylar from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, oy), oy + interval '1 month', interval '1 month') m;
  return jsonb_build_object(
    't', public.talaba_json(t, adm, oy) || jsonb_build_object(
          'tarix', (select coalesce(jsonb_agg(jsonb_build_array(a.boshlanish, g.nom, 'Faol') order by a.boshlanish), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id)
                || (select coalesce(jsonb_agg(jsonb_build_array(a.tugash, g.nom, 'Ketgan')), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id and a.sabab = 'ketdi'),
          'azolik', case when adm then public.azolik_json(t.id) end,
          'dav', (select coalesce(jsonb_object_agg(public.oy_matn(m), (select foiz from public.dav_oy(m) d where d.yozilish_id = t.id)), '{}') from unnest(oylar) m),
          'oyHisob', case when adm then public.oy_hisobi(t.id) end,
          'ch', case when adm then (select coalesce(jsonb_object_agg(public.oy_matn(h.oy), h.summa), '{}') from public.oylik_hisob h where h.yozilish_id = t.id) end,
          'narx', case when adm then (select jsonb_object_agg(public.oy_matn(m), (select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= m order by n.oydan desc limit 1)) from unnest(oylar) m) end),
    'tolovlar', case when adm then coalesce((select jsonb_agg(jsonb_build_object('sana', tl.sana, 'summa', tl.summa, 'usul', tl.usul, 'izoh', coalesce(tl.izoh, ''), 'bekor', tl.bekor,
                   'taq', (select string_agg(case when tq.avans then 'avans ' when tq.oy is null then 'eski qarz ' else to_char(tq.oy, 'MM.YYYY') || ': ' end || tq.summa, ', ')
                             from public.tolov_taqsimot tq where tq.tolov_id = tl.id)) order by tl.sana, tl.id)
                 from public.tolovlar tl where tl.yozilish_id = t.id), '[]') end,
    'oylar', (select jsonb_agg(public.oy_matn(m) order by m) from unnest(oylar) m), 'joriy', public.oy_matn(oy));
end $function$;

