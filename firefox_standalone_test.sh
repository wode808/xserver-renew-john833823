#!/usr/bin/env bash
set -euo pipefail
export MOZ_ENABLE_WAYLAND=0
mkdir -p screenshots
TEST_DIR=$(mktemp -d "$HOME/firefox-input-test.XXXXXX")
trap 'rm -rf "$TEST_DIR"; kill ${FF_PID:-} ${WM_PID:-} 2>/dev/null || true' EXIT
cat > "$TEST_DIR/test.html" <<'HTML'
<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>Keyboard input test</title>
<style>body{font:22px sans-serif;margin:80px}label{display:block;margin:25px 0}input{font:22px sans-serif;padding:12px}input:focus{outline:3px solid #0877ef}</style>
<h1>Firefox 键盘输入测试</h1>
<label>用户名 <input id="user" autocomplete="off" autofocus></label>
<label>密码 <input id="pass" type="password" autocomplete="off"></label>
<label><input id="check" type="checkbox"> 空格键测试复选框</label>
<p id="result">复选框尚未勾选</p>
<script>document.getElementById('check').addEventListener('change',e=>document.getElementById('result').textContent=e.target.checked?'空格键测试成功：已勾选':'复选框尚未勾选');</script>
</html>
HTML
openbox > openbox.log 2>&1 & WM_PID=$!
PROFILE="$TEST_DIR/profile"; mkdir -p "$PROFILE"
cat > "$PROFILE/user.js" <<'PREFS'
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.shell.checkDefaultBrowser", false);
PREFS
FIREFOX_BIN=/usr/bin/firefox
"$FIREFOX_BIN" --no-remote --new-instance --profile "$PROFILE" --width 1280 --height 900 "file://$TEST_DIR/test.html" > firefox-test.log 2>&1 & FF_PID=$!
sleep 12
WINDOW=$(xdotool search --onlyvisible --name 'Keyboard input test' | head -n 1)
[ -n "$WINDOW" ] || { echo 'Test window not found'; exit 1; }
xdotool windowactivate --sync "$WINDOW" || true
xdotool windowfocus --sync "$WINDOW" || true
scrot screenshots/00_before.png
# The local test page autofocuses the username field.
xdotool type --clearmodifiers --delay 90 'TEST_USERNAME'
sleep 1
scrot screenshots/username_attempt.png
xdotool key --clearmodifiers Tab
xdotool type --clearmodifiers --delay 90 'TEST_PASSWORD'
sleep 1
scrot screenshots/password_attempt.png
xdotool key --clearmodifiers Tab
xdotool key --clearmodifiers space
sleep 1
scrot screenshots/space_attempt.png
echo 'Test complete. Only a local test page was used.'
