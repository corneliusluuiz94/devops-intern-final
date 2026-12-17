![CI](https://github.com/corneliusluuiz94/devops-intern-final/actions/workflows/ci.yml/badge.svg)

# DevOps Intern Final Assessment

**Author:** Cornelius Tobechukwu Luis (GitHub: corneliusluuiz94)
**Submission date:** 2026-12-17

> TODO markers below must be replaced with your real commands' output before submitting.

## Architecture

```
 Git push/PR --> GitHub Actions --> GHCR --> Nomad (+Consul) --> Docker logs --> Promtail --> Loki --> Grafana
                 lint/build/test    image    docker driver       nginx-app       labels       store    Explore
                 publish (main)     :sha     /healthz check
```

Each stage consumes the previous one's output: CI builds the image from `app/`, publishes it to GHCR tagged with the commit SHA, Nomad deploys that tag, and Promtail ships the container's logs to Loki.

## Prerequisites (pinned versions)

| Tool | Version |
|---|---|
| Docker | TODO |
| Nomad | TODO |
| Consul | TODO |
| ShellCheck | TODO |

Nomad and Consul need Linux (native, WSL2 or a VM).

## Quick Start

```bash
git clone https://github.com/corneliusluuiz94/devops-intern-final.git && cd devops-intern-final
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t devops-intern-final:local app/
docker run -d --name web -p 8080:8080 devops-intern-final:local
./scripts/healthcheck.sh http://localhost:8080
docker compose -f monitoring/docker-compose.yaml up -d
```

TODO: verify on a clean clone, and add the Nomad steps (see Task 5).

## Task 1: Source control

Feature branches (`feature/scripts`, `feature/container`, `feature/ci`, `feature/nomad`, `feature/loki`, `feature/docs`), conventional commits, one PR per branch, tag `v1.0.0`.
TODO: link the merged PRs.

## Task 2: Scripts

Both scripts use `#!/usr/bin/env bash` because `set -o pipefail` is not POSIX; `sh` would not accept it.

```bash
shellcheck scripts/*.sh
./scripts/sysinfo.sh
./scripts/healthcheck.sh http://localhost:8080
```

TODO: paste sample output.

## Task 3: Container

```bash
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t devops-intern-final:local app/
docker images devops-intern-final:local
docker run -d --name web -p 8080:8080 devops-intern-final:local
curl -i localhost:8080/
curl -i localhost:8080/healthz
```

TODO: paste image size (must be under 60 MB) and curl output.

## Task 4: CI

Jobs: `lint` -> `build` -> `test` -> `publish` (main only, `packages: write` scoped to that job). Authentication uses `GITHUB_TOKEN`; no stored credentials.
TODO: screenshot of the green run, and of a deliberately failing test job.

## Task 5: Nomad

```bash
consul agent -dev
sudo nomad agent -dev
nomad job validate -var image_tag=<sha> nomad/nginx-app.nomad.hcl
nomad job plan     -var image_tag=<sha> nomad/nginx-app.nomad.hcl
nomad job run      -var image_tag=<sha> nomad/nginx-app.nomad.hcl
nomad job status nginx-app
```

TODO: paste output. Make the GHCR package public so Nomad can pull it.

## Task 6: Loki

See [monitoring/loki_setup.md](monitoring/loki_setup.md).
TODO: add `![Explore](docs/screenshots/grafana-explore.png)`.

## Troubleshooting

TODO: at least three failures you actually hit.

## Known Limitations

- Nomad and Consul run in dev mode on a single node, with no ACLs or TLS.
- Promtail mounts the Docker socket, which is broad access.
- Grafana runs with anonymous admin access, for local use only.
- `latest` is also pushed, but deployments use the SHA tag.
- With more time: signed images, vulnerability scanning, and a Grafana dashboard provisioned as code.
