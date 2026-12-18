![CI](https://github.com/corneliusluuiz94/devops-intern-final/actions/workflows/ci.yml/badge.svg)

# DevOps Intern Final Assessment

**Author:** Cornelius Tobechukwu Luis (GitHub: [corneliusluuiz94](https://github.com/corneliusluuiz94))
**Submission date:** 2026-12-18

An end-to-end pipeline for a containerised NGINX app: source control, build, automated CI, orchestrated deployment with Nomad and Consul, and log aggregation with Grafana Loki. Each stage consumes the output of the previous one.

## Architecture

```
 git push / PR --> GitHub Actions --> GHCR --> Nomad (+ Consul) --> Docker logs --> Promtail --> Loki --> Grafana
                   lint, build,       image    docker driver        nginx-app       labels       store    Explore
                   test, publish      :sha     /healthz check       container
                   (publish on main)  :latest  rolling update
```

- `app/` holds the NGINX image source. CI builds it with `BUILD_SHA=${{ github.sha }}`.
- CI publishes `ghcr.io/corneliusluuiz94/devops-intern-final` tagged with the commit SHA and `latest`.
- Nomad deploys the SHA tag, and registers the service in Consul with an HTTP health check on `/healthz`.
- Promtail discovers the container through the Docker socket and ships its logs to Loki, labelled `job`, `container`, `service` and `nomad_alloc_id`.

## Prerequisites (pinned versions)

Developed on Ubuntu 26.04 under WSL2 (Windows). Nomad and Consul need Linux.

| Tool | Version |
|---|---|
| Docker | 29.5.3 |
| Nomad | 2.1.1 |
| Consul | 2.1.1 |
| ShellCheck | 0.11.0 |
| Hadolint | 2.12.0 |

Also used: `curl`, `jq`, `git`, and the GitHub CLI (`gh`).

## Quick Start

```bash
git clone https://github.com/corneliusluuiz94/devops-intern-final.git
cd devops-intern-final
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t devops-intern-final:local app/
docker run -d --name web -p 8080:8080 devops-intern-final:local
./scripts/healthcheck.sh http://localhost:8080
docker compose -f monitoring/docker-compose.yaml up -d
```

The app is at http://localhost:8080, Grafana at http://localhost:3000. The Nomad deployment is described in Task 5.

## Task 1: Source control

- Work was done on short-lived feature branches, each merged through a pull request that was self-reviewed with a comment, then deleted.
- Commits follow conventional prefixes (`feat`, `fix`, `docs`, `ci`, `chore`, `test`).
- `.gitignore` excludes IDE metadata (`.idea/`, `.vscode/`), secrets and local notes.

| PR | Branch | Purpose |
|---|---|---|
| #1 | `feature/scripts` | sysinfo and healthcheck scripts |
| #2 | `feature/container` | NGINX image |
| #3 | `feature/ci` | CI workflow |
| #4 | `feature/nomad` | Nomad job |
| #5 | `experiment/break-healthz` | closed, never merged: proves the CI test gate |
| #6 | `feature/loki` | Loki, Promtail, Grafana |
| #7 | `feature/docs` | README and screenshots |

The final state is tagged `v1.0.0`.

## Task 2: Linux scripting

Both scripts use `#!/usr/bin/env bash` with `set -euo pipefail`. `pipefail` is not POSIX, so a `#!/bin/sh` shebang would not accept it; bash was chosen to satisfy the `set -euo pipefail` requirement. Both pass ShellCheck and are executable in Git (mode `100755`).

```bash
shellcheck scripts/*.sh
git ls-files -s scripts/
./scripts/sysinfo.sh
```

Sample `sysinfo.sh` output (trimmed):

```
=== Host report ===
User:            hp (effective UID 1000)
Hostname:        Qdubz
Kernel release:  6.18.33.1-microsoft-standard-WSL2
System date:     2026-12-17T23:22:22Z

--- Memory usage ---
               total        used        free      shared  buff/cache   available
Mem:           3.7Gi       1.7Gi       204Mi       4.0Mi       2.0Gi       2.0Gi
Swap:          1.0Gi       861Mi       162Mi

--- Docker daemon ---
Docker daemon: running
```

`healthcheck.sh` takes a URL as `$1` (default `http://localhost:8080`), asserts HTTP 200, and exits non-zero with a diagnostic otherwise:

```
$ ./scripts/healthcheck.sh http://172.18.145.80:27888
OK: http://172.18.145.80:27888 returned 200

$ ./scripts/healthcheck.sh http://localhost:1; echo "exit=$?"
FAIL: could not connect to http://localhost:1 (no HTTP response)
exit=1
```

## Task 3: Containerisation

- Base image pinned to `nginx:1.27-alpine-slim`; no `latest`.
- Custom `nginx.conf` listens on 8080 and exposes `/healthz`.
- Runs as the unprivileged `nginx` user; all writable paths are under `/tmp`.
- `EXPOSE 8080` and a `HEALTHCHECK` are declared.
- `BUILD_SHA` is injected at build time into the page and the `X-Build-SHA` response header.

```bash
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t devops-intern-final:local app/
docker images devops-intern-final:local
docker run -d --name web -p 8080:8080 devops-intern-final:local
curl -i localhost:8080/
curl -i localhost:8080/healthz
```

Image size (limit 60 MB):

```
IMAGE                       ID             DISK USAGE   CONTENT SIZE
devops-intern-final:local   9449cf4ba48b       19.5MB         5.45MB
```

`/` and `/healthz` (headers trimmed):

```
HTTP/1.1 200 OK
Content-Type: text/html
X-Build-SHA: 6526546
```

```
HTTP/1.1 200 OK
Content-Type: text/plain
X-Build-SHA: 6526546

ok
```

Runtime checks:

```
$ docker inspect --format '{{.State.Health.Status}}' web
healthy
$ docker exec web id
uid=101(nginx) gid=101(nginx) groups=101(nginx)
```

## Task 4: Continuous integration

`.github/workflows/ci.yml` runs on push and pull request to `main`.

| Job | What it does |
|---|---|
| `lint` | ShellCheck on `scripts/`, Hadolint on `app/Dockerfile` |
| `build` | builds the image with `BUILD_SHA=${{ github.sha }}` and uploads it as an artifact |
| `test` | loads the image, starts it, waits for `/healthz`, runs `scripts/healthcheck.sh`; fails the job if the endpoint is not 200 |
| `publish` | push to `main` only; pushes `:<sha>` and `:latest` to GHCR |

Security: the workflow-level permission is `contents: read`; only `publish` has `packages: write`, authenticating with `GITHUB_TOKEN`. No long-lived credentials are stored. Third-party actions are pinned to a major version.

Pull request run: lint, build and test green, publish skipped (as designed).

![CI on a pull request](docs/screenshots/ci-pr-green.png)

Run on `main`: all four jobs green, image published.

![CI on main](docs/screenshots/ci-main-green.png)

**The test job really gates.** In closed PR #5, `/healthz` was deliberately changed to return 500. Lint and build passed, `test` failed, and `publish` did not run:

![CI test gate failing](docs/screenshots/ci-gate-fails.png)

The package is public, so Nomad pulls it without credentials.

## Task 5: Orchestration with Nomad

`nomad/nginx-app.nomad.hcl` is a `service` job with one group and one `docker` task. The image tag is an HCL variable (`image_tag`), and the deployed tag is the commit SHA, never `latest`.

| Setting | Value |
|---|---|
| Resources | 100 MHz CPU, 64 MB memory |
| Port | dynamic, named `http`, mapped to container port 8080 |
| Consul service | `nginx-app`, HTTP check on `/healthz`, interval 10s, timeout 2s |
| Update | `max_parallel = 1`, `min_healthy_time = 10s`, `healthy_deadline = 2m`, `auto_revert = true` |
| Restart / reschedule | both configured |

No resource deviation was needed: the running task used 5.7 MiB of its 64 MiB and 0/100 MHz.

```bash
consul agent -dev                                     # terminal 1
sudo nomad agent -dev -network-interface=eth0         # terminal 2
export TAG=54e62ad04b2971b742b82383ca75d7ee40b7be7d   # commit SHA built by CI
nomad job validate -var image_tag=$TAG nomad/nginx-app.nomad.hcl
nomad job plan     -var image_tag=$TAG nomad/nginx-app.nomad.hcl
nomad job run      -var image_tag=$TAG nomad/nginx-app.nomad.hcl
nomad job status nginx-app
```

`validate`:

```
Job Warnings:
1 warning:

* group "web" defines services, but neither the group nor any of its tasks have shutdown_delay set

Job validation successful
```

`plan` (run against the already-deployed job, so there is nothing to change):

```
Job: "nginx-app"
Task Group: "web" (1 ignore)
  Task: "nginx"

Scheduler dry-run:
- All tasks successfully allocated.
```

`status` after `run`, with the allocation healthy:

```
Status        = running

Summary
Task Group  Queued  Starting  Running  Failed  Complete  Lost  Unknown
web         0       0         1        0       0         0     0

Latest Deployment
Status      = successful
Description = Deployment completed successfully

Deployed
Task Group  Auto Revert  Desired  Placed  Healthy  Unhealthy
web         true         1        1       1        0
```

The deployment only reports `Healthy` once the Consul HTTP check passes. The app answers on the allocation's dynamic port:

```
$ curl -i 172.18.145.80:27888/healthz
HTTP/1.1 200 OK
X-Build-SHA: 54e62ad04b2971b742b82383ca75d7ee40b7be7d

ok
```

The served page and the `X-Build-SHA` header show the full commit SHA that CI built, which proves source, CI, registry and Nomad are one chain.

![Nomad job healthy](docs/screenshots/nomad-job-healthy.png)

## Task 6: Log aggregation with Loki

Files: `monitoring/docker-compose.yaml`, `loki-config.yaml`, `promtail-config.yaml`, and the full write-up in [`monitoring/loki_setup.md`](monitoring/loki_setup.md).

```bash
docker compose -f monitoring/docker-compose.yaml up -d
```

Promtail discovers the NGINX container through the Docker socket and applies the labels `job`, `container`, `service` and `nomad_alloc_id` (parsed from the Nomad container name). After deliberately requesting a missing path, this query isolates the non-200 lines:

```
{job="nginx-app"} != " 200 "
```

![Grafana Explore](docs/screenshots/grafana-explore.png)

## Troubleshooting

1. **Image was 73.7 MB, over the 60 MB limit.** `nginx:1.27-alpine` bundles extra modules. Switched to the pinned `nginx:1.27-alpine-slim`: 19.5 MB on disk, 5.45 MB compressed. Note that newer Docker shows both "disk usage" and "content size".
2. **`docker` not found in WSL.** Docker Desktop's WSL integration was not applied to the Ubuntu distro. Fixed by toggling the integration, then running `wsl --shutdown` and reopening Ubuntu.
3. **`short read ... unexpected EOF` pulling Grafana images** on an unstable connection. Fixed by pulling each image separately with `docker pull` until it completed.
4. **`Ingester not ready: waiting for 15s after being ready`** when querying Loki straight after start-up. Not a fault; waiting about 15 seconds fixed it.
5. **App not reachable on `localhost` under Nomad.** Nomad binds the dynamic port to the interface passed with `-network-interface=eth0`, so the app is reached on the WSL address (`172.18.145.80:<port>`).

## Known Limitations

- Nomad and Consul run in dev mode on a single node: no ACLs, no TLS, no persistence. A restarted dev agent forgets its jobs.
- Promtail mounts the Docker socket, which is broad access to the host. A production setup would use the Nomad log API or a log-shipping sidecar.
- Grafana runs with anonymous admin access and the Loki data source is added by hand; both are for local use only. With more time I would provision the data source and a dashboard as code.
- `latest` is also pushed to GHCR for convenience, but deployments use the commit SHA tag.
- `nomad job validate` warns that no `shutdown_delay` is set. I would add one so the service is deregistered from Consul before the container stops.
- No image vulnerability scanning or signing in CI.
- Loki retention is short (7 days) and storage is a local volume.