-- DOSTON ACADEMY — 44-qism: reestr xabarlarida Kelajak edu to'garagi, qavs ichida bizdagi fan
--   «16:00 · Ism (1/14) · tel · Diyorbek · Yosh matemtatiklar (Matematika)»; to'garak noma'lum bo'lsa — avvalgidek «Diyorbek (Matematika)»
create or replace function public.reestr_qator_matn(r jsonb) returns text
language sql immutable set search_path = public as $$
  select coalesce(r ->> 'vaqt', '--:--') || ' · ' || (r ->> 'ism') || coalesce(' (' || (r ->> 'keldi') || '/' || (r ->> 'reja') || ')', '') || ' · ' || coalesce(r ->> 'tel', 'tel. yo''q')
         || ' · ' || coalesce((r ->> 'guruh') || coalesce(' · ' || (r ->> 'togarak') || ' (' || (r ->> 'fan') || ')', ' (' || (r ->> 'fan') || ')'),
                              coalesce(r ->> 'togarak', '') || ' — bizda biriktirilmagan')
         || coalesce(' — ' || (r ->> 'soni') || ' dars: ' || (r ->> 'sanalar'), '')
         || coalesce(' — ' || (r ->> 'yetmaydi') || ' dars yetmaydi', '')
$$;
revoke execute on function public.reestr_qator_matn(jsonb) from public, anon, authenticated;
