#!/bin/bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: ssm-wait.sh <command-id> <instance-id> [timeout-seconds]" >&2
  exit 2
fi
COMMAND_ID="$1"
INSTANCE_ID="$2"
TIMEOUT_SECONDS="${3:-600}"
[[ "$TIMEOUT_SECONDS" =~ ^[0-9]+$ ]] || { echo "Timeout must be a positive integer." >&2; exit 2; }
STARTED_AT=$(date +%s)

while true; do
  STATUS=$(aws ssm list-command-invocations \
    --command-id "$COMMAND_ID" \
    --instance-id "$INSTANCE_ID" \
    --query 'CommandInvocations[0].Status' \
    --output text 2>/dev/null || true)
  case "$STATUS" in
    Success)
      aws ssm list-command-invocations --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" --details
      exit 0
      ;;
    Failed|Cancelled|TimedOut|Cancelling)
      aws ssm list-command-invocations --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" --details || true
      echo "SSM command finished with status: $STATUS" >&2
      exit 1
      ;;
    Pending|InProgress|Delayed|"") ;;
    *) echo "Unexpected SSM status: $STATUS" >&2; exit 1 ;;
  esac
  if (( $(date +%s) - STARTED_AT >= TIMEOUT_SECONDS )); then
    echo "Timed out waiting for SSM command $COMMAND_ID." >&2
    exit 1
  fi
  sleep 5
done
