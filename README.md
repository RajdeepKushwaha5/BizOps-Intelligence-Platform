# BizOps Intelligence Platform
### Built with Kestra — Workflow Orchestration Challenge

A production-grade business intelligence and monitoring platform that demonstrates the full power of Kestra's workflow orchestration. Ingests real-time market data, runs in-memory analytics with DuckDB, generates executive HTML reports, and monitors service health — all fully automated.

---

## Architecture

```
master_orchestrator (06)
├── PHASE 1 → health_monitor (01)          — Parallel API health checks
├── PHASE 2 → market_data_ingestion (02)   — Live data from 4 sources
├── PHASE 3 → data_analytics (03)          — DuckDB analytics engine
├── PHASE 4 → daily_report (05)            — HTML report + ForEach distribution
│                └── notification_handler (04)  ← Reusable notification subflow
└── notification_handler (04)              — Pipeline completion alert
```

---

## Kestra Concepts Demonstrated

| Concept | Where Used |
|---|---|
| **Schedule trigger** | All flows — daily automation |
| **Webhook trigger** | health_monitor, master_orchestrator |
| **Flow trigger** | data_analytics — event-driven pattern, disabled for demo to avoid duplicate runs |
| **Parallel tasks** | health_monitor, market_data_ingestion, daily_report |
| **If / Else** | health_monitor (per-service), data_analytics (score gate) |
| **ForEach** | daily_report (distribute to recipients) |
| **Switch** | notification_handler (severity routing), master_orchestrator (env) |
| **Subflows** | master_orchestrator calls all 4 pipelines |
| **Python + DuckDB** | data_analytics (in-memory SQL analytics) |
| **File outputs** | analytics_report.csv, daily_report.html |
| **Flow outputs** | market_data_ingestion, data_analytics, daily_report |
| **Expressions** | Throughout — date filters, conditionals, joins |
| **Labels** | All flows — team, component, env metadata |
| **Inputs with defaults** | All flows — environment, symbols, recipients |

---

## Quick Start

### 1. Start Kestra

```powershell
docker compose -f .\docker-compose.yml up -d
```

Open: http://localhost:8080

Login:

```text
admin@kestra.io
KestraDemo123!
```

### 2. Import Flows

```powershell
.\import_flows.ps1
```

### 3. Warm Up the Demo

This imports the latest YAML and runs the main flows once so the Kestra UI already has clean execution history for recording.

```powershell
.\run_demo_warmup.ps1
```

### 4. Run the Full Platform

In the UI, go to `bizops / master_orchestrator` -> **Execute** -> keep defaults -> **Run**.

Tip for recording: on the Kestra Flows page, filter/search for `bizops`. Kestra also includes tutorial flows in the `tutorial` namespace; those are not part of this project and can be ignored.

Or run flows individually:
1. `health_monitor` — Check all 4 APIs
2. `market_data_ingestion` — Ingest data, view Python outputs
3. `data_analytics` — DuckDB analytics + health score
4. `daily_report` — Full HTML report (download from Outputs tab)
5. `master_orchestrator` — Complete end-to-end pipeline

---

## Data Sources (All Free, No API Keys Required)

| Source | API | Data |
|---|---|---|
| Open-Meteo | api.open-meteo.com | Weather + 5-day forecast |
| CoinLore | api.coinlore.net | Crypto prices + market caps |
| JSONPlaceholder | jsonplaceholder.typicode.com | Mock orders + users |
| RestCountries | restcountries.com | Country profiles |

---

## Gemini AI Copilot

Kestra is already configured for Gemini 2.5 Flash in `docker-compose.yml`. Create a local `.env` file from `.env.example` and replace the placeholder with your free Google AI Studio key:

```powershell
Copy-Item .env.example .env
notepad .env
```

Then restart Kestra:

```powershell
docker compose -f .\docker-compose.yml up -d
```

The official Kestra docs confirm that the open-source version supports Google Gemini models for Copilot, and Gemini 2.5 Flash is the documented model name.

---

## Flow Outputs

### health_monitor
- Parallel health status for 4 APIs
- If/Else alerts per service

### market_data_ingestion
- `ingestion_date`, `bitcoin_price_usd`, `ethereum_price_usd`
- `order_count`, `temperature_c`

### data_analytics
- `overall_health_score` (0–100)
- `market_score`, `weather_score`, `ops_score`
- `analytics_report.csv` (downloadable)

### daily_report
- `daily_report.html` — full styled HTML report
- `health_score`, `health_label`, `btc_price`

---

## Enabling Schedules

Triggers are `disabled: true` by default to prevent noise. To enable:

1. Open any flow in the Kestra editor
2. Remove `disabled: true` from the trigger
3. Save

---

## Enabling Slack Alerts

In `04_notification_handler.yml`, replace the `slack_channel_note` task with:

```yaml
- id: send_slack
  type: io.kestra.plugin.notifications.slack.SlackIncomingWebhook
  url: "{{ secret('SLACK_WEBHOOK_URL') }}"
  payload: |
    {"text": "{{ inputs.severity }}: {{ inputs.title }}\n{{ inputs.message }}"}
```

Then add your Slack webhook as a Kestra secret:
```bash
echo -n "https://hooks.slack.com/your/webhook" | base64
# Add SECRET_SLACK_WEBHOOK_URL=<base64> to docker-compose.yml environment
```

---

## Project Structure

```
d:\BizOps-Intelligence-Platform\
├── .env.example                     — Gemini API key template
├── docker-compose.yml               — Kestra + PostgreSQL
├── import_flows.ps1                 — Authenticated flow importer
├── run_demo_warmup.ps1              — Import + pre-run demo executions
├── VIDEO_SCRIPT.md                  — Recording script and scene guide
└── flows/
    ├── 01_health_monitor.yml        — API health monitoring
    ├── 02_market_data_ingestion.yml — Multi-source data ingestion
    ├── 03_data_analytics.yml        — DuckDB analytics engine
    ├── 04_notification_handler.yml  — Reusable notification subflow
    ├── 05_daily_report.yml          — HTML report generation
    └── 06_master_orchestrator.yml   — Full pipeline coordinator
```
