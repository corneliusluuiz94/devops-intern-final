#!/usr/bin/env bash
# sysinfo.sh - report the host environment.
set -euo pipefail

echo "=== Host report ==="
echo "User:            $(id -un) (effective UID $(id -u))"
echo "Hostname:        $(hostname)"
echo "Kernel release:  $(uname -r)"
echo "System date:     $(date -u +%Y-%m-%dT%H:%M:%SZ)"

echo
echo "--- Disk usage ---"
df -h

echo
echo "--- Memory usage ---"
if command -v free >/dev/null 2>&1; then
    free -h
else
    echo "'free' not available on this system"
fi

echo
echo "--- Docker daemon ---"
# A stopped daemon must not abort the report, so test the command in an if.
if command -v docker >/dev/null 2>&1; then
    if docker info >/dev/null 2>&1; then
        echo "Docker daemon: running"
    else
        echo "Docker daemon: NOT reachable (stopped or no permission)"
    fi
else
    echo "Docker: not installed"
fi
