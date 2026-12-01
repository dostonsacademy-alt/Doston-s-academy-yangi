#!/usr/bin/env python3
"""0019: reestr o'quvchilar uchun JSHSHIR (Kelajak edu bilan shu orqali moslanadi — ismlar mos kelmasligi mumkin).
   python3 supabase/kochirish/yamoq_0019.py FUNKSIYALAR.sql > supabase/migrations/20261201000019_jshshir.sql"""
import re, sys
fn = {}
for q in re.split(r"(?=CREATE OR REPLACE FUNCTION public\.)", open(sys.argv[1], encoding="utf-8").read()):
    m = re.match(r"CREATE OR REPLACE FUNCTION public\.(\w+)\(", q)
    if m: fn[m.group(1)] = q.strip()
def yamoq(nom, juftlar):
    t = fn[nom]
    for eski, yangi, *n in juftlar:
        k = t.count(eski)
        if k != (n[0] if n else 1): sys.exit(f"{nom}: «{eski[:60]}» {k} marta")
        t = t.replace(eski, yangi)
    return t + ";\n"
BOSH = """-- =====================================================================
--  DOSTON ACADEMY — 19-qism: reestr o'quvchilar JSHSHIR (Kelajak edu bilan moslash shu orqali)
-- =====================================================================
create index if not exists reestr_malumot_jshshir on public.reestr_malumot (jshshir);

-- JSHSHIR yozish: berilsa — tekshiriladi va saqlanadi; reestr o'quvchida umuman yo'q bo'lsa — xato
create or replace function public.jshshir_yoz(p_oquvchi int, p_jsh text, p_reestr boolean) returns void
language plpgsql security definer set search_path = public as $$
declare j text := nullif(regexp_replace(coalesce(p_jsh, ''), '\\D', '', 'g'), ''); boshqa text;
begin
  if j is not null then
    if length(j) <> 14 then perform public.xato_kod('JSHSHIR 14 ta raqamdan iborat bo''lishi kerak', 'JSHSHIR'); end if;
    select string_agg(o.fish, ', ') into boshqa from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id
     where r.jshshir = j and r.oquvchi_id <> p_oquvchi;
    if boshqa is not null then perform public.xato_kod('Bu JSHSHIR boshqa o''quvchida yozilgan: ' || boshqa || '. Bitta bola bo''lsa — adminga ayting (birlashtirish kerak).', 'JSHSHIR'); end if;
    insert into public.reestr_malumot (oquvchi_id, jshshir) values (p_oquvchi, j)
    on conflict (oquvchi_id) do update set jshshir = excluded.jshshir;
  elsif p_reestr and not exists (select 1 from public.reestr_malumot where oquvchi_id = p_oquvchi and jshshir is not null) then
    perform public.xato_kod('Reestr o''quvchi uchun JSHSHIR (14 ta raqam) yozing — Kelajak edu davomati shu orqali topiladi', 'JSHSHIR');
  end if;
end $$;
revoke execute on function public.jshshir_yoz(int, text, boolean) from public, anon, authenticated;
"""
out = [yamoq("sayt_oquvchisaqla", [
    ("    return jsonb_build_object('id', v_kod, 'yangi', true,",
     "    perform public.jshshir_yoz(oid, p ->> 'jshshir', y.reestr);\n    return jsonb_build_object('id', v_kod, 'yangi', true,"),
    ("  return jsonb_build_object('id', y.kod, 'yangi', false,",
     "  perform public.jshshir_yoz(y.oquvchi_id, p ->> 'jshshir', coalesce((p ->> 'reestr')::boolean, false));\n  return jsonb_build_object('id', y.kod, 'yangi', false,"),
]), yamoq("talaba_json", [
    ("'narx0', coalesce(", "'jshshir', coalesce((select r.jshshir from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id), ''),\n           'narx0', coalesce("),
]), yamoq("sayt_bosh", [
    ("    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',",
     "    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'jshshir', 'sarl', count(*) || ' ta reestr o''quvchining JSHSHIR yozilmagan',\n"
     "             'matn', 'Kelajak edu davomati JSHSHIR orqali topiladi: ' || string_agg(t.ism, ', '), 'havola', '#/oquvchilar?f=jshshirsiz'))\n"
     "           from public.talaba_v t where t.reestr and not t.ketgan\n"
     "            and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null) having count(*) > 0), '[]');\n"
     "    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh',"),
])]
print(BOSH + "\n" + "\n".join(out))
