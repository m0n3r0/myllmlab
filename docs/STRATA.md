# Strata on this Mac (Apple Silicon, Metal)

Strata (https://github.com/Niko1221/Strata) is a separate local inference
app/engine: chat, coding and image work with models running locally. It is
free/open source (MIT), no account, and supports Apple Silicon through its own
Metal engine.

Status: Strata v0.2.32 documented 2026-12-16 (check the releases page for a
newer build). This Mac qualifies: M1 Max, 32 GB unified memory, macOS 27.2.1
(requires 15+), 108 GiB free at last check. The Strata Mac guide measured an
M1 Max with 34 GB; your 32 GB is close, so large models will stream parts from
the internal SSD instead of staying fully resident.

## What it is — and what it is not

- Strata has its own model packs/quantizations: Inkling-2-Mini, Qwen4-35B-A3B,
  Qwen3.8-Flash-Next, Qwen3.6/Ornith, Tencent Hy4-Flash, etc. It is **not** a
  drop-in for the Sushi 2bpw EXL3-Affine pack. Use Sushi for that exact pack;
  Strata can run other Qwen3.8 quantizations (Q2_0, IQ2_XS, IQ3_XXS, IQ3_S) and
  other models/packs it lists.
- It is an inference/UI app, not a training tool. Sushi remains the frontier
  inference path here; Unsloth Studio remains the training/eval/export path.

## Install (desktop app)

1. Open the official releases page:
   https://github.com/Niko1221/Strata/releases/latest
2. Download `Strata-0.2.32-macos-arm64.dmg` (~154 MB). The Metal engine is
   inside the Mac build; nothing is compiled and no Command Line Tools are
   needed for the app or the Terminal install.
3. Open the DMG, drag Strata into Applications, then launch it. If macOS says
   the app is "damaged" or unverified, use the project's official
   troubleshooting/Open Anyway step; don't disable Gatekeeper globally. Optional:
   verify the release against `SHA256SUMS.txt`.
4. Choose a model and storage folder, download/prepare, then chat. The first
   launch can take a while to check/prepare large files; there is no fixed
   startup time. Closing the app stops its managed engine.

Terminal alternative (same engine, no GUI):

```sh
curl -fsSL --connect-timeout 15 --max-time 120 \
  https://github.com/Niko1221/Strata/releases/latest/download/install.sh \
  -o install.sh && sh install.sh

strata launch
```

`strata launch --plan` inspects what fits/what is missing before downloading.
For scripts: `strata launch --yes --no-tui`. Other commands:
`strata launch --status`, `strata launch --stop`, `strata update --check`.

Default local endpoint: `http://127.0.0.1:8080` — chat page at `/`,
OpenAI-compatible API at `/v1`, Anthropic-style API at `/v1/messages`.

The app/terminal path needs no Command Line Tools; a source build
(`./setup.sh`) does and builds the Metal engine locally.

## 32 GB guidance

Unified memory counts once. The GPU maps the model and keeps it resident while
running; when the pack plus ~12 GiB for the OS/prompt/KV/draft layer does not
fit, the engine streams experts from the internal SSD with read-ahead (and can
write a secondary experts copy). That works but is slower. The Strata guide's
M1 Max 34 GB measurement is close to this machine.

- **Inkling-2-Mini**: SQ-20 (~19.4 GB; 32+ GB unified) or SQ-15 (~14.3 GB;
  24 GB Mac) are comfortable fits. SQ-10 (~10.5 GB) is for 16 GB.
- **Qwen4-35B-A3B**: Compact (~11.5 GB) / Balanced (~22.6 GB) / Ultra
  (~28.1 GB). Balanced is the plausible 32 GB pick; Ultra is tight. Check the
  app/plan.
- **Qwen3.8-Flash-Next**: Q2_0 (~37.6 GB file; ~50 GB with buffers),
  IQ3_XXS (~47 / ~60), IQ3_S (~54.8 / ~68) will not stay resident; they
  stream. The Coder (~23 GB of experts) is the smaller coding option. Downloads
  for the smaller Qwen3.8 packs are 66–76 GB plus prep/draft; not the first
  choice on 32 GB.
- Let the app/plan recommend. `strata launch --plan` shows missing pieces before
  download. A bigger pack can be forced with a warning; streaming works but is
  slower.

## Disk / practical notes

- Model download size is not RAM use; prep, draft layers and sometimes a
  separate experts copy add more. Keep free space (108 GiB at last check).
- Keep models on the internal SSD. An external disk is untested and likely much
  slower.
- Other heavy disk I/O slows generation; close big apps while a model runs.
- First launch can take time to check/prepare; no fixed startup time.
- Strata is not a training tool; don't expect fine-tuning here.

## Relationship to this repo's stack

- **Sushi** — frontier Qwen3.8 2bpw streamed pack; use Sushi for that exact pack.
- **Strata** — alternative frontend for its own supported packs/models; useful
  when you want a different UI/quant or a model not in Sushi's catalog.
- **Unsloth Studio** — training/eval/export; Strata is not a training tool.
- Don't run big inference loads concurrently; unified memory and disk are shared.