#!/usr/bin/env bash
set -euo pipefail
export MOZ_ENABLE_WAYLAND=0
export NO_AT_BRIDGE=1
URL='https://secure.xserver.ne.jp/xapanel/login/xvps'
# Launch a window manager inside the existing Xvfb display.
openbox > openbox.log 2>&1 &
OPENBOX_PID=$!
sleep 2
mkdir -p screenshots
PROFILE="$(mktemp -d)"
cat > "$PROFILE/user.js" <<'PREFS'
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.translations.automaticallyPopup", false);
user_pref("browser.translations.enable", false);
user_pref("datareporting.policy.firstRunURL", "");
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("toolkit.telemetry.reportingpolicy.firstRun", false);
PREFS
firefox --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 "$URL" > firefox-standalone.log 2>&1 &
FIREFOX_PID=$!
trap 'kill "$FIREFOX_PID" "$OPENBOX_PID" 2>/dev/null || true; rm -rf "$PROFILE"' EXIT
sleep 18
# Pick largest visible Firefox window rather than a small popup.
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
# Openbox provides EWMH focus handling.
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool windowfocus --sync "$WINDOW_ID" || true
echo "Focused window: $(xdotool getwindowfocus 2>/dev/null || echo unknown)"
scrot screenshots/firefox_before.png
if [ -n "${CLICK_X:-}" ] && [ -n "${CLICK_Y:-}" ]; then
  if ! [[ "$CLICK_X" =~ ^[0-9]+$ && "$CLICK_Y" =~ ^[0-9]+$ ]]; then
    echo 'Coordinates must be nonnegative integers'; exit 2
  fi
  echo "Clicking screen coordinates: $CLICK_X $CLICK_Y"
  echo '===== Pointer before ====='
  xdotool getmouselocation --shell
  echo '===== Firefox window ====='
  xdotool getwindowgeometry --shell "$WINDOW_ID"
  xdotool mousemove --sync "$CLICK_X" "$CLICK_Y"
  sleep 1
  echo '===== Pointer after movement ====='
  xdotool getmouselocation --shell
  scrot screenshots/firefox_pointer_position.png
  xdotool click --clearmodifiers 1
  echo '===== Pointer after click ====='
  xdotool getmouselocation --shell
  sleep 12
  scrot screenshots/firefox_after.png
fi
echo 'Standalone Firefox diagnostic finished (no WebDriver).'
