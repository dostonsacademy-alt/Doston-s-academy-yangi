-- =====================================================================
--  DOSTON ACADEMY — 20-qism: Kelajak edu davomati (Chrome kengaytmasi orqali)
--  • Kengaytma kelajak.uzedu.uz sahifasi ochiq bo'lganda GetAllStudentAttendances javobini shu yerga yuboradi (kelajak_yukla).
--  • Moslash: o'quvchi — JSHSHIR (reestr_malumot), to'garak — admin bizdagi guruhga biriktiradi (kelajak_togarak.guruh_id).
--  • Sanalarga qaralmaydi: oy bo'yicha umumiy darslar va kelganlar soni olinadi.
--  • Pul: KELAJAK_PUL_OYI (2026-12) dan boshlab reestr summasi = tarif × kelgan ÷ Kelajak edu'dagi umumiy darslar.
--    Undan oldingi oylar (noyabr) — faqat hisobot / solishtirish uchun.
--  Yasalgan: supabase/kochirish/yamoq_0020.py
-- =====================================================================
insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('KELAJAK_PUL_OYI', '"2026-12-01"', 'Shu oydan boshlab reestr puli Kelajak edu davomati bo''yicha (oldingilari — faqat hisobot)'),
  ('KELAJAK_HOLAT', '{"keldi":[2],"kelmadi":[1],"rejada":[3]}', 'Kelajak edu attendanceStatus kodlari: keldi / kelmadi / dars bor, hali o''tilmagan (qolganlari — dars yo''q)')
on conflict (kalit) do nothing;

create table public.kelajak_togarak (
  id         bigint primary key,                  -- extraActivityId
  nom        text not null,
  yonalish   text,
  turi       text,
  guruh_id   int references public.guruhlar (id), -- bizdagi qaysi guruh (admin biriktiradi)
  oxirgi     timestamptz not null default now()
);
create table public.kelajak_davomat (
  oy          date   not null,
  pinfl       text   not null,
  togarak_id  bigint not null references public.kelajak_togarak (id),
  kelajak_id  bigint,
  fish        text,
  holatlar    jsonb  not null default '[]',        -- [{s: attendanceStatus, k: kun}]
  yangilangan timestamptz not null default now(),
  primary key (oy, pinfl, togarak_id)
);
create table public.kelajak_kalit (
  id      serial primary key,
  xesh    text not null,
  yaratdi uuid references public.xodimlar (id),
  vaqt    timestamptz not null default now(),
  faol    boolean not null default true
);
create table public.kelajak_sinx (
  id            bigserial primary key,
  vaqt          timestamptz not null default now(),
  oy            date,
  soni          int,
  token_tugash  timestamptz,
  izoh          text
);
do $$ declare t text; begin
  foreach t in array array['kelajak_togarak', 'kelajak_davomat', 'kelajak_kalit', 'kelajak_sinx'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- Kunlik holatlardan sonlar (kodlar KELAJAK_HOLAT sozlamasidan — keyin o'zgarsa, qayta yuklash shart emas)
create or replace function public.kelajak_son(h jsonb) returns table (umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[3]}') j),
       s as (select (e ->> 's')::int s from jsonb_array_elements(coalesce(h, '[]')) e)
  select count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'rejada')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k))::int,
         count(*) filter (where s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)
                                or s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k))::int
    from s
$$;

-- Moslash: Kelajak edu qatori → bizdagi reestr yozilish (JSHSHIR + to'garak → guruh; to'garak biriktirilmagan bo'lsa —
-- o'quvchining shu oyda bitta reestr yozilishi bo'lsa, o'sha)
create or replace function public.kelajak_moslik(m date)
returns table (pinfl text, togarak_id bigint, yozilish_id int, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with d as (select d.*, t.guruh_id, s.* from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
             cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, y.oquvchi_id, r.jshshir from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
              where y.reestr and r.jshshir is not null
                and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id,
         case when d.guruh_id is not null then
                (select ry.id from ry where ry.jshshir = d.pinfl and exists (select 1 from public.azolik a where a.yozilish_id = ry.id and a.guruh_id = d.guruh_id
                   and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)) limit 1)
              else (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1) end,
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d
$$;
revoke execute on function public.kelajak_son(jsonb) from public, anon, authenticated;
revoke execute on function public.kelajak_moslik(date) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.hisobla(p_y integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  y public.yozilishlar;
  bosh date := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01');
  joriy date := public.joriy_oy();
  kelgusi date := (public.joriy_oy() + interval '1 month')::date;
  yC numeric := public.soz_son('CHEGIRMA_YAXLITLASH', 10000);
  yP numeric := public.soz_son('PROPORSIYA_YAXLITLASH', 10000);
  yR numeric := public.soz_son('REESTR_YAXLITLASH', 1000);
  yU numeric := public.soz_son('ULUSH_YAXLITLASH', 1000);
  rN int; kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); ke int; kj int;
  m date; mox date; ket_oy date; asosiy int; qator public.oylik_hisob;
  asos bigint; cheg numeric; sof numeric; v_summa bigint; hA smallint[]; jami int; bor int; kel int; rnarx bigint; roo numeric;
  -- FIFO "savat": 1-element — eski qarz
  b_oy date[]; b_q bigint[]; b_oqt uuid[]; b_reestr boolean := false; n int; i int;
  t record; qoldi bigint; ol bigint; pOy date; kOy date; z_sana date; ulushli boolean; s bigint;
  tolangan bigint := 0; avans bigint := 0; avto bigint := 0; z_jami bigint; zq bigint; x bigint; qarz bigint;
begin
  select * into y from public.yozilishlar where id = p_y;
  if y.id is null then return; end if;
  b_reestr := y.reestr;

  -- Ketgan oyi: oxirgi "ketdi" sanasi (a'zolik yoki yozilish)
  select public.oy_boshi(max(d)) into ket_oy from (
    select a.tugash d from public.azolik a where a.yozilish_id = p_y and a.sabab = 'ketdi' and a.tugash is not null
       and not exists (select 1 from public.azolik a2 where a2.yozilish_id = p_y and a2.id <> a.id and a2.boshlanish >= a.tugash)
    union all select y.ketgan_sana where y.holat = 'Ketgan') q;

  -- ---------- 1) Oylik hisob
  delete from public.oylik_hisob where yozilish_id = p_y and not yopilgan;
  for m in select generate_series(bosh, kelgusi, interval '1 month')::date loop
    if exists (select 1 from public.oylik_hisob where yozilish_id = p_y and oy = m) then continue; end if;   -- yopilgan oy
    mox := public.oy_oxiri(m);
    -- har kun qaysi guruhda faol
    create temp table if not exists _kun (kun date, guruh_id int) on commit drop;
    truncate _kun;
    insert into _kun
    select k::date, (select a.guruh_id from public.azolik a
                      where a.yozilish_id = p_y and a.boshlanish <= k::date and (a.tugash is null or a.tugash >= k::date)
                        and (y.holat <> 'Ketgan' or k::date <= y.ketgan_sana)        -- ketgan kunidan keyin faol emas
                      order by a.boshlanish desc, a.id desc limit 1)
      from generate_series(m, mox, interval '1 day') k;
    select guruh_id into asosiy from _kun where guruh_id is not null group by guruh_id order by count(*) desc, min(kun) limit 1;
    v_summa := 0; kel := null; jami := null; rnarx := null; roo := 0;
    if asosiy is not null and not (ket_oy is not null and ket_oy = m) then
      if y.reestr then
        if m <= joriy then
          select coalesce(sum(case when v.keldi then 1 else 0 end), 0) into kel
            from public.davomat v join public.darslar d on d.id = v.dars_id
           where v.yozilish_id = p_y and d.holat = 'rejada' and d.sana between m and mox;
          select coalesce(max(c), 0) into jami from (
            select count(*) c from public.darslar d
             where d.holat = 'rejada' and d.sana between m and mox
               and d.guruh_id in (select guruh_id from public.azolik a where a.yozilish_id = p_y and a.boshlanish <= mox and (a.tugash is null or a.tugash >= m))
             group by d.guruh_id) q;
          select narx, ota_ona_foiz into rnarx, roo from public.reestr_narx where oydan <= m order by oydan desc limit 1;
          rnarx := coalesce(y.reestr_tarif, rnarx);   -- o'quvchining o'z tarifi (yangi qo'shilganlar — boshqa narxda)
          select sum(km.keldi), sum(km.umumiy) into ke, kj from public.kelajak_moslik(m) km where km.yozilish_id = p_y;
          if m >= kpul and coalesce(kj, 0) > 0 then
            kel := least(ke, kj); jami := kj;   -- Kelajak edu: kelgan ÷ umumiy darslar (sanalarga qaralmaydi)
          elsif jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi
          if jami > 0 and rnarx > 0 then
            v_summa := case when kel >= jami then rnarx else public.yaxlit(rnarx::numeric * kel / jami, yR) end;
          end if;
        end if;
      else
        select narx, chegirma_foiz into asos, cheg from public.narxlar where yozilish_id = p_y and oydan <= m order by oydan desc limit 1;
        if coalesce(asos, 0) > 0 then
          sof := case when cheg > 0 then public.yaxlit(asos * (1 - cheg / 100), yC) else asos end;
          if not exists (select 1 from _kun where guruh_id is null) then
            v_summa := sof;
          else
            select dars_kunlari into hA from public.guruhlar where id = asosiy;
            if coalesce(array_length(hA, 1), 0) > 0 then
              select count(*) into jami from _kun where extract(dow from kun)::smallint = any (hA);
              select count(*) into bor from _kun k left join public.guruhlar g on g.id = k.guruh_id
               where k.guruh_id is not null
                 and extract(dow from k.kun)::smallint = any (case when coalesce(array_length(g.dars_kunlari, 1), 0) > 0 then g.dars_kunlari else hA end);
            else
              select count(*), count(guruh_id) into jami, bor from _kun;
            end if;
            v_summa := case when jami > 0 then public.yaxlit(sof * least(bor::numeric / jami, 1), yP) else 0 end;
            jami := null; bor := null;
          end if;
        end if;
      end if;
    end if;
    insert into public.oylik_hisob (yozilish_id, oy, summa, guruh_id, oqituvchi_id, turi, dav_kel, dav_jami, ota_ona_qismi, yopilgan)
    values (p_y, m, v_summa,
            coalesce(asosiy, (select guruh_id from _kun where kun = mox)),
            case when coalesce(asosiy, (select guruh_id from _kun where kun = mox)) is not null
                 then public.guruh_oqituvchisi(coalesce(asosiy, (select guruh_id from _kun where kun = mox)), least(mox, greatest(public.bugun(), m))) end,
            case when y.reestr then 'reestr' else 'oddiy' end, kel, jami,
            case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end,
            exists (select 1 from public.oy_yopish oyy where oyy.oy = m));
  end loop;
  update public.oylik_hisob set zarar = 0, eski_zarar = 0 where yozilish_id = p_y;

  -- ---------- 2) FIFO: avval eski qarz, keyin o'tgan va joriy oylar
  delete from public.tolov_taqsimot where yozilish_id = p_y;
  b_oy := array[null::date]; b_q := array[greatest(y.oldingi_qarz, 0)]; b_oqt := array[null::uuid];
  for qator in select * from public.oylik_hisob where yozilish_id = p_y and oy <= joriy order by oy loop
    b_oy := b_oy || qator.oy; b_q := b_q || qator.summa; b_oqt := b_oqt || qator.oqituvchi_id;
  end loop;
  n := array_length(b_oy, 1);
  select min(tl.sana) into z_sana from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar';

  for t in
    select null::bigint id, bosh sana, -y.oldingi_qarz summa, false haqiqiy where y.oldingi_qarz < 0   -- oldindan to'langan (avans)
    union all
    select tl.id, tl.sana, tl.summa, true from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul <> 'Zarar'
    order by 2, 1 nulls first
  loop
    qoldi := t.summa; pOy := public.oy_boshi(t.sana);
    if t.haqiqiy then tolangan := tolangan + t.summa; end if;
    for i in 1 .. n loop
      exit when qoldi <= 0;
      continue when b_q[i] <= 0;
      ol := least(qoldi, b_q[i]);
      b_q[i] := b_q[i] - ol; qoldi := qoldi - ol;
      if i = 1 then
        insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, summa) values (t.id, p_y, null, ol);
        continue;
      end if;
      ulushli := t.haqiqiy and not (z_sana is not null and t.sana >= z_sana);
      kOy := greatest(pOy, b_oy[i]);
      s := case when ulushli and b_oqt[i] is not null then public.yaxlit(ol * public.ulush_foiz(b_oqt[i], b_oy[i], b_reestr) / 100, yU) else 0 end;
      insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, summa, oqituvchi_id, ulush, ulush_oyi)
      values (t.id, p_y, b_oy[i], ol, b_oqt[i], s, case when ulushli then b_oy[i] end);
    end loop;
    if qoldi > 0 then
      avans := avans + qoldi;
      insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, avans, summa) values (t.id, p_y, null, true, qoldi);
    end if;
  end loop;

  -- ---------- 3) Ketgan: ketgan oyigacha to'lanmagani (eski qarz ham) — avtomatik zarar
  if ket_oy is not null then
    for i in 1 .. n loop
      continue when b_q[i] <= 0 or not (i = 1 or b_oy[i] <= ket_oy);
      avto := avto + b_q[i];
      if i = 1 then update public.oylik_hisob set eski_zarar = eski_zarar + b_q[i] where yozilish_id = p_y and oy = ket_oy;
      else update public.oylik_hisob set zarar = zarar + b_q[i] where yozilish_id = p_y and oy = b_oy[i]; end if;
      b_q[i] := 0;
    end loop;
  end if;

  -- ---------- 4) Qo'lda zarar ("Zarar" usuli): qolgan qarzdan ko'p emas
  select coalesce(sum(tl.summa), 0) into z_jami from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar';
  select coalesce(sum(v), 0) into qarz from unnest(b_q) v;
  zq := least(z_jami, qarz);
  for i in 1 .. n loop
    exit when zq <= 0;
    x := least(zq, b_q[i]);
    continue when x <= 0;
    if i = 1 then update public.oylik_hisob set eski_zarar = eski_zarar + x where yozilish_id = p_y and oy = (select min(oy) from public.oylik_hisob where yozilish_id = p_y);
    else update public.oylik_hisob set zarar = zarar + x where yozilish_id = p_y and oy = b_oy[i]; end if;
    b_q[i] := b_q[i] - x; zq := zq - x;
  end loop;

  -- ---------- 5) Balans
  insert into public.balans as b (yozilish_id, hisob, tolangan, zarar, avto_zarar, qarz, qarz_oldin, qarz_joriy, qarz_oylar, avans, yangilangan)
  select p_y,
         (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.yozilish_id = p_y and h.oy <= joriy),
         tolangan, avto + least(z_jami, qarz), avto,
         (select coalesce(sum(v), 0) from unnest(b_q) v),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] is null or b_oy[k] <> joriy),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] = joriy),
         (select coalesce(array_agg(coalesce(to_char(b_oy[k], 'YYYY-MM'), 'ESKI') order by k), '{}') from generate_subscripts(b_q, 1) k where b_q[k] > 0),
         avans, now()
  on conflict (yozilish_id) do update set hisob = excluded.hisob, tolangan = excluded.tolangan, zarar = excluded.zarar, avto_zarar = excluded.avto_zarar,
    qarz = excluded.qarz, qarz_oldin = excluded.qarz_oldin, qarz_joriy = excluded.qarz_joriy, qarz_oylar = excluded.qarz_oylar,
    avans = excluded.avans, yangilangan = excluded.yangilangan;
end $function$;

-- ================================================================ Kengaytma → baza
-- Kengaytma (anon kalit bilan) chaqiradi; ruxsat — saytda olingan sinxron kaliti (bazada faqat xeshi saqlanadi)
create or replace function public.kelajak_yukla(p_kalit text, p_oy text, p_items jsonb, p_token_tugash timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m date := public.oy_sana(p_oy); n int := 0; y int;
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if not exists (select 1 from public.kelajak_kalit where faol and xesh = encode(extensions.digest(coalesce(p_kalit, ''), 'sha256'), 'hex')) then
    perform public.xato_kod('Kalit noto''g''ri yoki eskirgan — saytdagi «Kelajak edu» sahifasidan yangi kalit oling', 'KALIT');
  end if;
  if m is null or m < coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()) or m > public.joriy_oy() then
    return jsonb_build_object('oy', p_oy, 'otkazildi', 'bu oy kerak emas');
  end if;
  if public.oy_yopiqmi(m) then return jsonb_build_object('oy', public.oy_matn(m), 'otkazildi', 'oy yopilgan — o''zgarmaydi'); end if;
  if jsonb_typeof(p_items) is distinct from 'array' then perform public.xato('Ma''lumot noto''g''ri'); end if;

  insert into public.kelajak_togarak as t (id, nom, yonalish, turi)
  select distinct on ((i ->> 'extraActivityId')::bigint) (i ->> 'extraActivityId')::bigint, coalesce(i ->> 'extraActivityName', '?'), i ->> 'spStudyFieldName', i ->> 'spExtraActivityName'
    from jsonb_array_elements(p_items) i where i ->> 'extraActivityId' is not null
  on conflict (id) do update set nom = excluded.nom, yonalish = excluded.yonalish, turi = excluded.turi, oxirgi = now();

  delete from public.kelajak_davomat where oy = m;
  insert into public.kelajak_davomat (oy, pinfl, togarak_id, kelajak_id, fish, holatlar)
  select distinct on (regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint)
         m, regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint, (i ->> 'id')::bigint, i ->> 'fullName',
         coalesce((select jsonb_agg(jsonb_build_object('s', (x ->> 'attendanceStatus')::int, 'k', left(x ->> 'markedAt', 10)) order by x ->> 'markedAt')
                     from jsonb_array_elements(coalesce(i -> 'dayAttendanceDTOs', '[]')) x), '[]')
    from jsonb_array_elements(p_items) i
   where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  get diagnostics n = row_count;

  if m >= pul then for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop; end if;
  insert into public.kelajak_sinx (oy, soni, token_tugash) values (m, n, p_token_tugash);
  return jsonb_build_object('oy', public.oy_matn(m), 'soni', n, 'pul', m >= pul,
                            'moslandi', (select count(*) from public.kelajak_moslik(m) k where k.yozilish_id is not null));
end $$;

-- ================================================================ Sayt: «Kelajak edu» sahifasi (admin)
create or replace function public.sayt_kelajak(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
        tarif bigint := (select narx from public.reestr_narx where oydan <= v_oy order by oydan desc limit 1);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy),
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'guruhlar', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom || ' · ' || f.nom) order by f.tartib, g.nom), '[]')
                   from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'guruh', t.guruh_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'togarak', t.nom, 'togarakId', t.id, 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', case when y.id is null or k.umumiy = 0 then null when k.keldi >= k.umumiy then coalesce(y.reestr_tarif, tarif)
                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k.keldi / k.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end,
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'togarak' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id
                   left join public.yozilishlar y on y.id = k.yozilish_id left join public.oquvchilar o on o.id = y.oquvchi_id
                   left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = v_oy
                  where d.oy = v_oy),
    -- bizda reestr, lekin Kelajak edu'da topilmadi
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and not exists (select 1 from public.kelajak_moslik(v_oy) k where k.yozilish_id = t.id)));
end $$;

-- Yangi sinxron kaliti (eskisi bekor bo'ladi). Kalit faqat bir marta ko'rsatiladi.
create or replace function public.sayt_kelajakkalit(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); k text := encode(extensions.gen_random_bytes(18), 'hex');
begin
  perform public.sayt_admin(c);
  update public.kelajak_kalit set faol = false where faol;
  insert into public.kelajak_kalit (xesh, yaratdi) values (encode(extensions.digest(k, 'sha256'), 'hex'), (c ->> 'xodim')::uuid);
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id) values ((c ->> 'xodim')::uuid, 'kelajak_kalit', 'Yangi kalit', null);
  return jsonb_build_object('kalit', k);
end $$;

-- To'garakni bizdagi guruhga biriktirish (guruh bo'sh — biriktirilmagan)
create or replace function public.sayt_kelajakmos(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); t public.kelajak_togarak; g int := nullif(p ->> 'guruh', '')::int; y int;
begin
  perform public.sayt_admin(c);
  select * into t from public.kelajak_togarak where id = (p ->> 'togarak')::bigint;
  if t.id is null then perform public.xato('To''garak topilmadi'); end if;
  if g is not null and not exists (select 1 from public.guruhlar where id = g) then perform public.xato('Guruh topilmadi'); end if;
  update public.kelajak_togarak set guruh_id = g where id = t.id;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_togarak', 'Guruhga biriktirildi', t.id::text, jsonb_build_object('guruh_id', t.guruh_id), jsonb_build_object('guruh_id', g, 'nom', t.nom));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $$;

grant execute on function public.kelajak_yukla(text, text, jsonb, timestamptz) to anon, authenticated;
revoke execute on function public.kelajak_yukla(text, text, jsonb, timestamptz) from public;
do $$ declare f text; begin
  foreach f in array array['public.sayt_kelajak(jsonb)', 'public.sayt_kelajakkalit(jsonb)', 'public.sayt_kelajakmos(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

