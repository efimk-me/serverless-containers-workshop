#!/usr/bin/env bash
# Usage:  source scripts/env.sh
# Loads the CloudFormation stack outputs into shell variables, so commands in the guide stay short.
STACK=${STACK:-uptime-monitor}
_out() { aws cloudformation describe-stacks --stack-name "$STACK" \
          --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text 2>/dev/null; }

export API_URL=$(_out ApiUrl)
export TABLE_NAME=$(_out TableName)
export API_FN=$(_out ApiFunctionName)
export CHECKER_FN=$(_out CheckerFunctionName)
export NOTIFIER_FN=$(_out NotifierFunctionName)
KEY_ID=$(_out ApiKeyId)
[ -n "$KEY_ID" ] && export API_KEY=$(aws apigateway get-api-key --api-key "$KEY_ID" --include-value --query value --output text)
export REPORTS_BUCKET=$(_out ReportsBucketName)
export TASK_EXEC_ROLE_ARN=$(_out TaskExecutionRoleArn)
export TASK_ROLE_ARN=$(_out TaskRoleArn)
export REPORT_LOG_GROUP=$(_out ReportLogGroupName)
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export AWS_REGION=${AWS_REGION:-$(aws configure get region)}
export ECR_REPO=uptime-report
export ECR_URI="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$ECR_REPO"

for v in API_URL API_KEY TABLE_NAME REPORTS_BUCKET ECR_URI; do
  val=$(printenv "$v"); printf "  %-15s %s\n" "$v" "${val:-(not deployed yet)}"
done
