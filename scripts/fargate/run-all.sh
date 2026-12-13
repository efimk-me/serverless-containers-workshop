#!/usr/bin/env bash
# FALLBACK ONLY — the same commands as in the stage 3 guide, in one go.
# Use it if you fell behind; otherwise type the commands yourself and read what each one returns.
set -euo pipefail
cd "$(dirname "$0")/../.."
source scripts/env.sh >/dev/null

echo "== 1. ECR repository"
aws ecr describe-repositories --repository-names "$ECR_REPO" >/dev/null 2>&1 \
  || aws ecr create-repository --repository-name "$ECR_REPO" --image-scanning-configuration scanOnPush=true >/dev/null

echo "== 2. build + push image"
aws ecr get-login-password | docker login --username AWS --password-stdin "${ECR_URI%%/*}"
docker build --platform linux/amd64 -t "$ECR_URI:v1" report/
docker push "$ECR_URI:v1"

echo "== 3. ECS cluster"
aws ecs create-cluster --cluster-name uptime >/dev/null

echo "== 4. task definition"
scripts/fargate/render-taskdef.sh > /tmp/taskdef.json
aws ecs register-task-definition --cli-input-json file:///tmp/taskdef.json >/dev/null

echo "== 5. run task on Fargate (default VPC, public subnet)"
SUBNET=$(aws ec2 describe-subnets --filters Name=default-for-az,Values=true --query 'Subnets[0].SubnetId' --output text)
TASK_ARN=$(aws ecs run-task --cluster uptime --launch-type FARGATE --task-definition uptime-report \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNET],assignPublicIp=ENABLED}" \
  --query 'tasks[0].taskArn' --output text)
echo "task: $TASK_ARN"
aws ecs wait tasks-stopped --cluster uptime --tasks "$TASK_ARN"
aws ecs describe-tasks --cluster uptime --tasks "$TASK_ARN" \
  --query 'tasks[0].{status:lastStatus,exitCode:containers[0].exitCode,reason:stoppedReason}'
