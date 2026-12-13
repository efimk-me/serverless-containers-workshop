#!/usr/bin/env bash
# Calls /health a few times and prints how long each call took.
# Run it twice: right after a deploy (cold) and again a few seconds later (warm).
: "${API_URL:?run 'source scripts/env.sh' first}"
for i in 1 2 3 4 5; do
  curl -s -o /tmp/health.json -w "call $i: %{time_total}s  " "$API_URL/health"
  cat /tmp/health.json; echo
done
