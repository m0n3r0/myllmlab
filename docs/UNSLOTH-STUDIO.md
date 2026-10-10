# Unsloth Studio — local training & inference UI (operator-confirmed working)

GUI/CLI companion to this repo's Sushi inference stack: **Sushi serves the
frontier model; Unsloth Studio is where fine-tuning, evaluation, export and
experiments happen.** Documented 2026-10-10 from the live installation;
operator confirms it works.

## What it is

Unsloth Studio — a local web UI +
CLI to **run and train** LLMs and diffusion models (GGUF, MLX, FLUX, …).
Free, Apache-2.0. Train LLM/diffusion/TTS/embedding models with Unsloth's
low-memory kernels, design datasets, evaluate checkpoints, export to
GGUF/merged/LoRA formats — all local.

Official sources: site **https://unsloth.ai** · repo
**https://github.com/unslothai/unsloth** (docs: https://docs.unsloth.ai)

## This installation

| Property | Value |
|---|---|
| Package version | `unsloth 2026.10.3` (installed 2026-10-10) |
| Desktop app | `~/Applications/Unsloth Studio.app` (thin launcher) |
| Launch chain | app → `~/.local/share/unsloth/launch-studio.sh` → `~/.unsloth/studio/unsloth_studio/bin/unsloth` |
| Real install | `~/.unsloth/studio/` — Python 3.13.14 venv, FastAPI + uvicorn |
| Web UI | `http://127.0.0.1:8888` (`/api`, `/api/health`) |
| LAN access | off by default; `unsloth studio -H 0.0.0.0 -p 8888` or Settings → Remote & LAN |
| Disk footprint | ~4.3 GB total (`~/.unsloth`) |
| Status | **confirmed working by operator, 2026-10-10** |

Bundled runtimes under `~/.unsloth/` (prebuilt by unslothai):

| Component | Version / build | Purpose |
|---|---|---|
| llama.cpp | b11505 (`unslothai/llama.cpp` fork, **Metal** backend) | GGUF inference |
| MLX stack | mlx 0.32.3, mlx-lm 0.31.3, mlx-vlm 0.7.4, transformers 5.5.0 | Apple-Silicon training & inference |
| whisper.cpp, audio.cpp | prebuilt | speech / audio |
| stable-diffusion.cpp | prebuilt | image generation |
| node | prebuilt | frontend tooling |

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
$U start             # launch a coding agent (Claude, Codex, Hermes, …) against it
```

State lives in `~/.unsloth/studio/`: `studio.db`, `runs/`, `outputs/`
(checkpoints), `exports/`, `rag/`, `data-designer/`, `logs/server/`.

## Limitations on this Mac (32 GB M1 Max)

Confirmed working, within these bounds:

- **MLX/Metal backend only — no CUDA.** Unsloth's headline training
  speedups are CUDA kernels; here training runs through the bundled MLX
  stack, so throughput is Apple-Silicon-bound (the on-host LoRA smoke test
  in `docs/LORA.md` measured ~360 tok/s on a 3B base).
- **LoRA/QLoRA only for mid-size models.** Budgets (validated on-host, see
  LORA.md): ~3B base ≈ 6 GB peak (trivial); 35B-class 4-bit base ≈ 24–26 GB
  (fits, tight — short sequences, `--num-layers 8`, everything else
  closed). **Full fine-tuning is realistic only for small models.**
- **Not interchangeable with the Sushi pack.** Studio trains/serves MLX and
  GGUF models; it cannot load `Qwen3.8-Flash-Next-Sushi-2bpw` (EXL3-Affine
  is sushi-only), and Sushi cannot train. Fine-tune a smaller MLX base in
  Studio; serve the frontier model with Sushi.
- **Shared resources.** Checkpoints/exports compete with the 65 GiB Sushi
  pack for disk. Never train while Sushi holds 18–22 GiB of wired GPU
  memory — one big job at a time.

## How it fits this repo

- **Inference of the frontier model → Sushi** (Qwen3.8-Flash-Next-2bpw,
  `docs/QWEN38-SUSHI-SETUP.md`). Studio is not used for that; its bundled
  llama.cpp/MLX serve smaller models.
- **Fine-tuning → Studio's web UI is the easy path**; the manual `mlx-lm`
  LoRA loop in `docs/LORA.md` remains the scriptable/headless path. Same
  32 GB memory rules apply either way (LoRA/QLoRA, short sequences, close
  other apps).
- **Ports**: Studio 8888, Sushi 12345, Ollama 11434 — no conflicts. Still
  don't run big model *loads* concurrently: unified memory is shared.
- Leftover from the Qwen3.6 era: `~/.unsloth/unsloth_qwen3_6_mlx/`
  (1.3 GB venv, July 2026) — not used by Studio; safe to delete if disk
  pressure ever demands it.
