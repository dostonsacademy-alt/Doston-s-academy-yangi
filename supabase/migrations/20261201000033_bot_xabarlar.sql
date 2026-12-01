-- =====================================================================
--  DOSTON ACADEMY — 33-qism: Telegram bot — xodimlar faqat bildirishnoma oladi (ish saytda), avtomatik xabarlar:
--   • kechqurun (20:00): ota-onaga — «bugun kelmadi», test natijasi; o'qituvchiga — o'z guruhlari xulosasi;
--     adminga — kun xulosasi (tushum, darslar, belgilanmaganlar, so'rovlar, Kelajak edu, yopilmagan oy)
--   • ertalab (10:00): ota-onaga — qarz eslatmasi (BOT_QARZ_KUNLARI), oy boshida — o'tgan oy hisoboti
--   • ota-ona ulanish so'rovi — adminga darhol
--  Jadval: bot_ish — bir kunda bir marta (qayta ishga tushsa takrorlanmaydi). Cron — 34-qismda.
-- =====================================================================
create table public.bot_ish (kun date not null, turi text not null, vaqt timestamptz not null default now(), primary key (kun, turi));
alter table public.bot_ish enable row level security;
revoke all on public.bot_ish from anon, authenticated;

create or replace function public.som_m(n numeric) returns text
language sql immutable set search_path = public as $$ select replace(to_char(round(coalesce(n, 0)), 'FM999G999G999G999'), ',', ' ') $$;

-- Mini App: xodim sahifalari endi botda yo'q (ish saytda)
create or replace function public.mini_soro(p_init text, p_amal text, p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
begin perform public.xato('Xodimlar saytdan foydalanadi — botga faqat bildirishnomalar keladi'); end $$;
create or replace function public.mini_sorovlar(p_init text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin perform public.xato('So''rovlar saytda tasdiqlanadi'); end $$;
create or replace function public.mini_sorov_hal(p_init text, p_turi text, p_id int, p_ha boolean, p_oquvchi int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin perform public.xato('So''rovlar saytda tasdiqlanadi'); end $$;

-- ---------------------------------------------------------------- Kechqurun
create or replace function public.bot_kechki(p_kun date default null) returns int
language plpgsql security definer set search_path = public as $$
declare
  b date := coalesce(p_kun, public.bugun()); r record; x record; m text; n int := 0; qism text;
  kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'kechki') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'kechki');

  -- bugungi o'tilgan darslar va har bolaning holati (a'zo bo'lgan, reestr Kelajak edu oylaridan tashqari)
  create temp table _bk on commit drop as
    select d.id dars_id, d.guruh_id, g.nom guruh, g.oqituvchi_id, f.nom fan, y.id yid, y.oquvchi_id, o.fish, y.reestr,
           exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = y.id and v.keldi) keldi,
           exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
      from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
      join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and (y.holat = 'Faol' or y.ketgan_sana >= d.sana)
      join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
     where d.sana = b and d.holat = 'rejada' and not (y.reestr and b >= kpul);

  -- 1) ota-onaga: bugun kelmadi
  for r in select distinct oo.telegram_id, k.fish, k.fan, k.guruh from _bk k
             join public.ota_ona_farzand ff on ff.oquvchi_id = k.oquvchi_id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where k.otdi and not k.keldi and coalesce((oo.obuna ->> 'kelmadi')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'❗ %s bugun (%s) %s darsiga kelmadi.\nGuruh: %s', r.fish, to_char(b, 'DD.MM'), r.fan, r.guruh), 'kelmadi');
    n := n + 1;
  end loop;

  -- 2) ota-onaga: bugungi test natijasi
  for r in select oo.telegram_id, o.fish, f.nom fan, t.max_ball, tb.ball,
                  (select count(*) + 1 from public.test_ballari t2 where t2.test_id = t.id and t2.ball > tb.ball) orin,
                  (select count(*) from public.test_ballari t2 where t2.test_id = t.id) jami
             from public.testlar t join public.test_ballari tb on tb.test_id = t.id
             join public.yozilishlar y on y.id = tb.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
             join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
             join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
            where t.sana = b and not t.bekor and coalesce((oo.obuna ->> 'test')::boolean, true) loop
    perform public.xabar_qosh(r.telegram_id, format(E'📝 %s — %s testi (%s)\nNatija: %s / %s ball (%s%%)\nGuruhda: %s-o''rin (%s ta o''quvchi)',
      r.fish, r.fan, to_char(b, 'DD.MM'), trim_scale(r.ball), trim_scale(r.max_ball), round(r.ball * 100 / nullif(r.max_ball, 0)), r.orin, r.jami), 'test');
    n := n + 1;
  end loop;

  -- 3) o'qituvchiga: o'z guruhlari
  for x in select xo.id, xo.telegram_id from public.xodimlar xo
            where xo.faol and xo.ochirilgan_vaqt is null and xo.telegram_id is not null
              and exists (select 1 from _bk where _bk.oqituvchi_id = xo.id) loop
    m := format(E'📋 Bugungi darslar (%s)', to_char(b, 'DD.MM'));
    for r in select guruh, fan, bool_or(otdi) otdi, count(*) filter (where keldi) kel, count(*) jami,
                    string_agg(fish, ', ' order by fish) filter (where not keldi) yoq
               from _bk where oqituvchi_id = x.id group by guruh, fan order by guruh loop
      m := m || E'\n\n' || case when r.otdi then format(E'✅ %s · %s — keldi %s / %s', r.guruh, r.fan, r.kel, r.jami)
                                   || coalesce(E'\n   Kelmadi: ' || r.yoq, '')
                               else format('❗ %s · %s — dars belgilanmagan', r.guruh, r.fan) end;
    end loop;
    -- ketma-ket 2 dars qoldirganlar (o'z guruhlari, oxirgi 2 ta o'tilgan dars)
    select string_agg(z.fish || ' (' || z.guruh || ')', ', ' order by z.fish) into qism from (
      select distinct o.fish, g.nom guruh from public.guruhlar g
        join public.azolik a on a.guruh_id = g.id and a.tugash is null
        join public.yozilishlar y on y.id = a.yozilish_id and y.holat = 'Faol' and not (y.reestr and b >= kpul)
        join public.oquvchilar o on o.id = y.oquvchi_id
       where g.oqituvchi_id = x.id and g.holat = 'Faol'
         and (select count(*) from (select d.id from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
                                     and exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) order by d.sana desc limit 2) l
               where not exists (select 1 from public.davomat v where v.dars_id = l.id and v.yozilish_id = y.id and v.keldi)) = 2
         and (select count(*) from public.darslar d where d.guruh_id = g.id and d.sana <= b and d.sana >= a.boshlanish and d.holat = 'rejada'
               and exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)) >= 2) z;
    if qism is not null then m := m || E'\n\n⚠️ Ketma-ket 2 dars qoldirgan: ' || qism; end if;
    perform public.xabar_qosh(x.telegram_id, m, 'oqt_kunlik');
    n := n + 1;
  end loop;

  -- 4) adminga: kun xulosasi
  m := format(E'📊 Kun xulosasi — %s', to_char(b, 'DD.MM.YYYY'));
  select E'\n\n💵 Tushum: ' || public.som_m(sum(s)) || ' so''m' || E'\n   ' || string_agg(usul || ': ' || public.som_m(s), ' · ' order by usul) into qism
    from (select usul, sum(summa) s from public.tolovlar where sana = b and not bekor and usul <> 'Zarar' group by usul) t;
  m := m || coalesce(qism, E'\n\n💵 Bugun to''lov yo''q');
  select E'\n\n📚 Darslar: ' || count(*) || ' ta, belgilangan ' || count(*) filter (where otdi)
         || coalesce(E'\n   ❗ Belgilanmagan: ' || string_agg(guruh, ', ' order by guruh) filter (where not otdi), '')
         || E'\n   Kelmaganlar: ' || coalesce(sum(yoq) filter (where otdi), 0) || ' ta' into qism
    from (select dars_id, guruh, bool_or(otdi) otdi, count(*) filter (where not keldi) yoq from _bk group by dars_id, guruh) z having count(*) > 0;
  m := m || coalesce(qism, '');
  select E'\n\n👥 Bugun qo''shildi: ' || (select count(*) from public.yozilishlar where qoshilgan = b)
         || ' · ketdi: ' || (select count(*) from public.yozilishlar where ketgan_sana = b) into qism;
  m := m || qism;
  select E'\n🔔 Kutilayotgan so''rovlar: ' || n2 into qism from (select (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
         + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda') n2) z where n2 > 0;
  m := m || coalesce(qism, '');
  if exists (select 1 from public.kelajak_kalit where faol) and coalesce((select max(vaqt) from public.kelajak_sinx), '-infinity') < now() - interval '3 days' then
    m := m || E'\n🏛 Kelajak edu 3 kundan beri yangilanmagan — kompyuterda kelajak.uzedu.uz ga kiring';
  end if;
  select E'\n🔒 Yopilmagan oy: ' || string_agg(public.oy_nomi(mm::date), ', ') into qism
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') mm
   where not exists (select 1 from public.oy_yopish y where y.oy = mm::date);
  m := m || coalesce(qism, '');
  for x in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null loop
    perform public.xabar_qosh(x.telegram_id, m, 'admin_kunlik');
    n := n + 1;
  end loop;
  return n;
end $$;

-- ---------------------------------------------------------------- Ertalab
create or replace function public.bot_ertalab(p_kun date default null) returns int
language plpgsql security definer set search_path = public as $$
declare b date := coalesce(p_kun, public.bugun()); r record; n int := 0; m date := (public.oy_boshi(coalesce(p_kun, public.bugun())) - interval '1 month')::date;
begin
  if exists (select 1 from public.bot_ish where kun = b and turi = 'ertalab') then return 0; end if;
  insert into public.bot_ish (kun, turi) values (b, 'ertalab');

  -- 1) qarz eslatmasi (BOT_QARZ_KUNLARI, masalan 10, 20, 30)
  if extract(day from b)::int in (select jsonb_array_elements_text(coalesce(public.soz('BOT_QARZ_KUNLARI'), '[10,20,30]'))::int) then
    for r in select oo.telegram_id, o.fish, f.nom fan, bl.qarz, bl.qarz_oylar
               from public.balans bl join public.yozilishlar y on y.id = bl.yozilish_id and y.holat = 'Faol' and not y.reestr
               join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
               join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
               join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
              where bl.qarz > 0 and coalesce((oo.obuna ->> 'qarz')::boolean, true) loop
      perform public.xabar_qosh(r.telegram_id, format(E'⏰ To''lov eslatmasi\n\n%s — %s\nQarz: %s so''m%s\n\nTo''lov uchun: %s',
        r.fish, r.fan, public.som_m(r.qarz),
        coalesce(E'\nOylar: ' || (select string_agg(case when q = 'ESKI' then 'oldingi qarz' else public.oy_nomi((q || '-01')::date) end, ', ') from unnest(r.qarz_oylar) q), ''),
        coalesce(public.soz('MARKAZ_TELEFON') #>> '{}', 'markaz')), 'qarz');
      n := n + 1;
    end loop;
  end if;

  -- 2) oy boshida — o'tgan oy hisoboti (davomat, vazifa, test, to'lov)
  if extract(day from b)::int = 1 then
    for r in select oo.telegram_id, o.fish, f.nom fan, y.reestr,
                    (select count(*) filter (where v.keldi) from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = y.id and d.sana between m and public.oy_oxiri(m)) kel,
                    (select count(*) from public.darslar d where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m)
                        and exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)
                        and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))) otdi,
                    (select count(*) filter (where v.vazifa) from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = y.id and d.sana between m and public.oy_oxiri(m)) vaz,
                    (select round(sum(tb.ball) * 100 / nullif(sum(t.max_ball), 0)) from public.test_ballari tb join public.testlar t on t.id = tb.test_id
                      where tb.yozilish_id = y.id and not t.bekor and t.sana between m and public.oy_oxiri(m)) test,
                    (select summa from public.oylik_hisob h where h.yozilish_id = y.id and h.oy = m) hisob,
                    (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.yozilish_id = y.id and t.oy = m and t.tolov_id is not null) tolandi
               from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id join public.fanlar f on f.id = y.fan_id
               join public.ota_ona_farzand ff on ff.oquvchi_id = o.id and ff.holat = 'tasdiqlangan'
               join public.ota_onalar oo on oo.id = ff.ota_ona_id and oo.faol and oo.telegram_id is not null
              where coalesce((oo.obuna ->> 'oylik')::boolean, true)
                and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)) loop
      perform public.xabar_qosh(r.telegram_id, format(E'📈 %s — %s hisoboti\n📚 %s\n\nDavomat: %s\nVazifa: %s\nTest: %s%s',
        r.fish, public.oy_nomi(m), r.fan,
        case when r.otdi > 0 then r.kel || ' / ' || r.otdi || ' (' || round(r.kel * 100.0 / r.otdi) || '%)' else '—' end,
        case when r.otdi > 0 then round(r.vaz * 100.0 / r.otdi) || '%' else '—' end,
        coalesce(r.test || '%', '—'),
        case when r.reestr then E'\n\n🏛 Reestr — davlat hisobidan'
             else E'\n\n💳 Hisob: ' || public.som_m(r.hisob) || ' so''m · to''landi: ' || public.som_m(r.tolandi) || ' so''m'
                  || case when coalesce(r.hisob, 0) > r.tolandi then E'\n❗ Qoldi: ' || public.som_m(r.hisob - r.tolandi) || ' so''m' else E'\n✅ To''langan' end end), 'oylik');
      n := n + 1;
    end loop;
  end if;
  return n;
end $$;

-- ---------------------------------------------------------------- Ota-ona so'rovi — adminga darhol
create or replace function public.bildirishnoma_bot() returns trigger
language plpgsql security definer set search_path = public as $$
declare x record;
begin
  for x in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null
            and (new.kimga is null or id = new.kimga) loop
    perform public.xabar_qosh(x.telegram_id, '🔔 ' || new.sarlavha || coalesce(E'\n' || nullif(new.matn, ''), '') || E'\n\nSaytda: So''rovlar', 'bildirishnoma');
  end loop;
  return new;
end $$;
drop trigger if exists bot on public.bildirishnomalar;
create trigger bot after insert on public.bildirishnomalar for each row execute function public.bildirishnoma_bot();

revoke execute on function public.bot_kechki(date) from public, anon, authenticated;
revoke execute on function public.bot_ertalab(date) from public, anon, authenticated;
revoke execute on function public.bildirishnoma_bot() from public, anon, authenticated;
revoke execute on function public.som_m(numeric) from public, anon, authenticated;
grant execute on function public.mini_soro(text, text, jsonb) to anon, authenticated;
grant execute on function public.mini_sorovlar(text) to anon, authenticated;
grant execute on function public.mini_sorov_hal(text, text, int, boolean, int) to anon, authenticated;
