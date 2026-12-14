#!/usr/bin/env bash
set -uo pipefail

cleanup() {
  trap '' TERM INT
  kill "${PID:-}" 2>/dev/null || true
  wait "${PID:-}" 2>/dev/null || true
  code tunnel unregister || true
  exit 0
}
trap cleanup TERM INT

code tunnel ${TUNNEL_NAME:+--name "$TUNNEL_NAME"} --accept-server-license-terms "$@" &
PID=$!
wait "$PID"
