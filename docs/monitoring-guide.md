# Mano's Monitoring and Observability Runbook

## Scope and trust boundaries

Grafana, Prometheus, Loki, Tempo, Blackbox Exporter, and Alloy run locally in Docker Compose. Prometheus scrapes configured EC2 Node Exporter through an approved restricted path and probes the approved website through Blackbox. Alloy reads logs only from its mounted local `monitoring/nginx-logs` directory in this Compose demo; this does not automatically collect EC2 logs. EC2 Nginx log forwarding requires an approved Alloy installation/tunnel configuration and administrator approval. Browser OTLP traces go to Alloy on the local workstation only when the browser is on that workstation; a different device cannot reach its localhost.

Never expose Prometheus, Node Exporter, Loki, Tempo, Alloy, Alertmanager, or Grafana publicly. Compose host ports bind to loopback. Do not send ticket descriptions, employee IDs, references, or full localStorage to telemetry. Browser telemetry is optional and must never block ticket creation.

## Configure and run local services

1. Install/start Docker Desktop. In `monitoring/`, copy `.env.example` to `.env`; choose a unique local Grafana password and set approved target values/webhook. Do not commit `.env` or generated configs. The webhook URL may contain a secret; do not print it or include it in evidence.
2. From repository root, load the private local env values and render config:

```bash
set -a
source monitoring/.env
set +a
bash scripts/configure-monitoring.sh
```

The renderer requires an HTTP(S) approved website URL, an approved restricted `host:9100` Node Exporter target, and an HTTPS notification webhook. It writes ignored `monitoring/prometheus/prometheus.yml` and `monitoring/alertmanager.yml`.
3. Review the rendered config without exposing webhook credentials, then validate/start:

```bash
docker compose -f monitoring/docker-compose.yml config
docker compose -f monitoring/docker-compose.yml up -d
docker compose -f monitoring/docker-compose.yml ps
```

4. Open local Grafana at `http://127.0.0.1:3000`, Prometheus at `http://127.0.0.1:9090`, Alertmanager at `http://127.0.0.1:9093`. Use the `.env` Grafana login. Verify Prometheus targets are UP, alert rules load, and Grafana Prometheus/Loki/Tempo data sources are healthy.
5. For a local-only log demo, place sanitized Nginx JSON access/error logs under `monitoring/nginx-logs/`. The `user-data.sh` format includes status and `request_time`; production log paths are not mounted automatically.
6. Stop services when done:

```bash
docker compose -f monitoring/docker-compose.yml down
```

## Browser traces and ticket outcomes

`js/telemetry.js` creates small OTLP/HTTP JSON spans tagged with `service.name`, `service.version`, and safe event attributes. Events include page load, valid submission attempt/success/failure, confirmation, and uncaught/runtime JavaScript exceptions. It deliberately omits ticket text, employee ID, and reference. The Alloy receiver accepts local dev origin `http://127.0.0.1:4173` and exports traces to Tempo; any other origin requires explicit CORS/security review.

For local testing only, open the browser on the same machine and set its endpoint in DevTools before reload:

```js
localStorage.setItem("servicedesk.telemetry.endpoint", "http://127.0.0.1:4318");
```

The module appends `/v1/traces`. Check Alloy health/logs and query Tempo for `service.name="servicedesk-pro-browser"`; filter span names such as `ticket_submission_success`, `ticket_submission_failure`, and `javascript_exception`. If the browser is on another device, use only an authorized HTTPS collector/tunnel reachable by that device, with TLS, auth, CORS allowlist and no public raw exporter exposure. Remove the local endpoint value when finished. Collector failure must not block form behavior.

Ticket success percentage is successful valid submissions / all valid submission attempts × 100. `ticket_validation_rejected` is an expected invalid-input rejection and must not be counted in valid attempts. Because traces are the current browser business-event signal, derive counts from a verified trace query or add a separately approved metrics pipeline; do not claim Prometheus ticket counters are populated unless such a pipeline has been configured.

## Signals, dashboard, and lab alerts

`monitoring/grafana/dashboards/servicedesk.json` includes Prometheus queries for Blackbox success/duration and Node Exporter CPU/memory/root disk/network, Loki queries for Nginx request rate/status/P95 request time/logs, and a Tempo query for browser spans. Empty panels are an indication of missing targets or telemetry, not zero traffic.

Prometheus rules alert on two consecutive probe failures (~30 seconds at the 15-second evaluation interval), Node target down, CPU >80% for 2 minutes, memory >85% for 2 minutes, root disk >80%, and probe duration >500 ms for 2 minutes. Prometheus sends notifications through Alertmanager to the approved HTTPS webhook. Test both firing and resolved notifications before claiming the channel works; the example URL is a placeholder until the team supplies a real approved receiver.

The lab targets are not an enterprise SLA. Record sample count, units, release, interval, and workload. HTTP 200 can coexist with a broken JavaScript workflow because static page delivery can remain healthy while ticket submission throws; browser error/valid submission success are separate from HTTP 5xx and EC2 CPU.

## EC2 metrics/logs and bounded load

- Node Exporter must be installed/configured on the approved EC2 using an administrator-approved method. Prometheus target should be available only over a restricted tunnel/VPN/approved route; do not add a public exporter ingress rule.
- Alloy in this local Compose file is a local collector. A remote EC2 agent needs a separately reviewed config that tails `/var/log/nginx/servicedesk-access.log` and `servicedesk-error.log` and sends only over an authorized secured connection. Do not point EC2 at an unreachable laptop `localhost`.
- Run k6 only against an explicitly approved EC2 URL with the fixed low bounded 5-VU/30-second profile. Example: `WEBSITE_URL=<approved-url> k6 run monitoring/k6/load-test.js`. Stop if cost/risk rises. Browser JS defects do not inherently raise EC2 CPU or HTTP 5xx.

## Verification/evidence

Record actual Prometheus target state, probe success/duration, HTTP request volume/status/P95, CPU/memory/disk/network, browser exceptions and success/failure spans, deployment release/commit/time, alert firing/resolved notifications, and load workload/window. Preserve sanitized reports/dashboard exports only. Do not invent values; do not include secret webhook URLs or ticket contents. Store operational evidence only in the approved project location.
