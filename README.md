# LLM Lab — 1-bit / 2-bit model selection for Apple M1 Max (32 GB)

Decision record: which 1-bit / 2-bit quantized LLM can run locally on this
host **including KV cache**, and how to run it.

> **New here? Start with the [ELI5 runbook](docs/ELI5-RUNBOOK.md)** — a
> plain-language, step-by-step guide for a human operator (no jargon).
> Commands below are the condensed version.

## Host

| Property | Value |
|---|---|
| CPU | Apple M1 Max, 10 cores |
| RAM | 32 GB unified memory |
| GPU | 24-core integrated (Metal) |
| OS | macOS 26.5 |
| Disk free | ~287 GB |
| Runner | Ollama 0.31.1 (already installed) |

## Decision

**Model: `majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit`** (HuggingFace)

- **2-bit** affine weight quantization, group size 64 (the "RotorQuant" /
  TurboQuant lineage; upstream llama.cpp/Ollama now handle KV-cache
  quantization natively, the legacy fork is NOT required)
- 35B total parameters, **3B active per token** (MoE) — 35B-class quality
  at ~3B-class inference speed
- Text-only (vision tower stripped) — smaller, no vision overhead
- License: Apache-2.0
- MLX-native (Apple Silicon), also servable via Ollama/llama.cpp
- Updated 2026-07-20 (current as of 2026-08-03)

## Why this one (and what was rejected)

Searched HuggingFace + Ollama registry 2026-08-03 for every 1-bit/2-bit
LLM candidate. Full table:

| Model | Bits | Total size | Fits 32 GB? | Notes |
|---|---|---|---|---|
| **Qwen3.6-35B-A3B 2bit (chosen)** | 2 | ~9–11.7 GB | **YES** | 3B active MoE, Apache-2.0, current |
| microsoft/bitnet-b1.58-2B-4T | 1.58 (ternary) | ~1.2 GB | YES | true 1-bit, but only 2B params — much weaker |
| DeepSeek-V4-Flash-2bit-DQ | 2 | 96.5 GB | NO | real DeepSeek 2-bit, but ~10× over budget |
| DeepSeek-V4-Flash-2bit-M-DQ | 2/8 mix | 106 GB | NO | same, larger |
| Kimi-K3-2bit-UVMAX | 2 | ~700 GB (2.81T params) | NO | 2.81T params — physically impossible |
| qwen3.5:122b-a10b q4 | 4 | 81.4 GB | NO | latest Qwen line has no 1/2-bit builds |
| Salad / Golem / Qubic | — | — | — | no Apple Silicon support at all |

The user wanted "the real DeepSeek / latest Qwen / Kimi3" — none of the
*real* flagship models fit: DeepSeek-V4 2-bit is 96–106 GB, Kimi K3 is
2.81T params (~700 GB even at 2-bit). The official 1-bit Qwen
(Qwen3-30B-A3B-Bitnet, 2025) has been pulled from HuggingFace (404). The
**latest 2-bit model that fits** is the Qwen3.6-35B-A3B 2-bit build.

## Memory budget (weights + KV cache + runtime)

Model config (verified from config.json): 40 layers, full-attention every
4 layers (10 full-attn layers), hidden 2048, 2 KV heads, head_dim 256.

KV cache per token (fp16): 2 (K+V) × 2 heads × 256 dim × 2 bytes × 10
attn layers = 20 KB/token. Halved with q8_0 KV-cache quantization.

| Context | KV fp16 | KV q8_0 |
|---|---|---|
| 8k | 0.17 GB | 0.08 GB |
| 32k | 0.67 GB | 0.34 GB |
| 128k | 2.68 GB | 1.34 GB |
| 256k | 5.37 GB | 2.68 GB |

Total budget at 128k context, q8 KV: ~11.7 GB weights + 1.34 GB KV +
~3 GB runtime/OS = **~16 GB of 32 GB — comfortable headroom** (leaves
room for the tier0 scan and system). Even 256k context with q4 KV cache
stays at ~16 GB. Reproduce with `./fit_check.py`.

## How to run

```bash
# MLX path (fastest on Apple Silicon)
pip install --upgrade mlx-lm        # (or use the repo venv: uv venv .venv)
python - <<'EOF'
from mlx_lm import load, generate
model, tokenizer = load("majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit")
response = generate(model, tokenizer, prompt="hello", max_tokens=100)
print(response)
EOF
```

Ollama path (KV-cache quantized, matches the model card's recommendation):

```bash
OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1 ollama run \
    hf.co/majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit
```

(If the Ollama registry import isn't available for this tag, the MLX
path above is the primary route.)

## Status

- [x] Research complete (2026-08-03)
- [x] `bench.py` added — measures load time, TTFT, tokens/s, peak RSS
- [x] Model downloaded + tested (2026-08-03): Huihui Q2_K GGUF, 14 GB,
      ~47 tok/s generation, 100% GPU. See "Token speed" above.
- [x] ELI5 runbook (`docs/ELI5-RUNBOOK.md`) + `smoke_test.sh` for a
      human operator; both verified working.
- [ ] MLX 2-bit build (`majentik/...`) benchmark — optional follow-up;
      the GGUF path is already measured and is the recommended one.

## Token speed

**Measured 2026-08-03** on this M1 Max (32 GB), Huihui Q2_K GGUF via
Ollama with `OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1`:

| Metric | Value |
|---|---|
| Generation (eval) rate | **~47 tokens/s** (46.99–47.90 across runs) |
| Prompt ingestion rate | 118–676 tokens/s (depends on prompt size) |
| Model size in RAM | 14 GB, **100% GPU** (Metal), 32k context |
| First-token latency | ~1 s after load (load itself ~0.2 s warm) |
| 252-token essay | 5.66 s wall time |

That's roughly 150–200 words per minute of streaming output — the model
is not the bottleneck; human reading speed is.

The `.venv` (mlx_lm) and `bench.py` remain available for the MLX 2-bit
build (`majentik/...`) if you ever want to compare the two runtimes.

## Alternative: Huihui GGUF (Ollama-servable)

Found via a Japanese local-AI recommendation post
([@croudgoat, 2026-08-03](https://x.com/croudgoat/status/2084161547467899296)):
`huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF`
(97,779 downloads). Same Qwen3.6-35B-A3B MoE base as the chosen MLX
build, but:

- Claude-4.7-Opus reasoning distillation
- abliterated (refusal behavior removed)
- MTP head (multi-token prediction — faster token generation)
- **GGUF** format — runs on the already-installed Ollama, no MLX needed

Sizes (verified from the HF tree) and fit at q8 KV cache, via
`./fit_check.py --model hh-qXk`:

| Profile | Effective bits | Weights | Total @32k ctx | Total @128k ctx | Fits 32 GB? |
|---|---|---|---|---|---|
| hh-q2k | 2.75 (Q2_K) | 13.25 GB | 16.59 GB | 17.59 GB | YES |
| hh-q3k | 3.5 (Q3_K) | 17.17 GB | 20.51 GB | 21.51 GB | YES |
| hh-q4k | 4.5 (Q4_K) | 21.71 GB | 25.05 GB | 26.05 GB | YES (tight) |

Run it:

```bash
# Ollama (uses the KV-cache quantization path from the model card)
OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1 ollama run \
    hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K
```

Notes:

- **Not a true 2-bit build.** Q2_K is ~2.75 effective bits — heavier than
  the MLX 2-bit pick (11.74 GB). The trade is the Opus-reasoning
  distillation + MTP speed + Ollama compatibility, for ~1.5 GB more.
- **Abliterated** = refusal-removed. Fine to run locally; it is a
  different use case from the clean Apache-2.0 MLX build. Check the
  license (huihui-ai builds are typically llama.cpp-permissive, but
  verify on the model card before redistribution).
- Same base model as the MLX pick, measured on this host (2026-08-03):
  ~47 tok/s generation, 14 GB RAM, 100% GPU (see "Token speed" above) —
  the GGUF path is the recommended one and is already verified end-to-end
  via `smoke_test.sh`; the MLX 2-bit build remains an optional follow-up.

---

## Current state (2026-08-04) — the GGUF path is the production setup

The decision record above traces the huihui Q2_K era. Since then the host
settled on a cleaner, verified setup (all findings documented in `docs/`):

| Doc | What's in it |
|---|---|
| [docs/QWEN36-35B-A3B-SETUP.md](docs/QWEN36-35B-A3B-SETUP.md) | Current model: Qwen3.6-35B-A3B (bartowski Q3_K_XL, 18.2 GB), how to run, verified results, offline-install workaround |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Every failure mode hit (400s, template hacks, CDN throttle, tail EOFs, server HTTP wedge) + fixes |
| [docs/RESEARCH-NOTES.md](docs/RESEARCH-NOTES.md) | Fact-checks: "Qwen3.8" doesn't exist, Escha-W2, Kimi K3 GGUF reality, bartowski identity, alternatives |
| [scripts/Modelfile.qwen36-q3kxl](scripts/Modelfile.qwen36-q3kxl) | Working Modelfile for `qwen36-35b-a3b:q3kxl` |
| [scripts/watch_pull.sh](scripts/watch_pull.sh) | PID-agnostic pull-completion watcher (verified 9/9) |

Installed models (`ollama list`, 2026-08-05):

- `qwen36-35b-a3b:q3kxl` — **current default for long coding** (thinking + tools, 64K ctx, 19 GB load)
- `qwen3-coder:64k` — previous pick (Q4_K_M, no thinking, template hack)
- `qwen3.6:27b`, `qwen2.5:7b`, `llama3.2:3b`, `snowflake-arctic-embed2`

Pruned 2026-08-05 (~73 GB reclaimed): `hf.co/huihui-ai/…:Q2_K` (degenerate —
see RESEARCH-NOTES progression), the HF-cache Qwen3.6-27B GGUF + UD-MLX-4bit
duplicates of `qwen3.6:27b`, and the local `models/Qwen3.6-35B-A3B-4bit` MLX
copy (GGUF/Ollama is the production path; re-download if the MLX comparison
is ever run).

Run it in Hermes: `/model qwen36-35b-a3b:q3kxl` (or
`hermes -m qwen36-35b-a3b:q3kxl --provider "Local (localhost:11434)"`).
