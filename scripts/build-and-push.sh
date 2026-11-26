#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

REGION="${AWS_REGION:-us-east-1}"
PROJECT="${PROJECT:-ecs-fargate-cicd}"
REPO="${PROJECT}-app"
TAG="${1:-$(git rev-parse --short HEAD 2>/dev/null || date +%Y%m%d%H%M%S)}"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"
URI="${REGISTRY}/${REPO}"

echo "→ Login en ECR"
aws ecr get-login-password --region "$REGION" \
  | docker login --username AWS --password-stdin "$REGISTRY"

echo "→ Build ${URI}:${TAG}"
docker build --platform linux/amd64 \
  -t "${URI}:${TAG}" -t "${URI}:latest" ./app

echo "→ Push"
docker push "${URI}:${TAG}"
docker push "${URI}:latest"

echo "✓ Publicada: ${URI}:${TAG}"