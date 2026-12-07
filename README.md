# cicd-docker-app — End-to-End CI/CD Pipeline for a Dockerized App

A flagship DevOps demo project that shows a complete, production-style delivery flow:

- A small Node.js (Express) web app with a real health endpoint
- Dockerized with a multi-stage `Dockerfile`
- Local dev with `docker-compose`
- GitHub Actions CI (lint + test on PRs/pushes)
- GitHub Actions CD (build image, tag with `sha`, Trivy scan, push to GHCR, deploy over SSH)
- Nginx reverse proxy in front of the app
- Simple rollback to the previous image tag (automatic on failed health check + manual script)

> Built to be easy to put on GitHub and demo in interviews: it proves CI/CD, Docker, Linux, and deployment fundamentals in one repo.

---

## What this project demonstrates

- **CI**: automated lint + tests on every pull request and push
- **Containerization**: multi-stage Docker build, non-root runtime image, healthcheck
- **Security**: Trivy image scan (fails build on HIGH/CRITICAL)
- **Registry**: image tagged with `latest` and immutable `sha-<commit>` and pushed to GHCR
- **CD**: GitHub Actions deploys to a Linux VM/EC2 over SSH using Docker Compose
- **Reverse proxy**: Nginx fronts the app on port 80
- **Reliability**: health-check gated deploy + rollback to previous image tag

---

## Architecture

```
Developer PR/push
      |
      v
GitHub Actions (CI)  ---> lint + test
      |
      v (push to main)
GitHub Actions (CD)  ---> build image ---> Trivy scan ---> push to GHCR
                                                              |
                                                              v (SSH)
                                                     Linux VM / EC2
                                                     /opt/cicd-docker-app
                                                              |
                                              docker compose pull && up -d
                                                              |
                                                Nginx (:80) -> app (:3000)
                                                              |
                                                   /health check + rollback
```

---

## Project structure

```
.
├── .github/workflows/
│   ├── ci.yml                 # PR/push: lint + test
│   └── cd.yml                 # main: build, scan, push, deploy
├── deploy/
│   └── .env.production.example
├── nginx/
│   └── nginx.conf             # reverse proxy config
├── scripts/
│   ├── deploy.sh              # pull + up + health check + record tag
│   ├── rollback.sh            # rollback to previous tag
│   └── server-setup.sh        # one-time Ubuntu/EC2 bootstrap
├── src/
│   ├── app.js                 # Express app
│   └── server.js              # server entry + graceful shutdown
├── tests/
│   └── app.test.js            # Jest + Supertest tests
├── .dockerignore
├── .env.example
├── docker-compose.yml         # local (builds image)
├── docker-compose.prod.yml    # server (pulls image from registry)
├── Dockerfile                 # multi-stage build
├── Makefile
└── package.json
```

---

## The app

Endpoints:

| Method | Path        | Description                         |
|--------|-------------|-------------------------------------|
| GET    | `/`         | Service info (name, version, build) |
| GET    | `/health`   | Health check (used by CD/compose)   |
| GET    | `/api/info` | Runtime info                        |
| POST   | `/api/echo` | Echoes JSON body                    |

Example:

```bash
curl http://localhost/health
# {"status":"ok","uptime":12.34,"version":"dev","build":"local","timestamp":"..."}
```

---

## Run locally (without Docker)

```bash
npm install
npm run dev
# http://localhost:3000/health
```

Run checks:

```bash
npm run lint
npm test
```

---

## Run locally with Docker Compose

```bash
cp .env.example .env   # optional, defaults work
docker compose up -d --build
curl http://localhost/health
```

This starts:
- `app` (Node.js, internal port 3000)
- `nginx` (reverse proxy, exposed on port 80 -> app)

Useful commands:

```bash
docker compose logs -f
docker compose ps
docker compose down
```

Or use the Makefile:

```bash
make docker-up
make docker-logs
make docker-down
```

---

## CI/CD (GitHub Actions)

### CI — `.github/workflows/ci.yml`
Triggers: pull requests to `main`/`master`, and pushes to `main`/`master`.

Steps:
1. Checkout
2. Setup Node 20 (with npm cache)
3. `npm ci`
4. `npm run lint`
5. `npm run test:ci`
6. Upload coverage artifact

### CD — `.github/workflows/cd.yml`
Triggers: push to `main` (and manual `workflow_dispatch`).

**Build, Scan & Push job:**
1. Build Docker image
2. Tag image as:
   - `latest` (default branch)
   - `sha-<full-commit-sha>` (immutable, used for deploy/rollback)
3. Scan image with **Trivy** (fails on HIGH/CRITICAL)
4. Push to **GHCR** (`ghcr.io/<owner>/<repo>`)

**Deploy job (SSH to Linux server):**
1. Copy `docker-compose.prod.yml`, `nginx/`, `scripts/` to `/opt/cicd-docker-app`
2. SSH into the server
3. Update `.env` with the new `IMAGE_TAG=sha-<commit>`
4. `docker login ghcr.io`
5. Run `scripts/deploy.sh` which:
   - pulls the new image
   - runs `docker compose up -d`
   - waits for `/health` to return OK
   - records the previous tag for rollback
   - **auto-rolls back** if the health check fails

---

## Setup: put this on your GitHub

1. Create a new **empty** GitHub repository (e.g. `cicd-docker-app`).
2. From this project directory:

```bash
git init
git add .
git commit -m "feat: initial end-to-end CI/CD docker app"
git branch -M main
git remote add origin https://github.com/<your-username>/cicd-docker-app.git
git push -u origin main
```

3. In your GitHub repo settings, make sure **Actions** are enabled.
4. GHCR images will be published to `ghcr.io/<your-username>/cicd-docker-app`.
   - For a public image: after the first push, set the package visibility to Public in GitHub Packages (optional).
   - For a private image: the deploy uses `GITHUB_TOKEN` to log in on the server.

---

## Setup: deploy target (Linux VM / AWS EC2)

### 1. Provision a small Linux VM
- Ubuntu 22.04+ (t2.micro/t3.micro is enough)
- Open inbound ports: **22** (SSH), **80** (HTTP) (and 443 if you add TLS later)

### 2. Bootstrap the server
SSH into the VM and run:

```bash
# copy scripts/server-setup.sh to the server, then:
sudo bash server-setup.sh
# or run the commands manually (installs Docker + compose plugin)
```

This installs Docker, enables it, and creates `/opt/cicd-docker-app`.

### 3. First-time server config
On the server:

```bash
cd /opt/cicd-docker-app
cp deploy/.env.production.example .env
# edit .env and set IMAGE_NAME=ghcr.io/<your-username>/<your-repo>
nano .env
```

Make sure the deploy user can run docker (re-login after `usermod -aG docker`).

### 4. Add GitHub Actions secrets
In your GitHub repo: **Settings → Secrets and variables → Actions → New repository secret**

| Secret           | Value                                      |
|------------------|--------------------------------------------|
| `SERVER_HOST`    | VM public IP or DNS                        |
| `SERVER_USER`    | SSH user (e.g. `ubuntu` / `ec2-user`)     |
| `SERVER_SSH_KEY` | Private SSH key contents (PEM)             |
| `SERVER_PORT`    | (optional) SSH port, default `22`          |

> The workflow uses `GITHUB_TOKEN` to authenticate to GHCR during deploy; no extra registry secret needed for GHCR.

### 5. Deploy
Push/merge to `main`. The CD workflow will build, scan, push, and deploy automatically.

Manual deploy on the server (if needed):

```bash
cd /opt/cicd-docker-app
# ensure .env has the right IMAGE_NAME/IMAGE_TAG
./scripts/deploy.sh
```

---

## Rollback

### Automatic
`scripts/deploy.sh` checks `http://localhost/health` after `docker compose up`. If it fails, it automatically rolls back to the previously recorded tag.

### Manual
On the server:

```bash
cd /opt/cicd-docker-app
./scripts/rollback.sh                 # roll back to previous tag
ROLLBACK_TAG=sha-<commit> ./scripts/rollback.sh   # roll back to a specific tag
```

The deploy script stores tag state in `/opt/cicd-docker-app/.deploy/`:
- `current_image_tag`
- `previous_image_tag`

---

## Configuration

Environment variables (`.env`):

| Variable      | Default             | Description                          |
|---------------|---------------------|--------------------------------------|
| `IMAGE_NAME`  | `cicd-docker-app`   | Image name (registry/repo for prod)  |
| `IMAGE_TAG`   | `local`             | Image tag (CD sets `sha-<commit>`)  |
| `APP_VERSION` | `dev`               | App version string                   |
| `BUILD_SHA`   | `local`             | Git SHA baked into the image         |
| `HOST_PORT`   | `80`                | Host port Nginx listens on           |

---

## Useful commands

```bash
# local
npm run lint
npm test
docker compose up -d --build
curl http://localhost/health

# server
cd /opt/cicd-docker-app
docker compose -f docker-compose.prod.yml --env-file .env ps
docker compose -f docker-compose.prod.yml --env-file .env logs -f app
./scripts/rollback.sh
```

---

## Notes / next improvements (nice interview talking points)

- Add HTTPS with Let's Encrypt (Certbot) + Nginx TLS config
- Add a `/ready` endpoint and separate liveness/readiness checks
- Push to Docker Hub instead of/alongside GHCR
- Use GitHub Environments with required reviewers for production deploys
- Add IaC (Terraform) to provision the EC2 + security group
- Add a staging environment and promote the same image tag to prod
- Add metrics (Prometheus) and structured logging

---

## License

MIT
