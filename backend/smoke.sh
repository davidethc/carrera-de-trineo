#!/bin/sh
# Comprueba la API real con PostgreSQL. Uso: ./smoke.sh [url]
# Escribe en un circuito de prueba nuevo; no toca los del juego.
set -eu
API=${1:-http://127.0.0.1:8090}
RUN=$(uuidgen | tr 'A-Z' 'a-z')
TRACK="prueba-$(echo "$RUN" | cut -c1-8)"
TAIL=$(echo "$RUN" | cut -c3-)
lap() { printf '{"id":"%s%s","pilot_id":"%s","track_id":"%s","lap_ms":%s,"recorded_at":"2026-12-23T20:00:00.123456Z"}' "$1" "$TAIL" "$2" "$TRACK" "$3"; }
post() { curl -s -o /dev/null -w '%{http_code}' -H 'content-type: application/json' -d "$2" "$API$1"; }
expect() { if [ "$2" = "$3" ]; then echo "bien  $1"; else echo "FALLO $1: esperaba $3, llegó $2"; exit 1; fi; }

expect "vuelta nueva"        "$(post /laps "$(lap a1 nilo 50000)")" 201
expect "reintento"           "$(post /laps "$(lap a1 nilo 50000)")" 200
expect "id con otros datos"  "$(post /laps "$(lap a1 nilo 41000)")" 409
expect "tiempo imposible"    "$(post /laps "$(lap a2 nilo 39999)")" 422
# El mismo lote enviado cinco veces a la vez solo debe crear una vuelta.
BATCH="{\"laps\":[$(lap a3 brasa 48000),$(lap a4 bruma 1)]}"
CREATED=$(for _ in 1 2 3 4 5; do curl -s -H 'content-type: application/json' -d "$BATCH" "$API/sync/batch" & done | grep -o '"created"' | wc -l | tr -d ' ')
expect "lotes simultáneos"   "$CREATED" 1
BOARD=$(curl -s "$API/leaderboard?track_id=$TRACK")
expect "orden y puntos" "$(echo "$BOARD" | grep -o '"pilot_id":"[a-z]*"\|"points":[0-9]*' | tr '\n' ' ')" '"pilot_id":"brasa" "points":25 "pilot_id":"nilo" "points":18 '
CURSOR=$(echo "$BOARD" | sed 's/.*"next_cursor":"\([^"]*\)".*/\1/')
expect "cursor sin cambios" "$(curl -s "$API/leaderboard?track_id=$TRACK&updated_after=$CURSOR" | grep -c '"entries":\[\]')" 1
