#!/usr/bin/env bash
set -euo pipefail

# Rollback to the previously deployed image tag.
# Usage:
#   ./scripts/rollback.sh            # rolls back to last known good tag
#   ROLLBACK_TAG=sha-<commit> ./scripts/rollback.sh

COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
ENV_FILE="${ENV_FILE:-.env}"
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${APP_DIR}/.deploy"
PREVIOUS_TAG_FILE="${STATE_DIR}/previous_image_tag"
CURRENT_TAG_FILE="${STATE_DIR}/current_image_tag"
HEALTH_URL="${HEALTH_URL:-http://localhost/health}"

cd "$APP_DIR"

if [ ! -f "$ENV_FILE" ]; then
  echo "ERROR: $ENV_FILE not found."
  exit 1
fi

if [ -z "${ROLLBACK_TAG:-}" ]; then
  if [ ! -f "$PREVIOUS_TAG_FILE" ]; then
    echo "ERROR: No previous tag recorded. Set ROLLBACK_TAG=<tag> manually."
    exit 1
  fi
  ROLLBACK_TAG="$(cat "$PREVIOUS_TAG_FILE")"
fi

echo "==> Rolling back to tag: ${ROLLBACK_TAG}"

# Update .env
if grep -q '^IMAGE_TAG=' "$ENV_FILE"; then
  sed -i "s|^IMAGE_TAG=.*|IMAGE_TAG=${ROLLBACK_TAG}|" "$ENV_FILE"
else
  echo "IMAGE_TAG=${ROLLBACK_TAG}" >> "$ENV_FILE"
fi

# Load env
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

echo "==> Pulling rollback image ${IMAGE_NAME}:${IMAGE_TAG}..."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" pull app

echo "==> Starting services..."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d --remove-orphans

echo "==> Waiting for health check..."
ATTEMPTS=30
SLEEP=2
for i in $(seq 1 "$ATTEMPTS"); do
  if curl -fsS "$HEALTH_URL" > /dev/null 2>&1; then
    echo "==> Rollback successful. Now running tag: ${ROLLBACK_TAG}"
    echo "$ROLLBACK_TAG" > "$CURRENT_TAG_FILE"
    exit 0
  fi
  echo "    waiting... ($i/$ATTEMPTS)"
  sleep "$SLEEP"
done

echo "ERROR: Rollback health check failed."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" logs --tail=100 app || true
exit 1
