# Notes — current stack & limits (2026-12-16)

## Current stack

- Sushi 1.2.1 + `beamster/Qwen3.8-Flash-Next-Sushi-2bpw` (SSD-streamed) for
  frontier inference. The model pack was removed from disk on 2026-12-16 to
  free space; re-pull with `./setup.sh` (~65 GiB).
- Unsloth Studio 2026.12.9 for training/eval/export. MLX/Metal; LoRA/QLoRA for
  mid-size models; no full fine-tuning of large models.
- Retired: the Ollama/GGUF and Qwen3.6-35B-A3B production stack, and the old
  1-bit/2-bit picks. The 2026-08-05 prune deleted the Qwen3.6 35B-A3B MLX-4bit
  and 27B MLX/GGUF copies; they are not re-downloaded. Choose a fresh base
  deliberately if one is ever needed.

## Not possible / no Apple Silicon runtime

- **DeepSeek V4-Flash** — the GGUF repo is a placeholder with no weights; even
  a real build is 400 GB+.
- **Kimi K3** — 2.8T params; checkpoints ~1.56 TB; ggml KDA support is still
  pending; cannot fit this Mac in any format.
- **Escha-W2** — 2-bit 35B; no llama.cpp kernel exists for its quant, and its
  runtimes are NVIDIA/Linux-only. No macOS path.
- **Qwen-AgentWorld** — an environment-simulator world model, not a coder.

## Other models that can fit

Sizes from 2026-08 research; re-check before use. The current pick is Qwen3.8
on Sushi.

- Gemma-4-26B-A4B, Q4 ~16.9 GB (Apache-2.0, 4B-active MoE)
- Ornith-1.0-35B, Q4 ~22.1 GB (MIT, Qwen3.5-MoE-based)
- Gemma-4-31B, Q4 ~18.3 GB (dense; slower than the A4B)
- Qwen3.6-35B-A3B, Q4 ~21–22 GB (older pick; retired in this repo's history)

## Sushi due diligence

Young OSS: repo created 2026-09-20, 862 commits by the lead, 322 by
mlx-serve author ddalcu, 10 contributors, MIT. The binary is ad-hoc signed,
not notarized (`spctl` rejects; brew bypasses Gatekeeper); updates verify
SHA-256 + signature. Independent measurement: ~21.5 tok/s on M1 Max 64 GB with
the 2.6bpw pack (v1.1.1). Treat it as a new dependency: pin versions, watch
the repo.

## Downloads

- ~4.4 MB/s per-IP HF throttle. `aria2c`/hf_xet parallelism stalls or kills the
  stream (0 B/s or HTTP/2 cancel); use a resumable `sushi pull` and rerun on
  failure. Parallel load adds fragility, not throughput.

## Pruned-model policy

2026-08-05 prune: Qwen3.6 35B-A3B MLX-4bit and 27B MLX/GGUF deleted; do not
silently re-pull. If a larger LoRA base is ever wanted, choose and download a
fresh model explicitly.