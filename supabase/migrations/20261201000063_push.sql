-- =====================================================================
--  DOSTON ACADEMY — 63-qism (foydalanuvchi so'rovi, 26.12.2026): push bildirishnoma — davomat kechiksa yoki ishlar e'tiborsiz qolsa, admin va ustozga hazil bilan eslatma
--   • Kim yoqsa, o'shanga boradi: har kim o'z qurilmasida yoqadi (Profil → «Telefonga eslatma»). Kassir va ota-onalarga yo'q
--   • Ustoz: faqat o'z guruhlari. Dars boshlanganidan 90 daqiqa, keyin 3 soat o'tsa; ertasi 08:30 da eskilari (yangisi qo'shilmasa 3 kunda bir)
--   • Admin: boshqa ustozlarning darsi 3,5 soat belgilanmasa; 10:00 da kutib qolgan ishlar bitta xabarda; so'rovlar 17:00 da ham
--   • Kechqurun jim: Telegram bot kechki xulosasi (BOT_KUNLIK_SOAT) o'sha kungi darslarni o'zi eslatadi, shuning uchun undan 15 daqiqa oldin to'xtaydi
--   • Matnlarda o'quvchi ismi, telefon va summa yo'q (qulflangan ekranda ko'rinadi)
--   • Jadvallar alohida «push» sxemasida: na saytga, na haftalik zaxira fayliga chiqadi. Maxfiy kalit — Vault'da (push_vapid_maxfiy), uni «push» Edge funksiyasi bir marta o'zi yaratadi
-- =====================================================================
create schema push;
revoke all on schema push from public;

create table push.qurilma (
  id bigserial primary key,
  xodim_id uuid not null references public.xodimlar (id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null, auth text not null, nom text,
  davomat boolean not null default true,    -- davomat kechiksa
  ishlar boolean not null default true,     -- kutib qolgan ishlar (faqat admin)
  yaratilgan timestamptz not null default now(), oxirgi_ok timestamptz, xato int not null default 0
);
create index on push.qurilma (xodim_id);
create table push.xabar (
  id bigserial primary key, qurilma_id bigint not null references push.qurilma (id) on delete cascade,
  tur text not null, sarlavha text not null, matn text not null, havola text not null default '#/', teg text not null,
  ttl int not null default 7200, holat text not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'yuborilmoqda', 'yuborildi', 'xato', 'eskirdi')),
  urinish int not null default 0, javob int, vaqt timestamptz not null default now(), olindi timestamptz
);
create index on push.xabar (holat, vaqt);
create table push.eslatma (kim uuid not null, kalit text not null, bosqich int not null, vaqt timestamptz not null default now(), primary key (kim, kalit, bosqich));   -- bitta eslatma ikki marta ketmasin
create table push.ish (kalit text primary key, birinchi timestamptz not null, oxirgi date);   -- admin ishi qachondan beri kutyapti va oxirgi marta qachon eslatilgan
create table push.kalit (bitta boolean primary key default true check (bitta), ochiq text not null);
create table push.matn (id serial primary key, tur text not null, matn text not null, ishlatilgan timestamptz);
do $$ declare t text; begin
  foreach t in array array['qurilma', 'xabar', 'eslatma', 'ish', 'kalit', 'matn'] loop execute format('alter table push.%I enable row level security', t); end loop;
end $$;

insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('PUSH_YOQIQ', 'true', 'Push bildirishnomalar umuman yoqilganmi'),
  ('PUSH_DAVOMAT_1', '90', 'Dars boshlanganidan necha daqiqa o''tib ustozga birinchi eslatma'),
  ('PUSH_DAVOMAT_2', '180', 'Ustozga ikkinchi eslatma (daqiqa)'),
  ('PUSH_DAVOMAT_ADMIN', '210', 'Adminga eslatma (daqiqa)')
on conflict (kalit) do nothing;

-- Hazil matnlar: har turda navbat bilan aylanadi. Hazil ishning o'ziga qaratilgan, odamga emas
insert into push.matn (tur, matn) values
  ('davomat1', 'Jurnal sizni sog''inibdi. Kim keldi, kim kelmadi, bir belgilab qo''ying.'),
  ('davomat1', 'Dars o''tdi, jurnal esa hali uxlab yotibdi. Uyg''otib qo''ysangiz.'),
  ('davomat1', 'Bo''sh jurnal zerikib qoldi. Ikki-uch bosish bilan xursand qilasiz.'),
  ('davomat1', 'Belgilar yo''lda adashibdi. Yo''lni bir o''zingiz ko''rsatib yuborasizmi?'),
  ('davomat2', 'Jurnal ikkinchi marta yo''taldi. Endi eshitmaganga olib bo''lmaydi.'),
  ('davomat2', 'Davomat hali ham eshik oldida turibdi. Ichkariga taklif qiling, uyalyapti.'),
  ('davomat2', 'Jurnal «meni unutishmadimi?» deb so''rayapti. Yo''q deb belgilab qo''ying.'),
  ('eski', 'Jurnal tunni bo''sh qorin bilan o''tkazdi. Nonushtasiga davomat bersangiz.'),
  ('eski', 'Eski darslar tarixga aylanmay turib belgilab qo''ysangiz, muzeyga topshirmaymiz.'),
  ('eski', 'Kechagi kataklar bugun ham bo''sh. Choydan oldin bir daqiqa yetadi.'),
  ('admin_davomat', 'Davomat yo''lda adashibdi. Ustozga bir og''iz eslatsangiz, topilib qoladi.'),
  ('admin_davomat', 'Jurnal ustozidan xabar kutib, eshikka qarab o''tiribdi.'),
  ('admin_davomat', 'Kataklar hali oppoq. Qor yog''gani yo''q, davomat olinmagan.'),
  ('belgilanmagan', 'Bu darslar ikki kundan beri «biz bo''lganmizmi o''zi?» deb o''ylanyapti.'),
  ('belgilanmagan', 'Jurnalda oq dog''lar bor. Ustozlar bilan birga bo''yab qo''ysangiz.'),
  ('sorov', 'So''rovlar navbatda turib, bir-biri bilan tanishib oldi. Javob bersangiz, tarqalishadi.'),
  ('sorov', 'Kimdir eshikni taqillatib turibdi. Ochib, bir «ha» yoki «yo''q» desangiz bas.'),
  ('oy', 'O''tgan oy ketmoqchi, lekin eshik ochiq qolgan. Tekshirib, yopib qo''ysangiz.'),
  ('oy', 'O''tgan oy chamadonini yig''ib, imzongizni kutyapti.'),
  ('kelajak', 'Kelajak edu o''tmishda qolib ketyapti. Kompyuterda bir kirib qo''ysangiz, yetib oladi.'),
  ('kelajak', 'Kelajak edu dam olishga chiqib ketgan ko''rinadi. Kompyuterdan bir chaqirib qo''ying.'),
  ('kut', 'Hisob-kitob qo''l ko''tarib turibdi: bir qarab, tasdiqlab yoki to''lovini yozib qo''ying.'),
  ('kut', 'Ketganlar ketdi, hisobi esa hali xayrlashmagan. Bir ko''rib qo''ysangiz.'),
  ('narx', 'Hisob daftari bu yerda nol ko''rib, ko''zoynagini ikki marta artdi. Narxini yozib qo''ying.'),
  ('narx', 'Narx katagi bo''sh turibdi. Tekin deb o''ylashmasdan yozib qo''ysangiz.'),
  ('jshshir', '14 ta raqam yo''lda qolib ketibdi. Topib yozib qo''ysangiz, davomat ham topiladi.'),
  ('ustozsiz', 'Guruh tayyor, doska tayyor, faqat ustozi biriktirilmagan.'),
  ('ulush', 'Kalkulyator foizni topolmay, nol ko''rsatib turibdi. Foizini yozib qo''ying.'),
  ('takror', 'Bitta ism ikki joyda ko''rinyapti. Egizak bo''lmasa, birini tekshirib qo''ying.'),
  ('jamlama', '%s ta ish sizni sog''inibdi'), ('jamlama', '%s ta ish qo''l ko''tarib turibdi'), ('jamlama', '%s ta ish navbatda, eng sabrlisi ham zerikdi');

-- Navbatdagi matn: eng ko'p dam olgani
create function push.gap(p_tur text) returns text language plpgsql security definer set search_path = '' as $$
declare v int; m text;
begin
  select id, matn into v, m from push.matn where tur = p_tur order by ishlatilgan nulls first, id limit 1;
  update push.matn set ishlatilgan = clock_timestamp() where id = v;
  return m;
end $$;

-- Hali olinmagan darslar (oddiy o'quvchisi borlari: faqat reestr guruhni ustoz belgilamaydi). Yopilgan oy kirmaydi
create function push.olinmagan(p_dan date, p_gacha date) returns table (dars int, guruh int, sana date, bosh timestamptz, nom text, fan text, oqt uuid)
language sql stable security definer set search_path = '' as $$
  select d.id, g.id, d.sana, (d.sana + g.dars_vaqti) at time zone 'Asia/Tashkent', g.nom, f.nom, g.oqituvchi_id
    from public.darslar d join public.guruhlar g on g.id = d.guruh_id and g.holat = 'Faol' join public.fanlar f on f.id = g.fan_id
   where d.holat = 'rejada' and d.sana between p_dan and p_gacha and not public.oy_yopiqmi(public.oy_boshi(d.sana)) and not public.dars_otildi(d.id)
     and exists (select 1 from public.azolik a join public.yozilishlar y on y.id = a.yozilish_id and not y.reestr and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
                  where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)) $$;

-- Adminning kutib qolgan ishlari: kut — shuncha vaqt e'tiborsiz qolsa, takror — necha kunda bir eslatiladi
create function push.ishlar(b date) returns table (kalit text, tartib int, soni bigint, sarlavha text, havola text, kut interval, takror int)
language sql stable security definer set search_path = '' as $$
  select z.kalit, z.tartib, z.soni, format(z.sarlavha, z.soni), z.havola, z.kut, z.takror from (
    select 'sorov' kalit, 1 tartib, (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda')
             + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda') + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') soni,
           'Javob kutayotgan so''rovlar: %s ta' sarlavha, '#/sorovlar' havola, interval '3 hours' kut, 1 takror
    union all select 'belgilanmagan', 2, (select count(*) from push.olinmagan((public.oy_boshi(b) - interval '1 month')::date, b - 2) o
             where not exists (select 1 from public.xodimlar x where x.id = o.oqt and x.rol = 'superadmin')), 'Belgilanmagan darslar: %s ta', '#/', interval '0', 3
    union all select 'oy', 3, (select count(*) from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.oy_boshi(b))::timestamp, public.oy_boshi(b) - interval '1 month', interval '1 month') m
             where not exists (select 1 from public.oy_yopish y where y.oy = m::date) and b >= (m + interval '1 month 3 days')::date), 'Yopilmagan oy: %s ta', '#/oyyopish', interval '0', 3
    union all select 'kut', 4, (select count(*) from public.talaba_v t where t.kut > 0), 'Ketganlar hisobi tasdiq kutyapti: %s ta', '#/qarzdorlar?b=kut', interval '2 days', 3
    union all select 'kelajak', 5, (select case when k.v is null then 0 else b - (k.v at time zone 'Asia/Tashkent')::date end from (select max(vaqt) v from public.kelajak_sinx) k
             where exists (select 1 from public.kelajak_kalit where faol) and b - (k.v at time zone 'Asia/Tashkent')::date >= 3), 'Kelajak edu %s kundan beri yangilanmagan', '#/kelajak', interval '0', 3
    union all select 'narx', 6, (select count(*) from public.talaba_v t where not t.ketgan and not t.reestr
             and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= public.oy_boshi(b) order by n.oydan desc limit 1), 0) = 0), 'Oylik narxi yozilmagan: %s ta', '#/oquvchilar?f=narxsiz', interval '1 day', 3
    union all select 'jshshir', 7, (select count(*) from public.talaba_v t where t.reestr and not t.ketgan
             and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)), 'JSHSHIR yozilmagan: %s ta', '#/oquvchilar?f=jshshirsiz', interval '3 days', 7
    union all select 'ustozsiz', 8, (select count(*) from public.guruhlar where oqituvchi_id is null and holat = 'Faol'), 'Ustozi biriktirilmagan guruh: %s ta', '#/guruhlar', interval '3 days', 7
    union all select 'ulush', 9, (select count(*) from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
             and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), 'Ulush foizi yozilmagan: %s ta ustoz', '#/oqituvchilar', interval '3 days', 7
    union all select 'takror', 10, (select count(*) from (select 1 from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) q), 'Takror yozilgan o''quvchi: %s ta', '#/', interval '3 days', 7
  ) z where z.soni > 0 $$;

create function push.qosh(p_qurilma bigint, p_tur text, p_sarlavha text, p_matn text, p_havola text, p_teg text, p_ttl int) returns void language sql security definer set search_path = '' as $$
  insert into push.xabar (qurilma_id, tur, sarlavha, matn, havola, teg, ttl) values (p_qurilma, p_tur, left(p_sarlavha, 120), left(p_matn, 400), p_havola, p_teg, p_ttl) $$;

-- Eslatmalarni yig'ish. h — hozirgi vaqt (sinovda boshqa vaqt beriladi). Qaytaradi: navbatga qo'shilgan xabarlar soni
create function push.yig(h timestamptz default now()) returns int language plpgsql security definer set search_path = '' as $$
declare
  mah timestamp := h at time zone 'Asia/Tashkent'; b date := mah::date; s time := mah::time; yak boolean := extract(dow from mah) = 0; n0 bigint; n int;
  t1 int := public.soz_son('PUSH_DAVOMAT_1', 90); t2 int := public.soz_son('PUSH_DAVOMAT_2', 180); t3 int := public.soz_son('PUSH_DAVOMAT_ADMIN', 210);
  tugash time := make_time(least(greatest(public.soz_son('BOT_KUNLIK_SOAT', 20)::int, 9), 21), 0, 0) - interval '15 minutes';
  r record; q record; g text; sr text; slot int; jami int; ro text;
begin
  select coalesce(max(id), 0) into n0 from push.xabar;
  if s < time '08:00' or s >= tugash or not exists (select 1 from push.qurilma) then return 0; end if;

  -- 1) ustoz: bugungi dars belgilanmagan (1- va 2-eslatma). Yangi kechikkani chiqsa, shu paytda ochiq turgan hamma guruhi bitta xabarda (telefonda eskisining o'rniga tushadi)
  for r in select o.oqt, array_agg(o.dars) darslar, array_agg(o.bq) bqlar, string_agg(o.nom, ', ' order by o.bosh, o.nom) nomlar, count(*) soni, min(o.fan) fan, min(o.nom) nom, max(o.bq) filter (where not o.aytilgan) bq
             from (select o.*, exists (select 1 from push.eslatma e where e.kim = o.oqt and e.kalit = 'dars:' || o.dars and e.bosqich >= o.bq) aytilgan
                     from (select o.*, case when h >= o.bosh + make_interval(mins => t2) then 2 else 1 end bq from push.olinmagan(b, b) o where h >= o.bosh + make_interval(mins => t1)) o) o
            where o.oqt is not null and exists (select 1 from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.faol and x.ochirilgan_vaqt is null where coalesce(x.oqt_uchun, x.id) = o.oqt and u.davomat)
            group by o.oqt having not bool_and(o.aytilgan) loop
    insert into push.eslatma (kim, kalit, bosqich) select r.oqt, 'dars:' || d, q0 from unnest(r.darslar, r.bqlar) z(d, q0) on conflict do nothing;
    g := push.gap('davomat' || r.bq);
    for q in select u.id from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.faol and x.ochirilgan_vaqt is null where coalesce(x.oqt_uchun, x.id) = r.oqt and u.davomat loop
      perform push.qosh(q.id, 'davomat' || r.bq, 'Davomat olinmagan: ' || r.nomlar, g, case when r.soni = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/davomat' end, 'davomat', 7200);
    end loop;
  end loop;

  -- 2) admin: boshqa ustozning bugungi darsi hali ham belgilanmagan (o'z guruhlari yuqorida)
  for r in select o.id, array_agg(o.dars) darslar, string_agg(o.nom, ', ' order by o.bosh, o.nom) nomlar, count(*) soni, min(o.fan) fan, min(o.nom) nom
             from (select x.id, o.*, exists (select 1 from push.eslatma e where e.kim = x.id and e.kalit = 'dars:' || o.dars and e.bosqich = 3) aytilgan
                     from public.xodimlar x join push.olinmagan(b, b) o on o.oqt is distinct from x.id and h >= o.bosh + make_interval(mins => t3)
                    where x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null and exists (select 1 from push.qurilma u where u.xodim_id = x.id and u.davomat)) o
            group by o.id having not bool_and(o.aytilgan) loop
    insert into push.eslatma (kim, kalit, bosqich) select r.id, 'dars:' || d, 3 from unnest(r.darslar) d on conflict do nothing;
    g := push.gap('admin_davomat');
    for q in select id from push.qurilma where xodim_id = r.id and davomat loop
      perform push.qosh(q.id, 'admin_davomat', 'Jurnal bo''sh: ' || r.nomlar, g, case when r.soni = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/davomat' end, 'davomat-admin', 7200);
    end loop;
  end loop;

  -- 3) ustoz, 08:30: oldingi kunlardan qolgan darslar. Yangisi qo'shilsa ertasigayoq, qo'shilmasa 3 kunda bir. Yakshanba jim
  if not yak and s >= time '08:30' and s < time '10:00' then
    for r in select o.oqt, count(*) soni, min(o.fan) fan, min(o.nom) nom, count(distinct o.guruh) guruh from push.olinmagan((public.oy_boshi(b) - interval '1 month')::date, b - 1) o
              where o.oqt is not null and exists (select 1 from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.faol and x.ochirilgan_vaqt is null where coalesce(x.oqt_uchun, x.id) = o.oqt and u.davomat)
              group by o.oqt
             having not exists (select 1 from push.eslatma e where e.kim = o.oqt and e.kalit = 'eski'
                                   and to_date(e.bosqich::text, 'YYYYMMDD') > case when max(o.sana) >= to_date(e.bosqich::text, 'YYYYMMDD') then b - 1 else b - 3 end) loop
      insert into push.eslatma (kim, kalit, bosqich) values (r.oqt, 'eski', to_char(b, 'YYYYMMDD')::int) on conflict do nothing;
      g := push.gap('eski');
      for q in select u.id from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.faol and x.ochirilgan_vaqt is null where coalesce(x.oqt_uchun, x.id) = r.oqt and u.davomat loop
        perform push.qosh(q.id, 'eski', 'Belgilanmagan darslar: ' || r.soni || ' ta', g, case when r.guruh = 1 then '#/jurnal/' || r.fan || '/' || r.nom else '#/' end, 'eski', 21600);
      end loop;
    end loop;
  end if;

  -- 4) admin: kutib qolgan ishlar — 10:00 da hammasi bitta xabarda, 17:00 da faqat so'rovlar. Yakshanba jim
  delete from push.ish where kalit not in (select kalit from push.ishlar(b));
  insert into push.ish (kalit, birinchi) select kalit, h from push.ishlar(b) on conflict (kalit) do nothing;
  slot := case when s >= time '10:00' and s < time '12:00' then 10 when s >= time '17:00' and s < time '18:00' then 17 end;
  if slot is not null and not yak and not exists (select 1 from push.eslatma where kalit = 'ishlar:' || slot and bosqich = to_char(b, 'YYYYMMDD')::int)
     and exists (select 1 from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null where u.ishlar) then
    insert into push.eslatma (kim, kalit, bosqich) values ('00000000-0000-0000-0000-000000000000', 'ishlar:' || slot, to_char(b, 'YYYYMMDD')::int);
    create temp table _pi on commit drop as select i.* from push.ishlar(b) i join push.ish j on j.kalit = i.kalit
      where h - j.birinchi >= i.kut and (j.oxirgi is null or b - j.oxirgi >= i.takror) and (slot = 10 or i.kalit = 'sorov');
    select count(*), min(kalit) into jami, ro from _pi;
    if jami > 0 then
      update push.ish set oxirgi = b where kalit in (select kalit from _pi);
      if jami = 1 then select sarlavha, push.gap(kalit), havola into sr, g, ro from _pi;
      else
        sr := format(push.gap('jamlama'), jami); ro := '#/';
        select string_agg(sarlavha, E'\n' order by tartib) into g from (select * from _pi order by tartib limit 4) z;
        if jami > 4 then g := g || E'\nva yana ' || (jami - 4) || ' ta'; end if;
      end if;
      for q in select u.id from push.qurilma u join public.xodimlar x on x.id = u.xodim_id and x.rol = 'superadmin' and x.faol and x.ochirilgan_vaqt is null where u.ishlar loop
        perform push.qosh(q.id, 'ishlar', sr, g, ro, 'ishlar', 21600);
      end loop;
    end if;
    drop table _pi;
    delete from push.xabar where vaqt < now() - interval '30 days';
    delete from push.eslatma where vaqt < now() - interval '60 days';
  end if;
  select count(*) into n from push.xabar where id > n0;
  return n;
end $$;

-- Navbatda xabar bo'lsa — Edge funksiyani chaqiradi (kalitlar va manzillarni uning o'zi bazadan oladi)
create function push.jonat() returns boolean language plpgsql security definer set search_path = '' as $$
begin
  update push.xabar set holat = 'eskirdi' where holat in ('kutilmoqda', 'yuborilmoqda') and (vaqt < now() - make_interval(secs => ttl) or urinish >= 3);
  update push.xabar set holat = 'kutilmoqda' where holat = 'yuborilmoqda' and olindi < now() - interval '3 minutes';   -- javob kelmay qolgan
  if not exists (select 1 from push.xabar where holat = 'kutilmoqda') then return false; end if;
  perform net.http_post(url := 'https://htrzsqsajcdffnjgunpl.supabase.co/functions/v1/push', body := '{"ish":"yubor"}'::jsonb,
                        headers := '{"Content-Type": "application/json"}'::jsonb, timeout_milliseconds := 30000);
  return true;
end $$;

-- pg_cron har 5 daqiqada. Sayt tuzatish uchun qulflangan bo'lsa (tamir.tekshir) — jim turadi
create function push.eslat() returns int language plpgsql security definer set search_path = '' as $$
declare n int := 0;
begin
  if coalesce(public.soz('PUSH_YOQIQ') #>> '{}', 'false') <> 'true' then return 0; end if;
  if exists (select 1 from pg_catalog.pg_db_role_setting s join pg_catalog.pg_roles r on r.oid = s.setrole where r.rolname = 'authenticator' and array_to_string(s.setconfig, ',') like '%tamir.tekshir%') then return 0; end if;
  n := push.yig();
  perform push.jonat();
  return n;
end $$;

-- ---------------------------------------------------------------- Edge funksiya uchun (faqat service_role)
create function public.push_kalit_bormi() returns boolean language sql stable security definer set search_path = '' as $$ select exists (select 1 from push.kalit) $$;
create function public.push_kalit_ornat(p_ochiq text, p_maxfiy text) returns boolean language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtext('push_kalit'));
  if exists (select 1 from push.kalit) then return false; end if;   -- bir marta: almashsa hamma obunalar ishlamay qoladi
  if p_ochiq !~ '^[A-Za-z0-9_-]{87}$' or p_maxfiy !~ '^[A-Za-z0-9_-]{43}$' then perform public.xato('Kalit noto''g''ri'); end if;
  perform vault.create_secret(p_maxfiy, 'push_vapid_maxfiy', 'Push bildirishnoma imzo kaliti (63-qism)');
  insert into push.kalit (ochiq) values (p_ochiq);
  return true;
end $$;
create function public.push_tayyorla() returns jsonb language plpgsql security definer set search_path = '' as $$
declare x jsonb;
begin
  with o as (select m.id from push.xabar m where m.holat = 'kutilmoqda' and m.urinish < 3 and m.vaqt > now() - make_interval(secs => m.ttl) order by m.id limit 100 for update skip locked),
       y as (update push.xabar m set holat = 'yuborilmoqda', olindi = now(), urinish = urinish + 1 from o where m.id = o.id returning m.*)
  select jsonb_agg(jsonb_build_object('id', y.id, 'endpoint', u.endpoint, 'p256dh', u.p256dh, 'auth', u.auth, 'ttl', greatest(y.ttl - extract(epoch from now() - y.vaqt)::int, 60),
           'shosh', y.tur <> 'ishlar', 'teg', y.teg, 'sarlavha', y.sarlavha, 'matn', y.matn, 'havola', y.havola)) into x from y join push.qurilma u on u.id = y.qurilma_id;
  if x is null then return null; end if;
  return jsonb_build_object('ochiq', (select ochiq from push.kalit), 'maxfiy', (select decrypted_secret from vault.decrypted_secrets where name = 'push_vapid_maxfiy' limit 1), 'xabarlar', x);
end $$;
create function public.push_natija(p jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  for r in select (e ->> 'id')::bigint id, coalesce((e ->> 'kod')::int, 0) kod, m.qurilma_id q from jsonb_array_elements(p) e join push.xabar m on m.id = (e ->> 'id')::bigint and m.holat = 'yuborilmoqda' loop
    if r.kod in (404, 410) then delete from push.qurilma where id = r.q;   -- qurilma obunani bekor qilgan
    elsif r.kod between 200 and 299 then
      update push.xabar set holat = 'yuborildi', javob = r.kod where id = r.id;
      update push.qurilma set oxirgi_ok = now(), xato = 0 where id = r.q;
    else
      update push.xabar set holat = case when r.kod in (0, 429) or r.kod >= 500 then 'kutilmoqda' else 'xato' end, javob = r.kod where id = r.id;   -- vaqtinchalik xato: keyingi safar yana
      update push.qurilma set xato = xato + 1 where id = r.q;
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------- Sayt: Profil → «Telefonga eslatma»
--  amal: holat | yoq | ochir | sina. Har kim faqat o'z loginidagi qurilmani ko'radi va o'zgartiradi
create function public.sayt_push(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = '' as $$
declare c jsonb := public.sayt_ctx(p); kim uuid := (c ->> 'xodim')::uuid; a text := coalesce(p ->> 'amal', 'holat'); e text := p ->> 'endpoint'; q push.qurilma;
begin
  if coalesce((c ->> 'kassir')::boolean, false) then perform public.xato_kod('Eslatmalar admin va o''qituvchilar uchun', 'RUXSAT'); end if;
  if a = 'yoq' then
    if coalesce(e, '') !~ '^https://([a-z0-9-]+\.)*(googleapis\.com|google\.com|push\.apple\.com|mozilla\.com|mozaws\.net|notify\.windows\.com)/[!-~]+$' or length(e) not between 40 and 1200 then perform public.xato('Bu brauzerning xabar xizmati qo''llanmaydi. Chrome yoki Safari''da oching'); end if;
    if coalesce(p ->> 'p256dh', '') !~ '^[A-Za-z0-9_-]{87}$' or coalesce(p ->> 'auth', '') !~ '^[A-Za-z0-9_-]{22}$' then perform public.xato('Qurilma kaliti noto''g''ri, sahifani yangilab qayta urinib ko''ring'); end if;
    insert into push.qurilma (xodim_id, endpoint, p256dh, auth, nom, davomat, ishlar) values (kim, e, p ->> 'p256dh', p ->> 'auth', left(p ->> 'nom', 60), coalesce((p ->> 'davomat')::boolean, true), coalesce((p ->> 'ishlar')::boolean, true))
    on conflict (endpoint) do update set xodim_id = excluded.xodim_id, p256dh = excluded.p256dh, auth = excluded.auth, nom = excluded.nom, davomat = excluded.davomat, ishlar = excluded.ishlar, xato = 0;
    delete from push.qurilma where xodim_id = kim and id not in (select id from push.qurilma where xodim_id = kim order by id desc limit 8);
  elsif a = 'ochir' then delete from push.qurilma where endpoint = e and xodim_id = kim;
  elsif a = 'sina' then
    select * into q from push.qurilma where endpoint = e and xodim_id = kim;
    if q.id is null then perform public.xato('Avval eslatmani yoqing'); end if;
    if exists (select 1 from push.xabar where qurilma_id = q.id and tur = 'sinov' and vaqt > now() - interval '20 seconds') then perform public.xato('Sinov xabari hozirgina ketdi, bir oz kuting'); end if;
    perform push.qosh(q.id, 'sinov', 'Salom, eslatma ishlayapti', 'Jurnal bilan tanishib oldik. Endi bittasi unutilsa, shu yerdan sekin turtib qo''yamiz.', '#/', 'sinov', 600);
    perform push.jonat();
  end if;
  select * into q from push.qurilma where endpoint = e and xodim_id = kim;
  return jsonb_build_object('kalit', (select ochiq from push.kalit), 'yoqiq', q.id is not null, 'davomat', coalesce(q.davomat, true), 'ishlar', coalesce(q.ishlar, true), 'admin', c ->> 'rol' = 'superadmin',
    'boshqa', (select count(*) from push.qurilma where xodim_id = kim and endpoint is distinct from e), 't1', public.soz_son('PUSH_DAVOMAT_1', 90), 't2', public.soz_son('PUSH_DAVOMAT_2', 180), 't3', public.soz_son('PUSH_DAVOMAT_ADMIN', 210));
end $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'push'::regnamespace or (p.pronamespace = 'public'::regnamespace and p.proname in ('push_kalit_bormi', 'push_kalit_ornat', 'push_tayyorla', 'push_natija', 'sayt_push')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function public.push_kalit_bormi(), public.push_kalit_ornat(text, text), public.push_tayyorla(), public.push_natija(jsonb) to service_role;
grant execute on function public.sayt_push(jsonb) to authenticated;
