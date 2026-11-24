#!/usr/bin/env bash
# Uji endpoint admin. Dari folder backend:
#   S_EMAIL=... S_PASS=... A_EMAIL=... A_PASS=... bash scripts/test-admin.sh
BASE=${BASE:-http://localhost:3000/api/v1}
: "${S_EMAIL:?}" "${S_PASS:?}" "${A_EMAIL:?}" "${A_PASS:?}"
OUT=$(mktemp); PASS=0; FAIL=0
js() { node -pe "try{const j=JSON.parse(require('fs').readFileSync('$OUT','utf8'));$1}catch(e){''}"; }
call() {
  local name=$1 exp=$2 m=$3 p=$4 tok=$5 body=$6 args=()
  [ -n "$tok" ] && args+=(-H "Authorization: Bearer $tok")
  [ -n "$body" ] && args+=(-H "Content-Type: application/json" -d "$body")
  CODE=$(curl -s -o "$OUT" -w '%{http_code}' -X "$m" "${args[@]}" "$BASE$p")
  if [ "$CODE" = "$exp" ]; then echo "PASS  $name ($CODE)"; PASS=$((PASS+1))
  else echo "FAIL  $name: dapat $CODE, seharusnya $exp"; head -c 300 "$OUT"; echo; FAIL=$((FAIL+1)); fi
}
call "login mahasiswa" 200 POST /auth/login "" "{\"email\":\"$S_EMAIL\",\"password\":\"$S_PASS\"}"; ST=$(js "j.data.token")
call "login admin" 200 POST /auth/login "" "{\"email\":\"$A_EMAIL\",\"password\":\"$A_PASS\"}"; AT=$(js "j.data.token")
[ -z "$ST" ] || [ -z "$AT" ] && { echo "Token kosong"; exit 1; }
call "laporan aktif (admin)" 200 GET "/admin/reports" "$AT"
echo "      -> total=$(js 'j.data.total')"
call "laporan dihapus (admin)" 200 GET "/admin/reports?status=removed" "$AT"
call "semua laporan (admin)" 200 GET "/admin/reports?status=all&limit=5" "$AT"
call "status tidak valid" 422 GET "/admin/reports?status=x" "$AT"
call "mahasiswa ditolak" 403 GET "/admin/reports" "$ST"
call "tanpa token" 401 GET "/admin/reports" ""
echo; echo "Lolos: $PASS  Gagal: $FAIL"; rm -f "$OUT"; [ "$FAIL" = 0 ]
