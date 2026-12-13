#!/usr/bin/env bash
# Deletes EVERYTHING created in the workshop. Safe to run more than once.
set -uo pipefail
cd "$(dirname "$0")/.."
STACK=${STACK:-uptime-monitor}
source scripts/env.sh >/dev/null 2>&1 || true

echo "== ECS: stop tasks, delete cluster, deregister task definitions"
for t in $(aws ecs list-tasks --cluster uptime --query 'taskArns[]' --output text 2>/dev/null); do
  aws ecs stop-task --cluster uptime --task "$t" >/dev/null; done
aws ecs delete-cluster --cluster uptime >/dev/null 2>&1 && echo "  cluster deleted"
for td in $(aws ecs list-task-definitions --family-prefix uptime-report --query 'taskDefinitionArns[]' --output text 2>/dev/null); do
  aws ecs deregister-task-definition --task-definition "$td" >/dev/null; done

echo "== ECR: delete repository and images"
aws ecr delete-repository --repository-name uptime-report --force >/dev/null 2>&1 && echo "  repo deleted"

echo "== S3: empty the reports bucket (CloudFormation can't delete a non-empty bucket)"
[ -n "${REPORTS_BUCKET:-}" ] && aws s3 rm "s3://$REPORTS_BUCKET" --recursive >/dev/null 2>&1 && echo "  bucket emptied"

echo "== CloudFormation: delete the SAM stack"
sam delete --stack-name "$STACK" --no-prompts

echo -e "\nDone. Double-check in the console: Billing → Bills, and CloudFormation → Stacks."
