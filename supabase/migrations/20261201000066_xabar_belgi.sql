-- =====================================================================
--  DOSTON ACADEMY — 66-qism (foydalanuvchi so'rovi, 27.12.2026): yangi xabar yoki kutayotgan ish bo'lsa, yon panelda «Xabarlar» va o'sha bo'lim qizaradi
--   • Telefonga keladigan eslatmalar (63-qism) endi saytdagi xabarlarga ham tushadi: telefonida yoqmaganlarga ham
--   • Har login faqat o'z xabarini ko'radi va faqat o'zinikini «ko'rildi» qiladi: bildirishnomalar.kimga (null — hamma superadminga, oldingidek)
--   • bolimlar — xabar qaysi bo'limni ko'rishga chaqiryapti (menyu nomi: davomat, qarzdorlar…). Bo'lim ochilsa shu ro'yxatdan chiqadi, xabarning o'zi o'qilgunicha turaveradi
--   • Ish bajarilgan bo'lsa (dars belgilandi, so'rov hal bo'ldi) qizili ko'rilmasa ham o'chadi. Bajarilmasa keyingi eslatma yana qizartiradi
-- =====================================================================
alter table public.bildirishnomalar add column bolimlar text[] not null default '{}';
-- Xabarlar sahifasi ichidagi bo'limlar (Eslatmalar, Reestr, Ota-onalar…): xabar o'z bo'limida ochib ko'rilganmi. «Hammasi» ochilganda o'zgarmaydi: yangi xabar qaysi bo'limda ekani ko'rinib turadi
alter table public.bildirishnomalar add column tab_oqildi boolean not null default false;
update public.bildirishnomalar set tab_oqildi = true where oqildi;
create function public.bildirishnoma_qayta() returns trigger language plpgsql set search_path = '' as $$ begin new.tab_oqildi := false; return new; end $$;
create trigger qayta before update of oqildi on public.bildirishnomalar for each row when (old.oqildi and not new.oqildi) execute function public.bildirishnoma_qayta();   -- kechki reestr xabari yangilansa, yana yangi

-- So'rov xabarlari «So'rovlar» bo'limini qizartiradi (yozadigan funksiyalar o'zgarmaydi)
create function public.bildirishnoma_bolim() returns trigger language plpgsql set search_path = '' as $$
begin
  if new.bolimlar = '{}' and new.turi in ('xodim_sorov', 'ota_ona_sorov', 'ota_ona_matn', 'kurs_ariza') then new.bolimlar := '{sorovlar}'; end if;
  return new;
end $$;
create trigger bolim before insert on public.bildirishnomalar for each row execute function public.bildirishnoma_bolim();

-- Telegram'ga eslatmalar bormaydi: ular telefonning o'ziga keladi, kechqurun esa botning o'z xulosasi bor
create or replace function public.bildirishnoma_bot() returns trigger
language plpgsql security definer set search_path = public as $$
declare x record;
begin
  if new.turi like 'eslatma%' then return new; end if;
  for x in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null
            and (new.kimga is null or id = new.kimga) loop
    perform public.xabar_qosh(x.telegram_id, '🔔 ' || new.sarlavha || coalesce(E'\n' || nullif(new.matn, ''), '') || E'\n\nSaytda: So''rovlar', 'bildirishnoma');
  end loop;
  return new;
end $$;

-- Shu login ko'radigan xabarlar. Admin: umumiylari va o'ziniki; ustoz: faqat o'ziniki; kassir: hech narsa.
-- Admin boshqa ustoz ko'rinishida — hech narsa (ustozning xabarini u o'qib qo'ymasin); o'zining o'qituvchi rolida — faqat o'z darslari haqidagilari
create function public.xabar_meniki(c jsonb) returns setof public.bildirishnomalar language sql stable security definer set search_path = '' as $$
  select b.* from public.bildirishnomalar b
   where b.vaqt >= public.bildirishnoma_chegara() and not coalesce((c ->> 'kassir')::boolean, false)
     and case when (c ->> 'admin')::boolean then b.kimga is null or b.kimga = (c ->> 'xodim')::uuid
              when c ->> 'rol' = 'superadmin' then c ->> 'oqt' = c ->> 'xodim' and b.kimga = (c ->> 'xodim')::uuid and b.turi in ('eslatma_davomat', 'eslatma_eski')
              else b.kimga = (c ->> 'xodim')::uuid end $$;
-- Davomat eslatmasidagi darslarning hammasi belgilab bo'linganmi (bitta xabar bir nechta dars haqida bo'lishi mumkin)
create function public.xabar_hal(m jsonb) returns boolean language sql stable security definer set search_path = '' as $$
  select case when m ? 'darslar' then not exists (select 1 from jsonb_array_elements_text(m -> 'darslar') z(id) join public.darslar d on d.id = z.id::int
                                                   where d.holat = 'rejada' and not public.dars_otildi(d.id)) else coalesce((m ->> 'hal')::boolean, false) end $$;
-- Kutayotgan so'rov qolganmi (turi bo'yicha); so'rov bo'lmagan xabarlar uchun doim ha
create function public.xabar_kutadi(p_turi text) returns boolean language sql stable security definer set search_path = '' as $$
  select case p_turi when 'xodim_sorov' then exists (select 1 from public.xodim_ulanish where holat = 'kutilmoqda') when 'ota_ona_sorov' then exists (select 1 from public.ota_ona_farzand where holat = 'kutilmoqda')
                     when 'ota_ona_matn' then exists (select 1 from public.ota_ona_matn_sorov where holat = 'kutilmoqda') when 'kurs_ariza' then exists (select 1 from public.kurs_ariza where holat = 'kutilmoqda') else true end $$;
-- Belgilar: bildirishnoma — o'qilmagan xabarlar soni, qizil — menyuda qizaradigan bo'limlar, tablar — Xabarlar ichida hali o'z bo'limida ko'rilmagan xabar turlari
create function public.xabar_belgi(c jsonb) returns jsonb language sql stable security definer set search_path = '' as $$
  with x as materialized (select b.turi, b.oqildi, b.tab_oqildi, b.bolimlar from public.xabar_meniki(c) b where (not b.oqildi or not b.tab_oqildi or b.bolimlar <> '{}') and not public.xabar_hal(b.malumot))
  select jsonb_build_object('bildirishnoma', (select count(*) from x where not oqildi),
    'tablar', coalesce((select jsonb_agg(t.turi order by t.turi) from (select distinct turi from x where not tab_oqildi) t where public.xabar_kutadi(t.turi)), '[]'),
    'qizil', coalesce((select jsonb_agg(distinct q.b) from x, unnest(x.bolimlar) q(b)
       where q.b <> 'sorovlar' or exists (select 1 from unnest(array['xodim_sorov', 'ota_ona_sorov', 'ota_ona_matn', 'kurs_ariza']) z where public.xabar_kutadi(z))), '[]')) $$;

-- Sayt: belgilarni yangilash; korildi — hozir ochilgan bo'lim, uning qizili o'chadi
create function public.sayt_belgilar(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = '' as $$
declare c jsonb := public.sayt_ctx(p); k text := p ->> 'korildi';
begin
  if coalesce(k, '') <> '' then
    update public.bildirishnomalar b set bolimlar = array_remove(b.bolimlar, k) where k = any (b.bolimlar) and b.id in (select id from public.xabar_meniki(c));
  end if;
  return public.xabar_belgi(c) || jsonb_build_object('sorovSoni', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
     + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda') + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') else 0 end);
end $$;

-- Xabarlar sahifasi: endi ustozlarga ham (faqat o'ziniki). oqildi: faqat ekranda ko'rsatilganlari (oqilganTuri — ochiq turgan filtr, gacha — eng yangisi) o'qilgan bo'ladi
create or replace function public.sayt_bildirishnomalar(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = 'public' as $$
declare c jsonb := public.sayt_ctx(p);
begin
  if coalesce((c ->> 'kassir')::boolean, false) then perform public.xato_kod('Xabarlar admin va o''qituvchilar uchun', 'RUXSAT'); end if;
  if coalesce((p ->> 'oqildi')::boolean, false) then
    update public.bildirishnomalar set oqildi = true, tab_oqildi = tab_oqildi or coalesce(p ->> 'oqilganTuri', '') <> '' where not (oqildi and tab_oqildi) and id <= coalesce((p ->> 'gacha')::bigint, 9223372036854775807)
       and turi like coalesce(p ->> 'oqilganTuri', '') || '%' and id in (select id from public.xabar_meniki(c));
  end if;
  return public.xabar_belgi(c) || jsonb_build_object(
    'oqilmagan', public.xabar_belgi(c) -> 'bildirishnoma',
    'royxat', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'turi', turi, 'sarlavha', sarlavha, 'matn', coalesce(matn, ''), 'havola', coalesce(havola, ''),
                 'oqildi', oqildi or hal, 'tabOqildi', tab_oqildi or hal, 'hal', hal, 'vaqt', vaqt, 'malumot', malumot) order by id desc)
                 from (select b.*, public.xabar_hal(b.malumot) hal from public.xabar_meniki(c) b where (p ->> 'turi') is null or b.turi like (p ->> 'turi') || '%' order by b.id desc limit 60) b), '[]'));
end $$;

-- Menyu: bildirishnoma soni endi shu loginniki, yoniga qizil bo'limlar qo'shildi
CREATE OR REPLACE FUNCTION public.sayt_men(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  return public.xabar_belgi(c) || jsonb_build_object(   -- bildirishnoma (o'qilmagan xabarlar) va qizil (ko'rilishi kerak bo'lgan bo'limlar)
    'foy', jsonb_build_object('login', c ->> 'login', 'ism', c ->> 'ism',
                              'rol', case c ->> 'rol' when 'superadmin' then 'admin' when 'kassir' then 'kassir' else 'oqituvchi' end, 'oqituvchi', c ->> 'ism'),
    'sifatida', c ->> 'sifatida', 'admin', (c ->> 'admin')::boolean, 'kassir', coalesce((c ->> 'kassir')::boolean, false), 'oqt', c ->> 'oqt_ism',
    -- superadmin o'zi ham o'qituvchimi (o'z guruhlari bor) — Admin / O'qituvchi almashtirgichi
    'menOqt', c ->> 'rol' = 'superadmin' and exists (select 1 from public.guruhlar g where g.oqituvchi_id = (c ->> 'xodim')::uuid and g.holat = 'Faol'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'oqituvchilar', case when c ->> 'rol' = 'superadmin' then
        coalesce((select jsonb_agg(ism order by ism) from (select distinct x.ism from public.xodimlar x join public.guruhlar g on g.oqituvchi_id = x.id where x.faol) z), '[]') else '[]' end,
    'fanlar', (select coalesce(jsonb_agg(nom order by tartib, id), '[]') from public.fanlar where faol),
    'filiallar', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nom', nom) order by id), '[]') from public.filiallar where faol),
    'joriy', public.oy_matn(public.joriy_oy()), 'oqtOy', public.oy_matn(public.oqt_hisob_oyi()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'yopiq', (select coalesce(jsonb_agg(public.oy_matn(oy) order by oy), '[]') from public.oy_yopish),
    'kelajakSinx', case when c ->> 'rol' = 'superadmin' then (select max(vaqt) from public.kelajak_sinx) end,
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'sorovSoni', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
                   + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
                   + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') else 0 end,
    'hisobQoldi', (select count(*) from public.hisob_navbat),   -- hali qayta hisoblanayotgan o'quvchilar
    'yangilandi', now(), 'versiya', '2.0');
end $function$;
-- ---------------------------------------------------------------- Eslatmalar: telefonga ham, saytga ham
-- Adminning ishi qaysi bo'limda ko'riladi
create function push.bolim(p_kalit text) returns text language sql immutable set search_path = '' as $$
  select case p_kalit when 'sorov' then 'sorovlar' when 'belgilanmagan' then 'davomat' when 'oy' then 'oyyopish' when 'kut' then 'qarzdorlar' when 'kelajak' then 'kelajak'
              when 'narx' then 'oquvchilar' when 'jshshir' then 'oquvchilar' when 'ustozsiz' then 'guruhlar' when 'ulush' then 'oqituvchilar' else 'bosh' end $$;
-- Ustozning loginlari: o'zi va unga bog'langan alohida o'qituvchi logini
create function push.loginlar(p_oqt uuid) returns setof uuid language sql stable security definer set search_path = '' as $$
  select x.id from public.xodimlar x where coalesce(x.oqt_uchun, x.id) = p_oqt and x.faol and x.ochirilgan_vaqt is null and x.auth_id is not null and x.rol <> 'kassir' $$;
-- Saytdagi xabar. Shu kungi xuddi shu turdagisi o'rniga tushadi: ro'yxat bir xil gap bilan to'lmasin, qizili esa yana yonsin
create function push.saytga(p_kimga uuid, p_turi text, p_sarlavha text, p_matn text, p_havola text, p_bolimlar text[], p_malumot jsonb, h timestamptz) returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.bildirishnomalar where kimga = p_kimga and turi = p_turi
     and (p_turi = 'eslatma_eski' or (vaqt at time zone 'Asia/Tashkent')::date = (h at time zone 'Asia/Tashkent')::date) and p_turi <> 'eslatma_ishlar';
  insert into public.bildirishnomalar (kimga, turi, sarlavha, matn, havola, bolimlar, malumot, vaqt) values (p_kimga, p_turi, left(p_sarlavha, 200), p_matn, p_havola, p_bolimlar, p_malumot, h);
end $$;

-- Eslatmalarni yig'ish. h — hozirgi vaqt (sinovda boshqa vaqt beriladi). Saytga — hammaga, telefonga — faqat yoqqanlarga. Qaytaradi: telefonga navbatga qo'shilganlar soni
create or replace function push.yig(h timestamptz default now()) returns int language plpgsql security definer set search_path = '' as $$
declare
  mah timestamp := h at time zone 'Asia/Tashkent'; b date := mah::date; s time := mah::time; yak boolean := extract(dow from mah) = 0; n0 bigint; n int;
  t1 int := public.soz_son('PUSH_DAVOMAT_1', 90); t2 int := public.soz_son('PUSH_DAVOMAT_2', 180); t3 int := public.soz_son('PUSH_DAVOMAT_ADMIN', 210);
  tugash time := make_time(least(greatest(public.soz_son('BOT_KUNLIK_SOAT', 20)::int, 9), 21), 0, 0) - interval '15 minutes';
  r record; q record; g text; sr text; slot int; jami int; ro text; ij jsonb; ket jsonb; hv text;
begin
  select coalesce(max(id), 0) into n0 from push.xabar;
  if s < time '08:00' or s >= tugash then return 0; end if;

  -- 1) ustoz: bugungi dars belgilanmagan (1- va 2-eslatma). Yangi kechikkani chiqsa, shu paytda ochiq turgan hamma guruhi bitta xabarda (telefonda eskisining o'rniga tushadi)
  for r in select o.oqt, array_agg(o.dars) darslar, array_agg(o.bq) bqlar, string_agg(o.nom, ', ' order by o.bosh, o.nom) nomlar, count(*) soni, min(o.fan) fan, min(o.nom) nom, max(o.bq) filter (where not o.aytilgan) bq
             from (select o.*, exists (select 1 from push.eslatma e where e.kim = o.oqt and e.kalit = 'dars:' || o.dars and e.bosqich >= o.bq) aytilgan
                     from (select o.*, case when h >= o.bosh + make_interval(mins => t2) then 2 else 1 end bq from push.olinmagan(b, b) o where h >= o.bosh + make_interval(mins => t1)) o) o
            where o.oqt is not null and exists (select 1 from push.loginlar(o.oqt))
            group by o.oqt having not bool_and(o.aytilgan) loop
    insert into push.eslatma (kim, kalit, bosqich) select r.oqt, 'dars:' || d, q0 from unnest(r.darslar, r.bqlar) z(d, q0) on conflict do nothing;
    g := push.gap('davomat' || r.bq); sr := 'Davomat olinmagan: ' || r.nomlar;
    hv := case when r.soni = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/davomat' end;
    perform push.saytga(l, 'eslatma_davomat', sr, g, hv, '{davomat}', jsonb_build_object('tur', 'eslatma', 'darslar', to_jsonb(r.darslar)), h) from push.loginlar(r.oqt) l;
    perform push.qosh(u.id, 'davomat' || r.bq, sr, g, hv, 'davomat', 7200) from push.qurilma u where u.davomat and u.xodim_id in (select push.loginlar(r.oqt));
  end loop;

  -- 2) admin: boshqa ustozning bugungi darsi hali ham belgilanmagan (o'z guruhlari yuqorida)
  for r in select o.id, array_agg(o.dars) darslar, string_agg(o.nom, ', ' order by o.bosh, o.nom) nomlar, count(*) soni, min(o.fan) fan, min(o.nom) nom
             from (select x.id, o.*, exists (select 1 from push.eslatma e where e.kim = x.id and e.kalit = 'dars:' || o.dars and e.bosqich = 3) aytilgan
                     from public.xodimlar x join push.olinmagan(b, b) o on o.oqt is distinct from x.id and h >= o.bosh + make_interval(mins => t3)
                    where x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null) o
            group by o.id having not bool_and(o.aytilgan) loop
    insert into push.eslatma (kim, kalit, bosqich) select r.id, 'dars:' || d, 3 from unnest(r.darslar) d on conflict do nothing;
    g := push.gap('admin_davomat'); sr := 'Jurnal bo''sh: ' || r.nomlar;
    hv := case when r.soni = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/davomat' end;
    perform push.saytga(r.id, 'eslatma_admin_davomat', sr, g, hv, '{davomat}', jsonb_build_object('tur', 'eslatma', 'darslar', to_jsonb(r.darslar)), h);
    perform push.qosh(u.id, 'admin_davomat', sr, g, hv, 'davomat-admin', 7200) from push.qurilma u where u.xodim_id = r.id and u.davomat;
  end loop;

  -- 3) ustoz, 08:30: oldingi kunlardan qolgan darslar. Yangisi qo'shilsa ertasigayoq, qo'shilmasa 3 kunda bir. Yakshanba jim
  if not yak and s >= time '08:30' and s < time '10:00' then
    for r in select o.oqt, array_agg(o.dars) darslar, count(*) soni, min(o.fan) fan, min(o.nom) nom, count(distinct o.guruh) guruh from push.olinmagan((public.oy_boshi(b) - interval '1 month')::date, b - 1) o
              where o.oqt is not null and exists (select 1 from push.loginlar(o.oqt))
              group by o.oqt
             having not exists (select 1 from push.eslatma e where e.kim = o.oqt and e.kalit = 'eski'
                                   and to_date(e.bosqich::text, 'YYYYMMDD') > case when max(o.sana) >= to_date(e.bosqich::text, 'YYYYMMDD') then b - 1 else b - 3 end) loop
      insert into push.eslatma (kim, kalit, bosqich) values (r.oqt, 'eski', to_char(b, 'YYYYMMDD')::int) on conflict do nothing;
      g := push.gap('eski'); sr := 'Belgilanmagan darslar: ' || r.soni || ' ta';
      hv := case when r.guruh = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/' end;
      perform push.saytga(l, 'eslatma_eski', sr, g, case when r.guruh = 1 then hv else '#/davomat' end, '{davomat}', jsonb_build_object('tur', 'eslatma', 'darslar', to_jsonb(r.darslar)), h) from push.loginlar(r.oqt) l;
      perform push.qosh(u.id, 'eski', sr, g, hv, 'eski', 21600) from push.qurilma u where u.davomat and u.xodim_id in (select push.loginlar(r.oqt));
    end loop;
  end if;

  -- 4) admin: kutib qolgan ishlar — 10:00 da hammasi bitta xabarda, 17:00 da faqat so'rovlar. Yakshanba jim
  select coalesce(jsonb_agg(to_jsonb(i) order by i.tartib), '[]') into ij from push.ishlar(b) i;
  delete from push.ish where kalit not in (select z ->> 'kalit' from jsonb_array_elements(ij) z);
  insert into push.ish (kalit, birinchi) select z ->> 'kalit', h from jsonb_array_elements(ij) z on conflict (kalit) do nothing;
  -- saytdagi ishlar xabari: bajarilgan qatorlari belgilanadi, bo'limining qizili o'chadi
  update public.bildirishnomalar x set malumot = x.malumot || jsonb_build_object('ochiq', y.ochiq, 'hal', y.ochiq = '[]'), bolimlar = array(select u from unnest(x.bolimlar) u where u = any (y.bolim))
    from (select x.id, coalesce(jsonb_agg(z ->> 'kalit') filter (where i.kalit is not null), '[]') ochiq, coalesce(array_agg(push.bolim(z ->> 'kalit')) filter (where i.kalit is not null), '{}') bolim
            from public.bildirishnomalar x cross join jsonb_array_elements(x.malumot -> 'qatorlar') z left join push.ish i on i.kalit = z ->> 'kalit' where x.turi = 'eslatma_ishlar' group by x.id) y
   where y.id = x.id and x.malumot -> 'ochiq' is distinct from y.ochiq;
  slot := case when s >= time '10:00' and s < time '12:00' then 10 when s >= time '17:00' and s < time '18:00' then 17 end;
  if slot is not null and not yak and not exists (select 1 from push.eslatma where kalit = 'ishlar:' || slot and bosqich = to_char(b, 'YYYYMMDD')::int)
     and exists (select 1 from public.xodimlar x where x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null) then
    insert into push.eslatma (kim, kalit, bosqich) values ('00000000-0000-0000-0000-000000000000', 'ishlar:' || slot, to_char(b, 'YYYYMMDD')::int);
    select coalesce(jsonb_agg(z order by (z ->> 'tartib')::int), '[]'), count(*) into ket, jami from jsonb_array_elements(ij) z join push.ish j on j.kalit = z ->> 'kalit'
     where h - j.birinchi >= (z ->> 'kut')::interval and (j.oxirgi is null or b - j.oxirgi >= (z ->> 'takror')::int) and (slot = 10 or z ->> 'kalit' = 'sorov');
    if jami > 0 then
      update push.ish set oxirgi = b where kalit in (select z ->> 'kalit' from jsonb_array_elements(ket) z);
      if jami = 1 then sr := ket #>> '{0,sarlavha}'; g := push.gap(ket #>> '{0,kalit}'); ro := ket #>> '{0,havola}';
      else
        sr := format(push.gap('jamlama'), jami); ro := '#/';
        select string_agg(z ->> 'sarlavha', E'\n' order by tr) into g from jsonb_array_elements(ket) with ordinality w(z, tr) where tr <= 4;
        if jami > 4 then g := g || E'\nva yana ' || (jami - 4) || ' ta'; end if;
      end if;
      perform push.saytga(x.id, 'eslatma_ishlar', sr, case when jami = 1 then g end, case when jami = 1 and ro <> '#/' then ro when jami = 1 then '#/' || replace(push.bolim(ket #>> '{0,kalit}'), 'bosh', '') end,
                (select array_agg(distinct push.bolim(z ->> 'kalit')) from jsonb_array_elements(ket) z),
                jsonb_build_object('tur', 'ishlar', 'ochiq', (select jsonb_agg(z ->> 'kalit') from jsonb_array_elements(ket) z),
                  'qatorlar', (select jsonb_agg(jsonb_build_object('kalit', z ->> 'kalit', 'sarlavha', z ->> 'sarlavha', 'havola', case when z ->> 'havola' = '#/' then '#/' || replace(push.bolim(z ->> 'kalit'), 'bosh', '') else z ->> 'havola' end)) from jsonb_array_elements(ket) z)), h)
         from public.xodimlar x where x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null;
      perform push.qosh(u.id, 'ishlar', sr, g, ro, 'ishlar', 21600) from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null where u.ishlar;
    end if;
    delete from push.xabar where vaqt < now() - interval '30 days';
    delete from push.eslatma where vaqt < now() - interval '60 days';
  end if;
  select count(*) into n from push.xabar where id > n0;
  return n;
end $$;

update public.sozlamalar set izoh = 'Eslatmalar (telefonga va saytdagi xabarlarga) umuman yoqilganmi' where kalit = 'PUSH_YOQIQ';

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'push'::regnamespace
                or (p.pronamespace = 'public'::regnamespace and p.proname in ('bildirishnoma_bolim', 'bildirishnoma_qayta', 'bildirishnoma_bot', 'xabar_kutadi', 'xabar_meniki', 'xabar_hal', 'xabar_belgi', 'sayt_belgilar', 'sayt_bildirishnomalar', 'sayt_men')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function public.sayt_belgilar(jsonb), public.sayt_bildirishnomalar(jsonb), public.sayt_men(jsonb) to authenticated;
