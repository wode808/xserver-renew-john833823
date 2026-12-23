#!/usr/bin/env bash
set -Eeuo pipefail

echo '[START] Firefox XServer checkbox focus diagnostic'
trap 'echo "[ERROR] line=$LINENO exit=$?"; ls -lh screenshots/ 2>/dev/null || true; tail -n 30 firefox-standalone.log 2>/dev/null || true' ERR
export MOZ_ENABLE_WAYLAND=0 NO_AT_BRIDGE=1
URL='https://secure.xserver.ne.jp/xapanel/login/xvps'
mkdir -p screenshots "$HOME/.mozilla/firefox"
openbox > openbox.log 2>&1 &
WM_PID=$!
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
[[ -x "$FIREFOX_BIN" ]] || { echo 'Missing /usr/bin/firefox'; exit 5; }
REAL_BIN=$(readlink -f "$FIREFOX_BIN")
echo "Firefox binary: $REAL_BIN"
if [[ "$REAL_BIN" == /snap/* ]]; then echo 'ERROR: Snap Firefox detected'; exit 5; fi
"$FIREFOX_BIN" --version
"$FIREFOX_BIN" --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 "$URL" > firefox-standalone.log 2>&1 &
FF_PID=$!
echo '[INFO] Browser launched'
sleep 18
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
    scrot screenshots/firefox_profile_error.png || true
    exit 3
  fi
  if [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] && (( w*h > MAX_AREA )); then
    WINDOW_ID=$wid; MAX_AREA=$((w*h))
  fi
done < <(xdotool search --onlyvisible --class firefox 2>/dev/null || true)
if [[ -z "$WINDOW_ID" || "$MAX_AREA" -lt 300000 ]]; then
  echo 'ERROR: No full-size Firefox page window'
  scrot screenshots/firefox_startup_error.png || true
  exit 4
fi
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool windowfocus --sync "$WINDOW_ID" || true
scrot screenshots/xserver_before.png
xwininfo -root -tree > x11_window_tree.txt 2>&1 || true

echo '[INFO] Keyboard focus inspection on XServer'
xdotool key --clearmodifiers ctrl+l
sleep 1
# Return focus from the address bar to the document without changing the URL.
xdotool key --clearmodifiers Escape
sleep 1
for i in $(seq 1 6); do
  xdotool key --clearmodifiers Tab
  sleep 0.8
  echo "Tab $i: X11 focus $(xdotool getwindowfocus 2>/dev/null || echo unknown)"
  if [[ "$i" == 4 ]]; then
    echo '[TEST] Entering dummy account text'
    xdotool type --clearmodifiers --delay 100 'TEST_USER'
  elif [[ "$i" == 5 ]]; then
    echo '[TEST] Entering dummy password text'
    xdotool type --clearmodifiers --delay 100 'TEST_PASS'
  elif [[ "$i" == 6 ]]; then
    echo '[TEST] Turnstile focus screenshot before Space'
    scrot screenshots/xserver_checkbox_before_space.png
    xdotool key --clearmodifiers space
    echo '[TEST] Space sent; waiting for widget response'
    sleep 8
    scrot screenshots/xserver_checkbox_after_space.png
  fi
  sleep 1
  scrot "screenshots/xserver_tab_$(printf '%02d' "$i").png"
done

echo '[DONE] Dummy credentials only. Login button was not pressed.'
echo '[NOTE] Screenshot changes alone do not prove a valid Turnstile token.'
ls -lh screenshots/*.png
