#!/usr/bin/env bash
# Despliegue completo desde cero.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "━━ 1/5 terraform init"
terraform -chdir=terraform init

echo "━━ 2/5 Crear solo el repositorio ECR (la imagen debe existir antes del servicio)"
terraform -chdir=terraform apply -auto-approve -target=aws_ecr_repository.app

echo "━━ 3/5 Construir y publicar la primera imagen"
./scripts/build-and-push.sh

echo "━━ 4/5 Resto de la infraestructura"
terraform -chdir=terraform apply -auto-approve

echo "━━ 5/5 Outputs"
terraform -chdir=terraform output

echo
echo "PENDIENTE MANUAL: autorizar la conexion de GitHub (consola → Developer Tools → Connections)"
echo "PENDIENTE MANUAL: crear el CNAME → ver dns_cname_target"
