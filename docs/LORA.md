# LoRA / QLoRA fine-tuning on this Mac (MLX path)

> **2026-10-10:** Unsloth Studio is now installed on this host and confirmed
> working — see `docs/UNSLOTH-STUDIO.md`. It is the easier GUI path for
> LoRA/QLoRA; this document remains the scriptable/headless path.

Ollama/llama.cpp cannot fine-tune — **MLX is the only local LoRA path** on this
host (`mlx-lm` 0.31.3 in `.venv-mlx`, supports `lora`/`dora`/`full`, quantized
base = QLoRA, and the `qwen3_5_moe` arch of our 35B-A3B production model).

## Memory budget (32 GB unified memory)

LoRA trains only the adapter matrices (rank 8–16, tens of MB) — but the full
base weights must be resident, plus activations. Batch 1, `--grad-checkpoint`:

| Base model (MLX 4-bit) | Weights | Training total | Verdict |
|---|---|---|---|
| Llama-3.2-3B (smoke test) | ~2 GB | ~6 GB | trivial |
| Qwen3.6-35B-A3B-4bit (production match) | ~19 GB | ~24–26 GB | **fits, tight** — `--num-layers 8`, `--max-seq-length 512`; **PRUNED 2026-08-05, do not re-download** (see policy below) |
| Qwen3.6-27B dense 4-bit | ~15 GB | ~22–25 GB | fits; dense = slower per step than the MoE; **also pruned** |

**Pruned-model policy (operator decision, 2026-08-05):** models deleted in the
2026-08-05 prune (35B-A3B MLX-4bit, 27B MLX/GGUF) are NOT re-downloaded. LoRA
work runs on models currently on disk or on a deliberately chosen *new* base —
never on a silent re-pull of a pruned one.

Rules: adapters on the top `--num-layers` only (8–16 is plenty for style/format
adaptation), short sequences for training, close everything else (the tier0
scan, browsers) while training anything ≥ 27B.

## The loop

```bash
V=~/llm-lab/.venv-mlx/bin

# 1. Pick an MLX base model (GGUF from Ollama does NOT work here).
#    Per the pruned-model policy, choose a NEW base deliberately — e.g.:
#    $V/hf download mlx-community/<chosen-model>-4bit
BASE=mlx-community/<chosen-model>-4bit

# 2. Prepare data: {train,valid,test}.jsonl, one {"text": ...} per line
#    (the old lora/data/ example fixture was purged 2026-10-10 — git
#    history, or regenerate a synthetic set, or use Studio's data-designer)
DATA=<your-data-dir>

# 3. Train (QLoRA on the quantized base)
$V/mlx_lm.lora --train \
  --model "$BASE" \
  --data "$DATA" \
  --fine-tune-type lora \
  --num-layers 8 --batch-size 1 --max-seq-length 512 \
  --grad-checkpoint \
  --learning-rate 1e-5 --iters 600 \
  --adapter-path lora/adapters

# 4. Fuse adapters into a standalone model
$V/mlx_lm.fuse --model "$BASE" \
  --adapter-path lora/adapters \
  --save-path lora/fused-model

# 5a. Serve the fused model (MLX-native)
$V/mlx_lm.server --model lora/fused-model --port 8080

# 5b. OR convert back to GGUF for serving elsewhere (optional):
#     fuse with --de-quantize first, then llama.cpp convert_hf_to_gguf.py,
#     then `ollama create` with a Modelfile pointing at the GGUF (offline
#     import — no registry pull needed). Note: the Sushi engine only loads
#     its own packs, so a fused MLX model serves via mlx_lm.server (5a),
#     not via sushi.
```

## Smoke test (validated pipeline, cheap to re-run)

The 64-example synthetic arithmetic fixture (`lora/data/`) was purged
2026-10-10 (git history). Regenerate an equivalent set:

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

Then, with the 3B model:

```bash
$V/mlx_lm.lora --train --model mlx-community/Llama-3.2-3B-Instruct-4bit \
  --data /tmp/lora-data --num-layers 4 --batch-size 1 --iters 20 \
  --adapter-path /tmp/lora-smoke
```

Success = falling train loss and an `adapters.safetensors` written at iter 20.

**Validated 2026-08-05 on this host**: val loss 2.489 → 0.746, train loss
2.212 → 0.779, ~360 tok/s training throughput, peak memory 2.03 GB,
`adapters.safetensors` written (1.737M trainable params, 0.054% of the 3B).

## Notes

- LoRA on a **quantized** base (QLoRA) is the default here — base stays 4-bit,
  adapters train in higher precision. Quality loss vs full fine-tune is minor
  for adaptation tasks.
- `--resume-adapter-file` continues an interrupted run.
- **Pruned models stay pruned** (policy, 2026-08-05): the 19 GB 35B-A3B MLX
  base and the 27B MLX/GGUF copies were deliberately deleted; do not re-pull
  them. If a full-size LoRA base is ever wanted, choose and download a fresh
  model explicitly (~80 min per 19 GB at this line's ~4 MB/s HF throttle;
  queue after any in-flight Ollama pull — the throttle is per-IP).
- Fine-tuning data quality is the whole game; the arithmetic set is a pipeline
  test, not a useful adapter.
