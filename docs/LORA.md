# Optional headless LoRA (mlx-lm)

Unsloth Studio is the primary path for LoRA/QLoRA. This document is the
manual/scriptable loop, using the mlx-lm venv at `~/llm-lab/.venv-mlx` (from
the older `llm-lab` repo). If that venv or its base models are absent, use
Studio instead.

Ollama/llama.cpp cannot fine-tune. MLX is the local path; Studio also trains
through MLX/llama.cpp, this doc is the manual control loop.

## Memory budget (32 GB unified)

LoRA trains adapter matrices (rank 8–16) but the full base must be resident,
plus activations. Batch 1, `--grad-checkpoint`:

| Base (MLX 4-bit) | Weights | Training total | Verdict |
|---|---|---|---|
| 3B smoke model | ~2 GB | ~6 GB | trivial |
| 35B-class 4-bit | ~19 GB | ~24–26 GB | fits, tight — `--num-layers 8`, `--max-seq-length 512`, everything else closed |

No full fine-tuning of large models. Old Qwen3.6 35B-A3B/27B bases were pruned
on 2026-08-05 and are not re-downloaded; choose a fresh base deliberately
rather than silently re-pulling an old one.

Rules: adapters on the top `--num-layers` only (8–16 is plenty for style/format),
short sequences, close everything else while training anything ≥ 27B.

## The loop

```bash
V=~/llm-lab/.venv-mlx/bin

# 1. Pick an MLX 4-bit base (a GGUF from Ollama does NOT work here).
#    Choose a fresh base deliberately; do not re-pull pruned old models.
#    $V/hf download mlx-community/<chosen-model>-4bit
BASE=mlx-community/<chosen-model>-4bit

# 2. Prepare data: {train,valid,test}.jsonl, one {"text": ...} per line.
DATA=<your-data-dir>

# 3. Train (QLoRA on the quantized base).
$V/mlx_lm.lora --train \
  --model "$BASE" \
  --data "$DATA" \
  --fine-tune-type lora \
  --num-layers 8 --batch-size 1 --max-seq-length 512 \
  --grad-checkpoint \
  --learning-rate 1e-5 --iters 600 \
  --adapter-path lora/adapters

# 4. Fuse adapters into a standalone model.
$V/mlx_lm.fuse --model "$BASE" \
  --adapter-path lora/adapters \
  --save-path lora/fused-model

# 5a. Serve the fused model (MLX-native). Sushi cannot load MLX models.
$V/mlx_lm.server --model lora/fused-model --port 8080

# 5b. Optional: convert to GGUF for serving elsewhere (fuse with
#     --de-quantize first, then llama.cpp convert_hf_to_gguf.py, then
#     `ollama create` with a Modelfile). Ollama currently has no models.
```

## Smoke test

Regenerate a small arithmetic fixture (the old `lora/data/` example was purged):

```bash
python3 -c "
import json, random, pathlib
random.seed(0)
d = pathlib.Path('/tmp/lora-data'); d.mkdir(exist_ok=True)
for name, n in [('train',48), ('valid',8), ('test',8)]:
    rows = []
    for _ in range(n):
        a, b = random.randint(2,99), random.randint(2,99)
        rows.append({'text': f'Q: what is {a} times {b}?\nA: {a} times {b} is {a*b}.'})
    (d/f'{name}.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows))
"
```

Then, with a 3B 4-bit base (first run downloads it if not cached):

```bash
$V/mlx_lm.lora --train --model mlx-community/Llama-3.2-3B-Instruct-4bit \
  --data /tmp/lora-data --num-layers 4 --batch-size 1 --iters 20 \
  --adapter-path /tmp/lora-smoke
```

Success = falling train loss and an `adapters.safetensors` written at iter 20.
Last validated 2026-08-05: ~360 tok/s, ~2.03 GB peak, 1.737M trainable params
(0.054% of the 3B).

## Notes

- LoRA on a quantized base (QLoRA) is the default — base stays 4-bit, adapters
  train in higher precision. Quality loss vs full fine-tune is minor for
  adaptation tasks.
- `--resume-adapter-file` continues an interrupted run.
- Pruned models stay pruned; if a larger LoRA base is ever wanted, choose and
  download a fresh model explicitly (allow time at this host's HF throttle;
  queue after any in-flight pull — the throttle is per-IP).
- Fine-tuning data quality is the whole game; the arithmetic set is a pipeline
  test, not a useful adapter.