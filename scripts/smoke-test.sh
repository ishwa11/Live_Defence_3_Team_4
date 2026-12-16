#!/bin/bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: smoke-test.sh <website-url>" >&2
  exit 2
fi

URL="${1%/}"
curl --fail --silent --show-error --max-time 15 "$URL/" >/dev/null
curl --fail --silent --show-error --max-time 15 "$URL/css/style.css" >/dev/null
curl --fail --silent --show-error --max-time 15 "$URL/js/app.js" >/dev/null
curl --fail --silent --show-error --max-time 15 "$URL/data/categories.json" >/dev/null
echo "HTTP smoke test passed for $URL"
