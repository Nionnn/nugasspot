#!/usr/bin/env bash
# Tes cepat API NugasSpot. Server harus sudah berjalan.
B="${API_BASE:-http://localhost:3000/api/v1}"
ADMIN_EMAIL="${ADMIN_EMAIL:-admin@nugasspot.test}"
OK=0; BAD=0

code() { curl -s -o /dev/null -w "%{http_code}" "$@"; }
body_post() { curl -s -X POST "$1" -H "Content-Type: application/json" -d "$2"; }
code_post() { curl -s -o /dev/null -w "%{http_code}" -X POST "$1" -H "Content-Type: application/json" -d "$2"; }
token_of() {
  node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{console.log(JSON.parse(s).data.token||"")}catch(e){console.log("")}})'
}
mkjson() {
  node -e 'const [e,p,n]=process.argv.slice(1);const o={email:e,password:p};if(n)o.name=n;console.log(JSON.stringify(o))' "$@"
}
check() {
  if [ "$2" = "$3" ]; then echo "OK    $1 -> $3"; OK=$((OK+1)); else echo "GAGAL $1 -> harapan $2, dapat $3"; BAD=$((BAD+1)); fi
}

if [ "$(code "$B/health")" != "200" ]; then
  echo "Server tidak menjawab di $B"
  echo "Jalankan dulu: cd backend && npm run dev"
  exit 1
fi

EMAIL="smoke$(date +%s)@example.com"
PASS="password123"

check "register baru" 201 "$(code_post "$B/auth/register" "$(mkjson "$EMAIL" "$PASS" "Tes Smoke")")"
check "register email sama" 409 "$(code_post "$B/auth/register" "$(mkjson "$EMAIL" "$PASS" "Tes Smoke")")"
check "register password pendek" 422 "$(code_post "$B/auth/register" "$(mkjson "pendek$EMAIL" "123" "Tes")")"
check "login password salah" 401 "$(code_post "$B/auth/login" "$(mkjson "$EMAIL" "salah-salah")")"
check "login benar" 200 "$(code_post "$B/auth/login" "$(mkjson "$EMAIL" "$PASS")")"

TOKEN="$(body_post "$B/auth/login" "$(mkjson "$EMAIL" "$PASS")" | token_of)"
check "profil dengan token" 200 "$(code "$B/auth/me" -H "Authorization: Bearer $TOKEN")"
check "admin ping, token mahasiswa" 403 "$(code "$B/admin/ping" -H "Authorization: Bearer $TOKEN")"
check "admin ping, tanpa token" 401 "$(code "$B/admin/ping")"

read -r -s -p "Password admin ($ADMIN_EMAIL), Enter untuk lewati: " AP; echo
if [ -n "$AP" ]; then
  ATOKEN="$(body_post "$B/auth/login" "$(mkjson "$ADMIN_EMAIL" "$AP")" | token_of)"
  check "admin ping, token admin" 200 "$(code "$B/admin/ping" -H "Authorization: Bearer $ATOKEN")"
fi

echo "Selesai: $OK lolos, $BAD gagal"
[ "$BAD" -eq 0 ]
