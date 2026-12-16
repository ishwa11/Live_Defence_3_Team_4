#!/bin/bash
set -euo pipefail

VERSION=$(cat VERSION)
OUT_DIR="${1:-dist}"
ARTIFACT="servicedesk-pro-${VERSION}.zip"
mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR/$ARTIFACT" "$OUT_DIR/$ARTIFACT.sha256" "$OUT_DIR/release-manifest.json"

zip -rq "$OUT_DIR/$ARTIFACT" index.html FLOW.md README.md VERSION css js data
CHECKSUM=$(sha256sum "$OUT_DIR/$ARTIFACT" | awk '{print $1}')
printf "%s  %s\n" "$CHECKSUM" "$ARTIFACT" > "$OUT_DIR/$ARTIFACT.sha256"

python3 - "$OUT_DIR/release-manifest.json" "$ARTIFACT" "$CHECKSUM" "$VERSION" <<'PY'
import json
import sys
from datetime import datetime, timezone

path, artifact, checksum, version = sys.argv[1:5]
manifest = {
    "application": "ServiceDesk Pro",
    "version": version,
    "commitSHA": "pending-pipeline-value",
    "artifactFilename": artifact,
    "checksum": checksum,
    "deploymentTimestamp": "pending-pipeline-value",
    "targetEnvironment": "approved-production",
    "verificationResult": "pending"
}
with open(path, "w", encoding="utf-8") as handle:
    json.dump(manifest, handle, indent=2)
PY
