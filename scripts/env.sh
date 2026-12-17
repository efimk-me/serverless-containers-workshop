#!/usr/bin/env bash
# Usage:  source scripts/env.sh
# Loads the CloudFormation stack outputs into shell variables, so commands in the guide stay short.
STACK=${STACK:-uptime-monitor}
_out() { aws cloudformation describe-stacks --stack-name "$STACK" \
          --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text 2>/dev/null; }

export API_URL=$(_out ApiUrl)
export TABLE_NAME=$(_out TableName)
export API_FN=$(_out ApiFunctionName)
KEY_ID=$(_out ApiKeyId)
[ -n "$KEY_ID" ] && export API_KEY=$(aws apigateway get-api-key --api-key "$KEY_ID" --include-value --query value --output text)
export AWS_REGION=${AWS_REGION:-$(aws configure get region)}

for v in API_URL API_KEY TABLE_NAME API_FN; do
  val=$(printenv "$v"); printf "  %-11s %s\n" "$v" "${val:-(not deployed yet)}"
done
