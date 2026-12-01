#!/usr/bin/env python3
"""0016-migratsiyani yasaydi: bazadagi joriy funksiya matnlarini olib, aniq joylarini almashtiradi.
   python3 supabase/kochirish/yamoq_0016.py FUNKSIYALAR.sql > supabase/migrations/20261201000016_oy_yopish.sql
   FUNKSIYALAR.sql — pg_get_functiondef natijalari (bazadan yoki mahalliy sinov bazasidan).
   Har almashtirish matnda aynan bir marta uchrashi shart — aks holda xato (eski matn o'zgargan bo'ladi)."""
import re, sys

matn = open(sys.argv[1], encoding="utf-8").read()
fn = {}
for qism in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", matn):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", qism)
    if m:
        fn[m.group(1)] = qism.strip()


def yamoq(nom, juftlar):
    t = fn[nom]
    for eski, yangi, *soni in juftlar:
        n = t.count(eski)
        kerak = soni[0] if soni else 1
        if n != kerak:
            sys.exit(f"{nom}: «{eski[:70]}…» {n} marta uchradi, {kerak} kerak edi")
        t = t.replace(eski, yangi)
    return t + ";\n"


chiqish = []

# ---------------------------------------------------------------- hisobla
chiqish.append(yamoq("hisobla", [
    # reestr: oyda N ta dars hisobga olinadi (N = REESTR_DARS_SONI, odatda 13)
    ("yU numeric := public.soz_son('ULUSH_YAXLITLASH', 1000);",
     "yU numeric := public.soz_son('ULUSH_YAXLITLASH', 1000);\n  rN int := greatest(public.soz_son('REESTR_DARS_SONI', 13)::int, 1);"),
    # ketgan oyi — faqat qaytib kelmagan bo'lsa (ketdi → keyin yana a'zo bo'lsa, oy darslar soniga mutanosib)
    ("select tugash d from public.azolik where yozilish_id = p_y and sabab = 'ketdi' and tugash is not null",
     "select a.tugash d from public.azolik a where a.yozilish_id = p_y and a.sabab = 'ketdi' and a.tugash is not null\n"
     "       and not exists (select 1 from public.azolik a2 where a2.yozilish_id = p_y and a2.id <> a.id and a2.boshlanish >= a.tugash)"),
    ("          if jami > 0 and rnarx > 0 then",
     "          jami := least(jami, rN); kel := least(kel, jami);\n          if jami > 0 and rnarx > 0 then"),
    # to'liq qatnashgan oy — tarifning o'zi (yaxlitlanmaydi)
    ("v_summa := public.yaxlit(rnarx::numeric * kel / jami, yR);",
     "v_summa := case when kel >= jami then rnarx else public.yaxlit(rnarx::numeric * kel / jami, yR) end;"),
    # yopilgan oyga yangi qator (oyda yo'q edi) — darhol yopilgan bo'lib yoziladi
    ("dav_kel, dav_jami, ota_ona_qismi)", "dav_kel, dav_jami, ota_ona_qismi, yopilgan)"),
    ("case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end);",
     "case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end,\n"
     "            exists (select 1 from public.oy_yopish oyy where oyy.oy = m));"),
    # zarar har safar noldan hisoblanadi (yopilgan oylarda ham) — aks holda har qayta hisoblashda ustma-ust qo'shilardi
    ("update public.oylik_hisob set zarar = 0, eski_zarar = 0 where yozilish_id = p_y and not yopilgan;",
     "update public.oylik_hisob set zarar = 0, eski_zarar = 0 where yozilish_id = p_y;"),
]))

# ---------------------------------------------------------------- oy_tahlil (reestr: ishlangan / prognoz / maksimal)
chiqish.append(yamoq("oy_tahlil", [
    ("narx bigint; res jsonb; seriya jsonb;",
     "narx bigint; res jsonb; seriya jsonb; rN int := greatest(public.soz_son('REESTR_DARS_SONI', 13)::int, 1);"),
    ("coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.jami, 0) w,",
     "coalesce(y.reestr_tarif, narx)::numeric / nullif(least(rt.jami, rN), 0) w,"),
    ("round(w * kel) ish, round(w * yoq) yoqs, round(w * (kel + yoq + kelgusi)) maks, round(w * kel + w * kelgusi * rate) prog",
     "round(w * least(kel, rN)) ish, round(w * (least(kel + yoq + kelgusi, rN) - least(kel + kelgusi, rN))) yoqs,\n"
     "         round(w * least(kel + yoq + kelgusi, rN)) maks, round(w * least(kel + kelgusi * rate, rN)) prog"),
    ("'kel', kel, 'yoq', yoq, 'kelgusi', kelgusi, 'jami', jami,",
     "'kel', least(kel, rN), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', least(jami, rN), 'darslar', jami,"),
    ("tn::numeric / jami", "tn::numeric / least(jami, rN)", 3),
]))

# ---------------------------------------------------------------- kunlik_ish: oy endi o'zi yopilmaydi
chiqish.append(yamoq("kunlik_ish", [
    ("  for m in select distinct oy from public.oylik_hisob where oy < public.joriy_oy() and not yopilgan order by oy loop\n"
     "    n := n + public.oyni_yop(m);\n  end loop;\n",
     "  -- oy avtomatik yopilmaydi: admin «Oyni yopish» sahifasida tasdiqlaydi\n"),
]))

# ---------------------------------------------------------------- sayt_bosh: tanlangan oy + yopilmagan oylar ogohlantirishi
chiqish.append(yamoq("sayt_bosh", [
    ("v_oy date := public.joriy_oy();",
     "v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());"),
    ("    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',",
     "    diq := coalesce((select jsonb_agg(jsonb_build_object('tur', 'oy', 'sarl', public.oy_nomi(m::date) || ' oyi hali yopilmagan',\n"
     "             'matn', 'Oy yopilsa — shu oy davomati, testlari, narxlari va guruh o''zgarishlari muzlatiladi, summalar boshqa o''zgarmaydi '\n"
     "                     || '(kech kelgan to''lovlar baribir shu oy qarziga tushadi). Avval tekshiring, keyin yoping.',\n"
     "             'havola', '#/oyyopish?oy=' || public.oy_matn(m::date)) order by m)\n"
     "           from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') m\n"
     "          where not exists (select 1 from public.oy_yopish y where y.oy = m::date)), '[]') || diq;\n"
     "    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',"),
    ("'oqtHisob', public.ledger((c ->> 'oqt')::uuid) -> -1,",
     "'oqtHisob', (select l from jsonb_array_elements(public.ledger((c ->> 'oqt')::uuid)) l where l ->> 'oy' = public.oy_matn(v_oy)),"),
    ("'oy', public.oy_matn(v_oy), 'bugun', b,", "'oy', public.oy_matn(v_oy), 'yopiq', public.oy_yopiqmi(v_oy), 'bugun', b,"),
]))

# ---------------------------------------------------------------- sayt_jurnal: oy yopilganmi
chiqish.append(yamoq("sayt_jurnal", [
    ("'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy),",
     "'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy),"),
]))

# ---------------------------------------------------------------- sayt_men: yopilgan oylar ro'yxati
chiqish.append(yamoq("sayt_men", [
    ("'pinDaqiqa',", "'yopiq', (select coalesce(jsonb_agg(public.oy_matn(oy) order by oy), '[]') from public.oy_yopish),\n    'pinDaqiqa',"),
]))

bosh = open(__file__.replace("yamoq_0016.py", "0016_bosh.sql"), encoding="utf-8").read()
oxir = open(__file__.replace("yamoq_0016.py", "0016_oxir.sql"), encoding="utf-8").read()
print(bosh + "\n-- ================================================================ Yangilangan funksiyalar\n\n" + "\n".join(chiqish) + "\n" + oxir)
