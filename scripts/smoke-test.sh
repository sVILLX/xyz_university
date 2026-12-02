#!/usr/bin/env bash
# =============================================================================
# Smoke test después de cada apply: espera a que el ALB responda y verifica
# que la app funcione de punta a punta.
#   1. GET /          → 200 (el ALB tiene al menos una instancia sana)
#   2. GET /students  → 200 (la app leyó Mydbsecret y llega a RDS)
#
# Uso: scripts/smoke-test.sh <url> [timeout_segundos]
#   scripts/smoke-test.sh "$(terraform -chdir=terraform output -raw alb_url)"
# =============================================================================
set -euo pipefail

URL="${1:?Uso: $0 <url> [timeout_segundos]}"
URL="${URL%/}"
TIMEOUT="${2:-${SMOKE_TIMEOUT:-900}}" # instancia nueva: apt + npm + health check ≈ 5–10 min
INTERVAL=15
DEADLINE=$((SECONDS + TIMEOUT)) # un solo límite para las dos rutas

status() {
  # curl imprime 000 si no hay conexión; || true evita que set -e corte el ciclo.
  curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$1" || true
}

wait_for_200() {
  local path="$1" code
  echo "Esperando 200 en ${URL}${path}…"
  while true; do
    code=$(status "${URL}${path}")
    if [ "$code" = "200" ]; then
      echo "  ✅ ${path} → 200"
      return 0
    fi
    if [ "$SECONDS" -ge "$DEADLINE" ]; then
      echo "  ❌ ${path} → ${code}: se agotaron los ${TIMEOUT}s" >&2
      return 1
    fi
    echo "  … ${path} → ${code}, reintento en ${INTERVAL}s"
    sleep "$INTERVAL"
  done
}

fail() {
  echo "::error title=Smoke test::$1" >&2
  exit 1
}

wait_for_200 "/" ||
  fail "El ALB no respondió 200 en /. Revisa el Target Group (aws elbv2 describe-target-health) y /var/log/cloud-init-output.log en las instancias."

# /students abre una conexión a MySQL: una sola petición basta.
wait_for_200 "/students" ||
  fail "/ responde pero /students no: la app no llega a RDS. Revisa Mydbsecret, app-sg → db-sg :3306 y journalctl -u xyz-app."

echo "Smoke test OK: ${URL}"
