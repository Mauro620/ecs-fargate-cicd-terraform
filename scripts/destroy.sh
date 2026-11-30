#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

cat <<'MSG'
Se destruira TODA la infraestructura gestionada por Terraform.
NO se borran:
  - el bucket del estado remoto (creado fuera de Terraform)
  - nada mas en AWS; la conexion de CodeStar se destruye con Terraform (si quedo PENDING, borrala en la consola si falla)
  - el CNAME en el proveedor DNS (queda apuntando a un ALB inexistente)
MSG
read -r -p "Escribe 'destruir' para continuar: " ans
[[ "$ans" == "destruir" ]] || { echo "Cancelado"; exit 1; }

terraform -chdir=terraform destroy -auto-approve
