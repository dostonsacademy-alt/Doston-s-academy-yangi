-- =====================================================================
--  DOSTON ACADEMY — 23-qism: Kelajak edu oxirgi sinxron vaqti (yuqori panel, Reestr sahifasi);
--  to'garak → fan biriktirish olib tashlandi (bitta to'garakda ikkala fan o'quvchilari bor) — moslash: JSHSHIR, kerak bo'lsa o'quvchi bo'yicha qo'lda.
--  (qo'lda yozildi: sayt_men / sayt_reestr — bazadagi matnga bitta maydon qo'shildi)
-- =====================================================================
update public.kelajak_togarak set fan_id = null where fan_id is not null;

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
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestr(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); tt jsonb; gl jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  tt := public.oy_tahlil(v_oy, case when adm then null else public.sayt_guruh_ids(c) end);
  select coalesce(jsonb_agg(v order by (v -> 'r' ->> 'yoq')::numeric desc), '[]') into gl from jsonb_each(tt -> 'guruh') e(k, v) where (v -> 'r' ->> 'soni')::int > 0;
  if not adm then
    return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', false, 'guruh', gl,
      'talaba', coalesce((select jsonb_agg(t - 'ish' - 'yoqS' - 'maks' - 'prog') from jsonb_array_elements(tt -> 'talaba') t), '[]'));
  end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', true, 'guruh', gl, 'talaba', tt -> 'talaba', 'R', tt -> 'R',
    'seriya', tt -> 'seriya', 'kunlar', tt -> 'kunlar', 'narx', tt -> 'narx', 'darsSoni', public.reestr_dars_soni(v_oy), 'kelajakSinx', (select max(vaqt) from public.kelajak_sinx), 'darsSoniOz', exists (select 1 from public.reestr_oy where oy = v_oy),
    'yopiq', public.oy_yopiqmi(v_oy), 'ulush', public.soz_son('REESTR_ULUSH', 30),
    'davlat', (select jsonb_build_object('kutilgan', coalesce(sum(h.summa), 0),
                 'tolangan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and y.reestr and t.tolov_id is not null),
                 'zarar', coalesce(sum(h.zarar), 0))
               from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and y.reestr));
end $function$;

