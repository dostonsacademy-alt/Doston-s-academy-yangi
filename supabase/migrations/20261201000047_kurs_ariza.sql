-- =====================================================================
--  DOSTON ACADEMY — 47-qism: bot orqali kursga yozilish (ota-ona arizasi)
--   • Ota-ona raqami bazada topilmasa — Mini App'da 2 tanlov: «Raqamni biriktirish» (avvalgidek — farzand ismini yozadi)
--     yoki «Kursga yozilish»: farzand FISH, tug'ilgan yili, kurs (narxi bilan), reestr (ixtiyoriy belgi), izoh.
--   • Kurs narxlari — Sozlamalar (KURS_NARX: {fan_id: so'm}); botda shu ko'rinadi. Reestr — tekin (yozuv bilan).
--   • Admin saytda (So'rovlar): «Qabul qilish» — guruh, reestr / oddiy, narx tanlanadi, o'quvchi yaratiladi,
--     ota-ona farzandiga darhol ulanadi; «Rad etish». Ikkalasida admin xat yozadi — Telegram'ga boradi (bir martalik javob).
--   • Boshqa ota-ona so'rovlariga ham (raqam / ism bo'yicha) tasdiq / rad bilan xat qo'shish mumkin.
-- =====================================================================

insert into public.sozlamalar (kalit, qiymat, izoh)
select 'KURS_NARX', coalesce(jsonb_object_agg(f.id::text, case when f.nom ilike 'ingliz%' then 250000 else 200000 end), '{}'),
       'Bot orqali kursga yozilishda ko''rinadigan oylik narx (fan id → so''m); qabulda o''quvchiga shu narx qo''yiladi'
  from public.fanlar f where f.faol
on conflict (kalit) do nothing;

alter table public.ota_ona_farzand drop constraint if exists ota_ona_farzand_usul_check;
alter table public.ota_ona_farzand add constraint ota_ona_farzand_usul_check check (usul in ('telefon', 'ism', 'ariza'));

create table public.kurs_ariza (
  id           serial primary key,
  ota_ona_id   uuid not null references public.ota_onalar (id),
  fish         text not null,
  tugilgan_yil int,
  fan_id       int  not null references public.fanlar (id),
  reestr       boolean,                     -- ota-ona belgisi (ixtiyoriy): true — reestrda turadi
  izoh         text,
  holat        text not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'qabul', 'rad')),
  vaqt         timestamptz not null default now(),
  hal_qildi    uuid references public.xodimlar (id),
  hal_vaqt     timestamptz,
  javob        text,                        -- admin xati
  yozilish_id  int references public.yozilishlar (id)
);
alter table public.kurs_ariza enable row level security;
revoke all on public.kurs_ariza from anon, authenticated;
grant select on public.kurs_ariza to authenticated;
create policy superadmin_oqish on public.kurs_ariza for select to authenticated using (public.men_superadmin());
create trigger jurnal after insert or update on public.kurs_ariza for each row execute function public.jurnal_trigger('id');
create index on public.kurs_ariza (holat);

-- Kurslar (botda): fan, narx
create or replace function public.kurs_royxat() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom, 'narx', (public.soz('KURS_NARX') ->> f.id::text)::bigint) order by f.tartib, f.id), '[]')
    from public.fanlar f where f.faol
$$;

-- ---------------------------------------------------------------- Mini App
CREATE OR REPLACE FUNCTION public.mini_men(p_init text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; oo public.ota_onalar;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  select * into oo from public.ota_onalar where telegram_id = t.telegram_id and faol;
  return jsonb_build_object(
    'tg', jsonb_build_object('id', t.telegram_id, 'ism', t.ism, 'telefon', t.telefon),
    'xodim', case when x.id is not null then jsonb_build_object('id', x.id, 'ism', x.ism, 'rol', x.rol, 'login', x.login) end,
    'farzandlar', coalesce((select jsonb_agg(jsonb_build_object('oquvchi_id', o.id, 'fish', o.fish, 'holat', f.holat,
                              'fanlar', (select coalesce(jsonb_agg(fn.nom order by fn.tartib), '[]') from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                                          where y.oquvchi_id = o.id and y.holat = 'Faol')) order by o.fish)
                              from public.ota_ona_farzand f join public.oquvchilar o on o.id = f.oquvchi_id
                             where f.ota_ona_id = oo.id and f.holat <> 'rad' and o.ochirilgan_vaqt is null), '[]'::jsonb),
    'matnSorov', coalesce((select jsonb_agg(jsonb_build_object('matn', s.matn, 'holat', s.holat, 'vaqt', s.vaqt) order by s.id desc)
                             from public.ota_ona_matn_sorov s where s.ota_ona_id = oo.id and s.vaqt > now() - interval '30 days'), '[]'::jsonb),
    -- 47-qism: kursga yozilish arizalari va kurslar
    'kursAriza', coalesce((select jsonb_agg(jsonb_build_object('fish', a.fish, 'fan', f.nom, 'holat', a.holat, 'vaqt', a.vaqt, 'javob', a.javob) order by a.id desc)
                             from public.kurs_ariza a join public.fanlar f on f.id = a.fan_id where a.ota_ona_id = oo.id and a.vaqt > now() - interval '30 days'), '[]'::jsonb),
    'kurslar', public.kurs_royxat(),
    'obuna', oo.obuna,
    'kutilmoqda', (select count(*) from public.ota_ona_farzand where ota_ona_id = oo.id and holat = 'kutilmoqda')
                + (select count(*) from public.ota_ona_matn_sorov where ota_ona_id = oo.id and holat = 'kutilmoqda')
                + (select count(*) from public.kurs_ariza where ota_ona_id = oo.id and holat = 'kutilmoqda'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'markazTel', public.soz('MARKAZ_TELEFON') #>> '{}',
    'telefon_kerak', t.telefon is null) || public.mini_nomzod_(t);
end $function$;

create or replace function public.mini_kurs_ariza(p_init text, p_fish text, p_fan int, p_yil int default null, p_reestr boolean default null, p_izoh text default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); oo uuid; f public.fanlar; v_fish text := regexp_replace(trim(coalesce(p_fish, '')), '\s+', ' ', 'g');
        narx bigint;
begin
  if t.telefon is null then perform public.xato('Avval telefon raqamingizni yuboring'); end if;
  if length(v_fish) < 5 or v_fish !~ '\s' then perform public.xato('Farzandingizning familiyasi va ismini to''liq yozing'); end if;
  select * into f from public.fanlar where id = p_fan and faol;
  if f.id is null then perform public.xato('Kursni tanlang'); end if;
  if p_yil is not null and p_yil not between extract(year from public.bugun())::int - 25 and extract(year from public.bugun())::int - 3 then
    perform public.xato('Tug''ilgan yili noto''g''ri');
  end if;
  if (select count(*) from public.kurs_ariza a join public.ota_onalar o on o.id = a.ota_ona_id
       where o.telegram_id = t.telegram_id and a.vaqt > now() - interval '1 day') >= 5 then
    perform public.xato('Bir kunda ko''pi bilan 5 ta ariza');
  end if;
  insert into public.ota_onalar (telegram_id, telefon, ism) values (t.telegram_id, t.telefon, t.ism)
  on conflict (telegram_id) do update set telefon = excluded.telefon returning id into oo;
  if exists (select 1 from public.kurs_ariza where ota_ona_id = oo and fan_id = f.id and holat = 'kutilmoqda' and public.ism_norm(fish) = public.ism_norm(v_fish)) then
    perform public.xato('Bu ariza allaqachon yuborilgan — javobni kuting');
  end if;
  insert into public.kurs_ariza (ota_ona_id, fish, tugilgan_yil, fan_id, reestr, izoh)
  values (oo, left(v_fish, 120), p_yil, f.id, case when p_reestr then true end, nullif(left(trim(coalesce(p_izoh, '')), 300), ''));
  narx := (public.soz('KURS_NARX') ->> f.id::text)::bigint;
  perform public.superadminga('kurs_ariza', 'Kursga yozilish arizasi',
    format('%s%s — %s%s · Telegram: %s, tel: +%s%s', left(v_fish, 120), coalesce(' (' || p_yil || ')', ''), f.nom,
           case when p_reestr then ' · reestrda turadi (ota-ona belgisi)' else '' end, coalesce(t.ism, '—'), t.telefon,
           coalesce(E'\nIzoh: ' || nullif(left(trim(coalesce(p_izoh, '')), 300), ''), '')), '#/sorovlar');
  return public.mini_men(p_init);
end $$;
revoke execute on function public.kurs_royxat() from public, anon, authenticated;
revoke execute on function public.mini_kurs_ariza(text, text, int, int, boolean, text) from public;
grant execute on function public.mini_kurs_ariza(text, text, int, int, boolean, text) to anon, authenticated;

-- ---------------------------------------------------------------- Sayt: so'rovlar ro'yxati (+ arizalar, guruhlar)
CREATE OR REPLACE FUNCTION public.sorovlar_royxati()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object(
    'xodim', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'xodim', x.ism, 'rol', x.rol, 'tg_ism', t.ism, 'telefon', t.telefon, 'vaqt', s.sorov_vaqt) order by s.id)
               from public.xodim_ulanish s join public.xodimlar x on x.id = s.xodim_id join public.tg_foydalanuvchilar t on t.telegram_id = s.telegram_id
              where s.holat = 'kutilmoqda'), '[]'::jsonb),
    'ota_ona', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'oquvchi_id', o.id, 'fish', o.fish, 'ota_ona_tel', o.ota_ona_tel, 'tg_ism', a.ism, 'telefon', a.telefon, 'vaqt', f.sorov_vaqt,
                 'guruh', (select string_agg(fn.nom || coalesce(', ' || g.nom, ''), '; ') from public.yozilishlar y join public.fanlar fn on fn.id = y.fan_id
                            left join public.azolik az on az.yozilish_id = y.id and az.tugash is null left join public.guruhlar g on g.id = az.guruh_id
                           where y.oquvchi_id = o.id and y.holat = 'Faol')) order by f.id)
               from public.ota_ona_farzand f join public.oquvchilar o on o.id = f.oquvchi_id join public.ota_onalar a on a.id = f.ota_ona_id
              where f.holat = 'kutilmoqda'), '[]'::jsonb),
    'matn', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'matn', s.matn, 'tg_ism', a.ism, 'telefon', a.telefon, 'vaqt', s.vaqt) order by s.id)
               from public.ota_ona_matn_sorov s join public.ota_onalar a on a.id = s.ota_ona_id where s.holat = 'kutilmoqda'), '[]'::jsonb),
    'kurs', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'fish', k.fish, 'yil', k.tugilgan_yil, 'fanId', k.fan_id, 'fan', f.nom, 'reestr', k.reestr, 'izoh', k.izoh,
                 'tg_ism', a.ism, 'telefon', a.telefon, 'vaqt', k.vaqt, 'narx', (public.soz('KURS_NARX') ->> k.fan_id::text)::bigint) order by k.id)
               from public.kurs_ariza k join public.ota_onalar a on a.id = k.ota_ona_id join public.fanlar f on f.id = k.fan_id where k.holat = 'kutilmoqda'), '[]'::jsonb),
    'guruhlar', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom, 'fan', g.fan_id, 'kunlar', public.kunlar_matn(g.dars_kunlari),
                 'vaqt', to_char(g.dars_vaqti, 'HH24:MI'), 'oqt', (select x.ism from public.xodimlar x where x.id = g.oqituvchi_id),
                 'soni', (select count(*) from public.azolik az join public.yozilishlar y on y.id = az.yozilish_id where az.guruh_id = g.id and az.tugash is null and y.holat = 'Faol'))
                 order by g.nom) from public.guruhlar g where g.holat = 'Faol'), '[]'::jsonb),
    'fanlar', public.kurs_royxat())
$function$;

-- Kursga yozilish arizasini hal qilish: ha — o'quvchi yaratiladi (sayt_oquvchisaqla), ota-ona ulanadi; xat Telegram'ga
create or replace function public.sayt_kurshal(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); a record; ha boolean := coalesce((p ->> 'ha')::boolean, false); xat text := nullif(trim(coalesce(p ->> 'xat', '')), '');
        f public.fanlar; g public.guruhlar; reestr boolean := coalesce((p ->> 'reestr')::boolean, false); j jsonb; y public.yozilishlar; matn text;
begin
  perform public.sayt_admin(c);
  select k.*, o.telegram_id tg into a from public.kurs_ariza k join public.ota_onalar o on o.id = k.ota_ona_id
   where k.id = (p ->> 'id')::int and k.holat = 'kutilmoqda' for update of k;
  if a.id is null then perform public.xato('Ariza topilmadi yoki allaqachon hal qilingan'); end if;
  if xat is null then perform public.xato('Ota-onaga xat yozing'); end if;
  if ha then
    select * into g from public.guruhlar where id = nullif(p ->> 'guruh', '')::int and holat = 'Faol';
    if g.id is null then perform public.xato('Guruhni tanlang'); end if;
    select * into f from public.fanlar where id = g.fan_id;
    j := public.sayt_oquvchisaqla(jsonb_strip_nulls(jsonb_build_object(
           'fish', coalesce(nullif(trim(p ->> 'fish'), ''), a.fish), 'fan', f.nom, 'guruh', g.nom,
           'tel', (select telefon from public.ota_onalar where id = a.ota_ona_id), 'reestr', reestr,
           'narx', case when not reestr then nullif(p ->> 'narx', '') end, 'qosh', nullif(p ->> 'qosh', ''),
           'jshshir', nullif(p ->> 'jshshir', ''), 'birlashtir', (p ->> 'birlashtir')::boolean,
           'majbur', (p ->> 'majbur')::boolean, 'sifatida', p ->> 'sifatida')));
    select * into y from public.yozilishlar where kod = j ->> 'id';
    insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat, usul, tasdiqladi, tasdiq_vaqt)
    values (a.ota_ona_id, y.oquvchi_id, 'tasdiqlangan', 'ariza', (c ->> 'xodim')::uuid, now())
    on conflict (ota_ona_id, oquvchi_id) do update set holat = 'tasdiqlangan', usul = 'ariza', tasdiqladi = excluded.tasdiqladi, tasdiq_vaqt = now(), uzildi_vaqt = null;
    update public.kurs_ariza set holat = 'qabul', hal_qildi = (c ->> 'xodim')::uuid, hal_vaqt = now(), javob = xat, yozilish_id = y.id where id = a.id;
    matn := format(E'✅ Arizangiz qabul qilindi\n👤 %s\n📚 %s · %s%s%s\n\n%s',
                   (select fish from public.oquvchilar where id = y.oquvchi_id), f.nom, g.nom,
                   coalesce(' · ' || public.kunlar_matn(g.dars_kunlari), ''), coalesce(' ' || to_char(g.dars_vaqti, 'HH24:MI'), ''), xat)
            || E'\n\nMini App''ni qayta oching — farzandingiz bo''limi ochildi.';
  else
    update public.kurs_ariza set holat = 'rad', hal_qildi = (c ->> 'xodim')::uuid, hal_vaqt = now(), javob = xat where id = a.id;
    matn := format(E'ℹ️ Arizangiz bo''yicha javob\n👤 %s · %s\n\n%s', a.fish, (select nom from public.fanlar where id = a.fan_id), xat);
  end if;
  perform public.xabar_qosh(a.tg, left(matn, 3900), 'sorov_javob');
  update public.bildirishnomalar set oqildi = true where not oqildi and turi = 'kurs_ariza'
     and not exists (select 1 from public.kurs_ariza where holat = 'kutilmoqda');
  return public.sorovlar_royxati() || jsonb_build_object('kod', j ->> 'id');
end $$;
revoke execute on function public.sayt_kurshal(jsonb) from public, anon;
grant execute on function public.sayt_kurshal(jsonb) to authenticated;

-- Boshqa so'rovlar (ota-ona / ism bo'yicha / xodim): tasdiq yoki rad bilan ixtiyoriy xat
CREATE OR REPLACE FUNCTION public.sayt_sorovhal(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); xat text := nullif(trim(coalesce(p ->> 'xat', '')), ''); tg bigint; r jsonb;
begin
  perform public.sayt_admin(c);
  tg := case p ->> 'turi'
          when 'xodim' then (select telegram_id from public.xodim_ulanish where id = (p ->> 'id')::int)
          when 'ota_ona' then (select a.telegram_id from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id where f.id = (p ->> 'id')::int)
          when 'matn' then (select a.telegram_id from public.ota_ona_matn_sorov m join public.ota_onalar a on a.id = m.ota_ona_id where m.id = (p ->> 'id')::int) end;
  r := public.sorov_hal_((c ->> 'xodim')::uuid, p ->> 'turi', (p ->> 'id')::int, (p ->> 'ha')::boolean,
                         coalesce(nullif(p ->> 'oquvchi', '')::int, (select oquvchi_id from public.yozilishlar where kod = p ->> 'oquvchiKod')));
  if xat is not null then perform public.xabar_qosh(tg, '✉️ ' || left(xat, 3500), 'sorov_javob'); end if;
  return r;
end $function$;

-- Menyudagi «So'rovlar» soni (+ arizalar)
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
                   + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
                   + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') else 0 end,
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $function$;

-- ---------------------------------------------------------------- Sozlamalar: kurs narxlari (KURS_NARX_<fan id>)
CREATE OR REPLACE FUNCTION public.sayt_sozlamalar(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('versiya', '2.0', 'fanHolat', '[]'::jsonb,
    'soz', jsonb_build_object(
      'SAYT_PIN_DAQIQA', public.soz('SAYT_PIN_DAQIQA') #>> '{}', 'DARS_OCHILISH_SOATI', public.soz('DARS_OCHILISH_SOATI') #>> '{}',
      'REESTR_NARX', (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1),
      'REESTR_ULUSH', public.soz('REESTR_ULUSH') #>> '{}', 'MARKAZ_NOMI', public.soz('MARKAZ_NOMI') #>> '{}', 'MARKAZ_TELEFON', public.soz('MARKAZ_TELEFON') #>> '{}',
      'QARZ_ESLATMA_KUNLARI', (select string_agg(x, ', ') from jsonb_array_elements_text(public.soz('BOT_QARZ_KUNLARI')) x),
      'KUNLIK_SOAT', public.soz('BOT_KUNLIK_SOAT') #>> '{}', 'CHEGIRMA_YAXLITLASH', public.soz('CHEGIRMA_YAXLITLASH') #>> '{}',
      'OTA_ONA_AVTO_TASDIQ', coalesce(public.soz('OTA_ONA_AVTO_TASDIQ') #>> '{}', 'true'),
      'REESTR_NARX_YANGI', coalesce(public.soz('REESTR_NARX_YANGI') #>> '{}', '560000'))
      || coalesce((select jsonb_object_agg('KURS_NARX_' || f.id, coalesce(public.soz('KURS_NARX') ->> f.id::text, '')) from public.fanlar f where f.faol), '{}'),
    'fanlar', (select jsonb_agg(jsonb_build_object('id', id, 'fan', nom, 'harf', id_harf, 'sayt', true) order by tartib) from public.fanlar where faol),
    'filiallar', (select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'faol', faol) order by id) from public.filiallar));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_sozsaqla(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); k text; v text;
begin
  perform public.sayt_admin(c);
  for k, v in select key, value from jsonb_each_text(coalesce(p -> 'soz', '{}')) loop
    if k ~ '^KURS_NARX_\d+$' then
      if not exists (select 1 from public.fanlar where id = substr(k, 11)::int) then perform public.xato('Fan topilmadi'); end if;
      if v !~ '^\d+$' or v::bigint not between 10000 and 10000000 then perform public.xato('Kurs narxi: so''mda, masalan 200000'); end if;
      insert into public.sozlamalar (kalit, qiymat, izoh) values ('KURS_NARX', jsonb_build_object(substr(k, 11), v::bigint), 'Bot orqali kursga yozilish narxi')
      on conflict (kalit) do update set qiymat = coalesce(public.sozlamalar.qiymat, '{}') || jsonb_build_object(substr(k, 11), v::bigint);
      continue;
    end if;
    case k
      when 'SAYT_PIN_DAQIQA' then
        if v !~ '^\d+$' or v::int not between 5 and 1440 then perform public.xato('PIN muddati 5 daqiqadan 24 soatgacha'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = k;
      when 'DARS_OCHILISH_SOATI' then
        if v !~ '^\d{1,2}:\d{2}$' then perform public.xato('Vaqtni 07:00 ko''rinishida yozing'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      when 'REESTR_NARX' then
        insert into public.reestr_narx (oydan, narx) values (public.joriy_oy(), round(v::numeric)) on conflict (oydan) do update set narx = excluded.narx;
      when 'REESTR_ULUSH', 'CHEGIRMA_YAXLITLASH' then update public.sozlamalar set qiymat = to_jsonb(v::numeric) where kalit = k;
      when 'KUNLIK_SOAT' then update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = 'BOT_KUNLIK_SOAT';
      when 'QARZ_ESLATMA_KUNLARI' then
        update public.sozlamalar set qiymat = (select coalesce(jsonb_agg(x::int order by x::int), '[]') from regexp_split_to_table(v, '[^0-9]+') x where x <> '' and x::int between 1 and 31)
         where kalit = 'BOT_QARZ_KUNLARI';
      when 'REESTR_NARX_YANGI' then
        if v !~ '^\d+$' or v::bigint not between 10000 and 10000000 then perform public.xato('Yangi reestr tarifi: so''mda, masalan 560000'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::bigint), 'Yangi qo''shilgan reestr o''quvchilarning oylik tarifi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'OTA_ONA_AVTO_TASDIQ' then
        if v not in ('true', 'false') then perform public.xato('Ha yoki yo''q'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::boolean), 'Ota-ona telefoni bazadagiga mos kelsa — darhol ulanadi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'MARKAZ_NOMI', 'MARKAZ_TELEFON' then update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      else perform public.xato('Bu sozlamani o''zgartirib bo''lmaydi: ' || k);
    end case;
  end loop;
  return '{}';
end $function$;
