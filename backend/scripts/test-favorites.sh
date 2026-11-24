#!/usr/bin/env bash
# Uji Favorit. Dari folder backend:
#   PLACE_ID=1 S_EMAIL=... S_PASS=... A_EMAIL=... A_PASS=... bash scripts/test-favorites.sh
BASE=${BASE:-http://localhost:3000/api/v1}
: "${PLACE_ID:?}" "${S_EMAIL:?}" "${S_PASS:?}" "${A_EMAIL:?}" "${A_PASS:?}"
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
call "tambah favorit" 200 PUT "/places/$PLACE_ID/favorite" "$ST"
call "tambah lagi (idempoten)" 200 PUT "/places/$PLACE_ID/favorite" "$ST"
call "daftar favorit" 200 GET /favorites "$ST"
echo "      -> total=$(js 'j.data.total') (harus 1)"
call "tempat tidak ada" 404 PUT /places/999999/favorite "$ST"
call "id tidak valid" 422 PUT /places/abc/favorite "$ST"
call "admin tidak boleh" 403 GET /favorites "$AT"
call "tanpa token" 401 GET /favorites ""
call "hapus favorit" 200 DELETE "/places/$PLACE_ID/favorite" "$ST"
call "daftar kosong" 200 GET /favorites "$ST"
echo "      -> total=$(js 'j.data.total') (harus 0)"
echo; echo "Lolos: $PASS  Gagal: $FAIL"; rm -f "$OUT"; [ "$FAIL" = 0 ]
