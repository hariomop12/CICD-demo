.PHONY: help install dev test lint lint-fix docker-build docker-up docker-down docker-logs deploy rollback clean

IMAGE_NAME ?= cicd-docker-app
IMAGE_TAG ?= local
APP_VERSION ?= dev
BUILD_SHA ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo local)

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

install: ## Install dependencies
	npm install

dev: ## Run locally (no docker)
	npm run dev

test: ## Run tests
	npm test

lint: ## Run linter
	npm run lint

lint-fix: ## Auto-fix lint issues
	npm run lint:fix

docker-build: ## Build docker image locally
	IMAGE_NAME=$(IMAGE_NAME) IMAGE_TAG=$(IMAGE_TAG) APP_VERSION=$(APP_VERSION) BUILD_SHA=$(BUILD_SHA) \
		docker compose build

docker-up: ## Start app + nginx locally
	IMAGE_NAME=$(IMAGE_NAME) IMAGE_TAG=$(IMAGE_TAG) APP_VERSION=$(APP_VERSION) BUILD_SHA=$(BUILD_SHA) \
		docker compose up -d --build
	@echo "App running at http://localhost:$${HOST_PORT:-80}"

docker-down: ## Stop local stack
	docker compose down

docker-logs: ## Tail logs
	docker compose logs -f

deploy: ## Deploy on server (run from /opt/cicd-docker-app on server)
	bash scripts/deploy.sh

rollback: ## Rollback on server (optionally ROLLBACK_TAG=sha-...)
	bash scripts/rollback.sh

clean: ## Remove node_modules and coverage
	rm -rf node_modules coverage
