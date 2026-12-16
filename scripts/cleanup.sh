#!/usr/bin/env bash
# Deletes EVERYTHING created in the workshop and checks that nothing is left.
# Safe to run at any stage, and more than once.
#
#   scripts/cleanup.sh                        # the workshop's resources
#   scripts/cleanup.sh --include-sam-bucket   # also SAM's shared helper stack (only if you use SAM for nothing else)
set -uo pipefail
cd "$(dirname "$0")/.."
STACK=${STACK:-uptime-monitor}
INCLUDE_SAM_BUCKET=0
[ "${1:-}" = "--include-sam-bucket" ] && INCLUDE_SAM_BUCKET=1
source scripts/env.sh >/dev/null 2>&1 || true

echo "== ECS: stop tasks, delete cluster, deregister task definitions"
for t in $(aws ecs list-tasks --cluster uptime --query 'taskArns[]' --output text 2>/dev/null); do
  aws ecs stop-task --cluster uptime --task "$t" >/dev/null; done
for td in $(aws ecs list-task-definitions --family-prefix uptime-report --query 'taskDefinitionArns[]' --output text 2>/dev/null); do
  aws ecs deregister-task-definition --task-definition "$td" >/dev/null
  aws ecs delete-task-definitions --task-definitions "$td" >/dev/null 2>&1; done
aws ecs delete-cluster --cluster uptime >/dev/null 2>&1 && echo "  cluster deleted"

echo "== ECR: delete repository and images"
aws ecr delete-repository --repository-name uptime-report --force >/dev/null 2>&1 && echo "  repo deleted"

echo "== S3: empty the reports bucket (CloudFormation can't delete a non-empty bucket)"
[ -n "${REPORTS_BUCKET:-}" ] && aws s3 rm "s3://$REPORTS_BUCKET" --recursive >/dev/null 2>&1 && echo "  bucket emptied"

echo "== CloudFormation: delete the SAM stack (and the build files SAM uploaded for it)"
if aws cloudformation describe-stacks --stack-name "$STACK" >/dev/null 2>&1; then
  sam delete --stack-name "$STACK" --no-prompts
else
  echo "  no stack $STACK"
fi

echo "== CloudWatch Logs: delete log groups the Lambdas created on their own"
for lg in $(aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/$STACK-" \
              --query 'logGroups[].logGroupName' --output text 2>/dev/null); do
  aws logs delete-log-group --log-group-name "$lg" && echo "  deleted $lg"; done

if [ "$INCLUDE_SAM_BUCKET" = 1 ]; then
  echo "== SAM helper stack (aws-sam-cli-managed-default)"
  SAM_BUCKET=$(aws cloudformation describe-stack-resource --stack-name aws-sam-cli-managed-default \
                 --logical-resource-id SamCliSourceBucket \
                 --query StackResourceDetail.PhysicalResourceId --output text 2>/dev/null)
  if [ -n "$SAM_BUCKET" ] && [ "$SAM_BUCKET" != "None" ]; then
    # The bucket is versioned: delete every object version and delete marker, then the stack.
    python3 - "$SAM_BUCKET" <<'PY'
import sys, boto3
boto3.resource("s3").Bucket(sys.argv[1]).object_versions.delete()
PY
    aws cloudformation delete-stack --stack-name aws-sam-cli-managed-default
    aws cloudformation wait stack-delete-complete --stack-name aws-sam-cli-managed-default && echo "  deleted"
  else
    echo "  not found"
  fi
fi

echo -e "\n== Verify: is anything left?"
LEFT=0
pass() { printf "  \033[32m✔\033[0m %s\n" "$1"; }
no()  { printf "  \033[31m✘\033[0m %s\n" "$1"; LEFT=1; }
aws cloudformation describe-stacks --stack-name "$STACK" >/dev/null 2>&1 \
  && no "stack $STACK still exists (CloudFormation → Stacks → Events shows why)" || pass "no CloudFormation stack $STACK"
[ "$(aws ecs describe-clusters --clusters uptime --query 'clusters[?status==`ACTIVE`] | length(@)' --output text 2>/dev/null)" = "1" ] \
  && no "ECS cluster uptime still exists (a task may still be stopping: run again in a minute)" || pass "no ECS cluster uptime"
aws ecr describe-repositories --repository-names uptime-report >/dev/null 2>&1 \
  && no "ECR repository uptime-report still exists" || pass "no ECR repository uptime-report"
LG=$(aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/$STACK-" --query 'length(logGroups)' --output text 2>/dev/null)
LG2=$(aws logs describe-log-groups --log-group-name-prefix "/ecs/$STACK-" --query 'length(logGroups)' --output text 2>/dev/null)
[ "${LG:-0}" = "0" ] && [ "${LG2:-0}" = "0" ] && pass "no workshop log groups" || no "workshop log groups are still there: run the script again"

if [ "$LEFT" = 0 ]; then
  echo -e "\nThe account is back to how it was before the workshop. Stop your Codespace too."
else
  echo -e "\nSomething is left (✘ above). Run scripts/cleanup.sh again, or ask the instructor."; exit 1
fi
