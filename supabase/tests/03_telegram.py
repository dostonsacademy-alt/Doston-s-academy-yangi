#!/usr/bin/env python3
"""Sinov: Telegram Mini App — imzo, ro'yxatdan o'tish, tasdiqlash. Telegram imzosi bu yerda Python'da
(rasmiy algoritm bo'yicha, bazadan mustaqil) yasaladi va SQL sinov chiqariladi."""
import hmac, hashlib, json, time, urllib.parse
TOKEN = "123456:SINOV-TOKEN"
def imzo(maydon):
    maydon = {k: v for k, v in maydon.items()}
    chek = "\n".join(f"{k}={maydon[k]}" for k in sorted(maydon))
    kalit = hmac.new(b"WebAppData", TOKEN.encode(), hashlib.sha256).digest()
    maydon["hash"] = hmac.new(kalit, chek.encode(), hashlib.sha256).hexdigest()
    return urllib.parse.urlencode(maydon, quote_via=urllib.parse.quote)
def init(uid, ism, eski=False):
    return imzo({"auth_date": str(int(time.time()) - (200000 if eski else 10)), "query_id": "AAH",
                 "user": json.dumps({"id": uid, "first_name": ism, "language_code": "uz"}, separators=(",", ":"), ensure_ascii=False)})
def kontakt(uid, tel):
    return imzo({"auth_date": str(int(time.time())), "contact": json.dumps({"user_id": uid, "phone_number": tel, "first_name": "X"}, separators=(",", ":"))})
q = lambda s: "'" + s.replace("'", "''") + "'"
ONA, USTOZ, ADMIN, BEGONA = 5001, 5002, 5003, 5004
print(f"""\\set ON_ERROR_STOP 0
\\pset tuples_only on
begin;
create function pg_temp.s(izoh text, ifoda text) returns text language plpgsql as $f$
declare r text; begin execute 'select (' || ifoda || ')::text' into r; return izoh || ': ' || coalesce(r, 'null');
exception when others then return izoh || ': XATO — ' || sqlerrm; end $f$;
insert into vault.decrypted_secrets values ('telegram_bot_token', '{TOKEN}');
update public.sozlamalar set qiymat = 'false' where kalit = 'OTA_ONA_AVTO_TASDIQ';   -- admin tasdiqlaydigan yo'l
insert into auth.users (id, email, encrypted_password) values
  ('00000000-0000-0000-0000-0000000000aa', 'admin@doston.local', extensions.crypt('admin123', extensions.gen_salt('bf'))),
  ('00000000-0000-0000-0000-0000000000bb', 'ustoz@doston.local', extensions.crypt('ustoz123', extensions.gen_salt('bf')));
insert into public.xodimlar (id, auth_id, login, ism, rol, telefon) values
  ('40000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000aa', 'admin', 'Admin', 'superadmin', '+998 97 000 00 01'),
  ('40000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000bb', 'ustoz', 'Ustoz Bir', 'oqituvchi', '+998 90 111 22 33');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.oquvchilar (id, fish, ota_ona_tel) values (901, 'Karimov Akmal', '901234567'), (902, 'Karimova Dilnoza', '998901234567'), (903, 'Boshqa Bola', '991112233');
insert into public.yozilishlar (oquvchi_id, fan_id, kod, qoshilgan) values (901, 1, 'M-901', '2026-11-01'), (902, 1, 'M-902', '2026-11-01'), (903, 1, 'M-903', '2026-11-01');

select pg_temp.s('imzo to''g''ri', $$ (public.mini_men({q(init(ONA, 'Ona'))}) ->> 'telefon_kerak') $$);
select pg_temp.s('soxta imzo', $$ public.mini_men({q(init(ONA, 'Ona').replace('Ona', 'Ota'))})::text $$);
select pg_temp.s('eskirgan', $$ public.mini_men({q(init(ONA, 'Ona', eski=True))})::text $$);
select pg_temp.s('begona raqam', $$ public.mini_telefon({q(init(ONA, 'Ona'))}, {q(kontakt(BEGONA, '+998901234567'))})::text $$);
select pg_temp.s('ota-ona raqami → nomzodlar', $$ (public.mini_telefon({q(init(ONA, 'Ona'))}, {q(kontakt(ONA, '+998 90 123 45 67'))}) -> 'nomzodlar')::text $$);
select pg_temp.s('hali hech kim ulanmagan', $$ (select count(*) from public.ota_ona_farzand)::text || ' bog''lanish, ' || (select count(*) from public.bildirishnomalar) || ' bildirishnoma' $$);
select pg_temp.s('ota-ona: faqat Akmalni tanladi', $$ (public.mini_farzand_tasdiq({q(init(ONA, 'Ona'))}, '[901]'::jsonb) -> 'farzandlar')::text $$);
select pg_temp.s('Dilnoza qayta so''ralmaydi', $$ (public.mini_men({q(init(ONA, 'Ona'))}) -> 'nomzodlar')::text $$);
select pg_temp.s('ustoz raqami → xodim nomzodi', $$ (public.mini_telefon({q(init(USTOZ, 'Ustoz'))}, {q(kontakt(USTOZ, '998901112233'))}) -> 'xodimNomzod')::text $$);
select pg_temp.s('ustoz noto''g''ri parol', $$ public.mini_xodim_tasdiq({q(init(USTOZ, 'Ustoz'))}, 'xato')::text $$);
select pg_temp.s('ustoz to''g''ri parol', $$ (public.mini_xodim_tasdiq({q(init(USTOZ, 'Ustoz'))}, 'ustoz123') -> 'xodim')::text $$);
select pg_temp.s('ota-ona xodim parolini sinasa', $$ public.mini_xodim_tasdiq({q(init(ONA, 'Ona'))}, 'ustoz123')::text $$);
select pg_temp.s('admin raqam + parol', $$ (public.mini_telefon({q(init(ADMIN, 'Admin'))}, {q(kontakt(ADMIN, '+998970000001'))}) ->> 'xodimNomzod') || ' → '
   || (public.mini_xodim_tasdiq({q(init(ADMIN, 'Admin'))}, 'admin123') -> 'xodim' ->> 'rol') $$);
select pg_temp.s('so''rovlar (Akmal kutilmoqda)', $$ (select string_agg(x ->> 'fish', ',') from jsonb_array_elements(public.mini_sorovlar({q(init(ADMIN, 'Admin'))}) -> 'ota_ona') x) $$);
select pg_temp.s('ota-ona rad etmoqchi bo''lsa (begona)', $$ public.mini_sorov_hal({q(init(ONA, 'Ona'))}, 'ota_ona', 1, true)::text $$);
select pg_temp.s('tasdiq Akmal', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'ota_ona', (select id from public.ota_ona_farzand where oquvchi_id = 901), true) -> 'ota_ona') || ' ta qoldi' $$);
select pg_temp.s('ota-ona endi', $$ (public.mini_men({q(init(ONA, 'Ona'))}) -> 'farzandlar')::text $$);
update public.sozlamalar set qiymat = 'true' where kalit = 'OTA_ONA_AVTO_TASDIQ';
select pg_temp.s('avto: Boshqa Bola', $$ (public.mini_telefon({q(init(5005, 'Ota2'))}, {q(kontakt(5005, '+998 99 111 22 33'))}) -> 'nomzodlar' -> 0 ->> 'fish') $$);
select pg_temp.s('avto: "Ha"', $$ (public.mini_farzand_tasdiq({q(init(5005, 'Ota2'))}, '[903]'::jsonb) -> 'farzandlar')::text $$);
select pg_temp.s('topilmagan ota-ona', $$ jsonb_array_length(public.mini_telefon({q(init(BEGONA, 'Begona'))}, {q(kontakt(BEGONA, '+998 93 000 00 00'))}) -> 'nomzodlar')
   || ' nomzod, so''rov: ' || (public.mini_farzand_yoz({q(init(BEGONA, 'Begona'))}, 'Boshqa Bola, 5-sinf') ->> 'kutilmoqda') $$);
select pg_temp.s('matn so''rovini bog''lash', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'matn', (select min(id) from public.ota_ona_matn_sorov), true, 903) -> 'matn') || ' ta qoldi' $$);
select pg_temp.s('navbat', $$ (select count(*) from public.xabar_navbat)::text || ' ta xabar; yuborildi: ' || public.navbat_yubor() $$);
select pg_temp.s('anon to''g''ridan-to''g''ri', $$ has_function_privilege('anon', 'public.tg_imzo(text,int)', 'execute')::text || ' / mini_men: ' || has_function_privilege('anon', 'public.mini_men(text)', 'execute')::text $$);
rollback;""")
