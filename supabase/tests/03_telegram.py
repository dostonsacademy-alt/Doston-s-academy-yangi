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
insert into auth.users (id, email, encrypted_password) values ('00000000-0000-0000-0000-0000000000aa', 'admin@doston.local', extensions.crypt('admin123', extensions.gen_salt('bf')));
insert into public.xodimlar (id, auth_id, login, ism, rol, telefon) values
  ('40000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000aa', 'admin', 'Admin', 'superadmin', null),
  ('40000000-0000-0000-0000-000000000002', null, 'ustoz', 'Ustoz Bir', 'oqituvchi', '+998 90 111 22 33');
insert into public.oquvchilar (id, fish, ota_ona_tel) values (901, 'Karimov Akmal', '901234567'), (902, 'Karimova Dilnoza', '998901234567'), (903, 'Boshqa Bola', '991112233');

select pg_temp.s('imzo to''g''ri', $$ (public.mini_men({q(init(ONA, 'Ona'))}) ->> 'telefon_kerak') $$);
select pg_temp.s('soxta imzo', $$ public.mini_men({q(init(ONA, 'Ona').replace('Ona', 'Ota'))})::text $$);
select pg_temp.s('eskirgan', $$ public.mini_men({q(init(ONA, 'Ona', eski=True))})::text $$);
select pg_temp.s('begona raqam', $$ public.mini_telefon({q(init(ONA, 'Ona'))}, {q(kontakt(BEGONA, '+998901234567'))})::text $$);
select 'ota-ona telefoni: topildi ' || (public.mini_telefon({q(init(ONA, 'Ona'))}, {q(kontakt(ONA, '+998 90 123 45 67'))}) ->> 'topildi');
select pg_temp.s('farzandlar (kutilmoqda)', $$ (public.mini_men({q(init(ONA, 'Ona'))}) -> 'farzandlar')::text $$);
select 'ustoz telefoni: topildi ' || (public.mini_telefon({q(init(USTOZ, 'Ustoz'))}, {q(kontakt(USTOZ, '998901112233'))}) ->> 'topildi');
select pg_temp.s('bildirishnomalar', $$ (select count(*) from public.bildirishnomalar)::text || ', superadminga navbat: ' || (select count(*) from public.xabar_navbat) $$);
select pg_temp.s('admin noto''g''ri parol', $$ public.mini_xodim_kirish({q(init(ADMIN, 'Admin'))}, 'admin', 'xato')::text $$);
select 'admin login: rol ' || (public.mini_xodim_kirish({q(init(ADMIN, 'Admin'))}, 'admin', 'admin123') -> 'xodim' ->> 'rol');
select pg_temp.s('so''rovlar', $$ public.mini_sorovlar({q(init(ADMIN, 'Admin'))})::text $$);
select pg_temp.s('ota-ona rad etmoqchi bo''lsa (begona)', $$ public.mini_sorov_hal({q(init(ONA, 'Ona'))}, 'ota_ona', 1, true)::text $$);
select pg_temp.s('tasdiq 1-farzand', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'ota_ona', (select min(id) from public.ota_ona_farzand), true) -> 'ota_ona') || ' ta qoldi' $$);
select pg_temp.s('rad 2-farzand', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'ota_ona', (select max(id) from public.ota_ona_farzand), false) -> 'ota_ona') || ' ta qoldi' $$);
select pg_temp.s('ustoz tasdiq', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'xodim', (select min(id) from public.xodim_ulanish), true) -> 'xodim') || ' ta qoldi' $$);
select pg_temp.s('ota-ona endi', $$ (public.mini_men({q(init(ONA, 'Ona'))}) -> 'farzandlar')::text $$);
select pg_temp.s('ustoz endi', $$ (public.mini_men({q(init(USTOZ, 'Ustoz'))}) -> 'xodim')::text $$);
select 'topilmagan ota-ona yozdi: ' || (public.mini_telefon({q(init(BEGONA, 'Begona'))}, {q(kontakt(BEGONA, '+998 93 000 00 00'))}) ->> 'topildi')
       || ', so''rov: ' || (public.mini_farzand_yoz({q(init(BEGONA, 'Begona'))}, 'Boshqa Bola, 5-sinf') ->> 'kutilmoqda');
select pg_temp.s('matn so''rovini bog''lash', $$ jsonb_array_length(public.mini_sorov_hal({q(init(ADMIN, 'Admin'))}, 'matn', (select min(id) from public.ota_ona_matn_sorov), true, 903) -> 'matn') || ' ta qoldi' $$);
select pg_temp.s('navbat', $$ (select count(*) from public.xabar_navbat)::text || ' ta xabar; yuborildi: ' || public.navbat_yubor() $$);
select pg_temp.s('anon to''g''ridan-to''g''ri', $$ has_function_privilege('anon', 'public.tg_imzo(text,int)', 'execute')::text || ' / mini_men: ' || has_function_privilege('anon', 'public.mini_men(text)', 'execute')::text $$);
rollback;""")
