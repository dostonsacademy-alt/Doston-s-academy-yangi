-- =====================================================================
--  DOSTON ACADEMY — 41-qism: Kelajak edu davomati guruh davomatiga (jurnalga) KETMA-KET tushadi
--   • har reestr bola + fan: Kelajak edu'dagi belgilangan darslar (keldi / kelmadi) sana tartibida →
--     guruhning shu oydagi darslariga tartib bilan: 1-belgi → 1-dars, 2-belgi → 2-dars, …
--     (Kelajak'da dars ertaga, guruhda kecha bo'lsa ham — kechagi darsga tushadi)
--   • qo'shimcha kunda (asosiy grafikdan tashqari) kelgani boshdagi «kelmadi» ni «keldi» qiladi; keldi oylik rejadan oshmaydi
--   • faqat «keldi» ustuni (manba = kelajak_edu); uyga vazifa — o'qituvchi saytda belgilaydi
--   • Kelajak edu har sinxronidan keyin avtomatik; pul bunga bog'liq emas (pul — kelajak_yozilish bo'yicha)
-- =====================================================================
create or replace function public.kelajak_davomatga(m date) returns int
language plpgsql security definer set search_path = public as $$
declare
  kp date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
  ox date := public.oy_oxiri(m); eski text := coalesce(current_setting('app.kochirish', true), '');
  y record; seq boolean[]; ds int[]; i int; q int; n int := 0; v public.davomat;
begin
  if m < kp or public.oy_yopiqmi(m) then return 0; end if;
  perform set_config('app.kochirish', 'on', true);   -- har yozuvda hisob / jurnal qayta ishlamasin (pul davomatga bog'liq emas)
  for y in
    with km as (select * from public.kelajak_moslik(m) where yozilish_id is not null),
         ky as (select * from public.kelajak_yozilish(m)),
         e as (select km.yozilish_id yid, left(x ->> 'k', 10)::date kun, public.kelajak_h((x ->> 's')::int) h,
                      position(extract(isodow from left(x ->> 'k', 10)::date)::int::text in km.kunlar) > 0 asos
                 from km join public.kelajak_davomat d on d.oy = m and d.pinfl = km.pinfl and d.togarak_id = km.togarak_id and d.kelajak_id = km.kelajak_id
                 cross join lateral jsonb_array_elements(d.holatlar) x),
         k as (select e.yid, e.kun, max(e.h) h, bool_or(e.asos) asos from e where e.h in (1, 2) group by e.yid, e.kun)
    select k.yid, array_agg(k.h = 2 order by k.kun) filter (where k.asos) seq, count(*) filter (where not k.asos and k.h = 2) qosh,
           max(ky.umumiy) reja, z.holat, z.ketgan_sana
      from k join public.yozilishlar z on z.id = k.yid and z.reestr left join ky on ky.yozilish_id = k.yid
     group by k.yid, z.holat, z.ketgan_sana
  loop
    seq := coalesce(y.seq, '{}');
    -- qo'shimcha kunda kelganlar: avval boshdagi «kelmadi» lar o'rniga, ortgani — oxiriga
    q := y.qosh;
    for i in 1 .. coalesce(array_length(seq, 1), 0) loop
      exit when q = 0;
      if not seq[i] then seq[i] := true; q := q - 1; end if;
    end loop;
    while q > 0 loop seq := seq || true; q := q - 1; end loop;
    if y.reja is not null and coalesce(array_length(seq, 1), 0) > y.reja then seq := seq[1:y.reja]; end if;
    -- guruh darslari (bola o'sha kuni guruhda bo'lgan), sana tartibida
    ds := array(select d.id from public.darslar d
                  join public.azolik a on a.guruh_id = d.guruh_id and a.yozilish_id = y.yid
                                       and d.sana between greatest(m, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
                 where d.holat = 'rejada' and d.sana between m and ox and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)
                 group by d.id, d.sana order by d.sana, d.id);
    for i in 1 .. coalesce(array_length(ds, 1), 0) loop
      select * into v from public.davomat where dars_id = ds[i] and yozilish_id = y.yid;
      if i <= coalesce(array_length(seq, 1), 0) then
        if v.dars_id is null then
          insert into public.davomat (dars_id, yozilish_id, keldi, manba) values (ds[i], y.yid, seq[i], 'kelajak_edu'); n := n + 1;
        elsif v.keldi is distinct from seq[i] or v.manba <> 'kelajak_edu' then
          update public.davomat set keldi = seq[i], manba = 'kelajak_edu', vaqt = now() where dars_id = ds[i] and yozilish_id = y.yid; n := n + 1;
        end if;
      elsif v.dars_id is not null and v.manba = 'kelajak_edu' then
        -- avval tushgan, endi ketma-ketlikdan tashqarida (Kelajak'da o'zgargan)
        if v.vazifa then update public.davomat set keldi = false, manba = 'sayt', vaqt = now() where dars_id = ds[i] and yozilish_id = y.yid;
        else delete from public.davomat where dars_id = ds[i] and yozilish_id = y.yid; end if;
        n := n + 1;
      end if;
    end loop;
  end loop;
  perform set_config('app.kochirish', eski, true);
  return n;
end $$;

-- Sinxrondan keyin: avval davomat jurnalga, keyin «to'ldi» va kechki xabar
create or replace function public.kelajak_sinx_xabar() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  begin perform public.kelajak_davomatga(new.oy);
  exception when others then raise warning 'kelajak_davomatga: %', sqlerrm; end;
  if new.oy = public.oy_boshi(public.bugun()) then
    begin perform public.reestr_toldi(null);
    exception when others then raise warning 'reestr_toldi: %', sqlerrm; end;
    begin perform public.reestr_kechki(null, false);
    exception when others then raise warning 'reestr_kechki: %', sqlerrm; end;
  end if;
  return new;
end $$;

-- Jurnal: reestr bolada Kelajak edu'dan tushgan belgi ko'rinadi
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
       dars as (select d.*, public.dars_ochiq(d) ochiq, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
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

revoke execute on function public.kelajak_davomatga(date), public.kelajak_sinx_xabar() from public, anon, authenticated;
grant execute on function public.sayt_jurnal(jsonb) to authenticated;
