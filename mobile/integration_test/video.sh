#!/bin/bash
# Graba la demo: ./integration_test/video.sh UDID_SIMULADOR salida.mp4   (desde mobile/)
# Usa un backend desechable (proyecto Docker "trineo-demo", puerto 8091), no el de juego.
set -euo pipefail
udid=$1 out=$2 log=$2.log
export API_PORT=8091
demo() { docker compose -f ../docker-compose.yml -p trineo-demo "$@"; }
demo up -d --wait db >/dev/null
demo create backend >/dev/null
demo stop backend >/dev/null 2>&1
rm -f "$out"; : >"$out.marcas"
now() { python3 -c 'import time; print(time.time())'; }
flutter test integration_test/demo_test.dart -d "$udid" \
  --dart-define=API_URL=http://127.0.0.1:8091 2>&1 | tee "$log" | while IFS= read -r line; do
  case $line in *"DEMO "*) mark=${line#*DEMO }; mark=${mark%% *} ;; *) continue ;; esac
  echo "$mark $(now)" >>"$out.marcas"
  case $mark in
    grabar) xcrun simctl io "$udid" recordVideo --codec=h264 --force "$out" >/dev/null 2>"$out.rec" </dev/null & echo $! >"$out.pid" ;;
    encender-servidor) demo start backend >/dev/null 2>&1 ;;
    fin) kill -INT "$(cat "$out.pid")" ;;
  esac
done
sleep 2
tail -3 "$log"
