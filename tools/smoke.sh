#!/usr/bin/env bash
# Запуск из корня проекта: bash tools/smoke.sh   (нужны godot 4.3, xvfb-run, node >= 20.10)
set -euo pipefail
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import
SPECTATOR=1 SPECTATOR_TOKEN=ci-token xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 > spectator.log 2>&1 &
PID=$!
trap 'kill $PID 2>/dev/null || true; cat spectator.log' EXIT
for _ in $(seq 60); do grep -q "Spectator: http" spectator.log && break; sleep 1; done
curl -fsS http://127.0.0.1:8080/ > /dev/null
MIN_FPS="${MIN_FPS:-2}" SAVE_FRAME=spectator_frame.jpg \
  node --experimental-websocket tools/check.mjs ws://127.0.0.1:8081 ci-token 20
node --experimental-websocket tools/check_auth.mjs
if grep -E "SCRIPT ERROR|Parse Error" spectator.log; then exit 1; fi
# Копия кадра в логе, чтобы проверить картинку без скачивания артефакта.
echo "FRAME_BASE64:$(base64 -w0 spectator_frame.jpg)"
