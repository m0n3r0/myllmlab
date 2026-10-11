# Qwen3.8-Flash-Next (Sushi 2bpw) — Setup & Runbook

Current local model stack on this Mac Studio (M1 Max, 32 GB), replacing the
Ollama/GGUF line. Installed 2026-10-10.

## What it is

| Property | Value |
|---|---|
| Base model | `Qwen/Qwen3.8-Flash-Next` (current Qwen generation) |
| Pack | [`beamster/Qwen3.8-Flash-Next-Sushi-2bpw`](https://huggingface.co/beamster/Qwen3.8-Flash-Next-Sushi-2bpw) |
| Engine | [Sushi](https://github.com/beamivalice/sushi) 1.2.1 (MLX inference server, Apple Silicon only) |
| Weights | 35.0 GiB — EXL3 2-bit routed experts + 8-bit affine dense parts |
| n-gram table | 29.8 GiB, 4-bit, read from SSD (never in GPU memory) |
| Disk footprint | **~65 GiB** total in `~/.sushi/models/` |
| MTP | head included; speculative decoding on by default for resident loads |
| Context | up to 1M tokens (YaRN ×4 over native 262 144) |
| API | OpenAI-compatible on `http://127.0.0.1:12345` |
| License | Qwen Community License 1.0 |

## Install (done 2026-10-10)

```bash
brew install beamivalice/tap/sushi                       # engine
sushi pull beamster/Qwen3.8-Flash-Next-Sushi-2bpw        # ~65 GiB download
```

`./setup.sh` in the repo root runs both steps.

## How to run (32 GB Mac — SSD-streaming recipe)

From the sushi README, tuned for this host:

```bash
sudo sysctl iogpu.wired_limit_mb=27000    # GPU may use ~27 GiB (resets at reboot;
                                          # this host currently runs 29696 — fine)
sushi serve --model ~/.sushi/models/Qwen3.8-Flash-Next-Sushi-2bpw \
  --ssd-budget-gb 18 --ctx-size 66000 --expert-pick-tolerance 0.3
```

- `--ssd-budget-gb 18` — keep 18 GiB resident (trunk, KV cache, expert
  cache), stream remaining experts from SSD. Answers are identical to a
  resident load.
- `--expert-pick-tolerance 0.3` — *lossy*: on a cache miss, reuse the best
  cached expert whose router probability is ≥ 0.7× the missed one. Saves SSD
  reads. **Leave it out for exact replies.**
- `--no-vision` is implied on streamed loads (vision weights would eat the
  expert cache); pass `--vision` only if image input is needed.
- Faster-but-tighter variant from the author's M1 Max 32 GB post
  ([@Beamsters1, 2026-10-06](https://x.com/Beamsters1/status/2107475620708118817))
  — **measured faster on this host (21.8 tok/s warm), recommended**:

```bash
sushi serve --model ~/.sushi/models/beamster/Qwen3.8-Flash-Next-Sushi-2bpw \
  --ssd-budget-gb 18 --ctx-size 66000 --kv-quant 8 --expert-pick-tolerance 0.3
```

(**not** 22 GiB at 66k ctx — that combination gets long prompts
memory-refused; see Caveats. The 22 GiB recipe works at 32k ctx only.)

Interactive chat instead of a bare server:

```bash
sushi run beamster/Qwen3.8-Flash-Next-Sushi-2bpw --ssd-budget-gb 18 \
  --ctx-size 66000 --expert-pick-tolerance 0.3
```

(`sushi run` pulls if needed, serves, and opens a chat in the terminal plus
a browser UI at the printed URL. `/bye` exits.)

Point any OpenAI-compatible client at `http://127.0.0.1:12345/v1`.
`sushi launch <agent>` wires up coding agents (claude, codex, hermes,
aider, …) against the local server automatically — agents run from their
own home under `~/.sushi/<agent>/`, so your usual config is untouched.
For an existing Hermes install instead, add a provider with
`base_url: http://127.0.0.1:12345/v1`,
model `beamster/Qwen3.8-Flash-Next-Sushi-2bpw`, `context_length` matching
the server's `--ctx-size` (use 66000 for agent sessions); no API key.

Agent choice (checked 2026-10-10): Sushi has no "official" agent — the
server normalizes Qwen3.8's XML tool-call dialect for every API, so pick
by UX. Most upstream-tested: Claude Code, Codex, omp, opencode (CHANGELOG
fixes). Installed on this host: hermes, opencode, grok → start with
`sushi launch hermes`; fall back to `sushi launch opencode` if tool
calling misbehaves. The old Hermes `reasoning_effort` 400s were
Ollama-side; Sushi accepts off→max (incl. xhigh) on every API.

## Other Sushi packs on this 32 GB Mac? (investigated 2026-10-10)

Sushi's whole catalog is six packs; engine support is pack-specific (it does
not load arbitrary MLX/GGUF models — that is what Unsloth Studio / Ollama
cover). Fit on 32 GB:

| Pack | Weights | Stated req. | 32 GB verdict |
|---|---|---|---|
| **Qwen3.8-Flash-Next-Sushi-2bpw** (ours) | 35.0 GiB | 48 GB, or **32 GB streamed** | YES — the only documented 32 GB path |
| Qwen3.8-Flash-Next-Sushi-2.6bpw | 44.0 GiB | 64 GB+ | Maybe — see below |
| Qwen3.8-Flash-Next-Sushi-3bpw | 49.3 GiB | 64 GB+ | Impractical |
| Qwen3.8-Flash-Next-Sushi-4bpw | 63.7 GiB | 96 GB+ | No |
| MiMo-V2.6-Flash-Sushi-2.3bpw | 83.6 GiB | 128 GB | No |
| GLM-5.3-Flash-Sushi-2.4bpw | 90.0 GiB | 128 GB | No |

Why 2.6bpw is the only "maybe": all Qwen3.8 packs share the **same 8-bit
dense trunk** (attention, embedding, lm_head) — only the routed experts
differ in size, and experts are exactly what SSD-streaming fetches on
demand. So the resident floor (trunk + KV + expert cache ≈ 18 GiB) is
identical; the author confirmed 2.6bpw streams on 48 GB, "way slower than
2bpw". On 32 GB it should load with the same `--ssd-budget-gb 18` recipe,
at roughly ~30% more expert bytes per token read (expect ~13–18 tok/s).
Blockers on this host: disk (the 2.6bpw pack is ~74 GiB and cannot coexist
with the 65 GiB 2bpw pack in current free space) and speed. Quality gain
per the model card: KLD 0.208 → 0.136. Verdict: stick with 2bpw on 32 GB;
2.6bpw is the upgrade path if RAM or disk grows.

## Expected performance (M1 Max 32 GB, SSD-bound)

From the author's post on the same chip/RAM: **~20–24 tok/s typical,
~28 tok/s max decode, ~200 tok/s prefill** (sushi 1.2.0-dev2, ram cache
22 GB, temp 0, small lossy mode). Sushi's README quotes ~20 tok/s decode
for the streamed 32 GB recipe. Local measurements: see "Verified results"
below.

For comparison, the retired Ollama GGUF setup did ~47 tok/s on a
Qwen3.6-35B-A3B — half the speed here is the price for a current-gen,
much larger model.

## Caveats

- **Disk**: the pack is ~65 GiB; keep ≥ 70 GiB free before pulling.
  (2026-10-10: to make room we deleted the stale 15 GB HF-cache leftover
  `orcarouter/OrcaSAQ-2-Cyber-27B-Uncensored-GGUF` — never part of this
  repo's model line — the 1.3 GB `~/.unsloth/unsloth_qwen3_6_mlx`
  venv from the July Qwen3.6 era, and the retired 17 GB
  `~/qwen36-convert/` folder (GGUF + Modelfiles/scripts) entirely.)
- **`iogpu.wired_limit_mb` resets at reboot** — re-set it before serving,
  or the load may be refused.
- **Speed is SSD-limited**: other heavy disk I/O during a session
  (downloads, backups) directly slows token generation.
- **Close big apps** while serving: the plan comes within ~1 GiB of the
  GPU wired limit (`--wired-margin-gib` tunes this).
- **Sushi packs only**: this engine runs its own EXL3-Affine quants — it
  does not load GGUF, and the pack does not load in transformers/vLLM/
  mlx-lm/ollama.
- **Lossy flag**: with `--expert-pick-tolerance` set, outputs differ from
  a resident load. Drop the flag when exactness matters (evals, diffs).
- **Context too small kills agent sessions (hit 2026-10-11)**: with
  `--ctx-size 32768`, a tool-using session dies mid-run with
  `400 (prompt 34438 tokens exceeds ctx_size 32768)` — tool schemas +
  tool results + thinking eat 32k fast. **Use `--ctx-size 66000` for chat/
  agent work.** The 32k recipe is only for max-speed short chats.
- **Big budget + big ctx = admission refusals (hit 2026-10-11)**: with
  `--ssd-budget-gb 22 --ctx-size 66000`, a 36.5k-token prompt was refused
  (`[admission] needed=4742 MB available=4342 MB`) — the fat expert cache
  leaves too little transient prefill workspace. **The documented
  `--ssd-budget-gb 18` pairing is the reliable one** (19.3 GiB resident,
  ~6 GB admission headroom, 18 tok/s decode); 22 GiB only works at 32k
  ctx. Rule: budget and context trade against each other on 32 GB.
- **Session-length ceiling ~50–65k tokens (hit 2026-10-11)**: a long
  browser-chat session eventually died with
  `400 (prompt 66272 tokens exceeds ctx_size 66000)`. Raising `--ctx-size`
  further doesn't help on this host — prefill workspace (~4.7 GB at 36.5k
  tokens, growing linearly) hits the admission wall before the context
  limit does; the model's 1M window is unreachable at 32 GB RAM.
  **Workflows: start a fresh chat, or compact-and-continue** (ask the
  model to summarize the session state, paste into a new chat — the SSD
  prefix cache makes the re-prefill cheap). Routinely needing 60k+
  sessions = the hardware limit talking; the fix is more RAM.
- **Ollama is untouched**: the old GGUF models still run via Ollama if
  ever wanted; the two servers use different ports (11434 vs 12345). Mind
  combined RAM — don't run both models at once.

## Verified results (this host, 2026-10-10, sushi 1.2.1)

- [x] Engine installed: sushi 1.2.1 via `beamivalice/tap`
- [x] Model pulled: 64.7 GB in `~/.sushi/models/` (~4.3 h at this line's
      ~4.4 MB/s per-IP HF throttle, one resume after a CDN drop)
- [x] Served + chat verified via the OpenAI API (count-to-20, transformer
      and photosynthesis explanations — all coherent)
- [x] Measured (prompt 824 tok for prefill; 180–250-token generations,
      temp 0):

| Recipe | Decode cold | Decode warm | Prefill |
|---|---|---|---|
| README: `--ssd-budget-gb 18 --ctx-size 66000` | 14.2–16.5 tok/s | ~15.8 tok/s | ~101 tok/s |
| **Author: `--ssd-budget-gb 22 --ctx-size 32768 --wired-margin-gib 2`** | 15.9 tok/s | **21.8 tok/s** | 133 tok/s |

The author's claims (20–24 typical / 28 max / ~200 prefill, on
v1.2.0-dev2) hold up: warm decode lands right in the typical range.
**The author recipe is the recommended one on this host** — but note the
22 GiB budget is refused (`ExpertCacheDoesNotFit`) with the default 4 GiB
wired margin; `--wired-margin-gib 2` is required with our
`iogpu.wired_limit_mb=29696`.
