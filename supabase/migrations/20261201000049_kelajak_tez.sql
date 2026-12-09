-- =====================================================================
--  DOSTON ACADEMY — 49-qism: Kelajak edu kengaytmasi «statement timeout» xatosi
--   Kengaytma anon kalit bilan yuboradi — Supabase'da anon so'rovi 3 soniyada uziladi. kelajak_yukla har safar
--   hamma reestr o'quvchilarining pulini qayta hisoblardi (37 ta — ~3 soniya) va vaqt tugab, ma'lumot saqlanmay qolardi.
--   Endi: kelajak_yukla faqat davomatni saqlaydi (tez), pul qayta hisobi — kelajak_hisobla() orqali, har daqiqada (50-qism, cron).
-- =====================================================================
alter table public.kelajak_sinx add column if not exists hisoblandi timestamptz;
update public.kelajak_sinx set hisoblandi = vaqt where hisoblandi is null;

create or replace function public.kelajak_yukla(p_kalit text, p_oy text, p_items jsonb, p_token_tugash timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m date := public.oy_sana(p_oy); n int := 0;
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
  -- har qator alohida: items[].id — o'quvchi raqami (bir o'quvchining hamma qatorida bir xil), shuning uchun kalit — qator tartibi
  select m, regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint, tartib, i ->> 'fullName',
         coalesce((select jsonb_agg(jsonb_build_object('s', (x ->> 'attendanceStatus')::int, 'k', left(x ->> 'markedAt', 10)) order by x ->> 'markedAt')
                     from jsonb_array_elements(coalesce(i -> 'dayAttendanceDTOs', '[]')) x), '[]')
    from jsonb_array_elements(p_items) with ordinality q(i, tartib)
   where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  get diagnostics n = row_count;

  -- 49-qism: pul qayta hisobi bu yerda emas (anon so'rovi 3 soniyada uziladi) — kelajak_hisobla() har daqiqada (pg_cron)
  insert into public.kelajak_sinx (oy, soni, token_tugash, hisoblandi) values (m, n, p_token_tugash, case when m < pul then now() end);
  return jsonb_build_object('oy', public.oy_matn(m), 'soni', n, 'pul', m >= pul,
                            'moslandi', (select count(*) from public.kelajak_moslik(m) k where k.yozilish_id is not null));
end $$;


-- Kelajak edu'dan yangi ma'lumot kelgan bo'lsa — reestr o'quvchilar pulini qayta hisoblaydi (bir vaqtda bittasi)
create or replace function public.kelajak_hisobla() returns int
language plpgsql security definer set search_path = public as $$
declare mx bigint; y int; n int := 0;
begin
  if not pg_try_advisory_xact_lock(hashtext('kelajak_hisobla')) then return 0; end if;
  select max(id) into mx from public.kelajak_sinx where hisoblandi is null;
  if mx is null then return 0; end if;
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); n := n + 1; end loop;
  update public.kelajak_sinx set hisoblandi = now() where hisoblandi is null and id <= mx;
  return n;
end $$;
revoke execute on function public.kelajak_hisobla() from public, anon, authenticated;
