#!/usr/bin/env bash
# Tes klaim tempat + dashboard owner.
# Sebelum dijalankan: PLACE_ID=1 node scripts/seed-owner.js (reset klaim/owner)
# Env: BASE, PLACE_ID, O_EMAIL, O_PASS, S_EMAIL, S_PASS, A_EMAIL, A_PASS
BASE="${BASE:-http://localhost:3000/api/v1}"
PLACE_ID="${PLACE_ID:-1}"
O_EMAIL="${O_EMAIL:-owner@nugasspot.test}"
O_PASS="${O_PASS:?Isi O_PASS (password akun owner uji)}"
S_EMAIL="${S_EMAIL:-mahasiswa.postman@example.com}"
S_PASS="${S_PASS:-passwordUji123}"
A_EMAIL="${A_EMAIL:-admin@nugasspot.test}"
A_PASS="${A_PASS:?Isi A_PASS (password akun admin)}"

PASS=0; FAIL=0
# j <path>: ambil nilai JSON dari stdin, mis. j data.id
j() { node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const o=JSON.parse(s);const v=process.argv[1].split(".").reduce((a,k)=>a==null?a:a[k],o);console.log(v===undefined?"":v)}catch(e){console.log("")}})' "$1"; }
check() { # check <nama> <diharapkan> <aktual>
  if [ "$2" = "$3" ]; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1 (harap: $2, dapat: $3)"; FAIL=$((FAIL+1)); fi
}
call() { # call <METHOD> <path> <token> [json]  -> $BODY, $CODE
  local out
  if [ -n "$4" ]; then
    out=$(curl -s -w '\n%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3" -H 'Content-Type: application/json' -d "$4")
  else
    out=$(curl -s -w '\n%{http_code}' -X "$1" "$BASE$2" -H "Authorization: Bearer $3")
  fi
  CODE=$(echo "$out" | tail -n1); BODY=$(echo "$out" | sed '$d')
}
login() { curl -s -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"email\":\"$1\",\"password\":\"$2\"}" | j data.token; }

OT=$(login "$O_EMAIL" "$O_PASS"); ST=$(login "$S_EMAIL" "$S_PASS"); AT=$(login "$A_EMAIL" "$A_PASS")
[ -z "$OT" ] && { echo "Login owner gagal (jalankan: node scripts/seed-owner.js)"; exit 1; }
[ -z "$ST" ] || [ -z "$AT" ] && { echo "Login student/admin gagal"; exit 1; }

call POST "/places/$PLACE_ID/claims" "$ST" '{"evidence":"saya pemilik kafe ini"}'
check "1. student tidak boleh klaim (403)" 403 "$CODE"

call POST "/places/$PLACE_ID/claims" "$OT" '{"evidence":"pendek"}'
check "2. bukti terlalu pendek (422)" 422 "$CODE"

call POST "/places/$PLACE_ID/claims" "$OT" '{"evidence":"Pemilik sah, NIB 1234567890 atas nama Owner Uji"}'
check "3. owner ajukan klaim (201)" 201 "$CODE"
CLAIM_ID=$(echo "$BODY" | j data.id)

call POST "/places/$PLACE_ID/claims" "$OT" '{"evidence":"Pemilik sah, NIB 1234567890 atas nama Owner Uji"}'
check "4. klaim pending ganda ditolak (409)" 409 "$CODE"

call GET "/claims/mine" "$OT"
check "5. klaim saya berstatus pending" pending "$(echo "$BODY" | j data.0.status)"

call GET "/admin/claims" "$OT"
check "6. owner tidak boleh lihat daftar klaim admin (403)" 403 "$CODE"

call GET "/admin/claims?status=pending" "$AT"
check "7. admin melihat klaim pending (200)" 200 "$CODE"

call GET "/owner/dashboard" "$OT"
check "8. dashboard kosong sebelum disetujui" 0 "$(echo "$BODY" | j data.totals.places)"

call PATCH "/admin/claims/$CLAIM_ID" "$AT" '{"decision":"maybe"}'
check "9. keputusan tidak valid (422)" 422 "$CODE"

call PATCH "/admin/claims/$CLAIM_ID" "$AT" '{"decision":"approve","note":"Dokumen sesuai"}'
check "10. admin menyetujui klaim (200)" 200 "$CODE"

call PATCH "/admin/claims/$CLAIM_ID" "$AT" '{"decision":"reject"}'
check "11. klaim yang sudah diproses (409)" 409 "$CODE"

call GET "/owner/dashboard" "$OT"
check "12. dashboard memuat 1 tempat" 1 "$(echo "$BODY" | j data.totals.places)"
check "13. dashboard memuat tempat yang benar" "$PLACE_ID" "$(echo "$BODY" | j data.places.0.id)"

call POST "/places/$PLACE_ID/claims" "$OT" '{"evidence":"Pemilik sah, NIB 1234567890 atas nama Owner Uji"}'
check "14. klaim tempat milik sendiri (409)" 409 "$CODE"

call GET "/owner/dashboard" "$ST"
check "15. student tidak boleh buka dashboard owner (403)" 403 "$CODE"

echo "----"; echo "Lolos: $PASS  Gagal: $FAIL"
[ "$FAIL" -eq 0 ]
