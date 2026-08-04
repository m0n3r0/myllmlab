#!/bin/bash
# Watch for an ollama pull to complete. PID-agnostic (pgrep by command).
# Usage: watch_pull.sh [timeout-minutes]   (default 240)
# Exits 0 with "PULL_COMPLETE" when the tag appears; 1 on death/timeout.
MAX="${1:-240}"
TAG_PATTERN="${TAG_PATTERN:-bartowski.*Q3_K_XL}"
for i in $(seq 1 "$MAX"); do
    if ! ls /Users/user/.ollama/models/blobs/*-partial >/dev/null 2>&1; then
        if ollama list 2>/dev/null | grep -q "$TAG_PATTERN"; then
            echo "PULL_COMPLETE after ${i}min of watching"
            exit 0
        fi
    fi
    if ! pgrep -f "ollama pull" >/dev/null 2>&1; then
        if ollama list 2>/dev/null | grep -q "$TAG_PATTERN"; then
            echo "PULL_COMPLETE (process exited, tag present)"
            exit 0
        fi
        echo "PULL_PROCESS_DIED_UNEXPECTEDLY"
        exit 1
    fi
    sleep 60
done
echo "WATCHER_TIMEOUT_${MAX}H"
exit 1
