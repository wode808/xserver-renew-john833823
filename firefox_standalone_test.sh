#!/usr/bin/env bash
set -euo pipefail
export MOZ_ENABLE_WAYLAND=0 NO_AT_BRIDGE=1
mkdir -p screenshots
openbox > openbox.log 2>&1 &
WM_PID=$!
PROFILE=$(mktemp -d)
cat > "$PROFILE/user.js" <<'PREFS'
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.translations.automaticallyPopup", false);
user_pref("browser.translations.enable", false);
PREFS
firefox --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 'https://secure.xserver.ne.jp/xapanel/login/xvps' > firefox-standalone.log 2>&1 &
FF_PID=$!
trap 'kill "$FF_PID" "$WM_PID" 2>/dev/null || true; rm -rf "$PROFILE"' EXIT
sleep 18
WINDOW_ID=''
MAX_AREA=0
while IFS= read -r wid; do
  geo=$(xdotool getwindowgeometry --shell "$wid" 2>/dev/null || true)
  w=$(echo "$geo" | sed -n 's/^WIDTH=//p')
  h=$(echo "$geo" | sed -n 's/^HEIGHT=//p')
  if [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] && (( w*h > MAX_AREA )); then
    WINDOW_ID=$wid; MAX_AREA=$((w*h))
  fi
done < <(xdotool search --onlyvisible --class firefox || true)
[ -n "$WINDOW_ID" ] || { echo 'Firefox window not found'; exit 1; }
echo "Firefox main window: $WINDOW_ID"
xdotool getwindowgeometry --shell "$WINDOW_ID"
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool windowfocus --sync "$WINDOW_ID" || true
scrot screenshots/firefox_before.png
printf '\n===== X11 root window tree =====\n'
xwininfo -root -tree | tee x11_window_tree.txt | head -n 65 || true
printf '\n===== Main window properties =====\n'
xprop -id "$WINDOW_ID" WM_CLASS WM_NAME _NET_WM_PID || true
printf '\n===== Pointer window diagnostics =====\n'
xdotool getmouselocation --shell
POINTER_WINDOW=$(xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p')
if [[ "$POINTER_WINDOW" =~ ^[0-9]+$ && "$POINTER_WINDOW" != 0 ]]; then
  echo "Pointer window ID: $POINTER_WINDOW"
  xwininfo -id "$POINTER_WINDOW" || true
  xprop -id "$POINTER_WINDOW" WM_CLASS WM_NAME _NET_WM_PID || true
fi
printf '\n===== Address bar keyboard control =====\n'
xdotool key --clearmodifiers ctrl+l
xdotool type --clearmodifiers --delay 100 'X11_ADDRESS_TEST_123'
sleep 2
scrot screenshots/firefox_address_test.png
xdotool key --clearmodifiers Escape
sleep 1
if [[ -n "${CLICK_X:-}" && -n "${CLICK_Y:-}" ]]; then
  [[ "$CLICK_X" =~ ^[0-9]+$ && "$CLICK_Y" =~ ^[0-9]+$ ]] || { echo 'Invalid coordinates'; exit 2; }
  echo "===== Clicking ordinary input at $CLICK_X,$CLICK_Y ====="
  xdotool mousemove --sync "$CLICK_X" "$CLICK_Y"
  xdotool getmouselocation --shell
  POINTER_WINDOW=$(xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p')
  echo "Pointer window at target: $POINTER_WINDOW"
  if [[ "$POINTER_WINDOW" =~ ^[0-9]+$ && "$POINTER_WINDOW" != 0 ]]; then
    xwininfo -id "$POINTER_WINDOW" || true
    xprop -id "$POINTER_WINDOW" WM_CLASS WM_NAME _NET_WM_PID || true
  fi
  scrot screenshots/firefox_pointer_position.png
  xdotool mousedown 1
  sleep 0.2
  xdotool mouseup 1
  echo "Focus after click: $(xdotool getwindowfocus || true)"
  scrot screenshots/firefox_click_focus.png
  xdotool type --clearmodifiers --delay 120 'X11_INPUT_TEST_123'
  sleep 2
  scrot screenshots/firefox_input_test.png
fi
scrot screenshots/firefox_after.png
echo 'Diagnostic completed. No form submitted.'
