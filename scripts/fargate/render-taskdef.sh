#!/usr/bin/env bash
# Fills the ${...} placeholders in report/taskdef.template.json from your shell variables.
# Usage: source scripts/env.sh && scripts/fargate/render-taskdef.sh > /tmp/taskdef.json
set -euo pipefail
python3 -c 'import os,sys; print(os.path.expandvars(open(sys.argv[1]).read()))' report/taskdef.template.json
