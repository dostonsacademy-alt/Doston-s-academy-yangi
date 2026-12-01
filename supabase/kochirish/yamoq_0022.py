#!/usr/bin/env python3
"""0022: KELAJAK_PUL_OYI dan boshlab reestr davomati faqat Kelajak edu'dan: jurnalda / reestr jadvalida belgilanmaydi,
   reestr hisoboti (ishlangan / prognoz / maksimal) Kelajak edu sonlaridan, bosh sahifada «Kelajak edu yangilanmagan» eslatmasi.
   python3 supabase/kochirish/yamoq_0022.py FUNKSIYALAR.sql > supabase/migrations/20261201000022_reestr_faqat_kelajak.sql"""
import re, sys
fn = {}
for q in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", open(sys.argv[1], encoding="utf-8").read()):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", q)
    if m: fn[m.group(1)] = q.strip()
def yamoq(nom, juftlar):
    t = fn[nom]
    for eski, yangi, *n in juftlar:
        k = t.count(eski)
        if k != (n[0] if n else 1): sys.exit(f"{nom}: «{eski[:70]}» {k} marta")
        t = t.replace(eski, yangi)
    return t + ";\n"
KPUL = "coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01')"
REESTR_EMAS = "not exists (select 1 from public.yozilishlar yy where yy.id = a.yozilish_id and yy.reestr)"
out = [
yamoq("oy_tahlil", [
    ("rN int := public.reestr_dars_soni(p_oy);", f"rN int := public.reestr_dars_soni(p_oy); kp boolean := p_oy >= {KPUL};"),
    ("  with dars as (\n",
     "  with km as (   -- Kelajak edu (KELAJAK_PUL_OYI dan): yozilish bo'yicha umumiy / kelgan / kelmagan / o'tilgan\n"
     "    select k.yozilish_id, max(k.umumiy) jami, least(sum(k.keldi), max(k.umumiy)) kel, sum(k.kelmadi) yoq, least(sum(k.otilgan), max(k.umumiy)) otilgan\n"
     "      from public.kelajak_moslik(p_oy) k where kp and k.yozilish_id is not null group by 1),\n  dars as (\n"),
    # reestr o'quvchi bo'lgan guruhda «belgilanmagan dars» — faqat oddiy o'quvchilar bo'yicha (reestr davomati Kelajak edu'dan)
    ("and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))), '{}') belgilanmagan",
     f"and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)\n"
     f"                                and (not kp or {REESTR_EMAS}))), '{{}}') belgilanmagan"),
    ("           count(*) filter (where not otdi and azo and sana >= b) kelgusi\n      from (select distinct on (yid, guruh_id, sana) * from rd) x group by yid, guruh_id),",
     "           count(*) filter (where not otdi and azo and sana >= b) kelgusi, rN n\n"
     "      from (select distinct on (yid, guruh_id, sana) * from rd) x where not kp or yid not in (select yozilish_id from km) group by yid, guruh_id\n"
     "    union all\n"
     "    select km.yozilish_id, (select a.guruh_id from public.azolik a where a.yozilish_id = km.yozilish_id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= p_oy)\n"
     "                             order by a.boshlanish desc, a.id desc limit 1),\n"
     "           km.jami, km.kel, least(km.yoq, km.jami - km.kel), greatest(km.jami - km.otilgan, 0), km.jami from km),"),
    ("coalesce(y.reestr_tarif, narx)::numeric / rN w,", "coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.n, 0) w,"),
    ("round(w * least(kel, rN)) ish, round(w * (least(kel + yoq + kelgusi, rN) - least(kel + kelgusi, rN))) yoqs,",
     "round(w * least(kel, n)) ish, round(w * (least(kel + yoq + kelgusi, n) - least(kel + kelgusi, n))) yoqs,"),
    ("round(w * least(kel + yoq + kelgusi, rN)) maks, round(w * least(kel + kelgusi * rate, rN)) prog from rs)",
     "round(w * least(kel + yoq + kelgusi, n)) maks, round(w * least(kel + kelgusi * rate, n)) prog from rs)"),
    ("'kel', least(kel, rN), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', rN,", "'kel', least(kel, n), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', n, 'kelajak', kp and yid in (select yozilish_id from km),"),
    ("jsonb_build_object('oy', public.oy_matn(p_oy), 'seriya', seriya,", "jsonb_build_object('oy', public.oy_matn(p_oy), 'kelajak', kp, 'seriya', case when kp then '[]'::jsonb else seriya end,"),
]),
yamoq("sayt_jurnal", [
    ("vz jsonb := coalesce(public.soz('VAZN'), '{\"davomat\":1,\"vazifa\":1,\"test\":1}'); r jsonb;",
     "vz jsonb := coalesce(public.soz('VAZN'), '{\"davomat\":1,\"vazifa\":1,\"test\":1}'); r jsonb; kp boolean;"),
    ("  ox := public.oy_oxiri(oy);\n", f"  ox := public.oy_oxiri(oy);\n  kp := oy >= {KPUL};   -- reestr davomati Kelajak edu'dan\n"),
    ("  with dars as (select d.*, public.dars_ochiq(d) ochiq,",
     "  with km as (select k.yozilish_id, least(sum(k.keldi), max(k.umumiy)) kel, max(k.umumiy) jami\n"
     "                from public.kelajak_moslik(oy) k where kp and k.yozilish_id is not null group by 1),\n"
     "       dars as (select d.*, public.dars_ochiq(d) ochiq,"),
    ("case when yz.reestr then (select count(*) filter (where keldi)::numeric",
     "case when yz.reestr and kp then (select km.kel::numeric / nullif(km.jami, 0) from km where km.yozilish_id = yz.id)\n"
     "                     when yz.reestr then (select count(*) filter (where keldi)::numeric"),
    ("'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))",
     "'K', case when kp and yz.reestr then coalesce((select jsonb_build_array(km.kel, km.jami) from km where km.yozilish_id = yz.id), '[null,null]'::jsonb) end,\n"
     "        'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))"),
    ("'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy),", "'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy), 'kelajak', kp,"),
]),
yamoq("sayt_belgila", [
    ("select id, holat, ketgan_sana into ychk from public.yozilishlar where kod = o ->> 'id';",
     "select id, holat, ketgan_sana, reestr into ychk from public.yozilishlar where kod = o ->> 'id';"),
    ("      if col % 2 = 0 then\n",
     f"      if col % 2 = 0 and ychk.reestr and d.sana >= {KPUL} then\n"
     "        perform public.xato('Reestr o''quvchi davomati Kelajak edu''dan olinadi — saytda belgilanmaydi');\n      end if;\n      if col % 2 = 0 then\n"),
]),
yamoq("sayt_reestrbelgila", [
    ("  if s > public.bugun() then perform public.xato('Kelgusi kunni belgilab bo''lmaydi'); end if;\n",
     "  if s > public.bugun() then perform public.xato('Kelgusi kunni belgilab bo''lmaydi'); end if;\n"
     f"  if s >= {KPUL} then perform public.xato('Bu oydan reestr davomati Kelajak edu''dan olinadi — saytda belgilanmaydi'); end if;\n"),
]),
yamoq("sayt_reestrjadval", [
    ("'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'qatorlar', q);",
     f"'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'kelajak', v_oy >= {KPUL}, 'qatorlar', q);"),
]),
yamoq("sayt_oyyopish", [
    ("and exists (select 1 from public.azolik a where a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))",
     f"and exists (select 1 from public.azolik a where a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)\n"
     f"                          and (m < {KPUL} or {REESTR_EMAS}))"),
    ("'narxsiz', (select count(*)",
     "'kelajakSinx', (select max(s.vaqt) from public.kelajak_sinx s where s.oy = m),\n      'narxsiz', (select count(*)"),
]),
yamoq("sayt_bosh", [
    ("    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',",
     "    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'kelajak',\n"
     "             'sarl', case when s.v is null then 'Kelajak edu hali yangilanmagan' else 'Kelajak edu ' || (public.bugun() - (s.v at time zone 'Asia/Tashkent')::date) || ' kundan beri yangilanmagan' end,\n"
     "             'matn', 'Reestr davomati va puli Kelajak edu''dan olinadi. Kompyuterda kelajak.uzedu.uz ga kiring — kengaytma o''zi yangilaydi.', 'havola', '#/kelajak'))\n"
     "           from (select max(vaqt) v from public.kelajak_sinx) s\n"
     "          where exists (select 1 from public.kelajak_kalit where faol) and (s.v is null or s.v < now() - interval '3 days')), '[]');\n"
     "    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',"),
]),
]
print("-- =====================================================================\n"
      "--  DOSTON ACADEMY — 22-qism: reestr davomati faqat Kelajak edu'dan (KELAJAK_PUL_OYI dan, 2026-12):\n"
      "--  jurnalda va reestr jadvalida belgilanmaydi (vazifa / test — saytda), reestr hisoboti Kelajak edu sonlaridan,\n"
      "--  «belgilanmagan dars» faqat oddiy o'quvchilar bo'yicha, «Kelajak edu yangilanmagan» eslatmasi.\n"
      "--  Yasalgan: supabase/kochirish/yamoq_0022.py\n"
      "-- =====================================================================\n\n" + "\n".join(out))
