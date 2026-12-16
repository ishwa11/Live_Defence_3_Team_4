#!/bin/bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: preflight.sh <expected-account-id> <aws-region> <ec2-instance-id>" >&2
  exit 2
fi
EXPECTED_ACCOUNT="$1"
REGION="$2"
INSTANCE_ID="$3"
[[ "$EXPECTED_ACCOUNT" =~ ^[0-9]{12}$ ]] || { echo "Invalid expected AWS account ID." >&2; exit 2; }
[[ "$INSTANCE_ID" =~ ^i-[0-9a-fA-F]+$ ]] || { echo "Invalid EC2 instance ID." >&2; exit 2; }

ACTUAL_ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
[[ "$ACTUAL_ACCOUNT" == "$EXPECTED_ACCOUNT" ]] || { echo "AWS account mismatch: expected $EXPECTED_ACCOUNT, got $ACTUAL_ACCOUNT" >&2; exit 1; }
STATE=$(aws ec2 describe-instances --region "$REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].State.Name' --output text)
[[ "$STATE" == "running" ]] || { echo "EC2 must be running; current state is $STATE" >&2; exit 1; }
PING=$(aws ssm describe-instance-information --region "$REGION" --filters "Key=InstanceIds,Values=${INSTANCE_ID}" --query 'InstanceInformationList[0].PingStatus' --output text)
[[ "$PING" == "Online" ]] || { echo "EC2 must be SSM Online; current status is $PING" >&2; exit 1; }

echo "Preflight passed: account=$ACTUAL_ACCOUNT region=$REGION instance=$INSTANCE_ID ssm=$PING"
