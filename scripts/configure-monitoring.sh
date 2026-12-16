#!/bin/bash
set -euo pipefail

: "${WEBSITE_URL:?Set WEBSITE_URL from approved infrastructure outputs}"
: "${NODE_EXPORTER_TARGET:?Set NODE_EXPORTER_TARGET to an approved restricted EC2 address}"
: "${ALERT_WEBHOOK_URL:?Set ALERT_WEBHOOK_URL to an approved HTTPS notification endpoint}"

python3 - <<'PY'
import json
import os
from pathlib import Path
from urllib.parse import urlparse

root = Path.cwd()
site = urlparse(os.environ["WEBSITE_URL"])
webhook = urlparse(os.environ["ALERT_WEBHOOK_URL"])
node = os.environ["NODE_EXPORTER_TARGET"]
if site.scheme not in ("http", "https") or not site.hostname:
    raise SystemExit("WEBSITE_URL must be an approved HTTP(S) URL")
if webhook.scheme != "https" or not webhook.hostname:
    raise SystemExit("ALERT_WEBHOOK_URL must use HTTPS and a host")
if not node or any(ch.isspace() for ch in node):
    raise SystemExit("NODE_EXPORTER_TARGET must be a restricted host:port target")

prom_template = (root / "monitoring/prometheus/prometheus.yml.template").read_text(encoding="utf-8")
prom = prom_template.replace("__WEBSITE_URL__", json.dumps(os.environ["WEBSITE_URL"]))
prom = prom.replace("__NODE_EXPORTER_TARGET__", json.dumps(node))
(root / "monitoring/prometheus/prometheus.yml").write_text(prom, encoding="utf-8")

alert_template = (root / "monitoring/alertmanager.yml.template").read_text(encoding="utf-8")
alert = alert_template.replace("__ALERT_WEBHOOK_URL__", json.dumps(os.environ["ALERT_WEBHOOK_URL"]))
(root / "monitoring/alertmanager.yml").write_text(alert, encoding="utf-8")
PY

printf '%s\n' "Generated private local Prometheus and Alertmanager configuration. Endpoint values were not printed."
echo "Review the generated files, then validate with docker compose -f monitoring/docker-compose.yml config before starting the local stack."
