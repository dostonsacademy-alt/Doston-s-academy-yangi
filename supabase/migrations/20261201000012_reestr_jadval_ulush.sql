-- =====================================================================
--  DOSTON ACADEMY — BAZA, 12-qism
--  1) Reestr davomat jadvali (Excel kabi): o'quvchilar × oy kunlari. O'tgan kunlarni ham o'zgartirish mumkin
--     (Kelajak edu'dagi davomatga moslash uchun). O'zgarish jurnalga va pulga darhol ta'sir qiladi (hisob trigger).
--  2) O'qituvchi ulushi tafsiloti: qaysi o'quvchining qaysi to'lovidan, necha foiz, qancha.
-- =====================================================================

-- ---------------------------------------------------------------- 1) Reestr davomat jadvali
create or replace function public.sayt_reestrJadval(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); ox date; narx bigint; q jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  ox := public.oy_oxiri(v_oy);
  select r.narx into narx from public.reestr_narx r where r.oydan <= v_oy order by r.oydan desc limit 1;
  with yz as (
    select y.id, y.kod, o.fish, y.holat, y.ketgan_sana, f.nom fan, f.tartib
      from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
      join public.fanlar f on f.id = y.fan_id
     where y.reestr and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
                                  and (adm or a.guruh_id = any (gids)))),
  -- o'quvchi a'zo bo'lgan kunlardagi darslar
  dr as (
    select yz.id yid, d.id dars_id, d.sana, d.guruh_id, v.keldi,
           exists (select 1 from public.davomat w where w.dars_id = d.id and w.keldi) otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada'
                           and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
                           and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id)
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', yz.kod, 'ism', yz.fish, 'fan', yz.fan, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'ketgan', yz.holat = 'Ketgan',
      -- kun raqami → [keldi (true/false/null), dars o'tilganmi]
      'k', coalesce((select jsonb_object_agg(extract(day from z.sana)::int::text, jsonb_build_array(z.keldi, z.otildi))
                       from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z), '{}'),
      'kel', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi),
      'jami', coalesce(h.dav_jami, (select count(distinct dars_id) from dr where dr.yid = yz.id)),
      'summa', case when adm then h.summa end) order by yz.tartib, g.nom, yz.fish), '[]')
    into q
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.oylik_hisob h on h.yozilish_id = yz.id and h.oy = v_oy;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', adm, 'bugun', public.bugun(),
    'kunlar', extract(day from ox)::int, 'narx', case when adm then narx end,
    'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'qatorlar', q);
end $$;

-- Bitta katak: o'quvchi + sana → keldi / kelmadi. Kelgusi kunlar va yopilgan oylar o'zgarmaydi.
create or replace function public.sayt_reestrBelgila(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; y public.yozilishlar; s date; gid int; d public.darslar;
  v_keldi boolean := (p ->> 'keldi')::boolean; h public.oylik_hisob;
begin
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null or not y.reestr then perform public.xato('Reestr o''quvchi topilmadi'); end if;
  begin s := (p ->> 'sana')::date; exception when others then s := null; end;
  if s is null or v_keldi is null then perform public.xato('Sana va holat kerak'); end if;
  if s > public.bugun() then perform public.xato('Kelgusi kunni belgilab bo''lmaydi'); end if;
  if exists (select 1 from public.oy_yopish where oy = public.oy_boshi(s)) then perform public.xato('Bu oy yopilgan — davomatni o''zgartirib bo''lmaydi'); end if;
  if y.holat = 'Ketgan' and s > y.ketgan_sana then perform public.xato('O''quvchi bu kunda ketgan edi'); end if;
  select a.guruh_id into gid from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= s and (a.tugash is null or a.tugash >= s)
   order by a.boshlanish desc, a.id desc limit 1;
  if gid is null then perform public.xato('O''quvchi bu kuni guruhda emas edi'); end if;
  if not adm and not gid = any (public.sayt_guruh_ids(c)) then perform public.xato_kod('Bu guruh sizniki emas', 'RUXSAT'); end if;
  select * into d from public.darslar where guruh_id = gid and sana = s and holat = 'rejada';
  if d.id is null then perform public.xato('Bu kuni guruhda dars yo''q'); end if;
  insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, y.id, v_keldi, (c ->> 'xodim')::uuid)
  on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = excluded.belgilagan, vaqt = now(), manba = 'sayt';
  select * into h from public.oylik_hisob where yozilish_id = y.id and oy = public.oy_boshi(s);
  return jsonb_build_object('kel', h.dav_kel, 'jami', h.dav_jami, 'summa', case when adm then h.summa end);
end $$;

-- ---------------------------------------------------------------- 2) O'qituvchi ulushi tafsiloti
-- p: { oy, ism (faqat admin — boshqa o'qituvchi) }
create or replace function public.sayt_ulushTafsil(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; oid uuid; v_ism text;
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
begin
  if adm and nullif(p ->> 'ism', '') is not null then
    select id, ism into oid, v_ism from public.xodimlar where ism = p ->> 'ism' and faol order by (rol = 'oqituvchi') desc limit 1;
  else
    oid := coalesce((c ->> 'oqt')::uuid, (c ->> 'xodim')::uuid);
    select ism into v_ism from public.xodimlar where id = oid;
  end if;
  if oid is null then perform public.xato('O''qituvchi topilmadi'); end if;
  return jsonb_build_object('ism', v_ism, 'oy', public.oy_matn(v_oy),
    'foiz', public.ulush_foiz(oid, v_oy, false), 'rFoiz', public.ulush_foiz(oid, v_oy, true),
    -- shu oyda berilishi kerak bo'lgan ulushlar (to'lov qaysi oy uchun bo'lsa ham — pul shu oyda tushgan)
    'qatorlar', coalesce((select jsonb_agg(jsonb_build_object(
        'ism', o.fish, 'kod', y.kod, 'fan', f.nom, 'reestr', y.reestr, 'sana', tl.sana, 'usul', tl.usul,
        'uchun', case when t.avans then 'avans' when t.oy is null then 'eski' else public.oy_matn(t.oy) end,
        'summa', t.summa, 'ulush', t.ulush, 'foiz', round(t.ulush * 100.0 / nullif(t.summa, 0)))
        order by y.reestr, o.fish, tl.sana, t.id)
      from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
      join public.fanlar f on f.id = y.fan_id left join public.tolovlar tl on tl.id = t.tolov_id
     where t.oqituvchi_id = oid and t.ulush_oyi = v_oy and t.ulush <> 0), '[]'),
    -- shu oy uchun hisoblangan, lekin hali to'lanmagan — to'langanda ulush qo'shiladi
    'kutilmoqda', coalesce((select jsonb_agg(jsonb_build_object('ism', z.fish, 'kod', z.kod, 'fan', z.fan, 'reestr', z.reestr,
        'hisob', z.summa, 'tolandi', z.tolandi, 'qoldi', z.summa - z.tolandi - z.zarar,
        'kutilganUlush', public.yaxlit((z.summa - z.tolandi - z.zarar) * public.ulush_foiz(oid, v_oy, z.reestr) / 100, 1000)) order by z.reestr, z.fish)
      from (select o.fish, y.kod, f.nom fan, y.reestr, h.summa, h.zarar,
                   coalesce((select sum(tq.summa) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                              where tq.yozilish_id = y.id and tq.oy = v_oy and not tl.bekor and tl.usul <> 'Zarar'), 0) tolandi
              from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
              join public.fanlar f on f.id = y.fan_id
             where h.oqituvchi_id = oid and h.oy = v_oy and h.summa > 0) z
     where z.summa - z.tolandi - z.zarar > 0), '[]'));
end $$;

-- ---------------------------------------------------------------- Ruxsatlar va Mini App
grant execute on function public.sayt_reestrJadval(jsonb), public.sayt_reestrBelgila(jsonb), public.sayt_ulushTafsil(jsonb) to authenticated;

create or replace function public.mini_soro(p_init text, p_amal text, p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; a text := lower(coalesce(p_amal, '')); r jsonb;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato_kod('Siz xodim sifatida ulanmagansiz', 'KIRISH'); end if;
  if a <> all (array['men', 'bosh', 'guruhlar', 'jurnal', 'belgila', 'oquvchilar', 'oquvchi', 'qarzdorlar', 'oquvchisaqla', 'moliyasaqla',
                     'guruhsaqla', 'testlar', 'testqosh', 'tolovlar', 'tolovqosh', 'tolovbekor', 'statistika', 'reestr', 'oqituvchilar',
                     'oqituvchisaqla', 'oylikber', 'oyligim', 'foydalanuvchilar', 'sozlamalar', 'jurnallog', 'sorovlar', 'sorovhal',
                     'bildirishnomalar', 'yangila', 'reestrjadval', 'reestrbelgila', 'ulushtafsil']) then
    perform public.xato_kod('Bu amal Mini App''da yo''q — saytdan foydalaning', 'RUXSAT');
  end if;
  perform set_config('app.tg_xodim', x.id::text, true);
  execute format('select public.%I($1)', 'sayt_' || a) into r using coalesce(p, '{}'::jsonb) - '_tg';
  perform set_config('app.tg_xodim', '', true);
  return r;
end $$;

-- Supabase yangi funksiyalarni anon'ga o'zi ochadi — aniq yopamiz (faqat kirgan xodimlar)
revoke execute on function public.sayt_reestrJadval(jsonb), public.sayt_reestrBelgila(jsonb), public.sayt_ulushTafsil(jsonb) from public, anon;
