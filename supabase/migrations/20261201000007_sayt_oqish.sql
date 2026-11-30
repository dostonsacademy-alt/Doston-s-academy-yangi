-- =====================================================================
--  DOSTON ACADEMY — BAZA, 7-qism: sayt sahifalari (o'qish) va jurnal belgilari
--  Har funksiya sayt_<amal>(p jsonb) → jsonb. Javob shakli hozirgi saytdagi (Apps Script API) bilan bir xil,
--  faqat summalar endi SO'MDA (ilgari ming so'mda edi).
--  Kirish: Supabase Auth + PIN. Xato kodi "hint" da: KIRISH / PIN / PIN_ORNAT / RUXSAT.
-- =====================================================================

create or replace function public.xato_kod(matn text, kod text) returns void
language plpgsql as $$ begin raise exception using message = matn, errcode = 'P0001', hint = kod; end $$;

-- Kim so'rayapti: { xodim, admin, oqt (o'qituvchi id — ko'rinish chegarasi), oqt_ism, sifatida, rol, login }
create or replace function public.sayt_ctx(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare x public.xodimlar; o public.xodimlar; s text := nullif(trim(coalesce(p ->> 'sifatida', '')), '');
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  if x.pin_xesh is null then perform public.xato_kod('Avval PIN kod o''rnating', 'PIN_ORNAT'); end if;
  if not public.pin_ok() then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  if x.rol = 'superadmin' and s is not null then
    select * into o from public.xodimlar where ism = s and faol and ochirilgan_vaqt is null order by (rol = 'oqituvchi') desc limit 1;
    if o.id is null then perform public.xato_kod('Bunday o''qituvchi yo''q: ' || s, 'RUXSAT'); end if;
    return jsonb_build_object('xodim', x.id, 'admin', false, 'oqt', o.id, 'oqt_ism', o.ism, 'sifatida', o.ism, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
  end if;
  return jsonb_build_object('xodim', x.id, 'admin', x.rol = 'superadmin', 'oqt', case when x.rol = 'superadmin' then null else x.id end,
                            'oqt_ism', x.ism, 'sifatida', null, 'rol', x.rol, 'login', x.login, 'ism', x.ism);
end $$;
revoke execute on function public.sayt_ctx(jsonb) from public, anon, authenticated;

create or replace function public.sayt_admin(c jsonb) returns void language plpgsql as $$
begin if not (c ->> 'admin')::boolean then perform public.xato_kod('Bu amal faqat admin uchun', 'RUXSAT'); end if; end $$;

-- O'qituvchi ko'radigan guruhlar: hozir o'qitayotgani yoki shu oyda o'qitgani. Admin — hammasi.
create or replace function public.sayt_guruh_ids(c jsonb) returns int[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct g.id), '{}') from public.guruhlar g
   where (c ->> 'admin')::boolean
      or g.oqituvchi_id = (c ->> 'oqt')::uuid
      or exists (select 1 from public.guruh_oqituvchi h where h.guruh_id = g.id and h.oqituvchi_id = (c ->> 'oqt')::uuid
                  and (h.tugash is null or h.tugash >= public.joriy_oy()))
$$;

create or replace function public.oy_matn(d date) returns text language sql immutable as $$ select to_char(d, 'YYYY-MM') $$;
create or replace function public.oy_sana(s text) returns date language sql immutable as $$
  select case when s ~ '^\d{4}-\d{2}$' then (s || '-01')::date end $$;

-- ---------------------------------------------------------------- O'quvchi ko'rinishi (har yozilish bitta qator)
create or replace view public.talaba_v with (security_invoker = false) as
select y.id, y.kod, o.id oquvchi_id, o.fish ism, f.nom fan, y.fan_id, y.reestr, y.holat, (y.holat = 'Ketgan') ketgan, y.ketgan_sana, y.qoshilgan qosh,
       coalesce(o.ota_ona_tel, '') tel, a.guruh_id, g.nom guruh, g.filial_id, g.oqituvchi_id oqt_id, coalesce(x.ism, '') oqt, y.oldingi_qarz oldingi,
       coalesce(b.qarz, 0) qarz, coalesce(b.avans, 0) avans, coalesce(b.hisob, 0) hisob, coalesce(b.tolangan, 0) tol, coalesce(b.zarar, 0) zarar,
       coalesce(b.qarz_oldin, 0) qold, coalesce(b.qarz_joriy, 0) qjor, coalesce(b.qarz_oylar, '{}') qoylar,
       case when y.reestr then 'reestr' when coalesce(b.qarz, 0) > 0 then 'qarz' else 'toladi' end tolov
  from public.yozilishlar y
  join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
  join public.fanlar f on f.id = y.fan_id
  left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = y.id
                      order by (az.tugash is null) desc, az.boshlanish desc, az.id desc limit 1) a on true
  left join public.guruhlar g on g.id = a.guruh_id
  left join public.xodimlar x on x.id = g.oqituvchi_id
  left join public.balans b on b.yozilish_id = y.id;
revoke all on public.talaba_v from anon, authenticated;

-- Oy bo'yicha davomat % (oddiy: o'tilgan darslardagi belgilar; reestr: oydagi barcha rejadagi darslarga nisbatan)
create or replace function public.dav_oy(p_oy date) returns table (yozilish_id int, foiz numeric)
language sql stable security definer set search_path = public as $$
  with otilgan as (
    select d.id from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and public.oy_oxiri(p_oy)
       and exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi))
  select v.yozilish_id, round(count(*) filter (where v.keldi)::numeric / nullif(count(*), 0), 4)
    from public.davomat v join otilgan o on o.id = v.dars_id join public.yozilishlar y on y.id = v.yozilish_id and not y.reestr
   group by v.yozilish_id
  union all
  select h.yozilish_id, round(h.dav_kel::numeric / nullif(h.dav_jami, 0), 4) from public.oylik_hisob h
   join public.yozilishlar y on y.id = h.yozilish_id and y.reestr where h.oy = p_oy and h.dav_jami > 0
$$;

-- ---------------------------------------------------------------- O'qituvchi hisob-kitobi (ledger)
-- Har oy: oldingi qoldiq + ulush − berildi = qoldiq ("Markaz berishi kerak")
create or replace function public.ledger(p_oqt uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with oylar as (
    select generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01'), public.joriy_oy(), interval '1 month')::date oy),
  u as (
    select t.ulush_oyi oy, sum(t.ulush) ulush, sum(t.ulush) filter (where y.reestr) ur,
           sum(t.ulush) filter (where t.oy < t.ulush_oyi) kech, sum(t.ulush) filter (where t.oy < t.ulush_oyi and y.reestr) kr
      from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id
     where t.oqituvchi_id = p_oqt and t.ulush_oyi is not null group by 1),
  b as (select oy, sum(summa) berildi from public.oyliklar where oqituvchi_id = p_oqt and not bekor group by 1),
  q as (
    select o.oy, coalesce(u.ulush, 0) ulush, coalesce(u.ur, 0) ur, coalesce(u.kech, 0) kech, coalesce(u.kr, 0) kr, coalesce(b.berildi, 0) berildi,
           sum(coalesce(u.ulush, 0) - coalesce(b.berildi, 0)) over (order by o.oy) qoldiq
      from oylar o left join u on u.oy = o.oy left join b on b.oy = o.oy)
  select coalesce(jsonb_agg(jsonb_build_object('oy', public.oy_matn(oy), 'oldingi', qoldiq - ulush + berildi, 'ulush', ulush, 'kech', kech,
           'uR', ur, 'kR', kr, 'uO', ulush - ur, 'kO', kech - kr, 'berildi', berildi, 'qoldiq', qoldiq) order by oy), '[]') from q
$$;

-- ---------------------------------------------------------------- Oy tahlili: guruhlar (o'tilgan / belgilanmagan darslar) va reestr
create or replace function public.oy_tahlil(p_oy date, p_guruhlar int[] default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  ox date := public.oy_oxiri(p_oy); b date := public.bugun(); narx bigint; res jsonb; seriya jsonb;
begin
  select r.narx into narx from public.reestr_narx r where r.oydan <= p_oy order by r.oydan desc limit 1;
  narx := coalesce(narx, 0);
  with dars as (
    select d.*, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
      from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  gr as (
    select g.id, f.nom fan, g.nom guruh, g.oqituvchi_id,
           count(d.id) jami, count(d.id) filter (where d.otdi) otilgan,
           coalesce(array_agg(public.oy_matn(d.sana) || '-' || to_char(d.sana, 'DD') order by d.sana) filter (where d.otdi), '{}') belgilangan,
           coalesce(array_agg(to_char(d.sana, 'YYYY-MM-DD') order by d.sana) filter (where not d.otdi and d.sana < b
                     and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))), '{}') belgilanmagan
      from public.guruhlar g join public.fanlar f on f.id = g.fan_id join dars d on d.guruh_id = g.id group by g.id, f.nom, g.nom),
  -- reestr o'quvchilar: har dars bo'yicha holat
  rd as (
    select y.id yid, d.guruh_id, d.sana, d.otdi, gr.jami, v.keldi,
           exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana
                    and (a.tugash is null or a.tugash >= d.sana) and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)) azo
      from public.yozilishlar y
      join public.azolik a0 on a0.yozilish_id = y.id and a0.boshlanish <= ox and (a0.tugash is null or a0.tugash >= p_oy)
      join dars d on d.guruh_id = a0.guruh_id
      join gr on gr.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where y.reestr),
  rt as (
    select yid, guruh_id, max(jami) jami,
           count(*) filter (where keldi) kel,
           count(*) filter (where otdi and azo and not coalesce(keldi, false)) yoq,
           count(*) filter (where not otdi and azo and sana >= b) kelgusi
      from (select distinct on (yid, guruh_id, sana) * from rd) x group by yid, guruh_id),
  rs as (
    select rt.*, y.kod, o.fish ism, gr.fan, gr.guruh, coalesce(xx.ism, '') oqt,
           narx::numeric / nullif(rt.jami, 0) w,
           case when rt.kel + rt.yoq > 0 then rt.kel::numeric / (rt.kel + rt.yoq) else 1 end rate
      from rt join public.yozilishlar y on y.id = rt.yid join public.oquvchilar o on o.id = y.oquvchi_id
      join gr on gr.id = rt.guruh_id left join public.xodimlar xx on xx.id = gr.oqituvchi_id
     where rt.kel + rt.yoq + rt.kelgusi > 0),
  rs2 as (select *, round(w * kel) ish, round(w * yoq) yoqs, round(w * (kel + yoq + kelgusi)) maks, round(w * kel + w * kelgusi * rate) prog from rs)
  select jsonb_build_object(
    'guruh', coalesce((select jsonb_object_agg(gr.fan || '|' || gr.guruh, jsonb_build_object('fan', gr.fan, 'guruh', gr.guruh, 'jami', gr.jami, 'otilgan', gr.otilgan,
               'belgilangan', to_jsonb(gr.belgilangan), 'belgilanmagan', to_jsonb(gr.belgilanmagan),
               'r', jsonb_build_object('soni', (select count(*) from rs2 where rs2.guruh_id = gr.id), 'ish', (select coalesce(sum(ish), 0) from rs2 where rs2.guruh_id = gr.id),
                     'yoq', (select coalesce(sum(yoqs), 0) from rs2 where rs2.guruh_id = gr.id), 'maks', (select coalesce(sum(maks), 0) from rs2 where rs2.guruh_id = gr.id),
                     'prog', (select coalesce(sum(prog), 0) from rs2 where rs2.guruh_id = gr.id)))) from gr), '{}'),
    'talaba', coalesce((select jsonb_agg(jsonb_build_object('id', kod, 'ism', ism, 'fan', fan, 'guruh', guruh, 'oqt', oqt, 'kel', kel, 'yoq', yoq, 'kelgusi', kelgusi, 'jami', jami,
               'ish', ish, 'yoqS', yoqs, 'maks', maks, 'prog', prog, 'foiz', case when kel + yoq > 0 then round(rate * 100) end) order by ism) from rs2), '[]'),
    'R', jsonb_build_object('soni', (select count(*) from rs2), 'ish', (select coalesce(sum(ish), 0) from rs2), 'yoq', (select coalesce(sum(yoqs), 0) from rs2),
                            'maks', (select coalesce(sum(maks), 0) from rs2), 'prog', (select coalesce(sum(prog), 0) from rs2)))
  into res;
  -- kunlik chiziq: ishlangan, prognoz (o'sha kungi holat bo'yicha), maksimal
  with rd as (
    select d.sana, d.guruh_id, v.keldi, (select count(*) from public.darslar d2 where d2.guruh_id = d.guruh_id and d2.holat = 'rejada' and d2.sana between p_oy and ox) jami,
           exists (select 1 from public.davomat v2 where v2.dars_id = d.id and v2.keldi) otdi, y.id yid
      from public.darslar d join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and y.reestr and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  k as (select sana, sum(narx::numeric / jami) filter (where keldi) e, sum(narx::numeric / jami) filter (where otdi and not coalesce(keldi, false)) qq,
               sum(narx::numeric / jami) p from rd group by sana),
  c as (select sana, sum(coalesce(e, 0)) over w e, sum(coalesce(qq, 0)) over w qq, (select sum(p) from k) jp from k window w as (order by sana))
  select coalesce(jsonb_agg(jsonb_build_object('kun', extract(day from sana)::int, 'ish', round(e), 'maks', round(jp),
           'prog', round(e + (jp - e - qq) * case when e + qq > 0 then e / (e + qq) else 1 end)) order by sana), '[]')
    into seriya from c where sana <= b;
  return res || jsonb_build_object('oy', public.oy_matn(p_oy), 'seriya', seriya, 'kunlar', extract(day from ox)::int, 'narx', narx);
end $$;

-- =====================================================================
--  SAHIFALAR
-- =====================================================================
create or replace function public.sayt_men(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  return jsonb_build_object(
    'foy', jsonb_build_object('login', c ->> 'login', 'ism', c ->> 'ism', 'rol', case when c ->> 'rol' = 'superadmin' then 'admin' else 'oqituvchi' end, 'oqituvchi', c ->> 'ism'),
    'sifatida', c ->> 'sifatida', 'admin', (c ->> 'admin')::boolean, 'oqt', c ->> 'oqt_ism',
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'oqituvchilar', case when c ->> 'rol' = 'superadmin' then
        coalesce((select jsonb_agg(ism order by ism) from (select distinct x.ism from public.xodimlar x join public.guruhlar g on g.oqituvchi_id = x.id where x.faol) z), '[]') else '[]' end,
    'fanlar', (select coalesce(jsonb_agg(nom order by tartib, id), '[]') from public.fanlar where faol),
    'filiallar', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nom', nom) order by id), '[]') from public.filiallar where faol),
    'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $$;

create or replace function public.sayt_bosh(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := public.joriy_oy(); b date := public.bugun(); v_tahlil jsonb; r jsonb; diq jsonb := '[]';
begin
  v_tahlil := public.oy_tahlil(v_oy, case when adm then null else gids end);
  -- belgilanmagan darslar
  select coalesce(jsonb_agg(jsonb_build_object('tur', 'davomat', 'sarl', format('%s · %s: %s ta dars belgilanmagan', v ->> 'guruh', v ->> 'fan', jsonb_array_length(v -> 'belgilanmagan')),
           'matn', 'Sanalar: ' || (select string_agg(to_char(x::date, 'DD.MM'), ', ') from jsonb_array_elements_text(v -> 'belgilanmagan') x) || '. Reestr o''quvchilari puli shu darslarga bog''liq.',
           'havola', '#/jurnal/' || (v ->> 'fan') || '/' || (v ->> 'guruh'))), '[]')
    into diq from jsonb_each(v_tahlil -> 'guruh') e(k, v) where jsonb_array_length(v -> 'belgilanmagan') > 0;
  if adm then
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta ulanish so''rovi kutilmoqda', 'matn', 'O''qituvchi / ota-ona Mini App orqali ulanmoqchi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda') z having count(*) > 0), '[]');
  end if;
  with tl as (select * from public.talaba_v where adm or guruh_id = any (gids)),
       faol as (select * from tl where not ketgan)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'bugun', b, 'faol', (select count(*) from faol),
    'fanSoni', coalesce((select jsonb_object_agg(fan, n) from (select fan, count(*) n from faol group by fan) z), '{}'),
    'yangi', (select count(*) from tl where qosh >= v_oy and qosh > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)), 'ketdi', (select count(*) from tl where ketgan and ketgan_sana >= v_oy),
    'guruhSoni', (select count(*) from public.guruhlar where holat = 'Faol' and (adm or id = any (gids))),
    'bugungi', coalesce((select jsonb_agg(jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
                 'soni', (select count(*) from faol where faol.guruh_id = g.id),
                 'belgilandi', exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)) order by g.dars_vaqti)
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
      'oqtHisob', public.ledger((c ->> 'oqt')::uuid) -> -1,
      'qarzSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz > 0),
      'toladiSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz <= 0))
    into r;
  end if;
  return r;
end $$;

create or replace function public.sayt_guruhlar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c); v_tahlil jsonb;
begin
  v_tahlil := public.oy_tahlil(public.joriy_oy(), case when adm then null else gids end) -> 'guruh';
  return jsonb_build_object(
    'guruhlar', coalesce((select jsonb_agg(jsonb_build_object(
        'id', g.id, 'fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'filial', g.filial_id,
        'kunlar', (select string_agg((array['Yak','Du','Se','Chor','Pay','Ju','Sha'])[k + 1], ', ' order by (k + 6) % 7) from unnest(g.dars_kunlari) k),
        'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''), 'hafta', to_jsonb(g.dars_kunlari),
        'soni', (select count(*) from public.talaba_v t where t.guruh_id = g.id and not t.ketgan),
        'reestr', (select count(*) from public.talaba_v t where t.guruh_id = g.id and not t.ketgan and t.reestr),
        'jami', coalesce((v_tahlil -> (f.nom || '|' || g.nom) ->> 'jami')::int, 0), 'otilgan', coalesce((v_tahlil -> (f.nom || '|' || g.nom) ->> 'otilgan')::int, 0),
        'belgilanmagan', coalesce(jsonb_array_length(v_tahlil -> (f.nom || '|' || g.nom) -> 'belgilanmagan'), 0))
      || case when adm then jsonb_build_object(
        'qarz', (select count(*) from public.talaba_v t where t.guruh_id = g.id and not t.ketgan and not t.reestr and t.qarz > 0),
        'qarzSumma', (select coalesce(sum(t.qarz), 0) from public.talaba_v t where t.guruh_id = g.id and not t.ketgan and not t.reestr)) else '{}' end
      order by f.tartib, g.nom) from public.guruhlar g join public.fanlar f on f.id = g.fan_id left join public.xodimlar x on x.id = g.oqituvchi_id
      where g.holat = 'Faol' and (adm or g.id = any (gids))), '[]'),
    'fanlar', (select jsonb_agg(nom order by tartib) from public.fanlar where faol),
    'oqituvchilar', (select coalesce(jsonb_agg(ism order by ism), '[]') from public.xodimlar where faol and ochirilgan_vaqt is null),
    'admin', adm);
end $$;

-- Guruh: shu so'rovchi ko'ra oladimi
create or replace function public.sayt_guruh(c jsonb, p_fan text, p_guruh text) returns public.guruhlar
language plpgsql stable security definer set search_path = public as $$
declare g public.guruhlar;
begin
  select g0.* into g from public.guruhlar g0 join public.fanlar f on f.id = g0.fan_id where f.nom = p_fan and g0.nom = p_guruh order by g0.id limit 1;
  if g.id is null then perform public.xato('Guruh topilmadi'); end if;
  if not ((c ->> 'admin')::boolean or g.id = any (public.sayt_guruh_ids(c))) then perform public.xato_kod('Bu guruh sizniki emas', 'RUXSAT'); end if;
  return g;
end $$;

-- ---------------------------------------------------------------- Jurnal
-- c (ustun) kodi: D = dars_id*2, V = dars_id*2+1, test = -test_id
create or replace function public.sayt_jurnal(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); oy date; ox date; b date := public.bugun();
  vz jsonb := coalesce(public.soz('VAZN'), '{"davomat":1,"vazifa":1,"test":1}'); r jsonb;
begin
  oy := coalesce(public.oy_sana(p ->> 'oy'),
                 (select max(public.oy_boshi(sana)) from public.darslar where guruh_id = g.id and sana <= b),
                 public.joriy_oy());
  ox := public.oy_oxiri(oy);
  with dars as (select d.*, public.dars_ochiq(d) ochiq, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
                  from public.darslar d where d.guruh_id = g.id and d.holat = 'rejada' and d.sana between oy and ox),
       tst as (select * from public.testlar where guruh_id = g.id and not bekor and sana between oy and ox),
       yz as (select distinct y.id, y.kod, o.fish, y.reestr, y.holat, y.ketgan_sana
                from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id
               where exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = g.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= oy))
                  or exists (select 1 from public.davomat v join dars d on d.id = v.dars_id where v.yozilish_id = y.id)),
       hujayra as (
         select yz.id yid, d.id did, d.sana, d.ochiq, d.otdi, v.keldi, v.vazifa,
                exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.boshlanish <= d.sana
                         and (a.tugash is null or a.tugash >= d.sana) and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)) azo
           from yz cross join dars d left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id),
       nat as (
         select yz.id yid,
                case when yz.reestr then (select count(*) filter (where keldi)::numeric / nullif((select count(*) from dars), 0) from hujayra h where h.yid = yz.id)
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
    'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy),
    'darslar', coalesce((select jsonb_agg(jsonb_build_object('d', id * 2, 'v', id * 2 + 1, 'sana', sana, 'ochiq', ochiq) order by sana) from dars), '[]'),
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
        'D', (select jsonb_agg(case when h.ochiq and (h.azo or h.keldi is not null) then (case when coalesce(h.keldi, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'V', (select jsonb_agg(case when h.ochiq and (h.azo or h.vazifa is not null) then (case when coalesce(h.vazifa, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'T', (select coalesce(jsonb_agg(coalesce(to_jsonb(tb.ball), '""'::jsonb) order by t.sana, t.id), '[]') from tst t left join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id),
        'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))
      -- hozir shu guruhda o'qiyotganlar tepada, boshqa guruhga o'tgan / ketganlar oxirida (shu oy tugaguncha)
      order by (yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null)) desc, yz.fish)
      from yz join nat2 n on n.yid = yz.id), '[]'))
  into r;
  return r;
end $$;

-- Jurnalga belgi: { fan, guruh, ozg: [{ id: kod, c, v }] }
create or replace function public.sayt_belgila(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh');
  o jsonb; yid int; col bigint; d public.darslar; t public.testlar; soni int := 0; ychk record; kim uuid := (c ->> 'xodim')::uuid;
begin
  for o in select * from jsonb_array_elements(coalesce(p -> 'ozg', '[]')) loop
    select id, holat, ketgan_sana into ychk from public.yozilishlar where kod = o ->> 'id';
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
      if col % 2 = 0 then
        insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = kim, vaqt = now(), manba = 'sayt';
      else
        insert into public.davomat (dars_id, yozilish_id, vazifa, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set vazifa = excluded.vazifa, belgilagan = kim, vaqt = now(), manba = 'sayt';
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
end $$;

-- ---------------------------------------------------------------- O'quvchilar
create or replace function public.talaba_json(t public.talaba_v, adm boolean, oy date) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''), 'holat', t.holat, 'ketgan', t.ketgan,
           'ketganSana', coalesce(t.ketgan_sana::text, ''), 'tel', t.tel, 'reestr', t.reestr, 'qosh', t.qosh, 'tolov', t.tolov,
           'qOylar', to_jsonb(t.qoylar))
       || case when adm then jsonb_build_object('oqt', t.oqt, 'och', false, 'oldingi', t.oldingi, 'hisob', t.hisob, 'tol', t.tol, 'zarar', t.zarar,
           'qarz', t.qarz, 'avans', t.avans, 'qOld', t.qold, 'qJor', t.qjor,
           'narx0', coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0),
           'cheg', coalesce((select n.chegirma_foiz from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0)) else '{}' end
$$;

create or replace function public.sayt_oquvchilar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c); oy date := public.joriy_oy();
begin
  return jsonb_build_object(
    'joriy', public.oy_matn(oy),
    'oylar', (select jsonb_agg(public.oy_matn(m::date) order by m) from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, oy), oy + interval '1 month', interval '1 month') m),
    'fanlar', (select jsonb_agg(jsonb_build_object('fan', nom, 'harf', id_harf) order by tartib) from public.fanlar where faol),
    'guruhlar', coalesce((select jsonb_agg(jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, '')) order by f.tartib, g.nom)
                  from public.guruhlar g join public.fanlar f on f.id = g.fan_id left join public.xodimlar x on x.id = g.oqituvchi_id
                 where g.holat = 'Faol' and (adm or g.id = any (gids))), '[]'),
    'tal', coalesce((select jsonb_agg(public.talaba_json(t, adm, oy) || jsonb_build_object('dav', jsonb_build_object(public.oy_matn(oy), d.foiz),
                        'narx', jsonb_build_object(public.oy_matn(oy), (select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1)))
                     order by t.ketgan, t.fan, t.ism)
               from public.talaba_v t left join public.dav_oy(oy) d on d.yozilish_id = t.id
              where adm or t.guruh_id = any (gids)), '[]'),
    'admin', adm);
end $$;

create or replace function public.sayt_oquvchi(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; t public.talaba_v; oy date := public.joriy_oy(); oylar date[];
begin
  select * into t from public.talaba_v where kod = p ->> 'id';
  if t.id is null or not (adm or t.guruh_id = any (public.sayt_guruh_ids(c))) then perform public.xato('O''quvchi topilmadi'); end if;
  select array_agg(m::date order by m) into oylar from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, oy), oy + interval '1 month', interval '1 month') m;
  return jsonb_build_object(
    't', public.talaba_json(t, adm, oy) || jsonb_build_object(
          'tarix', (select coalesce(jsonb_agg(jsonb_build_array(a.boshlanish, g.nom, 'Faol') order by a.boshlanish), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id)
                || (select coalesce(jsonb_agg(jsonb_build_array(a.tugash, g.nom, 'Ketgan')), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id and a.sabab = 'ketdi'),
          'dav', (select coalesce(jsonb_object_agg(public.oy_matn(m), (select foiz from public.dav_oy(m) d where d.yozilish_id = t.id)), '{}') from unnest(oylar) m),
          'ch', case when adm then (select coalesce(jsonb_object_agg(public.oy_matn(h.oy), h.summa), '{}') from public.oylik_hisob h where h.yozilish_id = t.id) end,
          'narx', case when adm then (select jsonb_object_agg(public.oy_matn(m), (select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= m order by n.oydan desc limit 1)) from unnest(oylar) m) end),
    'tolovlar', case when adm then coalesce((select jsonb_agg(jsonb_build_object('sana', tl.sana, 'summa', tl.summa, 'usul', tl.usul, 'izoh', coalesce(tl.izoh, ''), 'bekor', tl.bekor,
                   'taq', (select string_agg(case when tq.avans then 'avans ' when tq.oy is null then 'eski qarz ' else to_char(tq.oy, 'MM.YYYY') || ': ' end || tq.summa, ', ')
                             from public.tolov_taqsimot tq where tq.tolov_id = tl.id)) order by tl.sana, tl.id)
                 from public.tolovlar tl where tl.yozilish_id = t.id), '[]') end,
    'oylar', (select jsonb_agg(public.oy_matn(m) order by m) from unnest(oylar) m), 'joriy', public.oy_matn(oy));
end $$;

create or replace function public.sayt_qarzdorlar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c); oy date := public.joriy_oy();
begin
  return jsonb_build_object('admin', adm, 'joriy', public.oy_matn(oy),
    'tal', coalesce((select jsonb_agg(public.talaba_json(t, adm, oy) order by t.fan, t.guruh, t.qarz desc)
             from public.talaba_v t where t.qarz > 0 and (adm or (t.guruh_id = any (gids) and not t.ketgan))), '[]'));
end $$;

grant execute on function public.sayt_men(jsonb), public.sayt_bosh(jsonb), public.sayt_guruhlar(jsonb), public.sayt_jurnal(jsonb), public.sayt_belgila(jsonb),
  public.sayt_oquvchilar(jsonb), public.sayt_oquvchi(jsonb), public.sayt_qarzdorlar(jsonb) to authenticated;
