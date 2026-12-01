#!/usr/bin/env python3
"""Zaxira faylidan (doston-zaxira-....json.gz) bazani tiklash uchun SQL yasaydi.

   python3 supabase/zaxira_tikla.py doston-zaxira-2026-12-06_22-00.json.gz > tikla.sql
   python3 supabase/zaxira_tikla.py FAYL --jadval tolovlar,tolov_taqsimot > tikla.sql   # faqat shu jadvallar

Keyin SQL ni bazada bajarish: Supabase → SQL Editor (yoki: python3 supabase/sql_yubor.py tikla.sql).
DIQQAT: tanlangan jadvallardagi hozirgi ma'lumotlar O'CHIRILADI va fayldagisi yoziladi (bitta tranzaksiya —
xato bo'lsa hech narsa o'zgarmaydi). Avval hozirgi holatdan ham zaxira oling (Sozlamalar → Zaxira nusxa).
Kirish loginlari/parollar (Supabase Auth) bu faylda yo'q — ular Supabase'da alohida saqlanadi."""
import gzip, json, sys

args = sys.argv[1:]
if not args or args[0] in ("-h", "--help"):
    print(__doc__); sys.exit(0)
fayl = args[0]
faqat = None
if "--jadval" in args:
    faqat = [x.strip() for x in args[args.index("--jadval") + 1].split(",") if x.strip()]

ochuvchi = gzip.open if fayl.endswith(".gz") else open
with ochuvchi(fayl, "rt", encoding="utf-8") as f:
    z = json.load(f)
if z.get("dastur") != "Doston Academy" or "jadvallar" not in z:
    sys.exit("Bu Doston Academy zaxira fayli emas")
jad = z["jadvallar"]
if faqat:
    yoq = [t for t in faqat if t not in jad]
    if yoq: sys.exit("Faylda yo'q jadval(lar): " + ", ".join(yoq))
    jad = {t: jad[t] for t in faqat}

matn = json.dumps(jad, ensure_ascii=False, separators=(",", ":"))
teg = "zx"
while f"${teg}$" in matn: teg += "x"
sys.stderr.write(f"Zaxira vaqti: {z.get('vaqt')} · migratsiya: {z.get('migratsiya', '?')} · jadvallar: {len(jad)} · "
                 f"qatorlar: {sum(len(v) for v in jad.values())}\n")

print(f"""-- Doston Academy: zaxiradan tiklash ({z.get('vaqt')})
begin;
create temp table _zaxira (z jsonb) on commit drop;
insert into _zaxira values (${teg}${matn}${teg}$::jsonb);
do $tikla$
declare j jsonb := (select z from _zaxira); jadv text[]; qoldi text[]; tayyor text[] := '{{}}'; t text; n int; s record; bordi boolean;
begin
  -- faqat bazada ham bor jadvallar
  select array_agg(k order by k) into jadv from jsonb_object_keys(j) k
   where exists (select 1 from pg_class c join pg_namespace ns on ns.oid = c.relnamespace where ns.nspname = 'public' and c.relname = k and c.relkind = 'r');
  if jadv is null then raise exception 'Mos jadval topilmadi'; end if;
  foreach t in array jadv loop execute format('alter table public.%I disable trigger user', t); end loop;
  execute 'truncate ' || (select string_agg(format('public.%I', x), ', ') from unnest(jadv) x) || ' cascade';
  -- tashqi kalitlar tartibida yozish (avval bog'lanilgan jadval)
  qoldi := jadv;
  while array_length(qoldi, 1) > 0 loop
    bordi := false;
    foreach t in array qoldi loop
      if not exists (select 1 from pg_constraint k join pg_class c on c.oid = k.conrelid join pg_class r on r.oid = k.confrelid
                      join pg_namespace ns on ns.oid = c.relnamespace
                     where k.contype = 'f' and ns.nspname = 'public' and c.relname = t and r.relname <> t
                       and r.relname = any (qoldi)) then
        execute format('insert into public.%1$I select * from jsonb_populate_recordset(null::public.%1$I, $1 -> %2$L)', t, t) using j;
        get diagnostics n = row_count;
        raise notice '%: % qator', t, n;
        tayyor := tayyor || t; qoldi := array_remove(qoldi, t); bordi := true;
      end if;
    end loop;
    if not bordi then raise exception 'Jadvallar tartibini aniqlab bo''lmadi: %', qoldi; end if;
  end loop;
  foreach t in array jadv loop execute format('alter table public.%I enable trigger user', t); end loop;
  -- ketma-ketliklar (id) davomi
  for s in select c.relname tab, a.attname col, pg_get_serial_sequence(format('public.%I', c.relname), a.attname) seq
             from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace ns on ns.oid = c.relnamespace
            where ns.nspname = 'public' and c.relname = any (jadv) and a.attnum > 0 and not a.attisdropped
              and pg_get_serial_sequence(format('public.%I', c.relname), a.attname) is not null loop
    execute format('select setval(%L, coalesce((select max(%I) from public.%I), 0) + 1, false)', s.seq, s.col, s.tab);
  end loop;
end $tikla$;
commit;""")
