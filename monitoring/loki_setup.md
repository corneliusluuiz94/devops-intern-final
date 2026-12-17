# Loki setup notes

> Fill the `TODO` sections with your real output. Do not submit placeholders.

## How the stack was started

```bash
cd monitoring
docker compose up -d
docker compose ps
```

Grafana: http://localhost:3000 (anonymous admin, local use only).
Add the data source once: Connections -> Data sources -> Loki -> URL `http://loki:3100` -> Save & test.

## Label set

| Label | Source | Purpose |
|---|---|---|
| `job` | static `nginx-app` | selects the NGINX app streams |
| `container` | Docker container name | which container produced the line |
| `service` | static `nginx-app` | matches the Consul service name |
| `nomad_alloc_id` | parsed from the Nomad container name `nginx-<alloc-id>` | ties logs to a Nomad allocation |

## Generating traffic

```bash
curl -s localhost:<port>/ > /dev/null
curl -s localhost:<port>/does-not-exist > /dev/null   # deliberate 404
```

## LogQL queries and results

1. All app logs: `{job="nginx-app"}`
2. Non-200 responses: `{job="nginx-app"} != " 200 "`
3. 404s only: `{job="nginx-app"} |= " 404 "`
4. Request rate: `sum by (container) (rate({job="nginx-app"}[1m]))`

TODO: paste the result of each query and reference the screenshot, e.g. `![Explore](../docs/screenshots/grafana-explore.png)`.

## Problems and fixes

TODO: record real problems you hit (for example Docker socket permissions, or the container-name regex not matching) and how you fixed each.
