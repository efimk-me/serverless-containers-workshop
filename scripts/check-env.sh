#!/usr/bin/env bash
# Pre-flight check — run this before the workshop starts.
ok()   { printf "  \033[32m✔\033[0m %s\n" "$1"; }
bad()  { printf "  \033[31m✘\033[0m %s\n" "$1"; FAILED=1; }
FAILED=0
echo "Checking your workshop environment..."
command -v aws    >/dev/null && ok "aws cli  $(aws --version 2>&1 | cut -d' ' -f1)" || bad "aws cli missing"
command -v sam    >/dev/null && ok "sam cli  $(sam --version)"                       || bad "sam cli missing"
docker info >/dev/null 2>&1  && ok "docker   $(docker --version | cut -d, -f1)"     || bad "docker is not running"
REGION=$(aws configure get region || echo "${AWS_REGION:-}")
[ -n "$REGION" ] && ok "region   $REGION" || bad "no region set (export AWS_REGION=eu-central-1)"
if ID=$(aws sts get-caller-identity --query Arn --output text 2>/dev/null); then
  ok "logged in as $ID"
  case "$ID" in *":root") bad "you are using the ROOT user — create an IAM user / Identity Center user instead";; esac
else
  bad "not logged in to AWS (see the pre-work page: aws login --remote)"
fi
LIMIT=$(aws lambda get-account-settings --query AccountLimit.ConcurrentExecutions --output text 2>/dev/null)
[ -n "$LIMIT" ] && ok "Lambda concurrency limit in this account: $LIMIT  (remember this number!)"
[ "$FAILED" = 0 ] && echo -e "\nAll good — see you in class 🚀" || { echo -e "\nFix the ✘ items above."; exit 1; }
