-- 54-qism (foydalanuvchi so'rovi, 24.12.2026): reestr davomati Kelajak edu'dan tushsa ham, ustoz o'z davomatini olmaguncha dars «olindi» bo'lmaydi
--   • oddiy o'quvchisi bor guruhda dars faqat ustoz kimnidir «Keldi» desa yoki «Hech kim kelmadi» tugmasini bossa olingan hisoblanadi
--   • qo'yib olingan belgi (keldi = false) yoki reestr bolaning vazifasi davomat o'rniga o'tmaydi
--   • shu paytgacha oddiy o'quvchi «kelmadi» deb ko'rinmaydi, foizga kirmaydi, ota-onaga xabar bormaydi; dars belgilanmaganlar ro'yxatida turadi
alter table public.darslar add column if not exists davomat_olindi timestamptz;
alter table public.darslar add column if not exists davomat_oldi uuid references public.xodimlar (id);
comment on column public.darslar.davomat_olindi is 'Ustoz «oddiy o''quvchilardan hech kim kelmadi» deb tasdiqlagan vaqt (kimdir «Keldi» deb belgilansa — bo''shaydi)';

create or replace function public.dars_otildi(p_dars int) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.davomat v where v.dars_id = p_dars and v.keldi and v.manba <> 'kelajak_edu')
      or exists (select 1 from public.darslar d where d.id = p_dars and d.davomat_olindi is not null)
      -- faqat reestr o'quvchilar bor guruh: Kelajak edu'dan tushgan «Keldi» yetarli
      or (exists (select 1 from public.davomat v where v.dars_id = p_dars and v.keldi)
          and not exists (select 1 from public.darslar d join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                            join public.yozilishlar y on y.id = a.yozilish_id and not y.reestr and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
                           where d.id = p_dars)) $$;

-- Ustoz: «oddiy o'quvchilardan hech kim kelmadi» (olindi = true) yoki uni qaytarish (false)
create or replace function public.sayt_davomatolindi(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); d public.darslar; v boolean := coalesce((p ->> 'olindi')::boolean, true);
begin
  select * into d from public.darslar where id = (p ->> 'dars')::bigint / 2 and guruh_id = g.id and holat = 'rejada' for update;
  if d.id is null then perform public.xato('Dars topilmadi'); end if;
  if not public.dars_ochiq(d) then perform public.xato('Bu dars hali ochilmagan — dars kuni soat 07:00 da ochiladi'); end if;
  if v and exists (select 1 from public.davomat a join public.yozilishlar y on y.id = a.yozilish_id where a.dars_id = d.id and a.keldi and not y.reestr) then
    perform public.xato('Bu darsda «Keldi» belgisi bor. Sahifani yangilang');
  end if;
  update public.darslar set davomat_olindi = case when v then now() end, davomat_oldi = case when v then (c ->> 'xodim')::uuid end where id = d.id;
  return jsonb_build_object('olindi', v, 'otdi', public.dars_otildi(d.id));
end $$;
revoke execute on function public.sayt_davomatolindi(jsonb) from public, anon;
grant execute on function public.sayt_davomatolindi(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.sayt_belgila(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh');
  o jsonb; yid int; col bigint; d public.darslar; t public.testlar; soni int := 0; ychk record; kim uuid := (c ->> 'xodim')::uuid;
begin
  for o in select * from jsonb_array_elements(coalesce(p -> 'ozg', '[]')) loop
    select id, holat, ketgan_sana, reestr into ychk from public.yozilishlar where kod = o ->> 'id';
    yid := ychk.id;
    if yid is null then perform public.xato('O''quvchi topilmadi: ' || (o ->> 'id')); end if;
    col := (o ->> 'c')::bigint;
    if col > 0 then
      select * into d from public.darslar where id = col / 2 and guruh_id = g.id;
      if d.id is null then perform public.xato('Dars topilmadi'); end if;
      if not public.dars_ochiq(d) then perform public.xato('Bu dars hali ochilmagan — dars kuni soat 07:00 da ochiladi'); end if;
      if not exists (select 1 from public.azolik a where a.yozilish_id = yid and a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))
         and not exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = yid) then
        perform public.xato('O''quvchi o''sha kuni bu guruhda emas');
      end if;
      if col % 2 = 0 and ychk.reestr and d.sana >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then
        perform public.xato('Reestr o''quvchi davomati Kelajak edu''dan olinadi — saytda belgilanmaydi');
      end if;
      if col % 2 = 0 then
        insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = kim, vaqt = now(), manba = 'sayt';
        if (o ->> 'v')::boolean then update public.darslar set davomat_olindi = null, davomat_oldi = null where id = d.id and davomat_olindi is not null; end if;
      else
        insert into public.davomat (dars_id, yozilish_id, vazifa, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set vazifa = excluded.vazifa, belgilagan = kim, vaqt = now();
      end if;
    else
      select * into t from public.testlar where id = -col and guruh_id = g.id and not bekor;
      if t.id is null then perform public.xato('Test topilmadi'); end if;
      if t.sana > public.bugun() then perform public.xato('Test kuni hali kelmagan'); end if;
      if coalesce(o ->> 'v', '') = '' then
        delete from public.test_ballari where test_id = t.id and yozilish_id = yid;
      else
        if (o ->> 'v')::numeric < 0 or (o ->> 'v')::numeric > t.max_ball then perform public.xato(format('Ball 0 dan %s gacha bo''lsin', t.max_ball)); end if;
        insert into public.test_ballari (test_id, yozilish_id, ball, belgilagan) values (t.id, yid, (o ->> 'v')::numeric, kim)
        on conflict (test_id, yozilish_id) do update set ball = excluded.ball, belgilagan = kim, vaqt = now();
      end if;
    end if;
    soni := soni + 1;
  end loop;
  return jsonb_build_object('soni', soni);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_jurnal(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); oy date; ox date; b date := public.bugun();
  vz jsonb := coalesce(public.soz('VAZN'), '{"davomat":1,"vazifa":1,"test":1}'); r jsonb; kp boolean;
begin
  oy := coalesce(public.oy_sana(p ->> 'oy'),
                 (select max(public.oy_boshi(sana)) from public.darslar where guruh_id = g.id and sana <= b),
                 public.joriy_oy());
  ox := public.oy_oxiri(oy);
  kp := oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');   -- reestr davomati Kelajak edu'dan
  with km as (select k.yozilish_id, k.keldi kel, k.umumiy jami from public.kelajak_yozilish(oy) k where kp),
       dars as (select d.*, public.dars_ochiq(d) ochiq, public.dars_otildi(d.id) otdi
                  from public.darslar d where d.guruh_id = g.id and d.holat = 'rejada' and d.sana between oy and ox),
       tst as (select * from public.testlar where guruh_id = g.id and not bekor and sana between oy and ox),
       yz as (select distinct y.id, y.kod, o.fish, y.reestr, y.holat, y.ketgan_sana
                from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id
               where exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = g.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= oy))
                  or exists (select 1 from public.davomat v join dars d on d.id = v.dars_id where v.yozilish_id = y.id)),
       hujayra as (
         select yz.id yid, d.id did, d.sana, d.ochiq, d.otdi, case when kp and yz.reestr and v.manba <> 'kelajak_edu' then null else v.keldi end keldi, v.vazifa,
                exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.boshlanish <= d.sana
                         and (a.tugash is null or a.tugash >= d.sana) and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)) azo
           from yz cross join dars d left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id),
       nat as (
         select yz.id yid,
                case when yz.reestr and kp then (select km.kel::numeric / nullif(km.jami, 0) from km where km.yozilish_id = yz.id)
                     when yz.reestr then (select count(*) filter (where keldi)::numeric / nullif((select count(*) from dars), 0) from hujayra h where h.yid = yz.id)
                     else (select count(*) filter (where keldi)::numeric / nullif(count(*) filter (where otdi and (azo or keldi is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) end dav,
                (select count(*) filter (where vazifa)::numeric / nullif(count(*) filter (where otdi and (azo or vazifa is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) vaz,
                (select sum(tb.ball) / nullif(sum(t.max_ball), 0) from tst t join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id) tes
           from yz),
       nat2 as (select n.*, (coalesce(dav * (vz ->> 'davomat')::numeric, 0) + coalesce(vaz * (vz ->> 'vazifa')::numeric, 0) + coalesce(tes * (vz ->> 'test')::numeric, 0))
                    / nullif((case when dav is null then 0 else (vz ->> 'davomat')::numeric end) + (case when vaz is null then 0 else (vz ->> 'vazifa')::numeric end)
                           + (case when tes is null then 0 else (vz ->> 'test')::numeric end), 0) um from nat n)
  select jsonb_build_object(
    'fan', p ->> 'fan', 'guruh', g.nom, 'oqt', coalesce((select ism from public.xodimlar where id = g.oqituvchi_id), ''),
    'kunlar', (select string_agg((array['Yak','Du','Se','Chor','Pay','Ju','Sha'])[k + 1], ', ' order by (k + 6) % 7) from unnest(g.dars_kunlari) k),
    'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
    'oylar', (select coalesce(jsonb_agg(m order by m), '[]') from (select distinct public.oy_matn(sana) m from public.darslar where guruh_id = g.id and holat = 'rejada') z),
    'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy), 'kelajak', kp,
    'darslar', coalesce((select jsonb_agg(jsonb_build_object('d', id * 2, 'v', id * 2 + 1, 'sana', sana, 'ochiq', ochiq, 'otdi', otdi, 'olindi', davomat_olindi is not null) order by sana) from dars), '[]'),
    'testlar', coalesce((select jsonb_agg(jsonb_build_object('c', -id, 'nom', coalesce(nom, 'T'), 'max', max_ball, 'izoh', to_char(sana, 'DD.MM.YYYY') || ' — ' || trim_scale(max_ball) || ' ta savol',
                 'ochiq', sana <= b) order by sana, id) from tst), '[]'),
    'natija', '[{"c":1,"nom":"Davomat %"},{"c":2,"nom":"Vazifa %"},{"c":3,"nom":"Test %"},{"c":4,"nom":"Umumiy %"},{"c":5,"nom":"O''sish"}]'::jsonb,
    'qatorlar', coalesce((select jsonb_agg(jsonb_build_object(
        'id', yz.kod, 'ism', yz.fish, 'reestr', yz.reestr,
        'faol', yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null),
        'belgi', case when yz.holat = 'Ketgan' then 'ketgan · ' || to_char(yz.ketgan_sana, 'DD.MM.YYYY')
                      when not exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null) then
                        coalesce((select 'o''tdi → ' || g2.nom || ' (' || to_char(a2.boshlanish, 'DD.MM.YYYY') || ')' from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                   where a2.yozilish_id = yz.id and a2.tugash is null order by a2.boshlanish desc limit 1), 'guruhdan chiqqan')
                      else '' end,
        -- 41-qism: reestr (Kelajak edu oylari) — faqat Kelajak'dan tushgan belgi (yo'q bo'lsa — null)
        'D', (select jsonb_agg(case when kp and yz.reestr then (case when h.keldi then 1 when h.keldi = false then 0 end)
                                    when h.ochiq and (h.azo or h.keldi is not null) then (case when coalesce(h.keldi, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'V', (select jsonb_agg(case when h.ochiq and (h.azo or h.vazifa is not null) then (case when coalesce(h.vazifa, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'T', (select coalesce(jsonb_agg(coalesce(to_jsonb(tb.ball), '""'::jsonb) order by t.sana, t.id), '[]') from tst t left join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id),
        'K', case when kp and yz.reestr then coalesce((select jsonb_build_array(km.kel, km.jami) from km where km.yozilish_id = yz.id), '[null,null]'::jsonb) end,
        'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))
      -- hozir shu guruhda o'qiyotganlar tepada, boshqa guruhga o'tgan / ketganlar oxirida (shu oy tugaguncha)
      order by (yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null)) desc, yz.fish)
      from yz join nat2 n on n.yid = yz.id), '[]'))
  into r;
  return r;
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

CREATE OR REPLACE FUNCTION public.bot_kechki(p_kun date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  b date := coalesce(p_kun, public.bugun()); r record; x record; m text; n int := 0; qism text;
  kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'kechki') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'kechki');

  -- bugungi o'tilgan darslar va har bolaning holati (a'zo bo'lgan, reestr Kelajak edu oylaridan tashqari)
  create temp table _bk on commit drop as
    select d.id dars_id, d.guruh_id, g.nom guruh, g.oqituvchi_id, f.nom fan, y.id yid, y.oquvchi_id, o.fish, y.reestr,
           exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = y.id and v.keldi) keldi,
           public.dars_otildi(d.id) otdi, exists (select 1 from public.davomat v where v.dars_id = d.id and v.manba = 'kelajak_edu') rk
      from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
      join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
      join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
     where d.sana = b and d.holat = 'rejada' and not (y.reestr and b >= kpul);

  -- 1) ota-onaga: bugun kelmadi
  for r in select distinct oo.telegram_id, k.fish, k.fan, k.guruh from _bk k
             join public.ota_ona_farzand ff on ff.oquvchi_id = k.oquvchi_id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where k.otdi and not k.keldi and coalesce((oo.obuna ->> 'kelmadi')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'❗ %s bugun (%s) %s darsiga kelmadi.\nGuruh: %s', r.fish, to_char(b, 'DD.MM'), r.fan, r.guruh), 'kelmadi');
    n := n + 1;
  end loop;

  -- 2) ota-onaga: bugungi test natijasi
  for r in select oo.telegram_id, o.fish, f.nom fan, t.max_ball, tb.ball,
                  (select count(*) + 1 from public.test_ballari t2 where t2.test_id = t.id and t2.ball > tb.ball) orin,
                  (select count(*) from public.test_ballari t2 where t2.test_id = t.id) jami
             from public.testlar t join public.test_ballari tb on tb.test_id = t.id
             join public.yozilishlar y on y.id = tb.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
             join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where t.sana = b and not t.bekor and coalesce((oo.obuna ->> 'test')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'📝 %s — %s testi (%s)\nNatija: %s / %s ball (%s%%)\nGuruhda: %s-o''rin (%s ta o''quvchi)',
      r.fish, r.fan, to_char(b, 'DD.MM'), trim_scale(r.ball), trim_scale(r.max_ball), round(r.ball * 100 / nullif(r.max_ball, 0)), r.orin, r.jami), 'test');
    n := n + 1;
  end loop;

  -- 3) o'qituvchiga: o'z guruhlari
  for x in select xo.id, xo.telegram_id from public.xodimlar xo
            where xo.faol and xo.ochirilgan_vaqt is null and xo.telegram_id is not null
              and exists (select 1 from _bk where _bk.oqituvchi_id = xo.id) loop
    m := format(E'📋 Bugungi darslar (%s)', to_char(b, 'DD.MM'));
    for r in select guruh, fan, bool_or(otdi) otdi, bool_or(rk) rk, count(*) filter (where keldi) kel, count(*) jami,
                    string_agg(fish, ', ' order by fish) filter (where not keldi) yoq
               from _bk where oqituvchi_id = x.id group by guruh, fan order by guruh loop
      m := m || E'\n\n' || case when r.otdi then format(E'✅ %s · %s — keldi %s / %s', r.guruh, r.fan, r.kel, r.jami)
                                   || coalesce(E'\n   Kelmadi: ' || r.yoq, '')
                               else format('❗ %s · %s — dars belgilanmagan', r.guruh, r.fan)
                                    || case when r.rk then E'\n   Reestr davomati Kelajak edu''dan tushgan, qolganlarni siz belgilaysiz' else '' end end;
    end loop;
    -- ketma-ket 2 dars qoldirganlar (o'z guruhlari, oxirgi 2 ta o'tilgan dars)
    select string_agg(z.fish || ' (' || z.guruh || ')', ', ' order by z.fish) into qism from (
      select distinct o.fish, g.nom guruh from public.guruhlar g
        join public.azolik a on a.guruh_id = g.id and a.tugash is null
        join public.yozilishlar y on y.id = a.yozilish_id and y.holat = 'Faol' and not (y.reestr and b >= kpul)
        join public.oquvchilar o on o.id = y.oquvchi_id
       where g.oqituvchi_id = x.id and g.holat = 'Faol'
         and (select count(*) from (select d.id from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
                                     and public.dars_otildi(d.id) order by d.sana desc limit 2) l
               where not exists (select 1 from public.davomat v where v.dars_id = l.id and v.yozilish_id = y.id and v.keldi)) = 2
         and (select count(*) from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
               and public.dars_otildi(d.id)) >= 2) z;
    if qism is not null then m := m || E'\n\n⚠️ Ketma-ket 2 dars qoldirgan: ' || qism; end if;
    perform public.xabar_qosh(x.telegram_id, m, 'oqt_kunlik');
    n := n + 1;
  end loop;

  -- 4) adminga: kun xulosasi
  m := format(E'📊 Kun xulosasi — %s', to_char(b, 'DD.MM.YYYY'));
  select E'\n\n💵 Tushum: ' || public.som_m(sum(s)) || ' so''m' || E'\n   ' || string_agg(usul || ': ' || public.som_m(s), ' · ' order by usul) into qism
    from (select usul, sum(summa) s from public.tolovlar where sana = b and not bekor and usul <> 'Zarar' group by usul) t;
  m := m || coalesce(qism, E'\n\n💵 Bugun to''lov yo''q');
  select E'\n\n📚 Darslar: ' || count(*) || ' ta, belgilangan ' || count(*) filter (where otdi)
         || coalesce(E'\n   ❗ Belgilanmagan: ' || string_agg(guruh, ', ' order by guruh) filter (where not otdi), '')
         || E'\n   Kelmaganlar: ' || coalesce(sum(yoq) filter (where otdi), 0) || ' ta' into qism
    from (select dars_id, guruh, bool_or(otdi) otdi, count(*) filter (where not keldi) yoq from _bk group by dars_id, guruh) z having count(*) > 0;
  m := m || coalesce(qism, '');
  select E'\n\n👥 Bugun qo''shildi: ' || (select count(*) from public.yozilishlar where qoshilgan = b)
         || ' · ketdi: ' || (select count(*) from public.yozilishlar where ketgan_sana = b) into qism;
  m := m || qism;
  select E'\n🔔 Kutilayotgan so''rovlar: ' || n2 into qism from (select (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
         + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
         + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') n2) z where n2 > 0;
  m := m || coalesce(qism, '');
  if exists (select 1 from public.kelajak_kalit where faol) and coalesce((select max(vaqt) from public.kelajak_sinx), '-infinity') < now() - interval '3 days' then
    m := m || E'\n🏛 Kelajak edu 3 kundan beri yangilanmagan — kompyuterda kelajak.uzedu.uz ga kiring';
  end if;
  select E'\n🔒 Yopilmagan oy: ' || string_agg(public.oy_nomi(mm::date), ', ') into qism
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') mm
   where not exists (select 1 from public.oy_yopish y where y.oy = mm::date);
  m := m || coalesce(qism, '');
  for x in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null loop
    perform public.xabar_qosh(x.telegram_id, m, 'admin_kunlik');
    n := n + 1;
  end loop;
  return n;
end $function$;
