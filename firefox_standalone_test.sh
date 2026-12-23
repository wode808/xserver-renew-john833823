#!/usr/bin/env bash
set -Eeuo pipefail
echo "[START] Firefox XServer + local checkbox diagnostic"
trap 'echo "[ERROR] line=$LINENO exit=$?"; ls -lh screenshots/ 2>/dev/null || true; tail -n 30 firefox-standalone.log 2>/dev/null || true' ERR
export MOZ_ENABLE_WAYLAND=0 NO_AT_BRIDGE=1
URL='https://secure.xserver.ne.jp/xapanel/login/xvps'
mkdir -p screenshots "$HOME/.mozilla/firefox"
openbox > openbox.log 2>&1 &
WM_PID=$!
# Use a profile under HOME rather than /tmp (important for confined Firefox packages).
PROFILE=$(mktemp -d "$HOME/.mozilla/firefox/standalone-test.XXXXXX")
cat > "$PROFILE/user.js" <<'PREFS'
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.translations.automaticallyPopup", false);
user_pref("browser.translations.enable", false);
PREFS
FF_PID=''
cleanup() {
  if [[ -n "$FF_PID" ]]; then kill "$FF_PID" 2>/dev/null || true; fi
  kill "$WM_PID" 2>/dev/null || true
  rm -rf -- "$PROFILE"
}
trap cleanup EXIT
sleep 2
FIREFOX_BIN=/usr/bin/firefox
[[ -x "$FIREFOX_BIN" ]] || { echo "Missing /usr/bin/firefox"; exit 5; }
REAL_BIN=$(readlink -f "$FIREFOX_BIN")
echo "Firefox binary: $REAL_BIN"
if [[ "$REAL_BIN" == /snap/* ]]; then echo "ERROR: Snap Firefox detected"; exit 5; fi
"$FIREFOX_BIN" --version
printf 'Profile directory: %s\n' "$PROFILE"
"$FIREFOX_BIN" --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 "$URL" > firefox-standalone.log 2>&1 &
FF_PID=$!
echo "[INFO] Browser launched; checking page window"
sleep 18
printf '\n===== Firefox windows =====\n'
WINDOW_ID=''
MAX_AREA=0
while IFS= read -r wid; do
  [[ -n "$wid" ]] || continue
  title=$(xdotool getwindowname "$wid" 2>/dev/null || true)
  geo=$(xdotool getwindowgeometry --shell "$wid" 2>/dev/null || true)
  w=$(echo "$geo" | sed -n 's/^WIDTH=//p')
  h=$(echo "$geo" | sed -n 's/^HEIGHT=//p')
  printf 'id=%s title=%s width=%s height=%s\n' "$wid" "$title" "$w" "$h"
  if [[ "$title" == *'Profile Missing'* ]]; then
    echo 'ERROR: Firefox profile missing dialog detected'
    scrot screenshots/firefox_profile_error.png || true
    tail -n 60 firefox-standalone.log || true
    exit 3
  fi
  if [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] && ((w*h > MAX_AREA)); then
    WINDOW_ID=$wid; MAX_AREA=$((w*h))
  fi
done < <(xdotool search --onlyvisible --class firefox 2>/dev/null || true)
if [[ -z "$WINDOW_ID" || "$MAX_AREA" -lt 300000 ]]; then
  echo 'ERROR: No full-size Firefox page window'
  scrot screenshots/firefox_startup_error.png || true
  tail -n 60 firefox-standalone.log || true
  exit 4
fi
echo "Selected Firefox page window: $WINDOW_ID"
xdotool getwindowgeometry --shell "$WINDOW_ID"
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool windowfocus --sync "$WINDOW_ID" || true
scrot screenshots/firefox_before.png
xwininfo -root -tree > x11_window_tree.txt 2>&1 || true
printf '\n===== Pointer before =====\n'
xdotool getmouselocation --shell
printf '\n===== Keyboard-only username input diagnostic =====\n'
xdotool key --clearmodifiers ctrl+l
sleep 1
for i in $(seq 1 4); do
  xdotool key --clearmodifiers Tab
  sleep 0.5
  echo "Tab $i: X11 focus $(xdotool getwindowfocus 2>/dev/null || echo unknown)"
  scrot "screenshots/firefox_tab_$(printf '%02d' "$i").png"
done
echo 'Tab 04: entering dummy username on XServer page'
xdotool type --clearmodifiers --delay 100 'TEST_USERNAME'
sleep 1
scrot screenshots/xserver_username.png
xdotool key --clearmodifiers Tab
sleep 1
scrot screenshots/xserver_password_focus.png
xdotool type --clearmodifiers --delay 100 'TEST_PASSWORD'
sleep 1
scrot screenshots/xserver_password.png
xdotool key --clearmodifiers Tab
sleep 1
scrot screenshots/xserver_turnstile_focus.png
echo '[OK] XServer form screenshots saved; no login submitted.'

printf '\n===== Local checkbox Space key test =====\n'
cat > "$PROFILE/local_checkbox_test.html" <<'HTML'
<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>Local checkbox test</title>
<h1>本地空格键复选框测试</h1>
<label><input id="check" type="checkbox" autofocus> 按空格切换状态</label>
<p id="result">尚未勾选</p>
<script>
document.getElementById('check').addEventListener('change',e=>{
  document.getElementById('result').textContent=e.target.checked?'测试成功：已勾选':'尚未勾选';
});
</script></html>
HTML
echo "[INFO] Opening local checkbox test page"
xdotool key --clearmodifiers ctrl+l
xdotool type --clearmodifiers --delay 10 "file://$PROFILE/local_checkbox_test.html"
xdotool key --clearmodifiers Return
sleep 3
scrot screenshots/local_checkbox_before.png
echo "[OK] local_checkbox_before.png saved"
xdotool key --clearmodifiers space
sleep 1
scrot screenshots/local_checkbox_after.png
echo "[OK] local_checkbox_after.png saved"
echo 'Local Space key test complete. No XServer login submitted.'

echo '[DONE] Screenshots:'
ls -lh screenshots/*.png
