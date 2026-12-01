-- DOSTON ACADEMY — 24-qism: PIN — harf va raqam, 4–20 belgi (oldin faqat 4–6 raqam)
CREATE OR REPLACE FUNCTION public.pin_ornat(p_yangi text, p_parol text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; pw text;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if p_yangi is null or p_yangi !~ '^\S{4,20}$' then perform public.xato('PIN 4 tadan 20 tagacha belgi bo''lsin (harf va raqam, bo''sh joysiz)'); end if;
  if x.pin_xesh is not null then
    select encrypted_password into pw from auth.users where id = auth.uid();
    if p_parol is null or extensions.crypt(p_parol, pw) <> pw then perform public.xato('Joriy parol noto''g''ri'); end if;
  elsif not exists (select 1 from auth.sessions where id = s and created_at > now() - interval '15 minutes') then
    perform public.xato('PIN o''rnatish uchun qayta login qiling');
  end if;
  update public.xodimlar set pin_xesh = extensions.crypt(p_yangi, extensions.gen_salt('bf')) where id = x.id;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) values (s, x.id, now() + make_interval(mins => daq))
  on conflict (session_id) do update set amal_qiladi = excluded.amal_qiladi, xato = 0;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id) values (x.id, 'xodimlar', 'PIN o''rnatildi', x.id::text);
  return jsonb_build_object('ok', true, 'pinDaqiqa', daq);
end $function$;
