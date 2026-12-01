#!/usr/bin/env bash
# Genera carga REAL de CPU dentro de una tarea de ECS.
#
# Por que es interactivo y bloquea: ECS Exec mata el grupo de procesos
# cuando la sesion de SSM termina. Un 'yes &' lanzado y abandonado muere
# con la sesion, aunque se use setsid o nohup. La unica forma fiable es
# mantener la sesion abierta, y 'wait' se encarga de eso.
#
# Uso:
#   ./scripts/cpu-load.sh        → carga la primera tarea
#   ./scripts/cpu-load.sh 1      → carga la segunda tarea (otra terminal)
#
# Deja la ventana abierta. Ctrl+C detiene la carga y cierra la sesion.
set -euo pipefail

CLUSTER="${CLUSTER:-ecs-fargate-cicd-cluster}"
SERVICE="${SERVICE:-ecs-fargate-cicd-service}"
INDICE="${1:-0}"
PROCS="${PROCS:-2}"

TASK=$(aws ecs list-tasks --cluster "$CLUSTER" --service-name "$SERVICE" \
        --query "taskArns[$INDICE]" --output text)

[ "$TASK" = "None" ] || [ -z "$TASK" ] && { echo "No hay tarea en el indice $INDICE"; exit 1; }

CARGA=""
for _ in $(seq "$PROCS"); do CARGA="${CARGA}yes > /dev/null & "; done

echo "→ Cargando ${TASK##*/} con $PROCS procesos"
echo "  DEJA ESTA VENTANA ABIERTA. Ctrl+C para detener."
echo

aws ecs execute-command \
  --cluster "$CLUSTER" --task "$TASK" --container web --interactive \
  --command "/bin/sh -c '${CARGA}echo CARGA ACTIVA en \$(hostname); wait'"
