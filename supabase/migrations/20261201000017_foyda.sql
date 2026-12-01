-- =====================================================================
--  DOSTON ACADEMY — 17-qism: xarajatlar va «Foyda va zarar» hisoboti (kutilma / amalda)
-- =====================================================================
create table public.xarajatlar (
  id          bigserial primary key,
  oy          date not null check (extract(day from oy) = 1),          -- qaysi oy xarajati
  sana        date not null default ((now() at time zone 'Asia/Tashkent')::date),   -- pul chiqqan kun
  turi        text not null check (turi in ('Ijara', 'Kommunal', 'Maosh', 'Reklama', 'Jihoz', 'Soliq', 'Boshqa')),
  summa       bigint not null check (summa > 0),
  izoh        text,
  kim         uuid references public.xodimlar (id),
  yaratilgan  timestamptz not null default now(),
  bekor       boolean not null default false,
  bekor_sabab text,
  bekor_qildi uuid references public.xodimlar (id),
  bekor_vaqt  timestamptz
);
alter table public.xarajatlar enable row level security;
revoke all on public.xarajatlar from anon, authenticated;
create trigger jurnal after insert or update or delete on public.xarajatlar for each row execute function public.jurnal_trigger();
create trigger ochirish_taqiq before delete on public.xarajatlar for each row execute function public.ochirish_taqiq();

-- Qulfga xarajatlar ham qo'shildi (yopilgan oy xarajati o'zgarmaydi)
create or replace function public.oy_qulf() returns trigger
language plpgsql security definer set search_path = public as $$
declare s date[] := '{}'; d date;
begin
  if current_setting('app.kochirish', true) = 'on' then return coalesce(new, old); end if;
  case tg_table_name
    when 'davomat' then
      s := array[(select sana from public.darslar where id = case when tg_op = 'DELETE' then old.dars_id else new.dars_id end)];
    when 'test_ballari' then
      s := array[(select sana from public.testlar where id = case when tg_op = 'DELETE' then old.test_id else new.test_id end)];
    when 'testlar', 'darslar', 'tolovlar' then
      if tg_op <> 'INSERT' then s := s || old.sana; end if;
      if tg_op <> 'DELETE' then s := s || new.sana; end if;
    when 'xarajatlar' then
      if tg_op <> 'INSERT' then s := s || old.oy; end if;
      if tg_op <> 'DELETE' then s := s || new.oy; end if;
    when 'narxlar' then
      if tg_op <> 'INSERT' then s := s || old.oydan; end if;
      if tg_op <> 'DELETE' then s := s || new.oydan; end if;
    when 'azolik' then
      if tg_op = 'INSERT' then s := array[new.boshlanish, new.tugash];
      else
        if new.boshlanish is distinct from old.boshlanish then s := s || old.boshlanish || new.boshlanish; end if;
        if new.tugash is distinct from old.tugash then s := s || old.tugash || new.tugash; end if;
        if new.guruh_id <> old.guruh_id or new.yozilish_id <> old.yozilish_id then s := s || old.boshlanish || old.tugash; end if;
      end if;
    when 'yozilishlar' then
      if tg_op = 'INSERT' then s := array[new.qoshilgan];
      else
        if new.qoshilgan is distinct from old.qoshilgan then s := s || old.qoshilgan || new.qoshilgan; end if;
        if new.ketgan_sana is distinct from old.ketgan_sana then s := s || old.ketgan_sana || new.ketgan_sana; end if;
      end if;
  end case;
  foreach d in array s loop
    if public.oy_yopiqmi(d) then
      perform public.xato_kod(public.oy_nomi(d) || ' yopilgan — bu oyga tegishli ma''lumotni o''zgartirib bo''lmaydi. '
                              || 'Zarur bo''lsa admin «Oyni yopish» sahifasida oyni qayta ochadi.', 'OY_YOPIQ');
    end if;
  end loop;
  return coalesce(new, old);
end $$;
create trigger oy_qulf before insert or update or delete on public.xarajatlar for each row execute function public.oy_qulf();

create or replace function public.sayt_xarajatqosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); s bigint := nullif(regexp_replace(coalesce(p ->> 'summa', ''), '\D', '', 'g'), '')::bigint; r public.xarajatlar;
begin
  perform public.sayt_admin(c);
  if v_oy is null or v_oy > public.joriy_oy() then perform public.xato('Oy noto''g''ri'); end if;
  if coalesce(s, 0) <= 0 then perform public.xato('Summani so''mda yozing'); end if;
  insert into public.xarajatlar (oy, turi, summa, izoh, kim)
  values (v_oy, coalesce(nullif(p ->> 'turi', ''), 'Boshqa'), s, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid) returning * into r;
  return jsonb_build_object('id', r.id, 'summa', r.summa);
end $$;

create or replace function public.sayt_xarajatbekor(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  if length(trim(coalesce(p ->> 'sabab', ''))) < 3 then perform public.xato('Sababini yozing'); end if;
  update public.xarajatlar set bekor = true, bekor_sabab = trim(p ->> 'sabab'), bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where id = (p ->> 'id')::bigint and not bekor;
  if not found then perform public.xato('Xarajat topilmadi'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Foyda va zarar: tanlangan oy uchun kutilma (hisoblangan) va amalda (shu oy uchun hozirgacha tushgan)
create or replace function public.foyda_oy(m date) returns jsonb
language sql stable security definer set search_path = public as $$
  with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m),
       t as (select t.*, y.reestr from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = m and t.tolov_id is not null),
       tr as (select r, (select coalesce(sum(summa), 0) from h where h.reestr = r) hisob, (select coalesce(sum(zarar), 0) from h where h.reestr = r) zarar,
                     (select coalesce(sum(summa), 0) from t where t.reestr = r) tushgan,
                     (select coalesce(sum(round((h.summa - h.zarar) * public.ulush_foiz(h.oqituvchi_id, m, r) / 100)), 0) from h where h.reestr = r and h.oqituvchi_id is not null) ulush_k,
                     (select coalesce(sum(ulush), 0) from t where t.reestr = r) ulush_a
                from unnest(array[false, true]) r),
       x as (select coalesce(sum(summa), 0) s from public.xarajatlar where oy = m and not bekor)
  select jsonb_build_object('oy', public.oy_matn(m), 'yopiq', public.oy_yopiqmi(m),
    'oddiy', (select jsonb_build_object('hisob', hisob, 'zarar', zarar, 'kutilma', hisob - zarar, 'tushgan', tushgan, 'ulushK', ulush_k, 'ulushA', ulush_a) from tr where not r),
    'reestr', (select jsonb_build_object('hisob', hisob, 'zarar', zarar, 'kutilma', hisob - zarar, 'tushgan', tushgan, 'ulushK', ulush_k, 'ulushA', ulush_a) from tr where r),
    'xarajat', (select s from x),
    'foydaK', (select sum(hisob - zarar - ulush_k) from tr) - (select s from x),
    'foydaA', (select sum(tushgan - ulush_a) from tr) - (select s from x))
$$;

create or replace function public.sayt_foyda(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy()); ox date := public.oy_oxiri(v_oy);
begin
  perform public.sayt_admin(c);
  return public.foyda_oy(v_oy) || jsonb_build_object(
    'turlar', '["Ijara","Kommunal","Maosh","Reklama","Jihoz","Soliq","Boshqa"]'::jsonb,
    'xarajatlar', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'sana', x.sana, 'turi', x.turi, 'summa', x.summa, 'izoh', coalesce(x.izoh, ''), 'kim', coalesce(k.ism, ''),
                    'bekor', x.bekor, 'sabab', coalesce(x.bekor_sabab, '')) order by x.bekor, x.sana desc, x.id desc)
                  from public.xarajatlar x left join public.xodimlar k on k.id = x.kim where x.oy = v_oy), '[]'),
    -- pul oqimi: shu oy ichida kassaga kirgan va chiqqan pul (qaysi oy uchun bo'lishidan qat'i nazar)
    'kassa', jsonb_build_object(
      'kirim', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and ox),
      'oyliklar', (select coalesce(sum(summa), 0) from public.oyliklar where not bekor and sana between v_oy and ox),
      'xarajat', (select coalesce(sum(summa), 0) from public.xarajatlar where not bekor and sana between v_oy and ox)),
    -- reestr: oy tugamaguncha davomat bo'yicha prognoz (hozirgi davomat foizi bilan qolgan darslarga kelsa)
    'reestrProg', coalesce((public.oy_tahlil(v_oy) -> 'R' ->> 'prog')::bigint, 0),
    'oylikShuOy', (select coalesce(sum(summa), 0) from public.oyliklar where not bekor and oy = v_oy),
    'dinamika', (select jsonb_agg(public.foyda_oy(m::date) order by m)
                   from generate_series(greatest(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy), (v_oy - interval '5 month')::date), v_oy, interval '1 month') m));
end $$;

do $$ declare f text; begin
  foreach f in array array['public.sayt_xarajatqosh(jsonb)', 'public.sayt_xarajatbekor(jsonb)', 'public.sayt_foyda(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
revoke execute on function public.foyda_oy(date) from public, anon, authenticated;
