-- =====================================================================
--  DOSTON ACADEMY — 67-qism (foydalanuvchi so'rovi, 27.12.2026): ataylab shunday qoldirilgan holatni «E'tiborsiz qoldirish»
--   • Masalan, tekin o'qiydigan o'quvchi: narxi yo'qligi xato emas. Shu bitta holat eslatmalarda (telefon, Xabarlar, qizil belgi) va bosh sahifadagi «Diqqat»da boshqa chiqmaydi
--   • Faqat to'ldirilmay qolgan ma'lumotlarga: narx, ulush (foiz), jshshir, ustozsiz (guruh), takror (bir xil ism). Davomat, so'rov, oy yopish, ketganlar hisobi va Kelajak edu'da yo'q: ular bajarilishi kerak
--   • Har o'quvchi / guruh / ustoz alohida: yangisi chiqsa odatdagidek eslatiladi. Qaytarib olish mumkin. Ma'lumot to'g'rilansa yozuv o'zi o'chadi
--   • Hech qanday summa, narx, ulush va hisob-kitob o'zgarmaydi
-- =====================================================================
create table public.eslatma_etiborsiz (
  tur text not null check (tur in ('narx', 'ulush', 'jshshir', 'ustozsiz', 'takror')),
  obyekt text not null,                      -- yozilish / xodim / guruh id si; takrorda — bir xil ismlilarning id lari vergul bilan
  kim uuid references public.xodimlar (id), vaqt timestamptz not null default now(), primary key (tur, obyekt)
);
alter table public.eslatma_etiborsiz enable row level security;   -- siyosat yo'q: faqat quyidagi funksiyalar orqali
revoke all on public.eslatma_etiborsiz from public, anon, authenticated;
create trigger jurnal after insert or delete on public.eslatma_etiborsiz for each row execute function public.jurnal_trigger('obyekt');

create function public.etiborsizmi(p_tur text, p_obyekt text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.eslatma_etiborsiz where tur = p_tur and obyekt = p_obyekt) $$;
create function public.etiborsiz_soni() returns bigint language sql stable security definer set search_path = '' as $$ select count(*) from public.eslatma_etiborsiz $$;

-- To'ldirilmagan ma'lumotlar bittalab (e'tiborsiz qoldirilgani ham). Shartlari 63-qismdagi bilan bir xil
create function push.qatorlar(b date) returns table (tur text, obyekt text, nom text, izoh text) language sql stable security definer set search_path = '' as $$
  select 'narx', t.id::text, t.ism, concat_ws(' · ', t.fan, t.guruh, t.kod) || coalesce((select ' · narxi ' || to_char(n.oydan, 'MM.YYYY') || ' dan yozilgan' from public.narxlar n where n.yozilish_id = t.id and n.oydan > public.oy_boshi(b) and n.narx > 0 order by n.oydan limit 1), '')
    from public.talaba_v t where not t.ketgan and not t.reestr and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= public.oy_boshi(b) order by n.oydan desc limit 1), 0) = 0
  union all select 'jshshir', t.id::text, t.ism, concat_ws(' · ', t.fan, t.guruh, t.kod) from public.talaba_v t where t.reestr and not t.ketgan
             and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)
  union all select 'ustozsiz', g.id::text, g.nom, f.nom from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'
  union all select 'ulush', x.id::text, x.ism, 'O''qituvchi' from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id) and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)
  union all select 'takror', string_agg(t.id::text, ',' order by t.id), min(t.ism), t.fan || ': ' || string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ' order by t.id) from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1 $$;

-- Adminning kutib qolgan ishlari: e'tiborsiz qoldirilgani sanalmaydi
create or replace function push.ishlar(b date) returns table (kalit text, tartib int, soni bigint, sarlavha text, havola text, kut interval, takror int)
language sql stable security definer set search_path = '' as $$
  with q as materialized (select q.tur from push.qatorlar(b) q where not public.etiborsizmi(q.tur, q.obyekt))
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
    union all select 'narx', 6, (select count(*) from q where q.tur = 'narx'), 'Oylik narxi yozilmagan: %s ta', '#/oquvchilar?f=narxsiz', interval '1 day', 3
    union all select 'jshshir', 7, (select count(*) from q where q.tur = 'jshshir'), 'JSHSHIR yozilmagan: %s ta', '#/oquvchilar?f=jshshirsiz', interval '3 days', 7
    union all select 'ustozsiz', 8, (select count(*) from q where q.tur = 'ustozsiz'), 'Ustozi biriktirilmagan guruh: %s ta', '#/guruhlar', interval '3 days', 7
    union all select 'ulush', 9, (select count(*) from q where q.tur = 'ulush'), 'Ulush foizi yozilmagan: %s ta ustoz', '#/oqituvchilar', interval '3 days', 7
    union all select 'takror', 10, (select count(*) from q where q.tur = 'takror'), 'Takror yozilgan o''quvchi: %s ta', '#/', interval '3 days', 7
  ) z where z.soni > 0 $$;

-- Saytda turgan «ishlar» xabarini hozirgi holatga keltiradi: soni, bajarilgan (yoki e'tiborsiz qoldirilgan) qatorlari, qizil bo'limlari. ij — push.ishlar natijasi
create function push.xabar_yangila(ij jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare x record; q jsonb; o jsonb; ch jsonb; bl text[];
begin
  for x in select id, sarlavha, malumot, bolimlar from public.bildirishnomalar where turi = 'eslatma_ishlar' and vaqt >= public.bildirishnoma_chegara() loop
    select coalesce(jsonb_agg(case when i.v is not null then z.v || jsonb_build_object('sarlavha', i.v ->> 'sarlavha') else z.v end order by z.n), '[]'),
           coalesce(jsonb_agg(z.v ->> 'kalit' order by z.n) filter (where i.v is not null), '[]'), coalesce(array_agg(push.bolim(z.v ->> 'kalit')) filter (where i.v is not null), '{}'),
           coalesce(jsonb_agg(z.v ->> 'kalit' order by z.n) filter (where i.v is null and exists (select 1 from public.eslatma_etiborsiz e where e.tur = z.v ->> 'kalit')), '[]')
      into q, o, bl, ch from jsonb_array_elements(x.malumot -> 'qatorlar') with ordinality z(v, n) left join jsonb_array_elements(ij) i(v) on i.v ->> 'kalit' = z.v ->> 'kalit';
    q := jsonb_build_object('qatorlar', q, 'ochiq', o, 'chet', ch, 'hal', o = '[]');
    if x.malumot @> q and jsonb_array_length(x.malumot -> 'ochiq') = jsonb_array_length(o) then continue; end if;
    update public.bildirishnomalar set malumot = x.malumot || q, bolimlar = array(select u from unnest(x.bolimlar) u where u = any (bl)),
           sarlavha = case when jsonb_array_length(q -> 'qatorlar') = 1 and o <> '[]' then q #>> '{qatorlar,0,sarlavha}' else x.sarlavha end where id = x.id;
  end loop;
end $$;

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
  delete from public.eslatma_etiborsiz e where not exists (select 1 from push.qatorlar(b) k where k.tur = e.tur and k.obyekt = e.obyekt);   -- to'g'rilangan: qayta buzilsa yana eslatiladi
  perform push.xabar_yangila(ij);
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

-- ---------------------------------------------------------------- Sayt: «E'tiborsiz qoldirish» oynasi (faqat admin)
--  amal: royxat | qoy (e'tiborsiz) | qaytar. tur — bittasi yoki bo'sh (hammasi)
create function public.sayt_etiborsiz(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = '' as $$
declare c jsonb := public.sayt_ctx(p); a text := coalesce(p ->> 'amal', 'royxat'); t text := nullif(p ->> 'tur', ''); o text := p ->> 'obyekt'; b date := public.bugun();
  f text := nullif(case when p ? 'faqat' then p ->> 'faqat' else p ->> 'tur' end, '');   -- javobda qaysi turi ko'rinsin
begin
  perform public.sayt_admin(c);
  if a = 'qoy' then
    if not exists (select 1 from push.qatorlar(b) q where q.tur = t and q.obyekt = o) then perform public.xato('Bu holat allaqachon to''g''rilangan. Ro''yxatni yangilang'); end if;
    insert into public.eslatma_etiborsiz (tur, obyekt, kim) values (t, o, (c ->> 'xodim')::uuid) on conflict do nothing;
  elsif a = 'qaytar' then delete from public.eslatma_etiborsiz where tur = t and obyekt = o;
  elsif a <> 'royxat' then perform public.xato('Noma''lum amal');
  end if;
  if a <> 'royxat' then perform push.xabar_yangila((select coalesce(jsonb_agg(to_jsonb(i)), '[]') from push.ishlar(b) i)); end if;
  return public.xabar_belgi(c) || jsonb_build_object('etiborsiz', public.etiborsiz_soni(), 'qatorlar', coalesce((
    select jsonb_agg(jsonb_build_object('tur', q.tur, 'obyekt', q.obyekt, 'nom', q.nom, 'izoh', q.izoh, 'chet', e.tur is not null, 'vaqt', e.vaqt, 'kim', x.ism) order by array_position(array['narx', 'ulush', 'jshshir', 'ustozsiz', 'takror'], q.tur), q.nom)
      from push.qatorlar(b) q left join public.eslatma_etiborsiz e on e.tur = q.tur and e.obyekt = q.obyekt left join public.xodimlar x on x.id = e.kim where f is null or q.tur = f), '[]'));
end $$;

-- Xabarlar: e'tiborsiz qoldirilganlar soni ham
create or replace function public.sayt_bildirishnomalar(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = 'public' as $$
declare c jsonb := public.sayt_ctx(p);
begin
  if coalesce((c ->> 'kassir')::boolean, false) then perform public.xato_kod('Xabarlar admin va o''qituvchilar uchun', 'RUXSAT'); end if;
  if coalesce((p ->> 'oqildi')::boolean, false) then
    update public.bildirishnomalar set oqildi = true, tab_oqildi = tab_oqildi or coalesce(p ->> 'oqilganTuri', '') <> '' where not (oqildi and tab_oqildi) and id <= coalesce((p ->> 'gacha')::bigint, 9223372036854775807)
       and turi like coalesce(p ->> 'oqilganTuri', '') || '%' and id in (select id from public.xabar_meniki(c));
  end if;
  return public.xabar_belgi(c) || jsonb_build_object(
    'oqilmagan', public.xabar_belgi(c) -> 'bildirishnoma', 'etiborsiz', case when (c ->> 'admin')::boolean then public.etiborsiz_soni() else 0 end,
    'royxat', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'turi', turi, 'sarlavha', sarlavha, 'matn', coalesce(matn, ''), 'havola', coalesce(havola, ''),
                 'oqildi', oqildi or hal, 'tabOqildi', tab_oqildi or hal, 'hal', hal, 'vaqt', vaqt, 'malumot', malumot) order by id desc)
                 from (select b.*, public.xabar_hal(b.malumot) hal from public.xabar_meniki(c) b where (p ->> 'turi') is null or b.turi like (p ->> 'turi') || '%' order by b.id desc limit 60) b), '[]'));
end $$;

-- Bosh sahifa: «Diqqat talab qiladi»dan ham chiqadi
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
            and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null) and not public.etiborsizmi('jshshir', t.id::text) having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'kelajak',
             'sarl', case when s.v is null then 'Kelajak edu hali yangilanmagan' else 'Kelajak edu ' || (public.bugun() - (s.v at time zone 'Asia/Tashkent')::date) || ' kundan beri yangilanmagan' end,
             'matn', 'Reestr davomati va puli Kelajak edu''dan olinadi. Kompyuterda kelajak.uzedu.uz ga kiring — kengaytma o''zi yangilaydi.', 'havola', '#/kelajak'))
           from (select max(vaqt) v from public.kelajak_sinx) s
          where exists (select 1 from public.kelajak_kalit where faol) and (s.v is null or s.v < now() - interval '3 days')), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol' and not public.etiborsizmi('ustozsiz', g.id::text)), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr and not public.etiborsizmi('narx', t.id::text)
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := coalesce((select jsonb_build_array(jsonb_build_object('tur', 'zarar', 'sarl', count(*) || ' ta ketgan o''quvchi qarzi tasdiq kutmoqda: ' || public.som_m(sum(t.kut)) || ' so''m',
                              'matn', 'Hisob-kitobini ko''rib, zararga o''tkazing yoki to''lovini yozing', 'havola', '#/qarzdorlar?b=kut'))
                              from public.talaba_v t where t.kut > 0 having count(*) > 0), '[]') || diq;
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id) and not public.etiborsizmi('ulush', x.id::text)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1 and not public.etiborsizmi('takror', string_agg(t.id::text, ',' order by t.id))) z), '[]');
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
    'diqqat', diq, 'etiborsiz', case when adm then public.etiborsiz_soni() else 0 end, 'yangilandi', now())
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

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'push'::regnamespace
                or (p.pronamespace = 'public'::regnamespace and p.proname in ('etiborsizmi', 'etiborsiz_soni', 'sayt_etiborsiz')) loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end $$;
grant execute on function public.sayt_etiborsiz(jsonb) to authenticated;
