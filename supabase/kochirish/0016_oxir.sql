-- ================================================================ Yopilgan oy qulfi
-- Oy yopilgach unga tegishli davomat, test, dars, narx, a'zolik (kelish / ketish / o'tish sanasi) va to'lov sanasi
-- o'zgartirilmaydi. To'lovni bugungi sana bilan yozish mumkin — u yopilgan oy qarzini ham yopadi (FIFO).
create or replace function public.oy_qulf() returns trigger
language plpgsql security definer set search_path = public as $$
declare s date[] := '{}'; d date;
begin
  if current_setting('app.kochirish', true) = 'on' then return coalesce(new, old); end if;
  case tg_table_name
    when 'davomat' then
      s := array[(select sana from public.darslar where id = case when tg_op = 'DELETE' then old.dars_id else new.dars_id end)];
    when 'test_ballari' then
      s := array[(select sana from public.testlar where id = case when tg_op = 'DELETE' then old.test_id else new.test_id end)];
    when 'testlar', 'darslar', 'tolovlar' then
      if tg_op <> 'INSERT' then s := s || old.sana; end if;
      if tg_op <> 'DELETE' then s := s || new.sana; end if;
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
end $$;
revoke execute on function public.oy_qulf() from public, anon, authenticated;

do $$ declare t text; begin
  foreach t in array array['davomat', 'test_ballari', 'testlar', 'darslar', 'tolovlar', 'narxlar', 'azolik', 'yozilishlar'] loop
    execute format('drop trigger if exists oy_qulf on public.%I', t);
    execute format('create trigger oy_qulf before insert or update or delete on public.%I for each row execute function public.oy_qulf()', t);
  end loop;
end $$;

-- ================================================================ Oyni yopish sahifasi
-- Oylar ro'yxati: holat, yopishdan oldingi tekshiruv (belgilanmagan darslar, narxsiz o'quvchilar), summalar
create or replace function public.sayt_oyyopish(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); b date := public.bugun();
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('joriy', public.oy_matn(public.joriy_oy()), 'oylar', coalesce((
    select jsonb_agg(jsonb_build_object(
      'oy', public.oy_matn(m), 'nom', public.oy_nomi(m), 'joriy', m = public.joriy_oy(),
      'yopiq', y.oy is not null, 'yopdi', coalesce(x.ism, case when y.oy is not null then 'avtomatik' end), 'vaqt', y.vaqt,
      'hisob', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.oy = m),
      'zarar', (select coalesce(sum(h.zarar + h.eski_zarar), 0) from public.oylik_hisob h where h.oy = m),
      'tushgan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.oy = m and t.tolov_id is not null),
      'belgilanmagan', coalesce((select jsonb_agg(jsonb_build_object('fan', z.fan, 'guruh', z.guruh, 'soni', z.n) order by z.fan, z.guruh) from (
          select f.nom fan, g.nom guruh, count(*) n
            from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
           where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m) and d.sana < b
             and not exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)
             and exists (select 1 from public.azolik a where a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))
           group by f.nom, g.nom) z), '[]'),
      'narxsiz', (select count(*) from public.oylik_hisob h join public.yozilishlar yz on yz.id = h.yozilish_id
                   where h.oy = m and h.guruh_id is not null and not yz.reestr
                     and not exists (select 1 from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= m and n.narx > 0)))
      order by m desc)
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') g(mm)
    cross join lateral (select g.mm::date m) mm
    left join public.oy_yopish y on y.oy = mm.m
    left join public.xodimlar x on x.id = y.yopdi), '[]'));
end $$;

create or replace function public.sayt_oyyop(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); n int;
begin
  perform public.sayt_admin(c);
  if v_oy is null then perform public.xato('Oy tanlanmagan'); end if;
  if v_oy >= public.joriy_oy() then perform public.xato('Faqat tugagan oyni yopish mumkin'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato(public.oy_nomi(v_oy) || ' allaqachon yopilgan'); end if;
  n := public.oyni_yop(v_oy, (c ->> 'xodim')::uuid);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'qator', n);
end $$;

create or replace function public.sayt_oyoch(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); sabab text := trim(coalesce(p ->> 'sabab', ''));
begin
  perform public.sayt_admin(c);
  if not public.oy_yopiqmi(v_oy) then perform public.xato('Bu oy yopilmagan'); end if;
  if length(sabab) < 3 then perform public.xato('Nima uchun ochilayotganini yozing'); end if;
  delete from public.oy_yopish where oy = v_oy;
  update public.oylik_hisob set yopilgan = false where oy = v_oy;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'oy_yopish', 'Oy qayta ochildi', public.oy_matn(v_oy), null, jsonb_build_object('sabab', sabab));
  perform public.hammasini_hisobla();
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy));
end $$;

do $$ declare f text; begin
  foreach f in array array['public.sayt_oyyopish(jsonb)', 'public.sayt_oyyop(jsonb)', 'public.sayt_oyoch(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
revoke execute on function public.oy_yopiqmi(date) from public, anon, authenticated;
revoke execute on function public.oy_nomi(date) from public, anon, authenticated;

-- ================================================================ Noyabr qayta ochiladi
-- U 01.12 kechasi avtomatik yopilgan edi (endi admin o'zi tasdiqlaydi). Yangi qoidalar bilan qayta hisoblanadi.
delete from public.oy_yopish where oy = date '2026-11-01';
update public.oylik_hisob set yopilgan = false where oy = date '2026-11-01';
select public.hammasini_hisobla();
