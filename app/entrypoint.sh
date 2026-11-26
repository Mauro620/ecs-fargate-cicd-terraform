#!/bin/sh
set -e

DOCROOT="/usr/local/apache2/htdocs"

TASK_ID="local"
AZ="local"

# Esta variable solo existe dentro de Fargate.
if [ -n "$ECS_CONTAINER_METADATA_URI_V4" ]; then
  META=$(curl -s --max-time 3 "${ECS_CONTAINER_METADATA_URI_V4}/task" || echo "")
  if [ -n "$META" ]; then
    TASK_ARN=$(echo "$META" | jq -r '.TaskARN // empty')
    TASK_ID=$(echo "$TASK_ARN" | awk -F/ '{print $NF}')
    AZ=$(echo "$META" | jq -r '.AvailabilityZone // empty')
  fi
fi

sed -e "s|__TASK_ID__|${TASK_ID}|g" \
    -e "s|__AZ__|${AZ}|g" \
    -e "s|__BUILD_TAG__|${BUILD_TAG:-dev}|g" \
    /opt/index.html.template > "${DOCROOT}/index.html"

# Endpoint de salud para el Target Group (numeral 2)
echo "ok" > "${DOCROOT}/health"

echo "Task: ${TASK_ID} | AZ: ${AZ} | Build: ${BUILD_TAG:-dev}"

exec "$@"
