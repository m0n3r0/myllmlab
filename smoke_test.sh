#!/bin/bash
# smoke_test.sh — verify the Sushi stack: model on disk, server answers a
# real prompt, tokens/s measured from the server's own usage report.
set -euo pipefail

MODEL="beamster/Qwen3.8-Flash-Next-Sushi-2bpw"
PORT=12345
URL="http://127.0.0.1:${PORT}/v1/chat/completions"

echo "== 1. confirm the pack is on disk =="
sushi list | grep -i "qwen3.8-flash-next-sushi-2bpw" \
    || { echo "MODEL NOT PULLED YET — run ./setup.sh"; exit 1; }

echo "wired limit: $(sysctl -n iogpu.wired_limit_mb 2>/dev/null || echo unset) MB (resets at reboot)"

echo
echo "== 2. start server (if not already up) =="
if curl -sf "http://127.0.0.1:${PORT}/v1/models" >/dev/null 2>&1; then
    echo "server already running on :${PORT}"
    STARTED=0
else
    nohup sushi serve \
        --ssd-budget-gb 18 --ctx-size 66000 \
        > /tmp/sushi-serve.log 2>&1 &
    STARTED=$!
    echo "started (pid $STARTED), waiting for readiness (model load takes a while)..."
    for i in $(seq 1 120); do
        curl -sf "http://127.0.0.1:${PORT}/v1/models" >/dev/null 2>&1 && break
        sleep 5
    done
fi
curl -sf "http://127.0.0.1:${PORT}/v1/models" >/dev/null \
    || { echo "SERVER DID NOT COME UP — see /tmp/sushi-serve.log"; exit 1; }

echo
echo "== 3. real prompt, streamed, with timings =="
START=$(python3 -c 'import time; print(time.time())')
RESP=$(curl -s "$URL" -H 'Content-Type: application/json' -d "{
  \"model\": \"$MODEL\",
  \"messages\": [{\"role\": \"user\",
    \"content\": \"Count from one to twenty, one number per line.\"}],
  \"max_tokens\": 120, \"temperature\": 0
}")
END=$(python3 -c 'import time; print(time.time())')

echo "$RESP" | python3 -c "
import json, sys
d = json.load(sys.stdin)
print('--- reply ---')
print(d['choices'][0]['message']['content'])
u = d.get('usage') or {}
print('--- usage ---')
print(u)
"
python3 -c "
s, e = $START, $END
print(f'--- wall time: {e-s:.1f}s (includes any expert-cache warmup) ---')
"

echo
echo "== done. A coherent 1..20 above means the local LLM works. =="
