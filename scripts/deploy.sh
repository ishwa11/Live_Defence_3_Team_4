#!/bin/bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: deploy.sh <artifact-zip> <releases-bucket> <ec2-instance-id>" >&2
  exit 2
fi

ARTIFACT=$(realpath "$1")
BUCKET="$2"
INSTANCE_ID="$3"
VERSION=$(tr -d '\r\n' < VERSION)
ARTIFACT_NAME=$(basename "$ARTIFACT")
S3_KEY="releases/v${VERSION}/${ARTIFACT_NAME}"

[[ -f "$ARTIFACT" ]] || { echo "Artifact not found: $ARTIFACT" >&2; exit 2; }
[[ "$ARTIFACT_NAME" =~ ^[A-Za-z0-9._-]+\.zip$ ]] || { echo "Invalid artifact filename." >&2; exit 2; }
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION: $VERSION" >&2; exit 2; }
[[ "$BUCKET" =~ ^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$ ]] || { echo "Invalid S3 bucket name." >&2; exit 2; }
[[ "$INSTANCE_ID" =~ ^i-[0-9a-fA-F]+$ ]] || { echo "Invalid EC2 instance ID." >&2; exit 2; }
ARTIFACT_VERSION=$(unzip -p "$ARTIFACT" VERSION | tr -d '\r\n') || {
  echo "Refusing to deploy an artifact without a VERSION file." >&2
  exit 2
}
[[ "$ARTIFACT_VERSION" == "$VERSION" ]] || {
  echo "Refusing to deploy an artifact with a mismatched version." >&2
  exit 2
}

CHECKSUM=$(sha256sum "$ARTIFACT" | awk '{print $1}')
aws s3 cp "$ARTIFACT" "s3://${BUCKET}/${S3_KEY}"
printf '%s  %s\n' "$CHECKSUM" "$ARTIFACT_NAME" > "${ARTIFACT}.sha256"
aws s3 cp "${ARTIFACT}.sha256" "s3://${BUCKET}/${S3_KEY}.sha256"

REMOTE_PARAMETERS=$(python3 - "$BUCKET" "$S3_KEY" "$CHECKSUM" "$VERSION" <<'PY'
import json, sys
bucket, key, checksum, version = sys.argv[1:]
release = f"/var/www/servicedesk/releases/v{version}"
commands = [
    "set -euo pipefail",
    f"mkdir -p {release}",
    f"aws s3 cp s3://{bucket}/{key} /tmp/servicedesk-release.zip",
    f"echo '{checksum}  /tmp/servicedesk-release.zip' | sha256sum -c -",
    f"unzip -o /tmp/servicedesk-release.zip -d {release}",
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
  --comment "Deploy ServiceDesk Pro v${VERSION}" \
  --query 'Command.CommandId' --output text)

echo "SSM deployment command: $COMMAND_ID"

bash "$(dirname "$0")/ssm-wait.sh" "$COMMAND_ID" "$INSTANCE_ID" 900

printf 'Deployment verification succeeded: version=%s instance=%s command=%s\n' \
  "$VERSION" "$INSTANCE_ID" "$COMMAND_ID"
