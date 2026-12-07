#!/usr/bin/env bash
set -euo pipefail

# Deploy script for the production server.
# Usage: ./scripts/deploy.sh
# Expects: docker-compose.prod.yml and .env in the current directory (/opt/cicd-docker-app)

COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
ENV_FILE="${ENV_FILE:-.env}"
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${APP_DIR}/.deploy"
PREVIOUS_TAG_FILE="${STATE_DIR}/previous_image_tag"
CURRENT_TAG_FILE="${STATE_DIR}/current_image_tag"
HEALTH_URL="${HEALTH_URL:-http://localhost/health}"

cd "$APP_DIR"

if [ ! -f "$ENV_FILE" ]; then
  echo "ERROR: $ENV_FILE not found. Copy deploy/.env.production.example to .env and configure it."
  exit 1
fi

mkdir -p "$STATE_DIR"

# Load env
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

: "${IMAGE_NAME:?IMAGE_NAME is required}"
: "${IMAGE_TAG:?IMAGE_TAG is required}"

CURRENT_IMAGE="${IMAGE_NAME}:${IMAGE_TAG}"
echo "==> Deploying ${CURRENT_IMAGE}"

# Save previous tag for rollback (only if a container is already running)
if [ -f "$CURRENT_TAG_FILE" ]; then
  cp "$CURRENT_TAG_FILE" "$PREVIOUS_TAG_FILE"
  echo "==> Previous tag saved: $(cat "$PREVIOUS_TAG_FILE")"
fi

echo "==> Pulling image..."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" pull app

echo "==> Starting services..."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d --remove-orphans

echo "==> Waiting for health check at ${HEALTH_URL} ..."
ATTEMPTS=30
SLEEP=2
ok=false
for i in $(seq 1 "$ATTEMPTS"); do
  if curl -fsS "$HEALTH_URL" > /dev/null 2>&1; then
    echo "==> Health check passed (attempt $i)."
    ok=true
    break
  fi
  echo "    waiting... ($i/$ATTEMPTS)"
  sleep "$SLEEP"
done

if [ "$ok" != "true" ]; then
  echo "ERROR: Health check failed after $((ATTEMPTS * SLEEP))s."
  echo "==> Showing recent logs:"
  docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" logs --tail=100 app || true
  if [ -f "$PREVIOUS_TAG_FILE" ]; then
    echo "==> Attempting automatic rollback..."
    PREV_TAG="$(cat "$PREVIOUS_TAG_FILE")"
    export ROLLBACK_TAG="$PREV_TAG"
    "${APP_DIR}/scripts/rollback.sh" || true
  fi
  exit 1
fi

# Record current tag
echo "$IMAGE_TAG" > "$CURRENT_TAG_FILE"
echo "==> Deploy successful. Current tag: $IMAGE_TAG"

# Clean up old dangling images (safe)
docker image prune -f >/dev/null 2>&1 || true

echo "==> Done."
