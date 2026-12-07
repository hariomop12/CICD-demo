# Deployment Guide (Linux VM / AWS EC2)

This guide walks through deploying `cicd-docker-app` to a Linux server using the included GitHub Actions CD workflow.

## 1. Create a server

Example (AWS EC2):
- AMI: Ubuntu 22.04 LTS
- Instance type: t2.micro / t3.micro
- Security group inbound rules:
  - TCP 22 (SSH) from your IP
  - TCP 80 (HTTP) from 0.0.0.0/0
- Attach a key pair you control

## 2. Install Docker on the server

SSH in and run the bootstrap script from this repo:

```bash
sudo bash scripts/server-setup.sh
```

Or manually install Docker Engine + the Compose plugin (see Docker docs), then:

```bash
sudo usermod -aG docker $USER
# re-login
docker --version
docker compose version
```

## 3. Prepare the app directory

```bash
sudo mkdir -p /opt/cicd-docker-app
sudo chown -R $USER:$USER /opt/cicd-docker-app
cd /opt/cicd-docker-app
```

The CD workflow copies the needed files (`docker-compose.prod.yml`, `nginx/`, `scripts/`, `deploy/`) on deploy. You can also copy them manually for the first run.

Create the env file:

```bash
cp deploy/.env.production.example .env
nano .env
```

Set at minimum:

```env
IMAGE_NAME=ghcr.io/<your-github-username>/<your-repo>
IMAGE_TAG=latest
HOST_PORT=80
```

## 4. Configure GitHub secrets

Repo → Settings → Secrets and variables → Actions:

- `SERVER_HOST` – server public IP/DNS
- `SERVER_USER` – e.g. `ubuntu`
- `SERVER_SSH_KEY` – private key (PEM) contents
- `SERVER_PORT` – optional, defaults to 22

## 5. First deploy

Push to `main`. The `CD` workflow will:
- build and scan the image
- push to GHCR as `latest` and `sha-<commit>`
- copy deploy files to `/opt/cicd-docker-app`
- SSH in, pull the `sha-<commit>` image, and run `docker compose up -d`
- verify `http://localhost/health`

Check the Actions tab for logs.

## 6. Verify on the server

```bash
cd /opt/cicd-docker-app
docker compose -f docker-compose.prod.yml --env-file .env ps
docker compose -f docker-compose.prod.yml --env-file .env logs -f
curl http://localhost/health
```

From your machine:

```bash
curl http://<SERVER_HOST>/health
```

## 7. Rollback

Automatic: if health check fails during deploy, `deploy.sh` rolls back to the previous tag.

Manual:

```bash
cd /opt/cicd-docker-app
./scripts/rollback.sh
# or a specific version
ROLLBACK_TAG=sha-<full-commit-sha> ./scripts/rollback.sh
```

## 8. Common issues

- **Permission denied on docker**: re-login after adding user to `docker` group (`newgrp docker`).
- **GHCR pull denied**: make sure the package is public, or the workflow's `docker login` step ran (it uses `GITHUB_TOKEN`). For manual pulls of a private image, use a PAT with `read:packages`.
- **Health check fails**: check `docker compose ... logs app` and confirm the app listens on 3000.
- **Port 80 in use**: change `HOST_PORT` in `.env` and redeploy.
