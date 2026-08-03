#!/bin/bash
# smoke_test.sh — run after the model download completes.
# Chat test + token-speed measurement for the Huihui Q2_K GGUF via Ollama.
set -euo pipefail

MODEL="hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K"

echo "== 1. confirm the model is present =="
ollama list | grep -i huihui || { echo "MODEL NOT DOWNLOADED YET"; exit 1; }

echo
echo "== 2. first prompt (loads model into RAM; first reply is slow) =="
time ollama run "$MODEL" "Say hello in exactly one short sentence."

echo
echo "== 3. measured speed: 80-token generation =="
# non-interactive: send a prompt via stdin, capture the eval rate line
echo "Count from one to twenty, one number per line." | \
    ollama run "$MODEL" --verbose 2>&1 | tee /tmp/huihui_eval.txt

echo
echo "== eval stats (tokens/s appears here) =="
grep -E "eval rate|total duration|prompt eval" /tmp/huihui_eval.txt | head -6
rm -f /tmp/huihui_eval.txt

echo
echo "== done. If you saw a coherent answer above, the local LLM works. =="
