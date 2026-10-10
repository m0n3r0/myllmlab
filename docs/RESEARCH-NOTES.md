# Research notes — fact-checks & model landscape (2026-08-03/04)

Everything below was verified live against HuggingFace/GitHub APIs, not from
memory. Dates are 2026-08-04 unless noted.

> **2026-10-10 addendum — this record is superseded.** Two things aged out:
>
> 1. **"Qwen3.8 does not exist" (below) is no longer true.** `Qwen/Qwen3.8-Flash-Next`
>    is a real, current official release, and `beamster/*-Sushi-*bpw` packs of
>    it ship for Apple Silicon. The 2026-08 search was correct *at the time*
>    (only a renamed 4B distill existed); the model line moved on.
> 2. **The production pick changed.** The host now runs
>    `Qwen3.8-Flash-Next-Sushi-2bpw` on the Sushi engine (SSD-streamed, fits
>    32 GB) — see README.md and docs/QWEN38-SUSHI-SETUP.md. The
>    Qwen3.6-35B-A3B/Ollama stack below is retired; its docs were purged
>    (git history).
>
> What still holds: the "not possible on 32 GB" class (DeepSeek V4, Kimi K3,
> Escha-W2's missing Apple runtime), and the per-IP HF CDN throttle notes.

## "Qwen3.8" does not exist  *(true as of 2026-08-04; superseded — see addendum)*

- HF search for `Qwen3.8` returns exactly one thing:
  `Ma7ee7/Qwen3.8_4B_Distilled` — a random uploader's finetune of
  Qwen3-4B-Thinking, arbitrarily *renamed* "Qwen3.8". 1 like, 56 downloads.
- Qwen's official org, newest first: Qwen3-ASR (speech, Jul 22) →
  Qwen-AgentWorld-35B-A3B (world model, Jun 25) → Qwen3.5/3.6 line
  (Apr–Jun 2026). The newest real LLM generation is **Qwen3.6**
  (Qwen3.6-27B dense; Qwen3.6-35B-A3B MoE — 5.9M downloads).
- `Qwen/Qwen3.6-35B-A3B` official config: `qwen3_5_moe`, 40 layers,
  hidden 2048, 256 experts / 8 active, 262 144 ctx, multimodal.

## Sushi legitimacy due-diligence (2026-10-10)

Checked before betting the stack on it. Sources: GitHub API, HF API,
brew tap, local binary, X (authenticated, via CDP).

**Legit signals**

- `@Beamsters1` (author): X account since **May 2018**, Bangkok; interacts
  normally with `@ddalcu` (mlx-serve author — the project sushi forks).
- `github.com/beamivalice/sushi`: created 2026-09-20, **862 commits** by
  the lead, real day-by-day history; **ddalcu himself has 322 commits** in
  it; 10 contributors; 190★ / 23 forks; MIT (NOTICE lists ported/vendored
  code).
- Independent reproduction in the post's replies: `@_zhibo` measured
  21.5 tok/s on M1 Max 64 GB with the 2.6bpw pack (v1.1.1) — matches
  claims; `@joske0000` got real technical support answers.
- HF org `beamster`: ~3.1k total downloads across 6 packs, honest quality
  tables (their own KLD chart shows 2bpw worse than bigger packs —
  no overclaiming).
- Brew formula pins sha256 and downloads from GitHub releases
  (v1.0.5→v1.2.1, weekly cadence); `sushi update` verifies SHA-256 +
  signature before swapping.

**Risk notes (accepted)**

- Binary is **adhoc-signed, not notarized** (`spctl` rejects; no stapled
  ticket) — normal for brew CLI tools, but Gatekeeper is bypassed by brew.
  Mitigation: public source + pinned sha256.
- Project is ~3 weeks old, single lead author, self-reported benchmarks.
- Pack license: Qwen Community License 1.0 (fine for local use).

Verdict: **legit young OSS project**, not malware indicators; treat like
any new dependency — pinned versions, watch the repo.

## HF parallel-download attempts on this line (2026-10-10)

Tested while pulling the 64.8 GiB Sushi-2bpw pack:

- Baseline: `sushi pull` (sequential curl) holds a steady **~4.4 MB/s**.
- `aria2c -x16` on a resolve URL: redirects to the xet-bridge CDN, which
  serves **0 bytes** to range-parallel clients.
- `hf download` + hf_xet (`HF_XET_HIGH_PERFORMANCE=1`, single 2.24 GiB
  file, run solo): 10+ chunk connections establish (AWS xet backends) but
  sustain **0 B/s** — transfers stall before first byte.
- Parallel load breaks the working path: during one test, the concurrent
  sushi stream was killed (`curl (92) HTTP/2 ... CANCEL` at 85% of a file;
  partial kept, reruns resume).

Verdict: the 2026-08 "per-IP ~4 MB/s throttle" note still holds in the
Xet era — parallelism on this line adds fragility, not throughput. Use a
plain resumable `sushi pull`; on failure just rerun it.

## Escha-W2 (2-bit Qwen3.6-35B-A3B) fact-check

The Ciru Inference Lab report (llm.ciru.ai/research/escha-vs-35b) claims a
2-bit 12.3 GB build "leads the released 35B field".

- **Real**: `EschaLabs/Qwen3.6-35B-A3B-Escha-W2` (Apache-2.0, 2 682
  downloads, Jul 30 2026). 2/3-bit mixed experts + int8 trunk, 12.3 GB
  verified from the repo file listing.
- **Numbers conflict**: the report says HumanEval+ 90.9; Escha's own model
  card says **92.07**. Same model, same benchmark, two figures.
- **"Leads the field" is a dead heat**: per the report itself, 90.9 vs 90.24
  (Chadrock v2) on n=164 tasks — within EvalPlus sampling error (±2–3 pp).
  On MBPP+ Escha actually trails (75.7 vs 77). The #1 rank rests on their
  private "HermesAgent-20" suite.
- **Cannot run on this Mac**: custom `eschamoe` quant (no llama.cpp kernel —
  GitHub search for `eschamoe` = 0 repos), runtimes are NVIDIA/Linux-only
  (sm_80–sm_120, no macOS build). No path exists to run Escha on Apple
  Silicon from anyone.
- Verdict: direction plausible (2-bit MoE + int8 trunk ≈ near Q4), specific
  numbers = unverified vendor claims.

## Kimi K3 — why "GGUF first, then quant" breaks at 2.78T

- Official: 2.8T params, KDA attention + AttnRes, 896 experts / **16 active**,
  1M ctx, MXFP4-class weights; checkpoint = **1.56 TB** (verified: 118 files
  on HF). "World's first open 3T-class model."
- The fp16 intermediate for a textbook convert would be ~5.5 TB. Real K3
  GGUFs are **direct-packed** (no fp16 step): GrEarl Q2_K ≈ 930 GB,
  prometheusAIR REAP55-pruned IQ1_M ≈ 340 GB.
- Toolchain not merged: K3 arch (KDA) is pending in ggml-org PR #26185 +
  unsloth fork PR #48. Stock llama.cpp/Ollama can't load K3 GGUFs today.
- Only small-RAM path: `kimi-k3-in-c` (FareedKhan-dev, 1 217★) — 176 KB C99
  engine streaming MXFP4 experts from NVMe on 8 GB RAM. CPU-only, no Mac GPU
  build; single-digit tok/s class. Fun, not a daily driver.
- Bottom line: K3 physically cannot fit this Mac in any format.

## bartowski — who is the converter

- Individual, not a company. His own HF profile: "Senior Machine Learning
  Engineer at Red Hat". Most prolific/trusted GGUF converter in the local
  LLM scene since 2023: full quant ladders, imatrix-calibrated low-bit
  quants, benchmark tables, own llama.cpp fork.
- Caveat: one person, self-measured numbers, no org behind it. Still the
  community reference for GGUF quality.

## Alternatives that DO fit this Mac (for the record)

| Model | Quant/size | Notes |
|---|---|---|
| **Qwen3.6-35B-A3B** (chosen) | bartowski Q3_K_XL 18.2 GB | thinking + tools, 64K ctx |
| Qwen3.6-35B-A3B | Q4_K_M 21–22 GB (unsloth/bartowski) | max quality, ~32K ctx |
| Gemma-4-26B-A4B (Google) | Q4_K_M 16.9 GB | Apache-2.0, Jul 2026, 4B-active MoE, 1.4M downloads |
| Ornith-1.0-35B (DeepReinforce) | Q4_K_M 22.1 GB | MIT, Qwen3.5-MoE-based; tight fit |
| Gemma-4-31B (Google) | Q4_K_M 18.3 GB | dense; slower than A4B |

Not possible: DeepSeek V4-Flash (GGUF repo is a placeholder — no weight
files; even real, 400 GB+), Kimi K3 (above), Qwen-AgentWorld (it's an
environment-simulator world model, not a coder).

## Local model progression on this host

huihui Q2_K (worst — degenerate thinking loops, wrong math, empty content)
→ qwen3.6:27b (reliable, no thinking config fight)
→ qwen3-coder:64k (Q4_K_M, great code, NO thinking, template hack for tools)
→ qwen36-35b-a3b:q3kxl (thinking + tools, 64K, 19 GB)
→ **Qwen3.8-Flash-Next-Sushi-2bpw on Sushi** (current, 2026-10-10 —
SSD-streamed 2 bpw EXL3 experts, MTP, ~20–24 tok/s expected; engine switch:
Ollama/GGUF → Sushi)

## Re-verification 2026-08-05

Landscape re-checked against current sources (release trackers, 2026 local-LLM
roundups for 32 GB Macs): no new open-weight releases landed since the
2026-08-03/04 research, and the pick stands. External consensus independently
matches it: Qwen3.6-35B-A3B is the reference "best local coder on 32 GB Mac"
across 2026 roundups; the runner-ups are the same ones listed above
(Qwen3.6-27B Q6_K dense, Gemma-4-26B-A4B / Gemma-4-31B, gpt-oss-20b for
tool-call cleanliness). Nothing in the not-possible class changed: DeepSeek V4,
Kimi K3, and Qwen3.5-122B still exceed this host by an order of magnitude;
Escha-W2 still has no Apple Silicon runtime. Next re-check trigger: a new
open-weight release in the 20–40B class (any Qwen3.7/Gemma refresh, or a
merged llama.cpp KDA/eschamoe kernel).
