#!/bin/bash
# End-to-end API test for the Kharjban cloud worker.
# Usage: TEST_PHONE=09xxxxxxxxx cloud/test_api.sh <base-url> [admin-password]
set -u
BASE="${1:?base url required}"
ADMIN_PASS="${2:?admin password required as 2nd argument}"
PHONE="${TEST_PHONE:?set TEST_PHONE to a fresh 09xxxxxxxxx number}"
PHONE2="${TEST_PHONE2:-09350000000}"
FA=$(printf '%s' "$PHONE" | sed 'y/0123456789/۰۱۲۳۴۵۶۷۸۹/')
FAIL=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; FAIL=1; }
check() { # check <desc> <actual> <expected-substr>
  if echo "$2" | grep -q -- "$3"; then pass "$1"; else fail "$1 (got: $2)"; fi
}

echo "== base: $BASE phone: $PHONE"
echo "-- health"
R=$(curl -sS "$BASE/api/health"); echo "$R"
check "health ok" "$R" '"ok":true'

echo "-- pages"
R=$(curl -sS "$BASE/"); check "index has app name" "$R" 'خرج‌بان'
if echo "$R" | grep -q 'kharjban-2.1.2.apk'; then fail "index has no apk link"; else pass "index has no apk link"; fi
check "index is server notice" "$R" 'فقط سرور خرج‌بان'
check "index has privacy link" "$R" 'privacy'
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/admin"); check "admin page 200" "$R" '200'
R=$(curl -sS "$BASE/privacy"); check "privacy page 200" "$R" 'سیاست حریم خصوصی'
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/privacy"); check "privacy page 200 status" "$R" '200'

echo "-- otp request (invalid phone)"
R=$(curl -sS -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d '{"phone":"123"}'); check "invalid phone rejected" "$R" 'معتبر نیست'

echo "-- otp request (valid, persian digits)"
R=$(curl -sS -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d "{\"phone\":\"$FA\"}"); echo "$R"
check "otp sent in test mode" "$R" '"test_mode":true'
CODE=$(echo "$R" | jq -r '.dev_code // empty')
if [ -z "$CODE" ]; then fail "no dev code"; fi

echo "-- otp resend too fast -> 429"
R=$(curl -sS -o /dev/null -w '%{http_code}' -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\"}"); check "resend rate limited" "$R" '429'

echo "-- verify wrong code"
R=$(curl -sS -X POST "$BASE/api/auth/verify-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\",\"code\":\"000000\"}"); check "wrong code rejected" "$R" 'اشتباه'

echo "-- verify correct code"
R=$(curl -sS -X POST "$BASE/api/auth/verify-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\",\"code\":\"$CODE\"}"); echo "$R"
check "verify ok" "$R" '"ok":true'
TOKEN=$(echo "$R" | jq -r '.token // empty')
if [ -z "$TOKEN" ]; then fail "no token"; fi
AUTH="authorization: Bearer $TOKEN"

echo "-- me"
R=$(curl -sS "$BASE/api/me" -H "$AUTH"); check "me returns phone" "$R" "$PHONE"
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/api/me"); check "me without token 401" "$R" '401'

echo "-- empty data for new user"
R=$(curl -sS "$BASE/api/data" -H "$AUTH"); echo "$R" | head -c 300; echo
check "data empty arrays" "$R" '"accounts":\[\]'

echo "-- push full snapshot (all collections)"
NOW=$(date -u +%Y-%m-%dT%H:%M:%S.000Z)
BODY=$(cat <<EOF
{"collections":{
 "accounts":[
  {"id":1,"name":"نقد","type":"cash","initial_balance":500000,"color":4287532146,"icon":"cash","card_number":null,"note":null,"archived":0,"created_at":"$NOW"},
  {"id":2,"name":"کارت بانکی","type":"bank","initial_balance":42000000,"color":4287532146,"icon":"card","card_number":"6037991234567890","note":"حساب اصلی","archived":0,"created_at":"$NOW"}
 ],
 "categories":[
  {"id":1,"name":"خوراک","type":"expense","parent_id":null,"icon":"restaurant","color":4287532146,"archived":0,"sort_order":0,"created_at":"$NOW"},
  {"id":2,"name":"میوه","type":"expense","parent_id":1,"icon":"grocery","color":4287532146,"archived":0,"sort_order":1,"created_at":"$NOW"},
  {"id":3,"name":"حقوق","type":"income","parent_id":null,"icon":"payments","color":4287532146,"archived":0,"sort_order":2,"created_at":"$NOW"}
 ],
 "transactions":[
   {"id":1,"type":"expense","amount":50000,"account_id":1,"to_account_id":null,"category_id":1,"date":"2026-12-20","note":"تست ناهار","tags":"[\"تست\"]","receipt_file":"receipt-test.jpg","recurring_id":null,"ref_type":null,"ref_id":null,"created_at":"$NOW"},
   {"id":2,"type":"income","amount":200000,"account_id":1,"to_account_id":null,"category_id":3,"date":"2026-12-19","note":"حقوق","tags":"[]","receipt_file":null,"recurring_id":null,"ref_type":null,"ref_id":null,"created_at":"$NOW"}
 ],
 "budgets":[{"id":1,"category_id":1,"amount":7000000,"jy":1405,"jm":9}],
 "debts":[
  {"id":1,"title":"وام خودرو","type":"payable","counterparty":"بانک ملت","total_amount":120000000,"installment_count":12,"due_date":"2027-01-05","account_id":2,"note":"وام خرید خودرو","archived":0,"created_at":"$NOW"},
  {"id":2,"title":"طلب از علی","type":"receivable","counterparty":"علی رضایی","total_amount":12000000,"installment_count":4,"due_date":"2027-01-10","account_id":null,"note":null,"archived":0,"created_at":"$NOW"}
 ],
 "debt_payments":[{"id":1,"debt_id":1,"amount":10000000,"date":"2026-12-01","account_id":2,"note":"قسط اول","created_at":"$NOW"}],
 "goals":[{"id":1,"title":"سفر شمال","target_amount":25000000,"target_date":"2027-04-01","color":4287532146,"icon":"travel","note":"تعطیلات","archived":0,"created_at":"$NOW"}],
 "goal_contributions":[{"id":1,"goal_id":1,"amount":8000000,"date":"2026-11-01","account_id":2,"note":"پس‌انداز اولیه","created_at":"$NOW"}],
 "recurring":[{"id":1,"title":"اجارهٔ خانه","type":"expense","amount":28500000,"account_id":2,"category_id":1,"day_of_month":5,"next_due_date":"2027-01-05","reminder_enabled":1,"reminder_days_before":2,"reminder_hour":9,"active":1,"note":"پرداخت ماهانه","created_at":"$NOW"}]
},"settings":{"user_name":"احسان","theme_mode":"dark","lock_enabled":"1","pin_hash":"hash-value","pin_salt":"salt-value","pin_length":"4"}}
EOF
)
R=$(curl -sS -X PUT "$BASE/api/data" -H "$AUTH" -H 'content-type: application/json' -d "$BODY"); echo "$R"; check "push ok" "$R" '"ok":true'

echo "-- read back (all collections)"
R=$(curl -sS "$BASE/api/data" -H "$AUTH"); echo "$R" | head -c 400; echo
check "txn saved" "$R" 'تست ناهار'
check "settings saved" "$R" '"theme_mode":"dark"'
check "income saved" "$R" '"amount":200000'
check "account card number saved" "$R" '"card_number":"6037991234567890"'
check "account note saved" "$R" '"note":"حساب اصلی"'
check "child category saved" "$R" '"name":"میوه"'
check "income category saved" "$R" '"name":"حقوق"'
check "budget saved" "$R" '"amount":7000000'
check "debt saved" "$R" '"title":"وام خودرو"'
check "debt counterparty saved" "$R" '"counterparty":"بانک ملت"'
check "receivable saved" "$R" '"title":"طلب از علی"'
check "debt payment saved" "$R" '"note":"قسط اول"'
check "goal saved" "$R" '"title":"سفر شمال"'
check "goal contribution saved" "$R" '"note":"پس‌انداز اولیه"'
check "recurring saved" "$R" '"title":"اجارهٔ خانه"'
check "recurring reminder saved" "$R" '"reminder_days_before":2'
check "lock settings saved" "$R" '"lock_enabled":"1"'
check "pin hash saved" "$R" '"pin_hash":"hash-value"'

echo "-- second user is isolated"
R=$(curl -sS -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE2\"}")
CODE2=$(echo "$R" | jq -r '.dev_code // empty')
if [ -z "$CODE2" ]; then echo "note: second phone rate-limited; using stored token test skipped"; else
R=$(curl -sS -X POST "$BASE/api/auth/verify-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE2\",\"code\":\"$CODE2\"}")
TOKEN2=$(echo "$R" | jq -r '.token // empty'); AUTH2="authorization: Bearer $TOKEN2"
R=$(curl -sS "$BASE/api/data" -H "$AUTH2"); check "second user data is isolated" "$R" '"accounts":\[\]'
fi

echo "-- name after login (optional; default user)"
R=$(curl -sS -X POST "$BASE/api/me/name" -H "$AUTH" -H 'content-type: application/json' -d '{"name":"مریم"}'); echo "$R"; check "name saved" "$R" '"name":"مریم"'
R=$(curl -sS -X POST "$BASE/api/me/name" -H "$AUTH" -H 'content-type: application/json' -d '{"name":"   "}'); echo "$R"; check "empty name becomes default" "$R" '"name":"کاربر"'
R=$(curl -sS "$BASE/api/me" -H "$AUTH"); check "me returns saved name" "$R" '"name":"کاربر"'

echo "-- receipts are not stored on server"
R=$(curl -sS -o /dev/null -w '%{http_code}' -X PUT "$BASE/api/receipts/receipt-test.jpg" -H "$AUTH" -H 'content-type: image/jpeg' --data-binary 'FAKE'); check "receipt upload removed" "$R" '404'
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/api/receipts/receipt-test.jpg" -H "$AUTH"); check "receipt read removed" "$R" '404'

echo "-- online backup"
R=$(curl -sS -X POST "$BASE/api/backup" -H "$AUTH" -H 'content-type: application/json' -d '{}'); echo "$R"; check "backup created" "$R" '"ok":true'
BID=$(echo "$R" | jq -r '.backup.id // empty')
R=$(curl -sS "$BASE/api/backups" -H "$AUTH"); check "backup listed" "$R" '"transactions":2'
R=$(curl -sS "$BASE/api/backups/$BID" -H "$AUTH"); check "backup download format" "$R" 'kharjban-backup'
check "backup has card number" "$R" '"card_number":"6037991234567890"'
check "backup has debt" "$R" '"title":"وام خودرو"'
check "backup has debt payment" "$R" '"note":"قسط اول"'
check "backup has goal" "$R" '"title":"سفر شمال"'
check "backup has recurring" "$R" '"title":"اجارهٔ خانه"'

echo "-- modify data then restore backup"
R=$(curl -sS -X PUT "$BASE/api/data" -H "$AUTH" -H 'content-type: application/json' -d '{"collections":{"accounts":[],"categories":[],"transactions":[],"budgets":[],"debts":[],"debt_payments":[],"goals":[],"goal_contributions":[],"recurring":[]},"settings":{}}')
R=$(curl -sS "$BASE/api/data" -H "$AUTH"); check "data cleared" "$R" '"transactions":\[\]'
R=$(curl -sS -X POST "$BASE/api/backups/$BID/restore" -H "$AUTH" -H 'content-type: application/json' -d '{}'); echo "$R"; check "restore ok" "$R" '"transactions":2'
R=$(curl -sS "$BASE/api/data" -H "$AUTH"); check "restored data has txn" "$R" 'تست ناهار'

echo "-- uploaded backup file restore"
curl -sS "$BASE/api/backups/$BID" -H "$AUTH" -o /tmp/kharjban_backup.json
R=$(curl -sS -X POST "$BASE/api/backup/restore" -H "$AUTH" -H 'content-type: application/json' --data-binary @/tmp/kharjban_backup.json); echo "$R"; check "uploaded backup restore" "$R" '"ok":true'
R=$(curl -sS -X POST "$BASE/api/backup/restore" -H "$AUTH" -H 'content-type: application/json' -d '{"format":"bad"}'); check "bad backup rejected" "$R" 'پشتیبان معتبر'

echo "-- admin"
R=$(curl -sS -X POST "$BASE/api/admin/login" -H 'content-type: application/json' -d '{"password":"wrong"}'); check "wrong admin password 401" "$R" 'اشتباه'
R=$(curl -sS -X POST "$BASE/api/admin/login" -H 'content-type: application/json' -d "{\"password\":\"$ADMIN_PASS\"}"); check "admin login" "$R" '"ok":true'
ATOKEN=$(echo "$R" | jq -r '.token // empty'); AAUTH="authorization: Bearer $ATOKEN"
R=$(curl -sS "$BASE/api/admin/overview" -H "$AAUTH"); echo "$R" | head -c 500; echo
check "admin overview users" "$R" '"users":'
R=$(curl -sS "$BASE/api/admin/users" -H "$AAUTH"); echo "$R" | head -c 400; echo
check "admin users list" "$R" "$PHONE"
check "admin users balance" "$R" '"balance":'
if echo "$R" | grep -q 'تست ناهار'; then fail "admin users list leaks transaction details"; else pass "admin users list has no transaction details"; fi
R=$(curl -sS "$BASE/api/admin/transactions?limit=500" -H "$AAUTH"); check "admin transactions closed" "$R" 'برای مدیر غیرفعال'
R=$(curl -sS "$BASE/api/admin/reports" -H "$AAUTH"); echo "$R" | head -c 600; echo
check "admin reports totals" "$R" '"totals":'
check "admin reports total transactions" "$R" '"transactions":2'
check "admin reports expense total" "$R" '"expense":{"count":1,"total":50000}'
if echo "$R" | grep -qE 'per_user|top_categories|monthly|خوراک'; then fail "admin reports leaks details"; else pass "admin reports has aggregate totals only"; fi
R=$(curl -sS -X DELETE "$BASE/api/admin/users/999999" -H "$AAUTH"); check "admin delete missing user 404" "$R" 'پیدا نشد'
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/api/admin/overview"); check "admin overview without token 401" "$R" '401'

echo "-- logout invalidates token"
R=$(curl -sS -X POST "$BASE/api/auth/logout" -H "$AUTH"); check "logout ok" "$R" '"ok":true'
R=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/api/me" -H "$AUTH"); check "token invalid after logout" "$R" '401'

echo "-- second device login returns all data"
wait_secs=$(echo "$(curl -sS -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\"}")" | jq -r '.retry_after // 0')
if [ "$wait_secs" -gt 0 ] 2>/dev/null; then sleep "$((wait_secs + 2))"; fi
R=$(curl -sS -X POST "$BASE/api/auth/request-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\"}")
check "second login otp sent" "$R" '"ok":true'
CODE3=$(echo "$R" | jq -r '.dev_code // empty')
R=$(curl -sS -X POST "$BASE/api/auth/verify-otp" -H 'content-type: application/json' -d "{\"phone\":\"$PHONE\",\"code\":\"$CODE3\"}")
check "second device login ok" "$R" '"ok":true'
TOKEN3=$(echo "$R" | jq -r '.token // empty'); AUTH3="authorization: Bearer $TOKEN3"
if [ -z "$TOKEN3" ]; then fail "no token for second device"; fi
R=$(curl -sS "$BASE/api/data" -H "$AUTH3"); echo "$R" | head -c 300; echo
check "second device gets card number" "$R" '"card_number":"6037991234567890"'
check "second device gets transactions" "$R" 'تست ناهار'
check "second device gets categories" "$R" '"name":"میوه"'
check "second device gets budgets" "$R" '"amount":7000000'
check "second device gets debts" "$R" '"title":"وام خودرو"'
check "second device gets debt payments" "$R" '"note":"قسط اول"'
check "second device gets goals" "$R" '"title":"سفر شمال"'
check "second device gets goal contributions" "$R" '"note":"پس‌انداز اولیه"'
check "second device gets recurring" "$R" '"title":"اجارهٔ خانه"'
check "second device gets settings" "$R" '"theme_mode":"dark"'
check "second device gets lock settings" "$R" '"lock_enabled":"1"'

echo "-- apk (not served from server)"
R=$(curl -sS -o /dev/null -w '%{http_code}' -I "$BASE/kharjban-2.1.2.apk"); echo "apk status: $R"
check "apk 2.1.2 not served" "$R" '404'
R=$(curl -sS -o /dev/null -w '%{http_code}' -I "$BASE/kharjban-2.1.1.apk"); check "old apk 2.1.1 removed" "$R" '404'

if [ "$FAIL" = "0" ]; then echo "ALL TESTS PASSED"; else echo "SOME TESTS FAILED"; exit 1; fi
