#!/usr/bin/env python3
"""Supabase Management API orqali SQL bajarish.
   python3 supabase/sql_yubor.py supabase/migrations/FAYL.sql
   python3 supabase/sql_yubor.py -e "select 1"
Token: SUPABASE_TOKEN muhit o'zgaruvchisi (sbp_...). Claude sessiyasida token proksi orqali qo'yiladi."""
import json, os, sys, urllib.request, urllib.error
REF = "htrzsqsajcdffnjgunpl"
sql = sys.argv[2] if sys.argv[1] == "-e" else open(sys.argv[1], encoding="utf-8").read()
req = urllib.request.Request(f"https://api.supabase.com/v1/projects/{REF}/database/query", data=json.dumps({"query": sql}).encode(),
      headers={"Authorization": "Bearer " + os.environ.get("SUPABASE_TOKEN", "proxy-injected"), "Content-Type": "application/json", "User-Agent": "doston-sayt"}, method="POST")
try:
    with urllib.request.urlopen(req, timeout=180) as r: print(r.status, r.read().decode()[:5000])
except urllib.error.HTTPError as e:
    print("XATO", e.code, e.read().decode()[:5000]); sys.exit(1)
