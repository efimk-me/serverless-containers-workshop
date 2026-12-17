# Serverless Workshop · Session 7

📖 **Full guide:** https://having-fun-serverless.github.io/serverless-containers-workshop/

An architecture workshop where we build the API of an **Uptime Monitor** with API Gateway, Lambda and DynamoDB.
The code is already written. The focus is on **the decisions**: why we chose each component, the alternatives, and the cost.

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/having-fun-serverless/serverless-containers-workshop)

## Repo layout

```text
templates/01-api.yaml   SAM template: API Gateway + Lambda + DynamoDB
src/api/                The Lambda function
scripts/                check-env, env loader, cold-start demo, cleanup
tests/                  Local tests (pytest + moto), no AWS account needed
docs/                   The workshop guide and slides (MkDocs → GitHub Pages)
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
