# Loki setup notes

## How the stack was started

```bash
cd monitoring
docker compose up -d
docker compose ps
```

Grafana: http://localhost:3000 (anonymous admin, local use only).
Loki data source, added once in Grafana: Connections -> Data sources -> Loki -> URL `http://loki:3100` -> Save & test.

The application container is the Nomad-run `nginx-app` job. Promtail discovers it through the Docker socket.

## Label set

| Label | Source | Purpose |
|---|---|---|
| `job` | static `nginx-app` | selects the NGINX app streams |
| `container` | Docker container name | which container produced the line |
| `service` | static `nginx-app` | matches the Consul service name |
| `nomad_alloc_id` | parsed from the Nomad container name `nginx-<alloc-id>` | ties logs to a Nomad allocation |

Loki 3.x also adds `service_name` automatically.

Observed label values for the running allocation:

```json
{
  "container": "nginx-2a04155b-4992-ba51-2353-c89d14920a9e",
  "job": "nginx-app",
  "nomad_alloc_id": "2a04155b-4992-ba51-2353-c89d14920a9e",
  "service": "nginx-app",
  "service_name": "nginx-app"
}
```

## Generating traffic

```bash
for i in 1 2 3; do curl -s 172.18.145.80:27888/ > /dev/null; done
for i in 1 2 3; do curl -s 172.18.145.80:27888/does-not-exist > /dev/null; done   # deliberate 404s
```

## LogQL queries and results

1. All app logs: `{job="nginx-app"}`
2. Only 404s: `{job="nginx-app"} |= " 404 "`
3. Non-200 responses: `{job="nginx-app"} != " 200 "`
4. Request rate: `sum by (container) (rate({job="nginx-app"}[1m]))`

Queries 2 and 3 both isolated the three deliberate 404s, for example:

```
172.17.0.1 - - [17/Dec/2026:22:15:35 +0000] "GET /does-not-exist HTTP/1.1" 404 146 "-" "curl/8.18.0"
```

![Grafana Explore](../docs/screenshots/grafana-explore.png)

## Problems and fixes

1. **Image pull failed with `short read ... unexpected EOF`** while `docker compose up` pulled the Grafana images on an unstable connection. Fixed by pulling each image separately with `docker pull` and retrying until it completed.
2. **`Ingester not ready: waiting for 15s after being ready`** when querying Loki right after start-up. Not a fault: Loki needs about 15 seconds after start. Fixed by waiting and querying again.
3. **The app is not reachable on `localhost`.** Nomad binds the dynamic port to the interface given with `-network-interface=eth0`, so requests go to the WSL address (`172.18.145.80:27888`) and not `localhost`.