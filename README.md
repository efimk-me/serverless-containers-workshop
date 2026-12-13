# Serverless & Containers Workshop · מפגש 7

📖 **המדריך המלא:** https://having-fun-serverless.github.io/serverless-containers-workshop/

וורקשופ ארכיטקטורה שבו בונים **Uptime Monitor** עם Lambda, API Gateway, EventBridge, Docker, ECR ו-ECS Fargate.
הקוד כבר כתוב. הדגש הוא על **ההחלטות**: למה בחרנו כל רכיב, מה החלופות, ומה המחיר.

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/having-fun-serverless/serverless-containers-workshop)

## מבנה הריפו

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

## התחלה מהירה

```bash
scripts/check-env.sh
sam build -t templates/01-api.yaml && sam deploy
source scripts/env.sh
```

## ניקוי

```bash
scripts/cleanup.sh
```

## פיתוח המדריך

```bash
pip install mkdocs-material
mkdocs serve
```
