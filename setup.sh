#!/bin/bash
# setup.sh — install the Sushi engine and pull the current model pack.
# Safe to re-run: brew install is a no-op when present, sushi pull resumes.
set -euo pipefail
cd "$(dirname "$0")"

MODEL="beamster/Qwen3.8-Flash-Next-Sushi-2bpw"   # ~65 GiB on disk

echo "== 1. Sushi engine (brew) =="
if command -v sushi >/dev/null 2>&1; then
    echo "sushi already installed: $(sushi --version 2>/dev/null | head -1)"
else
    brew install beamivalice/tap/sushi
fi

echo "== 2. Disk space check (need ~70 GiB free on the home/Data volume) =="
FREE_GIB=$(df -g "$HOME" | awk 'NR==2 {print $4}')
echo "free: ${FREE_GIB} GiB"
if [ "$FREE_GIB" -lt 70 ]; then
    echo "WARNING: less than 70 GiB free — the pack is ~65 GiB. Aborting."
    exit 1
fi

echo "== 3. Pull model pack (${MODEL}) =="
sushi pull "$MODEL"

echo "== 4. GPU wired limit (allows the GPU ~27 GiB; resets at reboot) =="
echo "current: $(sysctl -n iogpu.wired_limit_mb 2>/dev/null || echo unset)"
echo "if unset/low, run: sudo sysctl iogpu.wired_limit_mb=27000"

echo
echo "done. Next: ./smoke_test.sh   (serves + verifies)"
