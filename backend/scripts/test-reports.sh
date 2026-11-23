#!/usr/bin/env bash
# Uji Reports & Score. Jalankan dari folder backend:
#   BASE=http://localhost:3000/api/v1 PLACE_ID=1 LAT=-6.2 LNG=106.8 \
#   S_EMAIL=... S_PASS=... A_EMAIL=... A_PASS=... bash scripts/test-reports.sh
# Butuh: curl dan node. Kata sandi dibaca dari environment, jangan ditulis di file.
BASE=${BASE:-http://localhost:3000/api/v1}
: "${PLACE_ID:?isi PLACE_ID}" "${LAT:?isi LAT}" "${LNG:?isi LNG}"
: "${S_EMAIL:?}" "${S_PASS:?}" "${A_EMAIL:?}" "${A_PASS:?}"
FAR_LAT=$(node -pe "0.1 + ($LAT)"); FAR_LNG=$LNG
OUT=$(mktemp); PASS=0; FAIL=0
js() { node -pe "try{const j=JSON.parse(require('fs').readFileSync('$OUT','utf8'));$1}catch(e){''}"; }

# call NAMA EXPECT METHOD PATH [TOKEN] [BODY]
call() {
  local name=$1 exp=$2 m=$3 p=$4 tok=$5 body=$6 args=()
  [ -n "$tok" ] && args+=(-H "Authorization: Bearer $tok")
  [ -n "$body" ] && args+=(-H "Content-Type: application/json" -d "$body")
  CODE=$(curl -s -o "$OUT" -w '%{http_code}' -X "$m" "${args[@]}" "$BASE$p")
  if [ "$CODE" = "$exp" ]; then echo "PASS  $name ($CODE)"; PASS=$((PASS+1))
  else echo "FAIL  $name: dapat $CODE, seharusnya $exp"; head -c 300 "$OUT"; echo; FAIL=$((FAIL+1)); fi
}

call "00 health" 200 GET /health
call "01 login mahasiswa" 200 POST /auth/login "" "{\"email\":\"$S_EMAIL\",\"password\":\"$S_PASS\"}"
ST=$(js "j.data.token")
call "02 login admin" 200 POST /auth/login "" "{\"email\":\"$A_EMAIL\",\"password\":\"$A_PASS\"}"
AT=$(js "j.data.token")
[ -z "$ST" ] || [ -z "$AT" ] && { echo "Token kosong: cek path/field login."; exit 1; }

call "03 skor awal" 200 GET "/places/$PLACE_ID/score" "$ST"
echo "      -> $(js 'j.data.status+" skor="+j.data.score+" sampel="+j.data.sample_count')"

NEAR="{\"type\":\"outlets\",\"value\":3,\"latitude\":$LAT,\"longitude\":$LNG,\"accuracy_m\":10}"
call "04 laporan valid" 201 POST "/places/$PLACE_ID/reports" "$ST" "$NEAR"
RID=$(js "j.data.id")
call "05 laporan ulang (rate limit)" 429 POST "/places/$PLACE_ID/reports" "$ST" "$NEAR"
call "06 di luar radius" 422 POST "/places/$PLACE_ID/reports" "$ST" \
  "{\"type\":\"crowd\",\"value\":2,\"latitude\":$FAR_LAT,\"longitude\":$FAR_LNG,\"accuracy_m\":10}"
call "07 tipe salah" 422 POST "/places/$PLACE_ID/reports" "$ST" "{\"type\":\"x\",\"value\":2,\"latitude\":$LAT,\"longitude\":$LNG,\"accuracy_m\":10}"
call "08 daftar laporan (mahasiswa)" 200 GET "/places/$PLACE_ID/reports" "$ST"
call "09 daftar laporan (admin)" 200 GET "/places/$PLACE_ID/reports" "$AT"
call "10 moderasi hapus (admin)" 200 PATCH "/reports/$RID/moderation" "$AT" '{"status":"removed"}'
call "11 moderasi oleh mahasiswa" 403 PATCH "/reports/$RID/moderation" "$ST" '{"status":"removed"}'
call "12 skor setelah" 200 GET "/places/$PLACE_ID/score" "$ST"
echo "      -> $(js 'j.data.status+" skor="+j.data.score+" laporan="+JSON.stringify(j.data.report_counts)')"

echo; echo "Lolos: $PASS  Gagal: $FAIL"; rm -f "$OUT"; [ "$FAIL" = 0 ]
