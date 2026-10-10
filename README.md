# LLM Lab — Sushi: Qwen3.8-Flash-Next on Apple M1 Max (32 GB)

Decision record: how this host runs a frontier-class local LLM, and with
what. **Current answer (2026-10-10): the Sushi engine streaming
`Qwen3.8-Flash-Next-Sushi-2bpw` from SSD** — a model class that previously
needed a 48 GB+ Mac, running on our 32 GB one.

This replaces the Ollama/GGUF era (Qwen3.6-35B-A3B Q3_K_XL and earlier).
The old docs were purged 2026-10-10; they live on in git history if ever
needed.

## Host

| Property | Value |
|---|---|
| Machine | Mac Studio (Mac13,1) |
| CPU | Apple M1 Max, 10 cores |
| RAM | 32 GB unified memory |
| GPU | 24-core integrated (Metal) |
| OS | macOS 26.6.2 |
| GPU wired limit | 29 696 MB (`sysctl iogpu.wired_limit_mb`, resets at reboot) |
| Runner | **Sushi 1.2.1** (brew `beamivalice/tap/sushi`) |

## Current setup

**Engine: [Sushi](https://github.com/beamivalice/sushi)** — a native
Apple Silicon inference server (fork of ddalcu's mlx-serve) running custom
EXL3-Affine hybrid "Sushi quants". OpenAI-compatible API on
`http://127.0.0.1:12345`, plus a built-in terminal/browser chat.

**Model:
[`beamster/Qwen3.8-Flash-Next-Sushi-2bpw`](https://huggingface.co/beamster/Qwen3.8-Flash-Next-Sushi-2bpw)**
(pack of `Qwen/Qwen3.8-Flash-Next`):

- Routed experts (48 layers × 512 + MTP layer) at **2 bits/weight** (EXL3);
  dense parts 8-bit affine — 35.0 GiB of weights
- **MTP head included** — multi-token-prediction speculative decoding
- Vision tower included (runs text-only by default on a streamed load)
- Context up to 1M tokens (YaRN ×4 over native 262 144)
- Quality: KLD 0.208 / 85.9 % top-1 vs the bf16 checkpoint; 84 % on
  LLMProbe Hard 50 (per the model card)
- License: Qwen Community License 1.0
- Disk footprint: ~65 GiB (35 GiB weights + 29.8 GiB 4-bit n-gram table,
  which stays on SSD and is never loaded into GPU memory)

## How a 48 GB model runs on 32 GB: SSD streaming

The pack is too big to be resident, so Sushi streams the routed experts
from SSD: `--ssd-budget-gb N` keeps N GiB resident (trunk + KV cache +
expert cache) and reads the rest per token. Same replies as a resident
load, at a speed set by the SSD; `--expert-pick-tolerance 0.3` is a small
lossy mode that skips SSD reads for near-equivalent cached experts.

Run commands, memory tables and caveats:
**[docs/QWEN38-SUSHI-SETUP.md](docs/QWEN38-SUSHI-SETUP.md)** — or the short
version:

```bash
./setup.sh        # installs sushi, pulls the model (~65 GiB download)
./smoke_test.sh   # verifies the server answers and measures tokens/s
```

## Why this replaces the Ollama/GGUF line

| | Old (Ollama GGUF) | New (Sushi) |
|---|---|---|
| Model | Qwen3.6-35B-A3B (2026-04) | Qwen3.8-Flash-Next (current gen) |
| Effective quant | Q3_K_XL, 18.2 GB resident | 2 bpw experts, 18 GiB resident + SSD stream |
| Generation speed | ~47 tok/s (measured) | ~20–28 tok/s expected on this host |
| Context | 64K practical | 66K default recipe, up to 1M possible |
| Extras | — | MTP speculative decoding, prompt-lookup decoding, vision tower |

The trade: roughly half the token speed for a much newer, much larger
model, with thinking and tool-calling kept. Speed on the M1 Max is
SSD-bound; the author's reference numbers for this exact chip/RAM class
([@Beamsters1, 2026-10-06](https://x.com/Beamsters1/status/2107475620708118817)):
~20–24 tok/s typical, ~28 tok/s max, ~200 tok/s prefill. Locally measured
numbers land in docs/QWEN38-SUSHI-SETUP.md once the first run completes.

## Repo layout

| Path | What |
|---|---|
| [docs/QWEN38-SUSHI-SETUP.md](docs/QWEN38-SUSHI-SETUP.md) | Setup & runbook for the Sushi stack (start here) |
| [docs/UNSLOTH-STUDIO.md](docs/UNSLOTH-STUDIO.md) | Unsloth Studio (local train/eval/export UI on :8888) — verified install notes |
| [docs/RESEARCH-NOTES.md](docs/RESEARCH-NOTES.md) | Fact-checks & model landscape, incl. the 2026-10 correction on "Qwen3.8" |
| [docs/LORA.md](docs/LORA.md) | LoRA/QLoRA fine-tuning via MLX (headless path; Studio is the GUI path) |
| `setup.sh` | One-shot install: brew sushi + model pull |
| `smoke_test.sh` | Server health + real-prompt speed check |
| `lora/data/` | Tiny working train/valid/test set for the LoRA pipeline |
