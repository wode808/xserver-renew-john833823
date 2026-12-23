#!/usr/bin/env bash
set -euo pipefail
export MOZ_ENABLE_WAYLAND=0
export NO_AT_BRIDGE=1
URL='https://secure.xserver.ne.jp/xapanel/login/xvps'
mkdir -p screenshots
# Direct Firefox process: no Selenium, geckodriver or WebDriver.
firefox --no-remote --new-instance "$URL" > firefox-standalone.log 2>&1 &
FIREFOX_PID=$!
trap 'kill "$FIREFOX_PID" 2>/dev/null || true' EXIT
sleep 15
WINDOW_ID="$(xdotool search --onlyvisible --class firefox 2>/dev/null | tail -n 1 || true)"
if [ -z "$WINDOW_ID" ]; then
  echo 'Firefox visible window not found'
  exit 1
fi
xdotool windowactivate --sync "$WINDOW_ID" || true
xdotool getwindowgeometry --shell "$WINDOW_ID"
scrot screenshots/firefox_before.png
# Optional manual coordinate test: set CLICK_X and CLICK_Y in workflow env.
# Leave unset for observation-only mode.
if [ -n "${CLICK_X:-}" ] && [ -n "${CLICK_Y:-}" ]; then
  case "$CLICK_X:$CLICK_Y" in
    *[!0-9:]* ) echo 'Coordinates must be nonnegative integers'; exit 2;;
  esac
  echo "Clicking screen coordinates: $CLICK_X $CLICK_Y"
  xdotool mousemove --sync "$CLICK_X" "$CLICK_Y"
  xdotool click 1
  sleep 12
  scrot screenshots/firefox_after.png
fi
printf 'Standalone Firefox test complete. No WebDriver was used.\n'
