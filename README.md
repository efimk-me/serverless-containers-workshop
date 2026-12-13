# Serverless & Containers Workshop · Session 7

📖 **Full guide:** https://having-fun-serverless.github.io/serverless-containers-workshop/

An architecture workshop where we build an **Uptime Monitor** with Lambda, API Gateway, EventBridge, Docker, ECR and ECS Fargate.
The code is already written. The focus is on **the decisions**: why we chose each component, the alternatives, and the cost.

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/having-fun-serverless/serverless-containers-workshop)

## Repo layout

```text
templates/        SAM templates, one per stage (each one = previous + new resources)
  01-api.yaml             API Gateway + Lambda + DynamoDB
  02-events.yaml          + EventBridge Scheduler + Event Bus rule
  03-container-infra.yaml + S3 bucket, IAM roles, log group for the Fargate job
src/              Lambda functions (api, checker, notifier)
report/           Container: Dockerfile + report job + ECS task definition template
scripts/          check-env, env loader, cold-start & load demos, Fargate fallback, cleanup
tests/            Local tests (pytest + moto), no AWS account needed
docs/             The workshop guide (MkDocs → GitHub Pages)
```

## Quick start

```bash
scripts/check-env.sh
sam build -t templates/01-api.yaml && sam deploy
source scripts/env.sh
```

## Cleanup

```bash
scripts/cleanup.sh
```

## Working on the guide

```bash
pip install mkdocs-material
mkdocs serve
```
