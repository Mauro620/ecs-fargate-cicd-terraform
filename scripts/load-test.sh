#!/usr/bin/env bash
# Carga HTTP contra el ALB: el balanceador la reparte entre TODAS las tareas.
# Se usa HTTP y no ECS Exec para no exigir task role ni tocar ecs.tf.
# Uso: ./scripts/load-test.sh <url> [concurrencia] [segundos]
set -euo pipefail

URL="${1:?Uso: $0 <url> [concurrencia=200] [segundos=600]}"
CONC="${2:-200}"
SECS="${3:-600}"

echo "→ Carga sobre ${URL}: ${CONC} hilos durante ${SECS}s (Ctrl+C para parar)"
end=$((SECONDS + SECS))
worker() { while ((SECONDS < end)); do curl -s -o /dev/null "$URL"; done; }
for _ in $(seq "$CONC"); do worker & done
trap 'kill 0' INT TERM
wait
echo "✓ Carga terminada"
