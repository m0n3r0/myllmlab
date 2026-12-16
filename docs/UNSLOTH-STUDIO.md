# Unsloth Studio — local training & inference UI

Current status: 2026-12-16. Unsloth Studio 2026.12.9 is installed and working.
It is the training/eval/export companion to the Sushi inference stack:
Sushi serves the frontier model; Studio is where fine-tuning, evaluation,
export and experiments happen.

## What it is

Unsloth Studio — a local web UI + CLI to run and train LLMs and diffusion
models (GGUF, MLX, FLUX, …). Free, Apache-2.0. Train LLM/diffusion/TTS/
embedding models with Unsloth's low-memory kernels, design datasets, evaluate
checkpoints, export to GGUF/merged/LoRA formats — all local.

Official sources: site https://unsloth.ai · repo
https://github.com/unslothai/unsloth (docs: https://docs.unsloth.ai)

## This installation

| Property | Value |
|---|---|
| Package version | `unsloth 2026.12.9` (installed) |
| Desktop app | `~/Applications/Unsloth Studio.app` (thin launcher) |
| Launch chain | app → `~/.local/share/unsloth/launch-studio.sh` → `~/.unsloth/studio/unsloth_studio/bin/unsloth` |
| Real install | `~/.unsloth/studio/` — Python venv, FastAPI + uvicorn |
| Web UI | `http://127.0.0.1:8888` (`/api`, `/api/health`) |
| LAN access | off by default; `unsloth studio -H 0.0.0.0 -p 8888` or Settings → Remote & LAN |
| Disk footprint | ~2.9 GB (`~/.unsloth`) |
| Status | installed, working |

Bundled runtimes under `~/.unsloth/` (prebuilt by unslothai): llama.cpp with
Metal, the MLX stack, whisper.cpp/audio.cpp, stable-diffusion.cpp and node.

## CLI (same binary the app launches)

```bash
U=~/.unsloth/studio/unsloth_studio/bin/unsloth
$U studio            # serve the web UI on :8888
$U train             # launch a training run (LoRA/QLoRA/full)
$U chat              # interactive chat, model stays warm
$U inference         # one-shot inference
$U export            # checkpoint → merged / GGUF / LoRA adapter
$U eval              # lm-eval-harness on a checkpoint or adapter
$U list-checkpoints  # what training produced so far
$U start             # launch a coding agent against it
```

State lives in `~/.unsloth/studio/`: `studio.db`, `runs/`, `outputs/`
(checkpoints), `exports/`, `rag/`, `data-designer/`, `logs/server/`.

## Limitations on this Mac (32 GB M1 Max)

- **MLX/Metal backend only — no CUDA.** Unsloth's headline training speedups are
  CUDA kernels; here training runs through the bundled MLX stack, so throughput
  is Apple-Silicon-bound.
- **LoRA/QLoRA only for mid-size models.** ~3B is trivial (~6 GB peak);
  a 35B-class 4-bit base is the ceiling and tight (~24–26 GB, short sequences,
  `--num-layers 8`, everything else closed). Full fine-tuning is realistic only
  for small models. Old pruned bases are not re-downloaded; choose a fresh base
  deliberately.
- **Not interchangeable with the Sushi pack.** Studio trains/serves MLX and
  GGUF models; it cannot load the Sushi EXL3 pack, and Sushi cannot train.
  Fine-tune a smaller MLX base in Studio; serve the frontier model with Sushi.
- **Shared resources.** Checkpoints/exports compete with the Sushi pack for
  disk. Don't run big model loads concurrently; unified memory is shared.

## How it fits this repo

- **Inference of the frontier model → Sushi** (see
  [QWEN38-SUSHI-SETUP](QWEN38-SUSHI-SETUP.md)). Studio is not used for that;
  its bundled llama.cpp/MLX serve smaller models.
- **Fine-tuning → Studio's web UI is the easy path**; its CLI is the
  scriptable/headless path. Same 32 GB rules apply either way.
- **Optional raw mlx-lm loop:** `~/llm-lab/.venv-mlx` (from the older
  `llm-lab` repo) if you need manual control — see [LORA](LORA.md). If that
  venv or its bases are absent, use Studio.
- **Ports:** Studio 8888, Sushi 12345, Ollama 11434 (Ollama has no models
  currently). Don't run big model loads concurrently.