#!/usr/bin/env bash
set -euo pipefail
export MOZ_ENABLE_WAYLAND=0
export NO_AT_BRIDGE=1
URL='https://secure.xserver.ne.jp/xapanel/login/xvps'
mkdir -p screenshots
openbox > openbox.log 2>&1 &
OPENBOX_PID=$!
sleep 2
PROFILE="$(mktemp -d)"
cat > "$PROFILE/user.js" <<'PREFS'
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.translations.automaticallyPopup", false);
user_pref("browser.translations.enable", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
PREFS
firefox --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 "$URL" > firefox-standalone.log 2>&1 &
FIREFOX_PID=$!
trap 'kill "$FIREFOX_PID" "$OPENBOX_PID" 2>/dev/null || true; rm -rf "$PROFILE"' EXIT
sleep 18
WINDOW_ID=''
MAX_AREA=0
while IFS= read -r wid; do
  [ -n "$wid" ] || continue
  geo="$(xdotool getwindowgeometry --shell "$wid" 2>/dev/null || true)"
  width="$(printf '%s\n' "$geo" | sed -n 's/^WIDTH=//p')"
  height="$(printf '%s\n' "$geo" | sed -n 's/^HEIGHT=//p')"
  if [[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ ]]; then
    area=$((width * height))
    if ((area > MAX_AREA)); then WINDOW_ID="$wid"; MAX_AREA="$area"; fi
  fi
done < <(xdotool search --onlyvisible --class firefox 2>/dev/null || true)
if [ -z "$WINDOW_ID" ]; then echo 'Firefox visible window not found'; exit 1; fi
echo "Selected Firefox window: $WINDOW_ID"
xdotool getwindowgeometry --shell "$WINDOW_ID"
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool windowfocus --sync "$WINDOW_ID" || true
echo "Focused window: $(xdotool getwindowfocus 2>/dev/null || echo unknown)"
echo '===== X11 window tree ====='
xwininfo -root -tree > x11_window_tree.txt 2>&1 || true
head -n 70 x11_window_tree.txt
echo '===== X11 active and focus ====='
xdotool getactivewindow 2>/dev/null || true
xdotool getwindowfocus 2>/dev/null || true
echo '===== Firefox window properties ====='
xprop -id "$WINDOW_ID" WM_CLASS _NET_WM_PID _NET_WM_STATE 2>/dev/null || true
scrot screenshots/firefox_before.png
# Test keyboard delivery through the Firefox address bar first.
echo '===== Ctrl+L address bar test ====='
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool key --clearmodifiers ctrl+l
sleep 1
xdotool type --clearmodifiers --delay 100 'X11_ADDRESS_TEST_123'
sleep 2
scrot screenshots/firefox_address_test.png
echo "Focus after address test: $(xdotool getwindowfocus 2>/dev/null || echo unknown)"
# Restore the page without navigating to the test string.
xdotool key --clearmodifiers Escape
sleep 1
echo '===== Focus after Escape ====='
xdotool getwindowfocus || true
if [ -n "${CLICK_X:-}" ] && [ -n "${CLICK_Y:-}" ]; then
  if ! [[ "$CLICK_X" =~ ^[0-9]+$ && "$CLICK_Y" =~ ^[0-9]+$ ]]; then
    echo 'Coordinates must be nonnegative integers'; exit 2
  fi
  echo "Clicking screen coordinates: $CLICK_X $CLICK_Y"
  echo '===== Pointer before ====='
  xdotool getmouselocation --shell
  xdotool mousemove --sync "$CLICK_X" "$CLICK_Y"
  sleep 1
  echo '===== Pointer after movement ====='
  xdotool getmouselocation --shell
  scrot screenshots/firefox_pointer_position.png
  echo '===== Active window and pointer target before click ====='
  xdotool getactivewindow || true
  xdotool getwindowfocus || true
  xwininfo -root -tree > x11_window_tree.txt 2>&1 || true
  xdotool mousedown 1
  sleep 0.2
  xdotool mouseup 1
  sleep 1
  echo '===== Focus after mouse down/up ====='
  xdotool getwindowfocus || true
  scrot screenshots/firefox_click_focus.png
  echo '===== Typing harmless test text (no form submission) ====='
  xdotool type --clearmodifiers --delay 120 'X11_INPUT_TEST_123'
  sleep 2
  scrot screenshots/firefox_input_test.png
  echo '===== Keyboard-only focus comparison (Ctrl+L, Escape, Tab) ====='
  xdotool key --clearmodifiers ctrl+l
  xdotool key --clearmodifiers Escape
  xdotool key --clearmodifiers Tab
  sleep 1
  scrot screenshots/firefox_tab_focus.png
  echo '===== Pointer after click and typing ====='
  xdotool getmouselocation --shell
  sleep 3
  scrot screenshots/firefox_after.png
fi
echo 'Standalone Firefox input diagnostic finished (no WebDriver, no form submission).'
