# LLM Lab — local stack on Apple M1 Max (32 GB)

Current status: 2026-12-16. Sushi 1.2.1 is installed, but the ~65 GiB
Qwen3.8 model pack was removed from disk to free space; re-pull it with
`./setup.sh`. Unsloth Studio 2026.12.9 is installed and working.

Primary tools, two jobs:

| Job | Tool | Status |
|---|---|---|
| Frontier inference (chat / agent backend) | Sushi 1.2.1 serving `beamster/Qwen3.8-Flash-Next-Sushi-2bpw`, SSD-streamed | engine installed; model pack not currently on disk (~65 GiB); `./setup.sh` re-pulls |
| Training / fine-tuning / eval / export (and small-model inference) | Unsloth Studio 2026.12.9 (web UI + CLI) | installed, working |

Strata is a separate alternative inference frontend; see [Strata](docs/STRATA.md).
It is not a drop-in for the Sushi 2bpw pack.

Docs:
- [QWEN38-SUSHI-SETUP](docs/QWEN38-SUSHI-SETUP.md) — Sushi setup, the reliable 18 GiB/66k recipe, limits.
- [UNSLOTH-STUDIO](docs/UNSLOTH-STUDIO.md) — Studio install/CLI/limits.
- [RESEARCH-NOTES](docs/RESEARCH-NOTES.md) — short notes: current picks, what doesn't fit, pruned models, download tips.

This is the current stack. The old Ollama/GGUF and Qwen3.6 era is retired; its
details are in git history.

## Host

| Property | Value |
|---|---|
| Machine | Mac Studio (Mac13,1) |
| CPU | Apple M1 Max, 10 cores |
| RAM | 32 GB unified |
| GPU | 24-core integrated (Metal) |
| OS | macOS 27.2.1 |
| GPU wired limit | 29,696 MB (resets at reboot) |
| Disk | 108 GiB free at last check; Sushi pack ~65 GiB (not currently pulled) |

## Tool 1 — Sushi (inference)

Model: [`beamster/Qwen3.8-Flash-Next-Sushi-2bpw`](https://huggingface.co/beamster/Qwen3.8-Flash-Next-Sushi-2bpw)
(pack of `Qwen/Qwen3.8-Flash-Next`).

- 35.0 GiB weights: 2-bit routed experts + 8-bit dense; 29.8 GiB n-gram read from SSD.
- MTP head included; vision included but text-only by default on streamed loads.
- Model window 1M; practical on 32 GB ~50–65k tokens (see the runbook).
- OpenAI-compatible API on `http://127.0.0.1:12345/v1`.
- Runs on 32 GB by streaming experts: the reliable recipe is
  `--ssd-budget-gb 18 --ctx-size 66000`. `22 GiB / 66k` is refused;
  `22 GiB / 32k` is short-chat-only.
- Last measured 2026-10-10 (model since removed): 21.8 tok/s warm with the
  22 GiB/32k recipe, 133 tok/s prefill; 18 GiB/66k ~15.8 tok/s warm.

```bash
./setup.sh        # engine (if needed) + pull ~65 GiB; checks the home disk
./smoke_test.sh   # serves + sends a real prompt, reports tok/s
```

`setup.sh` checks the home/Data volume (it used to check `/`), not the sealed
system volume.

## Tool 2 — Unsloth Studio (training / inference UI)

Web UI `http://127.0.0.1:8888`; CLI `train`, `chat`, `inference`, `export`,
`eval`, `list-checkpoints`, `start`.

- MLX/Metal only — no CUDA; LoRA/QLoRA for mid-size models; no full fine-tuning
  of large models.
- Cannot load the Sushi EXL3 pack; Sushi cannot train. Frontier inference =
  Sushi; fine-tune smaller models in Studio.
- Shares disk/RAM with the Sushi pack; don't run big model loads concurrently.

The Studio CLI is the scriptable/headless path; no external venv or repo dependency.

## Strata (alternative inference frontend)

Strata (Niko1221/Strata) is a separate local inference app/engine with its own
model packs. It runs on Apple Silicon via Metal; your M1 Max 32 GB qualifies
(macOS 15+, you're on 27.2.1). It is not a drop-in for the Sushi 2bpw EXL3
pack — use Sushi for that pack; use Strata for the models/packs it lists.

- Install: `Strata-0.2.32-macos-arm64.dmg` (~154 MB) from the official releases,
  drag to Applications, open; the Metal engine is included. Or terminal:
  `curl .../install.sh` then `strata launch`.
- 32 GB: unified memory counts once; large models stream experts from the
  internal SSD (works, slower). The guide measured an M1 Max 34 GB this way.
  Good fits: Inkling-2-Mini SQ-20 (~19.4 GB) / SQ-15 (~14.3 GB); Qwen4-35B-A3B
  Balanced (~22.6 GB) if offered; Qwen3.8 Q2_0 (~37.6 GB file) / Coder (~23 GB
  experts) will stream and are slower. Check the app/plan before downloading.
- `strata launch --plan` shows what fits/missing. API:
  `http://127.0.0.1:8080/v1` (OpenAI-compatible), `/v1/messages` (Anthropic),
  chat page at `/`. Stop/update: `strata launch --stop`,
  `strata update --check`.
- Disk: models are large (some Qwen3.8 downloads 66–76 GB) plus prep/draft;
  keep free space and keep models on the internal SSD. Full details:
  [STRATA](docs/STRATA.md).

## Repo layout

| Path | What |
|---|---|
| `docs/QWEN38-SUSHI-SETUP.md` | Sushi setup/runbook, reliable recipe, caveats |
| `docs/UNSLOTH-STUDIO.md` | Studio install/CLI/limits |
| `docs/STRATA.md` | Strata install/32 GB guidance |
| `docs/RESEARCH-NOTES.md` | current notes: fits/doesn't fit, pruned policy, download tips |
| `setup.sh` | install/pull Sushi model |
| `smoke_test.sh` | Sushi health + speed check |