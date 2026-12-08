#!/usr/bin/env bash
# Внешняя проверка «сервер жив». Тревога в Telegram только при смене состояния (упал / поднялся).
set -u
down=()
while IFS='|' read -r name url want; do
  [ -z "$name" ] && continue
  ok=0
  for try in 1 2 3; do
    body=$(curl -s -m 15 -w '\n%{http_code}' "$url" || true)
    code=$(tail -n1 <<<"$body")
    if [ "$code" = 200 ] && { [ -z "$want" ] || grep -qF "$want" <<<"$body"; }; then ok=1; break; fi
    sleep 10
  done
  [ $ok = 1 ] || down+=("$name (код $code)")
done < targets.txt
now=$( [ ${#down[@]} -eq 0 ] && echo up || printf '%s\n' "${down[@]}" | sort )
prev=$(cat state.txt 2>/dev/null || echo up)
send() {
  [ -n "${TG_TOKEN:-}" ] && curl -s -m 15 -o /dev/null "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" \
    --data-urlencode "chat_id=${TG_CHAT}" --data-urlencode "text=$1" || true
}
[ "${TEST_MSG:-}" = true ] && send "🧪 Внешняя проверка (GitHub) подключена. Сейчас: $( [ "$now" = up ] && echo всё отвечает || echo "$now")"
if [ "$now" != "$prev" ]; then
  if [ "$now" = up ]; then send "✅ Внешняя проверка: всё снова отвечает."
  else send "🔴 Внешняя проверка (GitHub): не отвечает
$now"; fi
  echo "$now" > state.txt
  git config user.name uptime-bot; git config user.email uptime-bot@users.noreply.github.com
  git add state.txt && git commit -qm "состояние: $(head -c 60 state.txt | tr '\n' ' ')" && git push -q
fi
echo "now=$now"
[ "$now" = up ]
