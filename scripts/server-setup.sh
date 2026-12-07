#!/usr/bin/env bash
set -euo pipefail

# One-time bootstrap script for an Ubuntu/Debian Linux VM (e.g. EC2).
# Run as a user with sudo privileges:
#   curl -fsSL <raw-url-to-this-script> | bash
# Or copy it to the server and run: sudo bash scripts/server-setup.sh

APP_DIR="${APP_DIR:-/opt/cicd-docker-app}"
DEPLOY_USER="${DEPLOY_USER:-$USER}"

echo "==> Updating packages..."
sudo apt-get update -y
sudo apt-get install -y ca-certificates curl gnupg lsb-release git

echo "==> Installing Docker (official repo)..."
if ! command -v docker >/dev/null 2>&1; then
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
  sudo apt-get update -y
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "Docker already installed."
fi

echo "==> Enabling Docker service..."
sudo systemctl enable --now docker

echo "==> Adding ${DEPLOY_USER} to docker group (re-login required)..."
sudo usermod -aG docker "$DEPLOY_USER" || true

echo "==> Creating app directory at ${APP_DIR}..."
sudo mkdir -p "$APP_DIR"
sudo chown -R "$DEPLOY_USER":"$DEPLOY_USER" "$APP_DIR"

echo "==> Done."
echo "Next steps:"
echo "  1. Re-login so docker group applies (or run: newgrp docker)"
echo "  2. Copy docker-compose.prod.yml, nginx/, scripts/, deploy/.env.production.example to ${APP_DIR}"
echo "  3. Create ${APP_DIR}/.env from deploy/.env.production.example"
echo "  4. Add GitHub Actions secrets: SERVER_HOST, SERVER_USER, SERVER_SSH_KEY, (optional) SERVER_PORT"
