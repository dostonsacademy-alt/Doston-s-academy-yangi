#!/usr/bin/env python3
"""Sinov: Mini App bo'limlari — xodim sahifalari (mini_soro), ota-ona (mini_farzand, mini_obuna) va ruxsatlar.
Ma'lumotlar to'qima (haqiqiy o'quvchilar emas)."""
import hmac, hashlib, json, time, urllib.parse
TOKEN = "123456:SINOV-TOKEN"


def imzo(maydon):
    chek = "\n".join(f"{k}={maydon[k]}" for k in sorted(maydon))
    kalit = hmac.new(b"WebAppData", TOKEN.encode(), hashlib.sha256).digest()
    maydon = dict(maydon, hash=hmac.new(kalit, chek.encode(), hashlib.sha256).hexdigest())
    return urllib.parse.urlencode(maydon, quote_via=urllib.parse.quote)


def kontakt(uid, tel):
    return imzo({"auth_date": str(int(time.time())), "contact": json.dumps({"user_id": uid, "phone_number": tel, "first_name": "X"}, separators=(",", ":"))})


def init(uid, ism):
    return imzo({"auth_date": str(int(time.time()) - 10), "user": json.dumps({"id": uid, "first_name": ism}, separators=(",", ":"))})


q = lambda s: "'" + s.replace("'", "''") + "'"
KASSA = q(init(6007, "Kassir"))
ADMIN, USTOZ, ONA, BEGONA = q(init(6001, "Admin")), q(init(6002, "Ustoz")), q(init(6003, "Ona")), q(init(6004, "Begona"))
print(f"""\\set ON_ERROR_STOP 0
\\pset tuples_only on
begin;
create function pg_temp.s(izoh text, ifoda text) returns text language plpgsql as $f$
declare r text; begin execute 'select (' || ifoda || ')::text' into r; return izoh || ': ' || coalesce(r, 'null');
exception when others then return izoh || ': XATO — ' || sqlerrm; end $f$;
select set_config('app.bugun', '2026-11-30', true) \\g /dev/null
update public.sozlamalar set qiymat = '"2026-10-01"' where kalit = 'BOSHLANISH_OYI';
insert into vault.decrypted_secrets values ('telegram_bot_token', '{TOKEN}');
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol, telegram_id) values
  ('50000000-0000-0000-0000-000000000001', 'admin', 'Admin', 'superadmin', 6001),
  ('50000000-0000-0000-0000-000000000002', 'ustoz', 'Ustoz Bir', 'oqituvchi', 6002),
  ('50000000-0000-0000-0000-000000000003', 'kassa', 'Kassir', 'kassir', 6007);
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, dars_vaqti) values
  (1, 1, 1, 'G1', '50000000-0000-0000-0000-000000000002', '{{2,4,6}}', '09:00');
select public.guruh_darslari(1, '2026-11-01', '2026-12-31') \\g /dev/null
insert into public.oquvchilar (id, fish, ota_ona_tel) values (801, 'Sinov Bola', '998900000001'), (802, 'Boshqa Bola', '998900000002');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) values (801, 801, 1, 'M-801', '2026-11-01'), (802, 802, 1, 'M-802', '2026-11-01');
insert into public.narxlar (yozilish_id, oydan, narx) values (801, '2026-11-01', 200000), (802, '2026-11-01', 200000);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (801, 1, '2026-11-01'), (802, 1, '2026-11-01');
insert into public.davomat (dars_id, yozilish_id, keldi, vazifa)
  select d.id, 801, row_number() over (order by d.sana) <> 2, row_number() over (order by d.sana) <= 3 from public.darslar d where d.guruh_id = 1 and d.sana <= '2026-11-30';
insert into public.davomat (dars_id, yozilish_id, keldi) select d.id, 802, true from public.darslar d where d.guruh_id = 1 and d.sana <= '2026-11-30';
insert into public.testlar (id, guruh_id, sana, max_ball, nom) values (1, 1, '2026-11-14', 30, 'T1');
insert into public.test_ballari (test_id, yozilish_id, ball) values (1, 801, 24), (1, 802, 27);
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (801, '2026-11-05', 150000, 'Naqd');
select public.hammasini_hisobla() \\g /dev/null
insert into public.ota_onalar (id, telegram_id, telefon, ism) values ('60000000-0000-0000-0000-000000000001', 6003, '998900000001', 'Ona');
insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat) values ('60000000-0000-0000-0000-000000000001', 801, 'tasdiqlangan');

select pg_temp.s('admin bosh', $$ (public.mini_soro({ADMIN}, 'bosh', '{{}}') ->> 'faol') $$);
select pg_temp.s('admin men', $$ (public.mini_soro({ADMIN}, 'men', '{{}}') -> 'foy' ->> 'rol') $$);
select pg_temp.s('ustoz guruhlar', $$ (select string_agg(g ->> 'guruh', ',') from jsonb_array_elements(public.mini_soro({USTOZ}, 'guruhlar', '{{}}') -> 'guruhlar') g) $$);
select pg_temp.s('ustoz to''lovlar (yo''q)', $$ public.mini_soro({USTOZ}, 'tolovlar', '{{}}')::text $$);
select pg_temp.s('parol (yo''q)', $$ public.mini_soro({ADMIN}, 'parolOzgartir', '{{}}')::text $$);
select pg_temp.s('ichki funksiya (yo''q)', $$ public.mini_soro({ADMIN}, 'ctx', '{{}}')::text $$);
select pg_temp.s('ota-ona xodim sahifasi (yo''q)', $$ public.mini_soro({ONA}, 'bosh', '{{}}')::text $$);
select pg_temp.s('admin to''lov qo''shdi', $$ (public.mini_soro({ADMIN}, 'tolovQosh', '{{"id": "M-801", "summa": 50000, "usul": "Naqd", "sana": "2026-11-30"}}') is not null)::text $$);
select pg_temp.s('kassir: to''lovlar / usullar', $$ (public.mini_soro({KASSA}, 'tolovlar', '{{}}') -> 'usullar')::text $$);
select pg_temp.s('kassir: o''quvchi qidirish', $$ (public.mini_soro({KASSA}, 'kassaOquvchilar', '{{}}') -> 'tal' -> 0 ->> 'ism') || ', qarz ' || (public.mini_soro({KASSA}, 'kassaOquvchilar', '{{}}') -> 'tal' -> 0 ->> 'qarz') $$);
select pg_temp.s('kassir: to''lov (o''tgan sana so''rasa ham bugun)', $$ (public.mini_soro({KASSA}, 'tolovQosh', '{{"id": "M-802", "summa": 10000, "usul": "Naqd", "sana": "2026-11-01"}}') ->> 'summa')
   || ' / sana ' || (select sana from public.tolovlar order by id desc limit 1) $$);
select pg_temp.s('kassir: Zarar (yo''q)', $$ public.mini_soro({KASSA}, 'tolovQosh', '{{"id": "M-802", "usul": "Zarar"}}')::text $$);
select pg_temp.s('kassir: bekor qilish (yo''q)', $$ public.mini_soro({KASSA}, 'tolovBekor', '{{"q": 1, "sabab": "sinov"}}')::text $$);
select pg_temp.s('kassir: guruhlar (bo''sh)', $$ jsonb_array_length(public.mini_soro({KASSA}, 'guruhlar', '{{}}') -> 'guruhlar') $$);
select pg_temp.s('kassir: o''quvchilar (bo''sh)', $$ jsonb_array_length(public.mini_soro({KASSA}, 'oquvchilar', '{{}}') -> 'tal') $$);
select pg_temp.s('kassir: hisobot (yo''q)', $$ public.mini_soro({KASSA}, 'statistika', '{{}}')::text $$);
select pg_temp.s('admin: menOqt / kassir men', $$ (public.mini_soro({ADMIN}, 'men', '{{}}') ->> 'menOqt') || ' / ' || (public.mini_soro({KASSA}, 'men', '{{}}') -> 'foy' ->> 'rol') $$);
select pg_temp.s('jurnalda kim', $$ (select x.ism from public.amallar_jurnali j join public.xodimlar x on x.id = j.xodim_id where j.jadval = 'tolovlar' order by j.id desc limit 1) $$);
select pg_temp.s('farzand', $$ (select string_agg(format('%s %s: kel %s/%s, vazifa %s, test %s%% (guruh %s%%, %s-o''rin), o''zl. %s, hisob %s, to''landi %s, qarz %s',
       f ->> 'fan', f ->> 'guruh', f ->> 'kel', f ->> 'otilgan', f ->> 'vazifa', f -> 'testlar' -> 0 ->> 'foiz', f -> 'testlar' -> 0 ->> 'guruhFoiz',
       f -> 'testlar' -> 0 ->> 'orin', f ->> 'ozlashtirish', f -> 'tolov' ->> 'hisob', f -> 'tolov' ->> 'tolandi', f -> 'tolov' ->> 'qarz'), '; ')
       from jsonb_array_elements(public.mini_farzand({ONA}, 801, null) -> 'fanlar') f) $$);
select pg_temp.s('begona farzand', $$ public.mini_farzand({ONA}, 802, null)::text $$);
select pg_temp.s('ro''yxatdan o''tmagan', $$ public.mini_farzand({BEGONA}, 801, null)::text $$);
select pg_temp.s('raqam mos → nomzod', $$ (public.mini_telefon({q(init(6005, "Ota"))}, {q(kontakt(6005, '+998 90 000 00 02'))}) -> 'nomzodlar' -> 0 ->> 'fish') $$);
select pg_temp.s('"Ha" → darhol ulandi', $$ (public.mini_farzand_tasdiq({q(init(6005, "Ota"))}, '[802]'::jsonb) -> 'farzandlar')::text $$);
select pg_temp.s('kutilgan so''rovlar / bildirishnoma', $$ jsonb_array_length(public.sorovlar_royxati() -> 'ota_ona') || ' / ' || (select sarlavha from public.bildirishnomalar order by id desc limit 1) $$);
select pg_temp.s('obuna', $$ public.mini_obuna({ONA}, 'qarz', false)::text $$);
select pg_temp.s('mini_men', $$ (public.mini_men({ONA}) -> 'farzandlar')::text $$);
select pg_temp.s('anon: mini_soro / oyni_yop / hisobla / ledger / sayt_bosh', $$
   has_function_privilege('anon', 'public.mini_soro(text,text,jsonb)', 'execute') || ' / ' || has_function_privilege('anon', 'public.oyni_yop(date,uuid)', 'execute')
   || ' / ' || has_function_privilege('anon', 'public.hisobla(int)', 'execute') || ' / ' || has_function_privilege('anon', 'public.ledger(uuid)', 'execute')
   || ' / ' || has_function_privilege('anon', 'public.sayt_bosh(jsonb)', 'execute') $$);
select pg_temp.s('authenticated: sayt_bosh / pin_tekshir / oyni_yop / oy_tahlil / sayt_ctx', $$
   has_function_privilege('authenticated', 'public.sayt_bosh(jsonb)', 'execute') || ' / ' || has_function_privilege('authenticated', 'public.pin_tekshir(text)', 'execute')
   || ' / ' || has_function_privilege('authenticated', 'public.oyni_yop(date,uuid)', 'execute') || ' / ' || has_function_privilege('authenticated', 'public.oy_tahlil(date,int[])', 'execute')
   || ' / ' || has_function_privilege('authenticated', 'public.sayt_ctx(jsonb)', 'execute') $$);
rollback;""")
