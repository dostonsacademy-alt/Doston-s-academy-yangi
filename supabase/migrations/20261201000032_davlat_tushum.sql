-- =====================================================================
--  DOSTON ACADEMY — 32-qism: davlat reestr puli bitta umumiy summa bo'lib keladi —
--  oy bo'yicha har reestr bolaga taqsimlab yozish (tasdiqlashdan oldin o'zgartirish mumkin), jami bank summasi bilan solishtiriladi.
-- =====================================================================
create table public.davlat_tushum (
  id          bigserial primary key,
  oy          date not null check (extract(day from oy) = 1),   -- qaysi oy uchun
  sana        date not null,                                    -- bankka tushgan kun
  jami        bigint not null default 0,                        -- bolalarga taqsimlangan
  bank        bigint,                                           -- bankka tushgan (solishtirish uchun)
  izoh        text,
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  bekor       boolean not null default false,
  bekor_sabab text,
  bekor_vaqt  timestamptz
);
alter table public.davlat_tushum enable row level security;
revoke all on public.davlat_tushum from anon, authenticated;
create trigger jurnal after insert or update or delete on public.davlat_tushum for each row execute function public.jurnal_trigger();
create trigger ochirish_taqiq before delete on public.davlat_tushum for each row execute function public.ochirish_taqiq();

alter table public.tolovlar add column davlat_tushum_id bigint references public.davlat_tushum (id);

-- Oy bo'yicha reestr bolalar: hisoblangan, shu oy uchun to'langan, qolgan (taqsimlash uchun)
create or replace function public.sayt_davlat(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
        v_oy date := coalesce(public.oy_sana(p ->> 'oy'), (public.joriy_oy() - interval '1 month')::date);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'bugun', public.bugun(),
    'qatorlar', coalesce((select jsonb_agg(z order by z ->> 'guruh', z ->> 'ism') from (
        select jsonb_build_object('kod', y.kod, 'ism', o.fish, 'fan', f.nom,
                 'guruh', coalesce((select g.nom from public.guruhlar g where g.id = h.guruh_id), ''),
                 'hisob', h.summa, 'zarar', h.zarar, 'kel', h.dav_kel, 'jami', h.dav_jami,
                 'tolangan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = v_oy and t.tolov_id is not null),
                 'qoldi', greatest(h.summa - h.zarar - (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = v_oy and t.tolov_id is not null), 0)) z
          from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id and y.reestr
          join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
         where h.oy = v_oy and (h.summa > 0 or exists (select 1 from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = v_oy))) q), '[]'),
    'tarix', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'oy', public.oy_matn(d.oy), 'sana', d.sana, 'jami', d.jami, 'bank', d.bank, 'izoh', coalesce(d.izoh, ''),
                 'bekor', d.bekor, 'soni', (select count(*) from public.tolovlar t where t.davlat_tushum_id = d.id)) order by d.id desc)
               from public.davlat_tushum d), '[]'));
end $$;

-- Tasdiqlash: har bolaga «Davlat» usulida to'lov (bir partiya — davlat_tushum)
create or replace function public.sayt_davlattolov(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); v_sana date := coalesce(nullif(p ->> 'sana', '')::date, public.bugun());
        r jsonb; y public.yozilishlar; s bigint; did bigint; n int := 0; v_jami bigint := 0;
begin
  perform public.sayt_admin(c);
  if v_oy is null then perform public.xato('Oy tanlanmagan'); end if;
  if v_sana > public.bugun() then perform public.xato('Sana kelajakda bo''lmasin'); end if;
  insert into public.davlat_tushum (oy, sana, bank, izoh, kim)
  values (v_oy, v_sana, nullif(regexp_replace(coalesce(p ->> 'bank', ''), '\D', '', 'g'), '')::bigint, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid)
  returning id into did;
  for r in select * from jsonb_array_elements(coalesce(p -> 'qatorlar', '[]')) loop
    s := nullif(regexp_replace(coalesce(r ->> 'summa', ''), '\D', '', 'g'), '')::bigint;
    continue when s is null or s <= 0;
    select * into y from public.yozilishlar where kod = r ->> 'kod';
    if y.id is null or not y.reestr then perform public.xato('Reestr o''quvchi topilmadi: ' || coalesce(r ->> 'kod', '')); end if;
    insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi, davlat_tushum_id)
    values (y.id, v_sana, s, 'Davlat', 'Davlat · ' || public.oy_nomi(v_oy) || ' uchun', (c ->> 'xodim')::uuid, did);
    n := n + 1; v_jami := v_jami + s;
  end loop;
  if n = 0 then perform public.xato('Hech kimga summa yozilmagan'); end if;
  update public.davlat_tushum set jami = v_jami where id = did;
  return jsonb_build_object('id', did, 'soni', n, 'jami', v_jami);
end $$;

-- Partiyani bekor qilish (xato yozilgan bo'lsa): hamma to'lovlari bekor, o'chirilmaydi
create or replace function public.sayt_davlatbekor(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); d public.davlat_tushum; sabab text := trim(coalesce(p ->> 'sabab', ''));
begin
  perform public.sayt_admin(c);
  select * into d from public.davlat_tushum where id = (p ->> 'id')::bigint and not bekor;
  if d.id is null then perform public.xato('Topilmadi'); end if;
  if length(sabab) < 3 then perform public.xato('Sababini yozing'); end if;
  update public.tolovlar set bekor = true, bekor_sabab = 'Davlat partiyasi bekor: ' || sabab, bekor_qildi = (c ->> 'xodim')::uuid, bekor_vaqt = now()
   where davlat_tushum_id = d.id and not bekor;
  update public.davlat_tushum set bekor = true, bekor_sabab = sabab, bekor_vaqt = now() where id = d.id;
  return jsonb_build_object('ok', true);
end $$;

do $$ declare f text; begin
  foreach f in array array['public.sayt_davlat(jsonb)', 'public.sayt_davlattolov(jsonb)', 'public.sayt_davlatbekor(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
