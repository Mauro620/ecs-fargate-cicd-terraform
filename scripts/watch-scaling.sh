#!/usr/bin/env bash
# Muestra en vivo el escalado del servicio. Util para grabar el video.
CLUSTER="${CLUSTER:-ecs-fargate-cicd-cluster}"
SERVICE="${SERVICE:-ecs-fargate-cicd-service}"

watch -n 20 "aws ecs describe-services --cluster $CLUSTER --services $SERVICE \
  --query 'services[0].{deseadas:desiredCount,corriendo:runningCount,pendientes:pendingCount}' \
  --output table"
