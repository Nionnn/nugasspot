#!/usr/bin/env bash
# Tes edit info tempat oleh owner. Jalankan SETELAH test-owner.sh (owner sudah memiliki PLACE_ID).
# Env: BASE, PLACE_ID, O_EMAIL, O_PASS, S_EMAIL, S_PASS
BASE="${BASE:-http://localhost:3000/api/v1}"
PLACE_ID="${PLACE_ID:-1}"
O_EMAIL="${O_EMAIL:-owner@nugasspot.test}"
O_PASS="${O_PASS:?Isi O_PASS (password akun owner uji)}"
S_EMAIL="${S_EMAIL:-mahasiswa.postman@example.com}"
S_PASS="${S_PASS:-passwordUji123}"

PASS=0; FAIL=0
j() { node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const o=JSON.parse(s);const v=process.argv[1].split(".").reduce((a,k)=>a==null?a:a[k],o);console.log(v===undefined?"":v)}catch(e){console.log("")}})' "$1"; }
check() { if [ "$2" = "$3" ]; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1 (harap: $2, dapat: $3)"; FAIL=$((FAIL+1)); fi; }
call() {
  local out
  if [ -n "$4" ]; then
    out=$(curl -s -w '\n%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' -d "$4")
  else
    out=$(curl -s -w '\n%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3")
  fi
  CODE=$(echo "$out" | tail -n1); BODY=$(echo "$out" | sed '$d')
}
login() { curl -s -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"email\":\"$1\",\"password\":\"$2\"}" | j data.token; }

OT=$(login "$O_EMAIL" "$O_PASS"); ST=$(login "$S_EMAIL" "$S_PASS")
[ -z "$OT" ] || [ -z "$ST" ] && { echo "Login gagal"; exit 1; }

call GET "/owner/places/$PLACE_ID" "$ST"
check "1. student tidak boleh buka info owner (403)" 403 "$CODE"

call GET "/owner/places/$PLACE_ID" "$OT"
check "2. owner pemilik membaca info (200)" 200 "$CODE"

call GET "/owner/places/99999999" "$OT"
check "3. tempat tidak ada (404)" 404 "$CODE"

call PATCH "/owner/places/$PLACE_ID" "$OT" '{}'
check "4. body kosong (422)" 422 "$CODE"

call PATCH "/owner/places/$PLACE_ID" "$OT" '{"open_time":"25:99"}'
check "5. format jam salah (422)" 422 "$CODE"

call PATCH "/owner/places/$PLACE_ID" "$OT" '{"description":"Kafe tenang, banyak stopkontak.","open_time":"08:00","close_time":"22:30"}'
check "6. owner mengedit info (200)" 200 "$CODE"

call GET "/owner/places/$PLACE_ID" "$OT"
check "7. jam buka tersimpan" "08:00" "$(echo "$BODY" | j data.open_time)"
check "8. jam tutup tersimpan" "22:30" "$(echo "$BODY" | j data.close_time)"

call PATCH "/owner/places/$PLACE_ID" "$OT" '{"name":"Nama Baru","latitude":1}'
check "9. field terlarang saja diabaikan -> 422" 422 "$CODE"

call PATCH "/owner/places/$PLACE_ID" "$ST" '{"description":"x"}'
check "10. student tidak boleh edit (403)" 403 "$CODE"

echo "----"; echo "Lolos: $PASS  Gagal: $FAIL"
[ "$FAIL" -eq 0 ]
