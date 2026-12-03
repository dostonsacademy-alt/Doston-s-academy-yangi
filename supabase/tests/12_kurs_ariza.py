#!/usr/bin/env python3
"""Sinov: bot orqali kursga yozilish — ota-ona ariza yuboradi, admin xat bilan qabul / rad qiladi.
Ma'lumotlar to'qima (haqiqiy o'quvchilar emas)."""
import hmac, hashlib, json, time, urllib.parse
TOKEN = "123456:SINOV-TOKEN"


def imzo(maydon):
    chek = "\n".join(f"{k}={maydon[k]}" for k in sorted(maydon))
    kalit = hmac.new(b"WebAppData", TOKEN.encode(), hashlib.sha256).digest()
    maydon = dict(maydon, hash=hmac.new(kalit, chek.encode(), hashlib.sha256).hexdigest())
    return urllib.parse.urlencode(maydon, quote_via=urllib.parse.quote)


def init(uid, ism):
    return imzo({"auth_date": str(int(time.time()) - 10), "user": json.dumps({"id": uid, "first_name": ism}, separators=(",", ":"))})


q = lambda s: "'" + s.replace("'", "''") + "'"
ONA, OTA, YANGI = q(init(6201, "Ona")), q(init(6202, "Ota")), q(init(6203, "Yangi"))
print(f"""\\set ON_ERROR_STOP 0
\\pset tuples_only on
begin;
create function pg_temp.x(ifoda text) returns text language plpgsql as $f$
begin execute 'select (' || ifoda || ')::text'; return 'xato yo''q';
exception when others then return sqlerrm; end $f$;
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql as $$
  select jsonb_build_object('admin', true, 'rol', 'superadmin', 'xodim', '76000000-0000-0000-0000-000000000001') $$;
select set_config('app.bugun', '2026-12-03', true) \\g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into vault.decrypted_secrets values ('telegram_bot_token', '{TOKEN}');
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M'), (2, 'Ingliz tili', 'I');
insert into public.sozlamalar (kalit, qiymat) values ('KURS_NARX', '{{"1": 200000, "2": 250000}}') on conflict (kalit) do update set qiymat = excluded.qiymat;
insert into public.xodimlar (id, login, ism, rol, telegram_id) values ('76000000-0000-0000-0000-000000000001', 'admin12', 'Admin', 'superadmin', 6200);
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari, dars_vaqti) values (1, 1, 1, 'GM', '{{2,4,6}}', '15:00'), (2, 1, 2, 'GI', '{{1,3,5}}', '16:00');
insert into public.tg_foydalanuvchilar (telegram_id, ism, telefon) values (6201, 'Ona', '998907770001'), (6202, 'Ota', '998907770002'), (6203, 'Yangi', null);

-- Sozlamalar: kurs narxi
select case when (public.sayt_sozlamalar() -> 'soz' ->> 'KURS_NARX_2') = '250000' then 'PASS' else 'FAIL' end || '  sozlamalarda kurs narxi';
select public.sayt_sozsaqla('{{"soz": {{"KURS_NARX_1": "220000"}}}}') \\g /dev/null
select case when (public.soz('KURS_NARX') ->> '1') = '220000' and (public.soz('KURS_NARX') ->> '2') = '250000' then 'PASS' else 'FAIL' end || '  kurs narxi saqlandi (boshqasi o''zgarmadi)';
select case when pg_temp.x($$public.sayt_sozsaqla('{{"soz": {{"KURS_NARX_1": "abc"}}}}')$$) like 'Kurs narxi%' then 'PASS' else 'FAIL' end || '  noto''g''ri narx rad etildi';

-- Mini App: kurslar ro'yxati va ariza
select case when (select x ->> 'narx' from jsonb_array_elements(public.mini_men({ONA}) -> 'kurslar') x where x ->> 'id' = '1') = '220000' then 'PASS' else 'FAIL' end || '  botda kurs narxi';
select case when pg_temp.x($$public.mini_kurs_ariza({YANGI}, 'Aliyev Vali', 1)$$) like 'Avval telefon%' then 'PASS' else 'FAIL' end || '  raqamsiz ariza yo''q';
select case when pg_temp.x($$public.mini_kurs_ariza({ONA}, 'Vali', 1)$$) like '%to''liq yozing%' then 'PASS' else 'FAIL' end || '  FISH to''liq bo''lsin';
select case when pg_temp.x($$public.mini_kurs_ariza({ONA}, 'Aliyev Vali', 1, 1990)$$) like 'Tug''ilgan yili%' then 'PASS' else 'FAIL' end || '  tug''ilgan yil tekshiriladi';
select public.mini_kurs_ariza({ONA}, 'Aliyev  Vali', 1, 2015, true, 'Kechki guruh') \\g /dev/null
select case when (select count(*) from public.kurs_ariza where fish = 'Aliyev Vali' and reestr and tugilgan_yil = 2015) = 1 then 'PASS' else 'FAIL' end || '  ariza saqlandi';
select case when pg_temp.x($$public.mini_kurs_ariza({ONA}, 'Aliyev Vali', 1)$$) like '%allaqachon%' then 'PASS' else 'FAIL' end || '  takror ariza yo''q';
select case when (public.mini_men({ONA}) ->> 'kutilmoqda') = '1' and (public.mini_men({ONA}) -> 'kursAriza' -> 0 ->> 'holat') = 'kutilmoqda' then 'PASS' else 'FAIL' end || '  botda «javob kutilmoqda»';
select case when exists (select 1 from public.bildirishnomalar where turi = 'kurs_ariza' and matn like 'Aliyev Vali (2015) — Matematika · reestrda%') then 'PASS' else 'FAIL' end || '  adminga bildirishnoma';
select public.mini_kurs_ariza({OTA}, 'Karimova Laylo', 2) \\g /dev/null
select case when jsonb_array_length(public.sorovlar_royxati() -> 'kurs') = 2 and (public.sayt_men() ->> 'sorovSoni')::int = 2 then 'PASS' else 'FAIL' end || '  So''rovlarda 2 ta ariza';

-- Admin: qabul
select case when pg_temp.x($$public.sayt_kurshal(jsonb_build_object('id', (select id from public.kurs_ariza where fish = 'Aliyev Vali'), 'ha', true, 'guruh', 1))$$) like '%xat yozing%' then 'PASS' else 'FAIL' end || '  xatsiz hal qilinmaydi';
select case when pg_temp.x($$public.sayt_kurshal(jsonb_build_object('id', (select id from public.kurs_ariza where fish = 'Aliyev Vali'), 'ha', true, 'guruh', 1, 'reestr', true, 'xat', 'Xush kelibsiz'))$$) like '%JSHSHIR%' then 'PASS' else 'FAIL' end || '  reestr — JSHSHIR so''raladi';
select public.sayt_kurshal(jsonb_build_object('id', (select id from public.kurs_ariza where fish = 'Aliyev Vali'), 'ha', true, 'guruh', 1, 'reestr', false, 'narx', '220000',
                                              'xat', 'Xush kelibsiz! Seshanba soat 15:00 da kutamiz.')) ->> 'kod';
select case when (select o.ota_ona_tel from public.kurs_ariza k join public.yozilishlar y on y.id = k.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
                   where k.fish = 'Aliyev Vali' and k.holat = 'qabul') = '998907770001'
             and (select n.narx from public.kurs_ariza k join public.narxlar n on n.yozilish_id = k.yozilish_id where k.fish = 'Aliyev Vali') = 220000 then 'PASS' else 'FAIL' end
       || '  o''quvchi yaratildi: ota-ona raqami va narx bilan';
select case when (select x ->> 'holat' from jsonb_array_elements(public.mini_men({ONA}) -> 'farzandlar') x) = 'tasdiqlangan' then 'PASS' else 'FAIL' end || '  ota-ona farzandiga ulandi';
select case when exists (select 1 from public.xabar_navbat where chat_id = 6201 and matn like '✅ Arizangiz qabul qilindi%Aliyev Vali%GM%Xush kelibsiz!%') then 'PASS' else 'FAIL' end || '  qabul xati Telegram''ga';
select case when pg_temp.x($$public.sayt_kurshal(jsonb_build_object('id', (select id from public.kurs_ariza where fish = 'Aliyev Vali'), 'ha', false, 'xat', 'x'))$$) like '%allaqachon%' then 'PASS' else 'FAIL' end || '  bir martalik javob';
select case when public.ota_ona_tekshir() = 0 then 'PASS' else 'FAIL' end || '  ariza bilan ulangan ota-ona kunlik tekshiruvda qoladi';

-- Admin: rad
select public.sayt_kurshal(jsonb_build_object('id', (select id from public.kurs_ariza where fish = 'Karimova Laylo'), 'ha', false, 'xat', 'Hozir joy yo''q, yanvarda xabar beramiz')) \\g /dev/null
select case when (select holat || ':' || javob from public.kurs_ariza where fish = 'Karimova Laylo') = 'rad:Hozir joy yo''q, yanvarda xabar beramiz'
             and exists (select 1 from public.xabar_navbat where chat_id = 6202 and matn like 'ℹ️ Arizangiz bo''yicha javob%Ingliz tili%yanvarda%') then 'PASS' else 'FAIL' end || '  rad xati Telegram''ga';
select case when (public.sayt_men() ->> 'sorovSoni') = '0' then 'PASS' else 'FAIL' end || '  So''rovlar soni 0';
rollback;
""")
