#!/bin/bash
# setup.sh — download the chosen 2-bit model via MLX and smoke-test it.
# WARNING: the tier0 GPU scan is running on this machine. Model download
# is network-only (safe); inference shares the GPU (interactive use OK).
set -euo pipefail
cd "$(dirname "$0")"

MODEL="majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit"

echo "== 1. Python + mlx-lm =="
if ! command -v uv >/dev/null 2>&1; then
    echo "uv not found; falling back to system python3"
    python3 -c "import mlx_lm" 2>/dev/null || pip3 install --user mlx-lm
else
    uv venv .venv 2>/dev/null || true
    uv pip install --python .venv/bin/python mlx-lm
    PY=.venv/bin/python
fi
PY="${PY:-python3}"

echo "== 2. Download weights (${MODEL}) =="
"$PY" - <<EOF
from mlx_lm import load
print("downloading + loading model...")
model, tokenizer = load("${MODEL}")
print("loaded OK")
EOF

echo "== 3. Smoke test =="
"$PY" - <<EOF
from mlx_lm import load, generate
model, tokenizer = load("${MODEL}")
out = generate(model, tokenizer, prompt="Say hello in one sentence.",
               max_tokens=64)
print("---")
print(out)
print("---")
EOF
echo "done."
