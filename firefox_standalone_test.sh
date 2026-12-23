#!/usr/bin/env bash
set -euo pipefail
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
printf '\n===== Keyboard control =====\n'
xdotool key --clearmodifiers ctrl+l
xdotool type --clearmodifiers --delay 100 'X11_ADDRESS_TEST_123'
sleep 1
scrot screenshots/firefox_address_test.png
xdotool key --clearmodifiers Escape
sleep 1
if [[ -n "${CLICK_X:-}" && -n "${CLICK_Y:-}" ]]; then
  [[ "$CLICK_X" =~ ^[0-9]+$ && "$CLICK_Y" =~ ^[0-9]+$ ]] || { echo 'Invalid coordinates'; exit 2; }
  echo "Clicking ordinary username field at $CLICK_X,$CLICK_Y"
  xdotool mousemove --sync "$CLICK_X" "$CLICK_Y"
  xdotool getmouselocation --shell
  POINTER_WINDOW=$(xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p')
  if [[ "$POINTER_WINDOW" =~ ^[0-9]+$ && "$POINTER_WINDOW" != 0 ]]; then
    xwininfo -id "$POINTER_WINDOW" || true
  fi
  xdotool mousedown 1
  sleep 0.2
  xdotool mouseup 1
  scrot screenshots/firefox_click_focus.png
  xdotool type --clearmodifiers --delay 120 'X11_INPUT_TEST_123'
  sleep 2
  scrot screenshots/firefox_input_test.png
fi
scrot screenshots/firefox_after.png
echo 'Diagnostic finished. No login submitted.'
