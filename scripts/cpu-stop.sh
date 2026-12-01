#!/usr/bin/env bash
# Detiene la carga de CPU en todas las tareas.
set -euo pipefail
CLUSTER="${CLUSTER:-ecs-fargate-cicd-cluster}"
SERVICE="${SERVICE:-ecs-fargate-cicd-service}"

for T in $(aws ecs list-tasks --cluster "$CLUSTER" --service-name "$SERVICE" \
             --query 'taskArns[]' --output text); do
  echo "→ Parando carga en ${T##*/}"
  aws ecs execute-command --cluster "$CLUSTER" --task "$T" --container web \
    --interactive --command "/bin/sh -c 'pkill yes; echo detenida'" || true
done
