#!/usr/bin/env python3
"""FAQAT MAHALLIY SINOV: Supabase'ning kirish (GoTrue) va RPC (PostgREST) qismini mahalliy PostgreSQL ustida
soxta qiladi — sayt kodini haqiqiy SQL funksiyalari bilan brauzerda sinash uchun.
  python3 supabase/tests/soxta_supabase.py [port=8766] [baza=da_real]
Saytni ochishda js/config.js o'rniga SUPABASE_URL = http://localhost:8766 beriladi (Playwright orqali)."""
import base64, http.server, json, re, subprocess, sys, time, uuid

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
DB = sys.argv[2] if len(sys.argv) > 2 else "da_real"


def psql(sql):
    r = subprocess.run(["su", "postgres", "-c", f"psql -q -tA -d {DB} -v ON_ERROR_STOP=1"], input=sql, capture_output=True, text=True)
    return r.returncode, r.stdout.strip(), r.stderr.strip()


def b64(o):
    return base64.urlsafe_b64encode(json.dumps(o).encode()).decode().rstrip("=")


def jwt(sub, sid):
    return b64({"alg": "HS256", "typ": "JWT"}) + "." + b64({"sub": sub, "session_id": sid, "role": "authenticated", "exp": int(time.time()) + 3600, "aud": "authenticated"}) + ".sinov"


def claims(tok):
    try:
        p = tok.split(".")[1]
        return json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4)))
    except Exception:
        return None


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def cors(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, PATCH, DELETE, OPTIONS")

    def javob(self, kod, obj):
        b = json.dumps(obj).encode()
        self.send_response(kod); self.cors()
        self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b)))
        self.end_headers(); self.wfile.write(b)

    def do_OPTIONS(self):
        self.send_response(204); self.cors(); self.end_headers()

    def tana(self):
        n = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(n) or b"{}") if n else {}

    def do_GET(self):
        if self.path.startswith("/auth/v1/user"):
            c = claims((self.headers.get("Authorization") or "").replace("Bearer ", ""))
            return self.javob(200, {"id": c["sub"], "aud": "authenticated", "role": "authenticated"} if c else {})
        self.javob(404, {})

    def do_POST(self):
        d = self.tana()
        if self.path.startswith("/auth/v1/token"):
            em, pw = d.get("email", ""), d.get("password", "")
            k, out, err = psql(f"select id from auth.users where email = $E${em}$E$ and encrypted_password = extensions.crypt($P${pw}$P$, encrypted_password);")
            if not out:
                return self.javob(400, {"error": "invalid_grant", "error_description": "Invalid login credentials", "msg": "Invalid login credentials"})
            sid = str(uuid.uuid4())
            psql(f"insert into auth.sessions (id, user_id) values ('{sid}', '{out}');")
            t = jwt(out, sid)
            return self.javob(200, {"access_token": t, "token_type": "bearer", "expires_in": 3600, "expires_at": int(time.time()) + 3600,
                                    "refresh_token": "r-" + sid, "user": {"id": out, "email": em, "aud": "authenticated", "role": "authenticated"}})
        if self.path.startswith("/auth/v1/logout"):
            self.send_response(204); self.cors(); self.end_headers(); return
        m = re.match(r"^/rest/v1/rpc/([a-z_0-9]+)", self.path)
        if m:
            fn = m.group(1)
            c = claims((self.headers.get("Authorization") or "").replace("Bearer ", "")) or {}
            args = ", ".join(f"{k} => $J${json.dumps(v) if isinstance(v, (dict, list)) else ('' if v is None else v)}$J$" + ("::jsonb" if isinstance(v, (dict, list)) else "") for k, v in d.items())
            args = args.replace("=> $J$$J$", "=> null")
            rol = "authenticated" if c.get("sub") else "anon"   # Mini App — anon kalit bilan
            sql = f"""set role {rol};
select set_config('request.jwt.claim.sub', '{c.get('sub', '')}', false) \\g /dev/null
select set_config('request.jwt.claims', '{json.dumps({'session_id': c.get('session_id', '')})}', false) \\g /dev/null
select to_json(public.{fn}({args}));"""
            k, out, err = psql(sql)
            if k != 0:
                msg = re.search(r"ERROR:\s+(.*)", err); hint = re.search(r"HINT:\s+(.*)", err)
                return self.javob(400, {"code": "P0001", "message": msg.group(1) if msg else err[:300], "hint": hint.group(1) if hint else None, "details": None})
            return self.javob(200, json.loads(out.splitlines()[-1]) if out else None)
        self.javob(404, {})


http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
