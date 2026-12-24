-- 61-qism: ustozlar bilan hisob-kitob 2026-yil dekabrdan boshlanadi (noyabr oyligi berilgan, lekin yozilmagan).
-- Oldingi oylar hisob tarixida ko'rinadi, lekin «Markaz berishi kerak» qoldig'iga kirmaydi. Foyda va o'quvchilar qarzi o'zgarmaydi.
insert into public.sozlamalar (kalit, qiymat, izoh) values ('OQT_HISOB_OYI', '"2026-12-01"', 'Ustozlar bilan hisob-kitob shu oydan boshlanadi (oldingi oylar tarixda ko''rinadi, qoldiqqa kirmaydi)');
create function public.oqt_hisob_oyi() returns date language sql stable security definer set search_path = public as $$
  select coalesce((public.soz('OQT_HISOB_OYI') #>> '{}')::date, (public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01') $$;
revoke all on function public.oqt_hisob_oyi() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.ledger(p_oqt uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with oylar as (   -- 61-qism: chet — ustozlar hisobi boshlanishidan oldingi oy: tarixda ko'rinadi, qoldiqqa kirmaydi
    select m::date oy, m::date < public.oqt_hisob_oyi() chet
      from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01'), public.joriy_oy(), interval '1 month') m),
  u as (
    select t.ulush_oyi oy, sum(t.ulush) ulush, sum(t.ulush) filter (where y.reestr) ur,
           sum(t.ulush) filter (where t.oy < t.ulush_oyi) kech, sum(t.ulush) filter (where t.oy < t.ulush_oyi and y.reestr) kr
      from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id
     where t.oqituvchi_id = p_oqt and t.ulush_oyi is not null group by 1),
  b as (select oy, sum(summa) berildi from public.oyliklar where oqituvchi_id = p_oqt and not bekor group by 1),
  k as (select oy, sum(summa) qosh from public.xarajatlar where oqituvchi_id = p_oqt and not bekor group by 1),   -- 60-qism: ulushdan tashqari qo'shimcha haq
  q as (
    select o.oy, o.chet, coalesce(k.qosh, 0) qosh, coalesce(u.ulush, 0) ulush, coalesce(u.ur, 0) ur, coalesce(u.kech, 0) kech, coalesce(u.kr, 0) kr, coalesce(b.berildi, 0) berildi,
           coalesce(sum(coalesce(u.ulush, 0) + coalesce(k.qosh, 0) - coalesce(b.berildi, 0)) filter (where not o.chet) over (order by o.oy), 0) qoldiq
      from oylar o left join u on u.oy = o.oy left join b on b.oy = o.oy left join k on k.oy = o.oy)
  select coalesce(jsonb_agg(jsonb_build_object('oy', public.oy_matn(oy), 'chet', chet, 'oldingi', case when chet then 0 else qoldiq - ulush - qosh + berildi end, 'qosh', qosh, 'ulush', ulush, 'kech', kech,
           'uR', ur, 'kR', kr, 'uO', ulush - ur, 'kO', kech - kr, 'berildi', berildi, 'qoldiq', qoldiq) order by oy), '[]') from q
$function$;

CREATE OR REPLACE FUNCTION public.oylikber_(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); x public.xodimlar; s bigint := round(nullif(p ->> 'summa', '')::numeric); v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
  oid bigint; q bigint; v_holat text;
begin
  perform public.sayt_admin(c);
  select * into x from public.xodimlar where ism = p ->> 'ism' and faol order by (rol = 'oqituvchi') desc limit 1;
  if x.id is null then perform public.xato('O''qituvchini tanlang'); end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  if v_oy < public.oqt_hisob_oyi() then perform public.xato('Ustozlar hisobi ' || public.oy_nomi(public.oqt_hisob_oyi()) || ' oyidan boshlanadi. Shu yoki keyingi oyni tanlang'); end if;
  insert into public.oyliklar (oqituvchi_id, oy, summa, izoh, berdi) values (x.id, v_oy, s, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid) returning id into oid;
  q := coalesce((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint, 0);
  if x.telegram_id is not null then
    perform public.xabar_qosh(x.telegram_id, format(E'💸 Sizga %s uchun %s so''m oylik berildi.\n\n%s', to_char(v_oy, 'MM.YYYY'), to_char(s, 'FM999G999G999'), public.hisob_matni(q)), 'oylik');
    v_holat := '✅ Telegram''ga yuborildi';
  else v_holat := 'Telegram ulanmagan'; end if;
  update public.oyliklar set xabar_holati = v_holat where id = oid;
  return jsonb_build_object('xabar', v_holat);
end $function$;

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
    'joriy', public.oy_matn(public.joriy_oy()), 'oqtOy', public.oy_matn(public.oqt_hisob_oyi()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'yopiq', (select coalesce(jsonb_agg(public.oy_matn(oy) order by oy), '[]') from public.oy_yopish),
    'kelajakSinx', case when c ->> 'rol' = 'superadmin' then (select max(vaqt) from public.kelajak_sinx) end,
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'sorovSoni', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
                   + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
                   + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') else 0 end,
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi and vaqt >= public.bildirishnoma_chegara()) else 0 end,
    'hisobQoldi', (select count(*) from public.hisob_navbat),   -- hali qayta hisoblanayotgan o'quvchilar
    'yangilandi', now(), 'versiya', '2.0');
end $function$;
