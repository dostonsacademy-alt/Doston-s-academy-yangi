-- =====================================================================
--  DOSTON ACADEMY — 37-qism: reestr xabarlari (Kelajak edu bo'yicha) va saytdagi qo'ng'iroqcha
--   • ertalab (REESTR_ERTALAB_SOAT, 07:00): bugun Kelajak edu grafigida darsi bor reestr bolalar — soati, ismi, telefoni
--   • kechqurun: REESTR_KECHKI_SOAT (19:00) dan keyingi birinchi Kelajak edu sinxronidan so'ng —
--       bugun kelmaganlar, Kelajak edu'da hali belgilanmaganlar, ketma-ket 2+ dars kelmaganlar;
--       sinxron bo'lmasa — REESTR_KECHKI_OXIRGI (23:00) da oxirgi ma'lumot bilan (ogohlantirish bilan)
--   • hammasi bildirishnomalar jadvaliga (saytdagi 🔔) + superadmin Telegram'iga (mavjud «bot» trigger)
--   • Kelajak edu sahifasi: har qatorning kunma-kun holati (hl) — «0 / 14» bosilganda ko'rinadi
--   • sayt_men: sorovSoni — kutilayotgan so'rovlar (menyudagi «So'rovlar» soni)
-- =====================================================================
alter table public.bildirishnomalar add column if not exists malumot jsonb;

insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('REESTR_ERTALAB_SOAT', '7', 'Reestr: ertalabki «bugun darsi borlar» xabari soati (Toshkent)'),
  ('REESTR_KECHKI_SOAT', '19', 'Reestr: shu soatdan keyingi birinchi Kelajak edu sinxronidan so''ng «kelmaganlar» xabari'),
  ('REESTR_KECHKI_OXIRGI', '23', 'Reestr: kechqurun sinxron bo''lmasa — «kelmaganlar» xabari shu soatda oxirgi ma''lumot bilan')
on conflict (kalit) do nothing;

-- 998901234567 → +998 90 123 45 67
create or replace function public.tel_chiroy(t text) returns text
language sql immutable set search_path = public as $$
  select case when coalesce(t, '') = '' then null
              when t ~ '^998\d{9}$' then '+998 ' || substr(t, 4, 2) || ' ' || substr(t, 6, 3) || ' ' || substr(t, 9, 2) || ' ' || substr(t, 11, 2)
              else t end
$$;

-- Kelajak edu holati → 2 keldi, 1 kelmadi, 0 dars bor (hali belgilanmagan / rejada), null — dars yo'q
create or replace function public.kelajak_h(s int) returns int
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j)
  select case when s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) then 2
              when s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) then 1
              when s in (select jsonb_array_elements_text(j -> 'rejada')::int from k) then 0 end
$$;

-- Bola haqida: bizdagi ism, telefon, guruh, fan, dars vaqti (yozilish bo'lmasa — JSHSHIR bo'yicha o'quvchi)
create or replace function public.reestr_bola(p_pinfl text, p_yoz int, b date)
returns table (kod text, ism text, tel text, tel2 text, fan text, guruh text, vaqt time)
language sql stable security definer set search_path = public as $$
  with o as (select o.*, y.kod, y.fan_id, y.id yid from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id where y.id = p_yoz
             union all
             select o.*, null, null, null from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id
              where p_yoz is null and r.jshshir = p_pinfl and o.ochirilgan_vaqt is null)
  select o.kod, o.fish, public.tel_chiroy(o.ota_ona_tel), public.tel_chiroy(o.qoshimcha_tel), f.nom, g.nom, g.dars_vaqti
    from (select * from o limit 1) o
    left join public.fanlar f on f.id = o.fan_id
    left join lateral (select g2.nom, g2.dars_vaqti from public.azolik a join public.guruhlar g2 on g2.id = a.guruh_id
                        where a.yozilish_id = o.yid and a.boshlanish <= b and (a.tugash is null or a.tugash >= b)
                        order by a.boshlanish desc, a.id desc limit 1) g on true
$$;

-- Bir kun: Kelajak edu grafigida darsi bor reestr bolalar va holati (bola + bizdagi fan bo'yicha bitta qator)
create or replace function public.reestr_kun(b date)
returns table (pinfl text, yozilish_id int, kod text, ism text, tel text, tel2 text, fan text, guruh text, vaqt time, togarak text, holat int)
language sql stable security definer set search_path = public as $$
  with m as (select * from public.kelajak_moslik(public.oy_boshi(b))),
       e as (select d.pinfl, d.fish, t.nom togarak, mm.yozilish_id, public.kelajak_h((x ->> 's')::int) h
               from public.kelajak_davomat d
               join public.kelajak_togarak t on t.id = d.togarak_id
               cross join lateral jsonb_array_elements(d.holatlar) x
               left join m mm on mm.pinfl = d.pinfl and mm.togarak_id = d.togarak_id and mm.kelajak_id = d.kelajak_id
              where d.oy = public.oy_boshi(b) and left(x ->> 'k', 10) = b::text),
       g as (select e.pinfl, e.yozilish_id, min(e.fish) fish, string_agg(distinct e.togarak, ', ') togarak, max(e.h) h
               from e where e.h is not null group by 1, 2)
  select g.pinfl, g.yozilish_id, i.kod, coalesce(i.ism, g.fish), i.tel, i.tel2, i.fan, i.guruh, i.vaqt, g.togarak, g.h
    from g left join lateral public.reestr_bola(g.pinfl, g.yozilish_id, b) i on true
   where g.yozilish_id is null
      or exists (select 1 from public.yozilishlar y where y.id = g.yozilish_id and (y.holat = 'Faol' or y.ketgan_sana >= b))
$$;

-- Ketma-ket kelmaganlar: b kunigacha (joriy va o'tgan oy) belgilangan darslarning oxirgilari ketma-ket «kelmadi»
create or replace function public.reestr_ketma(b date, p_kamida int default 2)
returns table (pinfl text, yozilish_id int, soni int, sanalar text, kod text, ism text, tel text, tel2 text, fan text, guruh text, vaqt time, togarak text)
language sql stable security definer set search_path = public as $$
  with mm as (select public.oy_boshi(b) oy, k.* from public.kelajak_moslik(public.oy_boshi(b)) k
              union all
              select (public.oy_boshi(b) - interval '1 month')::date, k.* from public.kelajak_moslik((public.oy_boshi(b) - interval '1 month')::date) k),
       e as (select d.pinfl, d.fish, t.nom togarak, m.yozilish_id, left(x ->> 'k', 10)::date kun, public.kelajak_h((x ->> 's')::int) h
               from public.kelajak_davomat d
               join public.kelajak_togarak t on t.id = d.togarak_id
               cross join lateral jsonb_array_elements(d.holatlar) x
               left join mm m on m.oy = d.oy and m.pinfl = d.pinfl and m.togarak_id = d.togarak_id and m.kelajak_id = d.kelajak_id
              where d.oy in (public.oy_boshi(b), (public.oy_boshi(b) - interval '1 month')::date) and left(x ->> 'k', 10)::date <= b),
       -- har bola + fan: kun bo'yicha (bir kun bir marta; kelgan bo'lsa — keldi)
       k as (select e.pinfl, e.yozilish_id, case when e.yozilish_id is null then e.togarak end tg, e.kun, max(e.h) h, min(e.fish) fish,
                    string_agg(distinct e.togarak, ', ') togarak
               from e where e.h in (1, 2) group by 1, 2, 3, 4),
       s as (select k.pinfl, k.yozilish_id, k.tg, min(k.fish) fish, string_agg(distinct k.togarak, ', ') togarak,
                    count(*) filter (where k.h = 1 and k.kun > coalesce(z.oxirgi, '-infinity')) soni,
                    string_agg(to_char(k.kun, 'DD.MM'), ', ' order by k.kun) filter (where k.h = 1 and k.kun > coalesce(z.oxirgi, '-infinity')) sanalar
               from k left join lateral (select max(k2.kun) oxirgi from k k2 where k2.pinfl = k.pinfl and k2.yozilish_id is not distinct from k.yozilish_id
                                           and k2.tg is not distinct from k.tg and k2.h = 2) z on true
              group by 1, 2, 3)
  select s.pinfl, s.yozilish_id, s.soni::int, s.sanalar, i.kod, coalesce(i.ism, s.fish), i.tel, i.tel2, i.fan, i.guruh, i.vaqt, s.togarak
    from s left join lateral public.reestr_bola(s.pinfl, s.yozilish_id, b) i on true
   where s.soni >= p_kamida
     and (s.yozilish_id is null or exists (select 1 from public.yozilishlar y where y.id = s.yozilish_id and y.holat = 'Faol'))
$$;

-- Bildirishnoma qatori (sayt uchun) va matn qatori (Telegram uchun)
create or replace function public.reestr_qator_json(kod text, ism text, tel text, tel2 text, fan text, guruh text, vaqt time, togarak text) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_strip_nulls(jsonb_build_object('kod', kod, 'ism', ism, 'tel', tel, 'tel2', tel2, 'fan', fan, 'guruh', guruh,
                                              'vaqt', to_char(vaqt, 'HH24:MI'), 'togarak', togarak))
$$;
create or replace function public.reestr_qator_matn(r jsonb) returns text
language sql immutable set search_path = public as $$
  select coalesce(r ->> 'vaqt', '--:--') || ' · ' || (r ->> 'ism') || ' · ' || coalesce(r ->> 'tel', 'tel. yo''q')
         || ' · ' || coalesce((r ->> 'guruh') || ' (' || (r ->> 'fan') || ')', coalesce(r ->> 'togarak', '') || ' — bizda biriktirilmagan')
         || coalesce(' — ' || (r ->> 'soni') || ' dars: ' || (r ->> 'sanalar'), '')
$$;

-- ---------------------------------------------------------------- Ertalab
create or replace function public.reestr_ertalab(p_kun date default null) returns int
language plpgsql security definer set search_path = public as $$
declare b date := coalesce(p_kun, public.bugun()); q jsonb; n int;
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'reestr_ertalab') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'reestr_ertalab');
  if b < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then return 0; end if;
  if not exists (select 1 from public.kelajak_davomat where oy = public.oy_boshi(b)) then
    insert into public.bildirishnomalar (turi, sarlavha, matn, havola, malumot)
    values ('reestr_ertalab', format('Reestr: %s uchun Kelajak edu ma''lumoti yo''q', public.oy_nomi(public.oy_boshi(b))),
            'Bugungi reestr darslarini aniqlab bo''lmadi. Kompyuterda kelajak.uzedu.uz ga kiring — davomat o''zi yuklanadi.', '#/kelajak',
            jsonb_build_object('tur', 'ertalab', 'kun', b, 'qatorlar', '[]'::jsonb));
    return 1;
  end if;
  select jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak) order by r.vaqt nulls last, r.ism), count(*)
    into q, n from public.reestr_kun(b) r;
  if coalesce(n, 0) = 0 then return 0; end if;
  insert into public.bildirishnomalar (turi, sarlavha, matn, havola, malumot)
  values ('reestr_ertalab', format('Reestr: bugun %s ta bolaning darsi bor (%s)', n, to_char(b, 'DD.MM')),
          left((select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(q) x), 3500), '#/kelajak',
          jsonb_build_object('tur', 'ertalab', 'kun', b, 'qatorlar', q));
  return 1;
end $$;

-- ---------------------------------------------------------------- Kechqurun
-- p_majbur: sinxronni kutmasdan (REESTR_KECHKI_OXIRGI da) — oxirgi ma'lumot bilan
create or replace function public.reestr_kechki(p_kun date default null, p_majbur boolean default false) returns int
language plpgsql security definer set search_path = public as $$
declare
  b date := coalesce(p_kun, public.bugun());
  soat int := coalesce(nullif(current_setting('app.soat', true), '')::int, extract(hour from now() at time zone 'Asia/Tashkent')::int);
  sinx timestamptz := (select max(vaqt) from public.kelajak_sinx where oy = public.oy_boshi(b));
  jami int; keldi int; kelm jsonb; belg jsonb; ketma jsonb; m text; sarl text; ogoh text;
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'reestr_kechki') then return 0; end if;
  if not p_majbur and soat < coalesce(public.soz_son('REESTR_KECHKI_SOAT', 19)::int, 19) then return 0; end if;
  if b < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'reestr_kechki');

  select count(*), count(*) filter (where r.holat = 2),
         jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak) order by r.vaqt nulls last, r.ism) filter (where r.holat = 1),
         jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak) order by r.vaqt nulls last, r.ism) filter (where r.holat = 0)
    into jami, keldi, kelm, belg from public.reestr_kun(b) r;
  if coalesce(jami, 0) = 0 then return 0; end if;   -- bugun reestr darsi yo'q
  select jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak)
                   || jsonb_build_object('soni', r.soni, 'sanalar', r.sanalar) order by r.soni desc, r.ism)
    into ketma from public.reestr_ketma(b) r;

  if p_majbur and (sinx is null or (sinx at time zone 'Asia/Tashkent') < b + make_time(coalesce(public.soz_son('REESTR_KECHKI_SOAT', 19)::int, 19), 0, 0)) then
    ogoh := 'Kelajak edu kechqurun yangilanmadi (oxirgi: ' || coalesce(to_char(sinx at time zone 'Asia/Tashkent', 'DD.MM HH24:MI'), 'yo''q')
            || ') — ma''lumot to''liq bo''lmasligi mumkin.';
  end if;
  sarl := case when kelm is null and belg is null then format('Reestr: bugun hamma keldi — %s / %s (%s)', keldi, jami, to_char(b, 'DD.MM'))
               else format('Reestr: bugun %s ta bola kelmadi (%s)', coalesce(jsonb_array_length(kelm), 0), to_char(b, 'DD.MM')) end;
  m := concat_ws(E'\n\n',
         ogoh,
         format('Keldi: %s / %s', keldi, jami),
         'Kelmadi:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(kelm) x),
         'Kelajak edu''da hali belgilanmagan:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(belg) x),
         'Ketma-ket 2 va undan ko''p dars kelmagan:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(ketma) x));
  insert into public.bildirishnomalar (turi, sarlavha, matn, havola, malumot)
  values ('reestr_kechki', sarl, left(m, 3500), '#/kelajak',
          jsonb_strip_nulls(jsonb_build_object('tur', 'kechki', 'kun', b, 'jami', jami, 'keldi', keldi, 'sinx', sinx, 'ogoh', ogoh,
                                               'kelmadi', kelm, 'belgilanmagan', belg, 'ketma', ketma)));
  return 1;
end $$;

-- Kelajak edu sinxronidan keyin (joriy oy) — kechki xabar vaqti kelgan bo'lsa yuboriladi. Xato sinxronni to'xtatmaydi.
create or replace function public.kelajak_sinx_xabar() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.oy = public.oy_boshi(public.bugun()) then
    begin perform public.reestr_kechki(null, false);
    exception when others then raise warning 'reestr_kechki: %', sqlerrm; end;
  end if;
  return new;
end $$;
drop trigger if exists reestr_xabar on public.kelajak_sinx;
create trigger reestr_xabar after insert on public.kelajak_sinx for each row execute function public.kelajak_sinx_xabar();

-- Har soat (pg_cron, 38-qismda): ertalabki va kechki (oxirgi muddat) xabarlar
create or replace function public.reestr_soatlik() returns int
language plpgsql security definer set search_path = public as $$
declare soat int := coalesce(nullif(current_setting('app.soat', true), '')::int, extract(hour from now() at time zone 'Asia/Tashkent')::int); n int := 0;
begin
  if soat = coalesce(public.soz_son('REESTR_ERTALAB_SOAT', 7)::int, 7) then n := n + public.reestr_ertalab(); end if;
  if soat = coalesce(public.soz_son('REESTR_KECHKI_OXIRGI', 23)::int, 23) then n := n + public.reestr_kechki(null, true); end if;
  return n;
end $$;

-- ---------------------------------------------------------------- Sayt: qo'ng'iroqcha
create or replace function public.sayt_bildirishnomalar(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  if coalesce((p ->> 'oqildi')::boolean, false) then update public.bildirishnomalar set oqildi = true where not oqildi; end if;
  return jsonb_build_object(
    'oqilmagan', (select count(*) from public.bildirishnomalar where not oqildi),
    'royxat', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'turi', turi, 'sarlavha', sarlavha, 'matn', coalesce(matn, ''), 'havola', coalesce(havola, ''),
                 'oqildi', oqildi, 'vaqt', vaqt, 'malumot', malumot) order by id desc)
                 from (select * from public.bildirishnomalar where (p ->> 'turi') is null or turi like (p ->> 'turi') || '%' order by id desc limit 60) b), '[]'));
end $$;

CREATE OR REPLACE FUNCTION public.sayt_men(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  return jsonb_build_object(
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
    'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'yopiq', (select coalesce(jsonb_agg(public.oy_matn(oy) order by oy), '[]') from public.oy_yopish),
    'kelajakSinx', case when c ->> 'rol' = 'superadmin' then (select max(vaqt) from public.kelajak_sinx) end,
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'sorovSoni', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
                   + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda') else 0 end,
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_kelajak(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
        tarif bigint := (select narx from public.reestr_narx where oydan <= v_oy order by oydan desc limit 1);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy),
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'fanlar', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom) order by f.tartib, f.id), '[]') from public.fanlar f where f.faol),
    -- «Fanga qo'shish» uchun: faol guruhlar (fan, dars kunlari ISO)
    'guruhlarK', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom, 'fan', g.fan_id, 'kunlar', public.kunlar_iso(g.dars_kunlari),
                   'oqt', coalesce((select x.ism from public.xodimlar x where x.id = g.oqituvchi_id), '')) order by g.nom), '[]') from public.guruhlar g where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'fan', t.fan_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda, 'kunlar', k.kunlar,
                     'tg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_tg(v_oy) g where g.pinfl = d.pinfl and g.togarak_id = d.togarak_id),
                     'tgQolda', (select f.yozilish_id is not null from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id),
                     'kg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_guruh(v_oy) g where g.pinfl = d.pinfl and g.kunlar = k.kunlar),
                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom,
                                     'guruh', (select g2.nom || ' · ' || public.kunlar_matn(g2.dars_kunlari) from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                                where a2.yozilish_id = y2.id and a2.tugash is null order by a2.boshlanish desc limit 1)) order by f2.tartib), '[]')
                                   from public.reestr_malumot r2 join public.yozilishlar y2 on y2.oquvchi_id = r2.oquvchi_id and y2.reestr and y2.holat = 'Faol'
                                   join public.fanlar f2 on f2.id = y2.fan_id where r2.jshshir = d.pinfl), 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'fan', (select nom from public.fanlar where id = y.fan_id), 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     -- 37-qism: shu qatordagi dars kunlari va holati: [kun, holat] (4 — dars yo'q — kirmaydi)
                     'hl', (select coalesce(jsonb_agg(jsonb_build_array(left(x ->> 'k', 10), (x ->> 's')::int) order by x ->> 'k'), '[]') from jsonb_array_elements(d.holatlar) x
                             where (x ->> 's')::int in (select jsonb_array_elements_text(j)::int from jsonb_each(coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}')) e(n, j))),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', (select case when k2.umumiy = 0 then null when k2.keldi >= k2.umumiy then coalesce(y.reestr_tarif, tarif)
                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k2.keldi / k2.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end
                                       from public.kelajak_yozilish(v_oy) k2 where k2.yozilish_id = y.id),
                     -- yozilish bo'yicha (turli kunlar bir martadan): birlashgan qator uchun
                     'shaxs', (select jsonb_build_object('umumiy', s.umumiy, 'keldi', s.keldi, 'kelmadi', s.kelmadi) from public.kelajak_pinfl(v_oy) s where s.pinfl = d.pinfl),
                     'yoz', (select jsonb_build_object('umumiy', k3.umumiy, 'keldi', k3.keldi, 'kelmadi', k3.kelmadi) from public.kelajak_yozilish(v_oy) k3 where k3.yozilish_id = y.id),
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'fan' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id and k.kelajak_id = d.kelajak_id
                   left join public.yozilishlar y on y.id = k.yozilish_id left join public.oquvchilar o on o.id = y.oquvchi_id
                   left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = v_oy
                  where d.oy = v_oy),
    -- bizda reestr, lekin Kelajak edu'da topilmadi
    -- biriktirish uchun: bizdagi faol reestr o'quvchilar
    'nomzodlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                   from public.talaba_v t where t.reestr and not t.ketgan),
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and not exists (select 1 from public.kelajak_moslik(v_oy) k where k.yozilish_id = t.id)));
end $function$;

revoke execute on function public.tel_chiroy(text), public.kelajak_h(int), public.reestr_bola(text, int, date), public.reestr_kun(date),
  public.reestr_ketma(date, int), public.reestr_qator_json(text, text, text, text, text, text, time, text), public.reestr_qator_matn(jsonb),
  public.reestr_ertalab(date), public.reestr_kechki(date, boolean), public.kelajak_sinx_xabar(), public.reestr_soatlik() from public, anon, authenticated;
grant execute on function public.sayt_bildirishnomalar(jsonb), public.sayt_men(jsonb), public.sayt_kelajak(jsonb) to authenticated;
