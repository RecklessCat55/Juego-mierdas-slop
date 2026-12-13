#!/bin/sh
# Instala Playwright + Chromium en /tmp (el sandbox puede vaciarlo entre turnos).
# Uso:  sh test/_deps.sh  &&  PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/vXX.js
set -e
if [ ! -d /tmp/node_modules/playwright ]; then
  mkdir -p /tmp && cd /tmp && npm init -y >/dev/null 2>&1
  npm i playwright@1.56.0 jsdom --silent
fi
if [ ! -x /tmp/pw-browsers/chromium_headless_shell-1194/chrome-linux/headless_shell ]; then
  mkdir -p /tmp/pw-browsers
  PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers npx playwright install chromium-headless-shell || true
  sudo -n apt-get install -y libnspr4 libnss3 libatk1.0-0 libatk-bridge2.0-0 libatspi2.0-0 libxdamage1 libxkbcommon0 libasound2 >/dev/null 2>&1 || true
fi
echo "deps listas"
