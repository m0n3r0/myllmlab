# LLM Lab — proven local LLM stack for Apple M1 Max (32 GB)

What actually runs on this host, verified. Two tools, two jobs:

| Job | Tool | Status |
|---|---|---|
| **Frontier inference** (chat, coding agent backend) | [Sushi](https://github.com/beamivalice/sushi) serving `Qwen3.8-Flash-Next-Sushi-2bpw`, SSD-streamed | installed 2026-10-10, model pulling |
| **Training / fine-tuning / eval / export** (and small-model inference) | [Unsloth Studio](https://github.com/unslothai/unsloth) 2026.10.3, web UI + CLI | **confirmed working by operator 2026-10-10** |

Setup details: [docs/QWEN38-SUSHI-SETUP.md](docs/QWEN38-SUSHI-SETUP.md) ·
[docs/UNSLOTH-STUDIO.md](docs/UNSLOTH-STUDIO.md)

This replaces the Ollama/GGUF era (Qwen3.6-35B-A3B Q3_K_XL and earlier).
The old docs were purged 2026-10-10; they live on in git history.

## Host

| Property | Value |
|---|---|
| Machine | Mac Studio (Mac13,1) |
| CPU | Apple M1 Max, 10 cores |
| RAM | 32 GB unified memory |
| GPU | 24-core integrated (Metal) |
| OS | macOS 26.6.2 |
| GPU wired limit | 29 696 MB (`sysctl iogpu.wired_limit_mb`, resets at reboot) |
| Disk free | tight — the Sushi pack alone is ~65 GiB |

## Tool 1 — Sushi (inference)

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

**How a 48 GB model runs on 32 GB:** `--ssd-budget-gb N` keeps N GiB
resident (trunk + KV cache + expert cache) and streams the remaining routed
experts from SSD — same replies, at SSD-set speed; the optional
`--expert-pick-tolerance 0.3` lossy mode skips reads for near-equivalent
cached experts. OpenAI-compatible API on `http://127.0.0.1:12345`.

Expected speed on this host (author's numbers, same chip/RAM,
[@Beamsters1 2026-10-06](https://x.com/Beamsters1/status/2107475620708118817)):
~20–24 tok/s typical decode, ~28 max, ~200 tok/s prefill. Locally measured
numbers land in the setup doc once the first run completes.

```bash
./setup.sh        # installs sushi, pulls the model (~65 GiB download)
./smoke_test.sh   # verifies the server answers and measures tokens/s
```

## Tool 2 — Unsloth Studio (training), and its limits on this Mac

Web UI on `http://127.0.0.1:8888` (launch the app, or
`~/.unsloth/studio/unsloth_studio/bin/unsloth studio`) plus a full CLI
(`train`, `chat`, `inference`, `export`, `eval`). Bundles Metal builds of
llama.cpp, whisper.cpp, stable-diffusion.cpp and the MLX stack. Full notes:
[docs/UNSLOTH-STUDIO.md](docs/UNSLOTH-STUDIO.md).

Proven to run here — within these hardware limits:

- **No CUDA**: training runs the MLX/Metal backend; Unsloth's headline
  CUDA-kernel speedups don't apply. Fine-tuning speed is Apple-Silicon-bound.
- **32 GB unified memory**: LoRA/QLoRA only, small-to-mid bases. ~3B is
  trivial (validated: ~6 GB peak); a 35B-class 4-bit base is the ceiling
  and tight (~24–26 GB, short sequences, everything else closed).
  **No full fine-tuning of large models.**
- **Not interchangeable with Sushi packs**: Studio trains/serves MLX and
  GGUF models; it cannot load the streamed EXL3-Affine 2bpw pack, and Sushi
  cannot train. Frontier inference stays with Sushi; Studio fine-tunes
  smaller models.
- **Shared disk and RAM**: Studio checkpoints/exports compete with the
  65 GiB Sushi pack for disk; don't train while Sushi holds 18–22 GiB wired.

The headless/scriptable LoRA alternative (raw `mlx-lm`, validated on-host):
[docs/LORA.md](docs/LORA.md).

## Repo layout

| Path | What |
|---|---|
| [docs/QWEN38-SUSHI-SETUP.md](docs/QWEN38-SUSHI-SETUP.md) | Sushi + Qwen3.8-Flash-Next setup & runbook |
| [docs/UNSLOTH-STUDIO.md](docs/UNSLOTH-STUDIO.md) | Unsloth Studio install, CLI, limitations |
| [docs/RESEARCH-NOTES.md](docs/RESEARCH-NOTES.md) | Fact-checks & model landscape, incl. the 2026-10 correction on "Qwen3.8" and the HF parallel-download tests |
| [docs/LORA.md](docs/LORA.md) | LoRA/QLoRA via raw MLX (headless path) |
| `setup.sh` | One-shot install: brew sushi + model pull |
| `smoke_test.sh` | Sushi server health + real-prompt speed check |
| `lora/data/` | Tiny working train/valid/test set for the LoRA pipeline |
