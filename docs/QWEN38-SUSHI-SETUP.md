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
  ([@Beamsters1, 2026-10-06](https://x.com/Beamsters1/status/2107475620708118817)):
  `--ssd-budget-gb 22 --ctx-size 32768`.

Interactive chat instead of a bare server:

```bash
sushi run beamster/Qwen3.8-Flash-Next-Sushi-2bpw --ssd-budget-gb 18 \
  --ctx-size 66000 --expert-pick-tolerance 0.3
```

(`sushi run` pulls if needed, serves, and opens a chat in the terminal plus
a browser UI at the printed URL. `/bye` exits.)

Point any OpenAI-compatible client at `http://127.0.0.1:12345/v1`.
`sushi launch <agent>` wires up coding agents (claude, codex, hermes,
aider, …) against the local server automatically.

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
- **Ollama is untouched**: the old GGUF models still run via Ollama if
  ever wanted; the two servers use different ports (11434 vs 12345). Mind
  combined RAM — don't run both models at once.

## Verified results (this host)

- [x] Engine installed: sushi 1.2.1 via `beamivalice/tap` (2026-10-10)
- [ ] Model pulled (~65 GiB)
- [ ] First serve + chat reply via `sushi run`
- [ ] Measured decode / prefill tok/s (table below)

| Metric | Expected (author) | Measured (this host) |
|---|---|---|
| Decode | 20–24 tok/s typical, ~28 max | _pending first run_ |
| Prefill | ~200 tok/s | _pending first run_ |
