#!/bin/bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: rollback.sh <previous-version> <releases-bucket> <ec2-instance-id>" >&2
  exit 2
fi
PREVIOUS_VERSION="$1"
BUCKET="$2"
INSTANCE_ID="$3"
ARTIFACT_NAME="servicedesk-pro-${PREVIOUS_VERSION}.zip"
S3_KEY="releases/v${PREVIOUS_VERSION}/${ARTIFACT_NAME}"

[[ "$PREVIOUS_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid previous version." >&2; exit 2; }
[[ "$BUCKET" =~ ^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$ ]] || { echo "Invalid S3 bucket name." >&2; exit 2; }
[[ "$INSTANCE_ID" =~ ^i-[0-9a-fA-F]+$ ]] || { echo "Invalid EC2 instance ID." >&2; exit 2; }
CHECKSUM=$(aws s3 cp "s3://${BUCKET}/${S3_KEY}.sha256" - | awk '{print $1}')
[[ "$CHECKSUM" =~ ^[a-fA-F0-9]{64}$ ]] || { echo "Missing or invalid checksum for retained artifact." >&2; exit 2; }

REMOTE_PARAMETERS=$(python3 - "$BUCKET" "$S3_KEY" "$PREVIOUS_VERSION" "$CHECKSUM" <<'PY'
import json, sys
bucket, key, version, checksum = sys.argv[1:]
release = f"/var/www/servicedesk/releases/v{version}"
commands = [
    "set -euo pipefail",
    f"mkdir -p {release}",
    f"aws s3 cp s3://{bucket}/{key} /tmp/servicedesk-rollback.zip",
    f"echo '{checksum}  /tmp/servicedesk-rollback.zip' | sha256sum -c -",
    f"unzip -o /tmp/servicedesk-rollback.zip -d {release}",
    f"test -s {release}/index.html",
    "nginx -t",
    f"ln -sfn {release} /var/www/servicedesk/current.next",
    "mv -Tf /var/www/servicedesk/current.next /var/www/servicedesk/current",
    "nginx -t && systemctl reload nginx",
    "curl --fail --silent --show-error http://127.0.0.1/ >/dev/null"
]
print(json.dumps({"commands": commands}, separators=(",", ":")))
PY
)

COMMAND_ID=$(aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --document-name "AWS-RunShellScript" \
  --parameters "$REMOTE_PARAMETERS" \
  --comment "Rollback ServiceDesk Pro to v${PREVIOUS_VERSION}" \
  --query 'Command.CommandId' --output text)
echo "SSM rollback command: $COMMAND_ID"
"$(dirname "$0")/ssm-wait.sh" "$COMMAND_ID" "$INSTANCE_ID" 900
printf 'Rollback verification succeeded: version=%s instance=%s command=%s\n' "$PREVIOUS_VERSION" "$INSTANCE_ID" "$COMMAND_ID"
