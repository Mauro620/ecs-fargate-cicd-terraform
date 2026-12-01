#!/usr/bin/env bash
# Satura la CPU de TODAS las tareas del servicio usando ECS Exec.
# El enunciado pide demostrar el Auto Scaling "generando carga en cpu".
# La carga HTTP no sirve: Apache con contenido estatico casi no consume CPU.
set -euo pipefail

CLUSTER="${CLUSTER:-ecs-fargate-cicd-cluster}"
SERVICE="${SERVICE:-ecs-fargate-cicd-service}"
PROCS="${1:-2}"   # procesos 'yes' por tarea

TASKS=$(aws ecs list-tasks --cluster "$CLUSTER" --service-name "$SERVICE" \
          --query 'taskArns[]' --output text)

[ -z "$TASKS" ] && { echo "No hay tareas corriendo."; exit 1; }

for T in $TASKS; do
  echo "→ Cargando ${T##*/}"
  aws ecs execute-command \
    --cluster "$CLUSTER" --task "$T" --container web --interactive \
    --command "/bin/sh -c 'for i in \$(seq $PROCS); do setsid yes > /dev/null 2>&1 & done; echo CPU cargada'"
done

echo
echo "✓ Carga lanzada. Vigila el escalado en otra terminal:"
echo "  ./scripts/watch-scaling.sh"
