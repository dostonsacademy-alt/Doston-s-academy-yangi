-- 60-qism: ustozga ulushdan tashqari qo'shimcha haq (masalan guruhga qaragani uchun).
-- xarajatlar'ga ustoz bilan yoziladi: ustozning «Markaz berishi kerak» hisobiga qo'shiladi va shu oy foydasidan bir marta ayiriladi.
-- Pul keyin odatdagidek «Oylik berish» bilan beriladi; kassada chiqim o'shanda sanaladi. Yopiq oyga yozish va undan bekor qilish — PIN bilan.
alter table public.xarajatlar add column oqituvchi_id uuid references public.xodimlar (id);
alter table public.xarajatlar drop constraint xarajatlar_turi_check;
alter table public.xarajatlar add constraint xarajatlar_turi_check check (turi in ('Ijara', 'Kommunal', 'Maosh', 'Reklama', 'Jihoz', 'Soliq', 'Boshqa', 'Ustozga qo''shimcha'));
alter table public.xarajatlar add constraint xarajatlar_ustoz check ((turi = 'Ustozga qo''shimcha') = (oqituvchi_id is not null));
create index xarajatlar_ustoz on public.xarajatlar (oqituvchi_id, oy) where oqituvchi_id is not null;

create function public.qoshimcha_json(p_oqt uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'sana', q.sana, 'ism', x.ism, 'oy', public.oy_matn(q.oy), 'summa', q.summa, 'izoh', coalesce(q.izoh, ''), 'yopiq', public.oy_yopiqmi(q.oy)) order by q.sana desc, q.id desc), '[]')
    from public.xarajatlar q join public.xodimlar x on x.id = q.oqituvchi_id where not q.bekor and (p_oqt is null or q.oqituvchi_id = p_oqt) $$;

create function public.qoshimchaqosh_(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; v_oy date := public.oy_sana(p ->> 'oy'); s bigint := nullif(regexp_replace(coalesce(p ->> 'summa', ''), '\D', '', 'g'), '')::bigint;
  v_izoh text := trim(coalesce(p ->> 'izoh', '')); px jsonb; v_id bigint;
begin
  perform public.sayt_admin(c);
  select * into x from public.xodimlar where ism = p ->> 'ism' and faol and ochirilgan_vaqt is null and oqt_uchun is null order by (rol = 'oqituvchi') desc limit 1;
  if x.id is null then perform public.xato('O''qituvchini tanlang'); end if;
  if v_oy is null or v_oy > public.joriy_oy() or v_oy < coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy) then perform public.xato('Oy noto''g''ri'); end if;
  if coalesce(s, 0) <= 0 then perform public.xato('Summani so''mda yozing'); end if;
  if s > 100000000 then perform public.xato('Summa juda katta'); end if;
  if length(v_izoh) < 3 then perform public.xato('Nima uchun berilishini yozing'); end if;
  if public.oy_yopiqmi(v_oy) then   -- yopiq oyga faqat PIN bilan
    px := public.amal_pin(p); if px is not null then return px; end if;
    perform set_config('app.yopiq_tuzat', 'on', true);
  end if;
  insert into public.xarajatlar (oy, turi, summa, izoh, kim, oqituvchi_id) values (v_oy, 'Ustozga qo''shimcha', s, v_izoh, (c ->> 'xodim')::uuid, x.id) returning id into v_id;
  perform set_config('app.yopiq_tuzat', '', true);
  return jsonb_build_object('id', v_id, 'summa', s, 'qoldiq', coalesce((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint, 0));
end $$;
create function public.sayt_qoshimchaqosh(p jsonb) returns jsonb language sql security definer set search_path = public as $$ select public.bir_marta('qoshimchaqosh', p) $$;
revoke all on function public.qoshimcha_json(uuid), public.qoshimchaqosh_(jsonb), public.sayt_qoshimchaqosh(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_qoshimchaqosh(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.ledger(p_oqt uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with oylar as (
    select generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01'), public.joriy_oy(), interval '1 month')::date oy),
  u as (
    select t.ulush_oyi oy, sum(t.ulush) ulush, sum(t.ulush) filter (where y.reestr) ur,
           sum(t.ulush) filter (where t.oy < t.ulush_oyi) kech, sum(t.ulush) filter (where t.oy < t.ulush_oyi and y.reestr) kr
      from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id
     where t.oqituvchi_id = p_oqt and t.ulush_oyi is not null group by 1),
  b as (select oy, sum(summa) berildi from public.oyliklar where oqituvchi_id = p_oqt and not bekor group by 1),
  k as (select oy, sum(summa) qosh from public.xarajatlar where oqituvchi_id = p_oqt and not bekor group by 1),   -- 60-qism: ulushdan tashqari qo'shimcha haq
  q as (
    select o.oy, coalesce(k.qosh, 0) qosh, coalesce(u.ulush, 0) ulush, coalesce(u.ur, 0) ur, coalesce(u.kech, 0) kech, coalesce(u.kr, 0) kr, coalesce(b.berildi, 0) berildi,
           sum(coalesce(u.ulush, 0) + coalesce(k.qosh, 0) - coalesce(b.berildi, 0)) over (order by o.oy) qoldiq
      from oylar o left join u on u.oy = o.oy left join b on b.oy = o.oy left join k on k.oy = o.oy)
  select coalesce(jsonb_agg(jsonb_build_object('oy', public.oy_matn(oy), 'oldingi', qoldiq - ulush - qosh + berildi, 'qosh', qosh, 'ulush', ulush, 'kech', kech,
           'uR', ur, 'kR', kr, 'uO', ulush - ur, 'kO', kech - kr, 'berildi', berildi, 'qoldiq', qoldiq) order by oy), '[]') from q
$function$;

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
  if tg_table_name = 'xarajatlar' and tg_op <> 'DELETE' and current_setting('app.yopiq_tuzat', true) = 'on' then   -- 60-qism: ustozga qo'shimcha haq (PIN bilan)
    if new.oqituvchi_id is not null then return new; end if;
  end if;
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

CREATE OR REPLACE FUNCTION public.sayt_foyda(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy()); ox date := public.oy_oxiri(v_oy);
begin
  perform public.sayt_admin(c);
  return public.foyda_oy(v_oy) || jsonb_build_object(
    'turlar', '["Ijara","Kommunal","Maosh","Reklama","Jihoz","Soliq","Boshqa"]'::jsonb,
    'xarajatlar', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'sana', x.sana, 'turi', x.turi, 'summa', x.summa, 'izoh', coalesce(x.izoh, ''), 'oqt', (select ism from public.xodimlar where id = x.oqituvchi_id), 'kim', coalesce(k.ism, ''),
                    'bekor', x.bekor, 'sabab', coalesce(x.bekor_sabab, '')) order by x.bekor, x.sana desc, x.id desc)
                  from public.xarajatlar x left join public.xodimlar k on k.id = x.kim where x.oy = v_oy), '[]'),
    -- pul oqimi: shu oy ichida kassaga kirgan va chiqqan pul (qaysi oy uchun bo'lishidan qat'i nazar)
    'kassa', jsonb_build_object(
      'kirim', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and ox),
      'oyliklar', (select coalesce(sum(summa), 0) from public.oyliklar where not bekor and sana between v_oy and ox),
      'xarajat', (select coalesce(sum(summa), 0) from public.xarajatlar where not bekor and oqituvchi_id is null and sana between v_oy and ox)),
    -- reestr: oy tugamaguncha davomat bo'yicha prognoz (hozirgi davomat foizi bilan qolgan darslarga kelsa)
    'reestrProg', coalesce((public.oy_tahlil(v_oy) -> 'R' ->> 'prog')::bigint, 0),
    'oylikShuOy', (select coalesce(sum(summa), 0) from public.oyliklar where not bekor and oy = v_oy),
    'dinamika', (select jsonb_agg(public.foyda_oy(m::date) order by m)
                   from generate_series(greatest(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy), (v_oy - interval '5 month')::date), v_oy, interval '1 month') m));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyligim(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); oid uuid := coalesce((c ->> 'oqt')::uuid, (c ->> 'xodim')::uuid);
begin
  return jsonb_build_object('ism', (select ism from public.xodimlar where id = oid),
    'ulush', coalesce((select ulush_foiz from public.oqituvchi_ulush where xodim_id = oid and oydan <= public.joriy_oy() order by oydan desc limit 1), 0),
    'rUlush', public.soz_son('REESTR_ULUSH', 30), 'ledger', public.ledger(oid),
    'qoshimcha', public.qoshimcha_json(oid),
    'oyliklar', coalesce((select jsonb_agg(jsonb_build_object('sana', sana, 'oy', public.oy_matn(oy), 'summa', summa, 'izoh', coalesce(izoh, '')) order by sana desc)
                 from public.oyliklar where oqituvchi_id = oid and not bekor), '[]'));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oqituvchilar(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('joriy', public.oy_matn(public.joriy_oy()), 'oylar', public.oylar_ruyxati(),
    'oqt', coalesce((select jsonb_agg(jsonb_build_object('ism', x.ism, 'login', case when x.auth_id is not null then x.login else '' end, 'rol', x.rol,
              'fan', coalesce((select string_agg(distinct f.nom, ', ') from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id = x.id), ''),
              'ulush', coalesce((select ulush_foiz from public.oqituvchi_ulush u where u.xodim_id = x.id and u.oydan <= public.joriy_oy() order by oydan desc limit 1), 0),
              'ulushYoz', exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id),
              'tel', coalesce(x.telefon, ''), 'tg', x.telegram_id is not null,
              'guruhlar', coalesce((select jsonb_agg(g.nom || ' (' || f.nom || ')' order by f.tartib, g.nom) from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id = x.id and g.holat = 'Faol'), '[]'),
              'ledger', public.ledger(x.id), 'qoldiq', coalesce((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint, 0)) order by x.ism)
            from public.xodimlar x where x.faol and x.ochirilgan_vaqt is null and x.oqt_uchun is null
              and (x.rol = 'oqituvchi' or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id))), '[]'),
    'qoshimcha', public.qoshimcha_json(null),
    'oyliklar', coalesce((select jsonb_agg(jsonb_build_object('q', o.id, 'sana', o.sana, 'ism', x.ism, 'oy', public.oy_matn(o.oy), 'summa', o.summa, 'izoh', coalesce(o.izoh, ''),
              'xabar', coalesce(o.xabar_holati, '')) order by o.sana desc, o.id desc) from public.oyliklar o join public.xodimlar x on x.id = o.oqituvchi_id where not o.bekor), '[]'));
end $function$;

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
           'matn', 'Sanalar: ' || (select string_agg(to_char(x::date, 'DD.MM'), ', ') from jsonb_array_elements_text(v -> 'belgilanmagan') x) || case when v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01')
                  then '. Ustoz davomatni olmagan (reestr belgisi Kelajak edu''dan alohida tushadi).' else '. Reestr o''quvchilari puli shu darslarga bog''liq.' end,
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
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'kelajak',
             'sarl', case when s.v is null then 'Kelajak edu hali yangilanmagan' else 'Kelajak edu ' || (public.bugun() - (s.v at time zone 'Asia/Tashkent')::date) || ' kundan beri yangilanmagan' end,
             'matn', 'Reestr davomati va puli Kelajak edu''dan olinadi. Kompyuterda kelajak.uzedu.uz ga kiring — kengaytma o''zi yangilaydi.', 'havola', '#/kelajak'))
           from (select max(vaqt) v from public.kelajak_sinx) s
          where exists (select 1 from public.kelajak_kalit where faol) and (s.v is null or s.v < now() - interval '3 days')), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := coalesce((select jsonb_build_array(jsonb_build_object('tur', 'zarar', 'sarl', count(*) || ' ta ketgan o''quvchi qarzi tasdiq kutmoqda: ' || public.som_m(sum(t.kut)) || ' so''m',
                              'matn', 'Hisob-kitobini ko''rib, zararga o''tkazing yoki to''lovini yozing', 'havola', '#/qarzdorlar?b=kut'))
                              from public.talaba_v t where t.kut > 0 having count(*) > 0), '[]') || diq;
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta so''rov kutilmoqda', 'matn', 'Botga ulanish yoki kursga yozilish arizasi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda'
                                    union all select id from public.kurs_ariza where holat = 'kutilmoqda') z having count(*) > 0), '[]');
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
                 'belgilandi', public.dars_otildi(d.id),
                 'reestrKeldi', (select count(*) from public.davomat v where v.dars_id = d.id and v.keldi and v.manba = 'kelajak_edu')) order by g.dars_vaqti)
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
          'kut', (select coalesce(sum(kut_zarar), 0) from h),
          'ulush', (select coalesce(sum(ulush), 0) from public.tolov_taqsimot where ulush_oyi = v_oy)),
      'qarzdor', jsonb_build_object('soni', (select count(*) from qd), 'summa', (select coalesce(sum(qarz), 0) from qd)),
      'bugunKassa', coalesce((select jsonb_object_agg(usul, s) from kassa where sana = b), '{}'),
      'kunlikKassa', (select jsonb_agg(coalesce((select sum(s) from kassa where kassa.sana = d::date), 0) order by d) from generate_series(v_oy, public.oy_oxiri(v_oy), interval '1 day') d),
      'haftaKassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between b - 6 and b),
      'oqtBerish', (select coalesce(sum((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint), 0) from public.xodimlar x
                     where exists (select 1 from public.tolov_taqsimot t where t.oqituvchi_id = x.id) or exists (select 1 from public.oyliklar o where o.oqituvchi_id = x.id) or exists (select 1 from public.xarajatlar q where q.oqituvchi_id = x.id)),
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
                   when 'oylikber' then public.oylikber_(p) when 'xarajatqosh' then public.xarajatqosh_(p) when 'qoshimchaqosh' then public.qoshimchaqosh_(p) end;
  if k is not null and not coalesce(r ? 'pinXato', false) then insert into public.amal_kalitlari (kalit, amal, xodim_id, natija) values (k, p_amal, kim, r); end if;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_xarajatbekor(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); x public.xarajatlar; px jsonb;
begin
  perform public.sayt_admin(c);
  if length(trim(coalesce(p ->> 'sabab', ''))) < 3 then perform public.xato('Sababini yozing'); end if;
  select * into x from public.xarajatlar where id = (p ->> 'id')::bigint and not bekor;
  if x.oqituvchi_id is not null and public.oy_yopiqmi(x.oy) then   -- 60-qism: yopiq oydagi qo'shimcha haq — PIN bilan
    px := public.amal_pin(p); if px is not null then return px; end if;
    perform set_config('app.yopiq_tuzat', 'on', true);
  end if;
  update public.xarajatlar set bekor = true, bekor_sabab = trim(p ->> 'sabab'), bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where id = (p ->> 'id')::bigint and not bekor;
  if not found then perform public.xato('Xarajat topilmadi'); end if;
  perform set_config('app.yopiq_tuzat', '', true);
  return jsonb_build_object('ok', true);
end $function$;
