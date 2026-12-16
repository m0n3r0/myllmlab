# Qwen3.8-Flash-Next (Sushi 2bpw) — Setup & Runbook

Current status: 2026-12-16. Sushi 1.2.1 is installed; the model pack was
removed from disk to free space. Re-pull with `./setup.sh` (~65 GiB) before
serving. Performance figures are from 2026-10-10, before removal.

## What it is

| Property | Value |
|---|---|
| Base model | `Qwen/Qwen3.8-Flash-Next` |
| Pack | [`beamster/Qwen3.8-Flash-Next-Sushi-2bpw`](https://huggingface.co/beamster/Qwen3.8-Flash-Next-Sushi-2bpw) |
| Engine | Sushi 1.2.1 (MLX inference server, Apple Silicon) |
| Weights | 35.0 GiB — EXL3 2-bit routed experts + 8-bit affine dense parts |
| n-gram table | 29.8 GiB, 4-bit, read from SSD (never in GPU memory) |
| Disk footprint | ~65 GiB in `~/.sushi/models/` |
| MTP | head included; speculative decoding on by default for resident loads |
| Model window | 1M tokens (YaRN ×4 over native 262,144) |
| Practical context on 32 GB | ~50–65k tokens (see Caveats) |
| API | OpenAI-compatible on `http://127.0.0.1:12345/v1` |
| License | Qwen Community License 1.0 |

## Install / re-pull

```bash
brew install beamivalice/tap/sushi      # engine (already installed here)
sushi pull beamster/Qwen3.8-Flash-Next-Sushi-2bpw   # ~65 GiB
```

`./setup.sh` runs both steps and checks the **home/Data** volume for ~70 GiB
free (it used to check `/`, the 18 GiB sealed system volume). It does not set
the GPU wired limit; see Caveats.

## Run (32 GB Mac — SSD streaming)

Reliable recipe for chat and agent sessions:

```bash
sudo sysctl iogpu.wired_limit_mb=27000    # resets at reboot; this host uses 29696
sushi serve --model ~/.sushi/models/beamster/Qwen3.8-Flash-Next-Sushi-2bpw \
  --ssd-budget-gb 18 --ctx-size 66000
```

- `--ssd-budget-gb 18` keeps ~18 GiB resident (trunk, KV, expert cache) and
  streams the rest from SSD. Answers match a resident load when the lossy flag
  is omitted.
- Omit `--expert-pick-tolerance` for exact outputs. Add
  `--expert-pick-tolerance 0.3` only if you accept slightly different answers
  for speed (it reuses a near-equivalent cached expert on a miss).
- `--no-vision` is implied on streamed loads; pass `--vision` only for images.
- The model's 1M window is not reachable at 32 GB; practical sessions top out
  around 50–65k tokens (see Caveats).

Short-chat-only variant (author's measured 21.8 tok/s warm, 133 tok/s prefill):

```bash
sushi serve --model ~/.sushi/models/beamster/Qwen3.8-Flash-Next-Sushi-2bpw \
  --ssd-budget-gb 22 --ctx-size 32768 --wired-margin-gib 2
```

Do **not** use `22 GiB / 66k`: it gets refused (`ExpertCacheDoesNotFit` /
admission). The 22 GiB budget works at 32k context only. 32k context also kills
agent sessions (a 34k prompt returns `400 prompt exceeds ctx_size`); use 66k
for agents. Rule: budget and context trade against each other on 32 GB.

Interactive chat:

```bash
sushi run beamster/Qwen3.8-Flash-Next-Sushi-2bpw --ssd-budget-gb 18 --ctx-size 66000
```

`/bye` exits. It opens a terminal chat plus a browser UI at the printed URL.

Point any OpenAI-compatible client at `http://127.0.0.1:12345/v1`. For an
existing Hermes install, add a provider with `base_url:
http://127.0.0.1:12345/v1`, model
`beamster/Qwen3.8-Flash-Next-Sushi-2bpw`, and `context_length` matching the
server (use 66000 for agent sessions). No API key.

`sushi launch hermes` wires up an agent automatically; fall back to
`sushi launch opencode` if tool calling misbehaves. Sushi normalizes the
model's XML tool-call dialect for every API.

## Other packs on 32 GB

Only the 2bpw pack is verified here. The 2.6bpw pack (~44 GiB weights, ~74 GiB
on disk) would stream with the same ~18 GiB resident floor, but needs ~30% more
expert bytes per token (expect ~13–18 tok/s; not verified on this host) and
cannot coexist with the 2bpw pack in current free space. It is the upgrade path
if RAM or disk grows. The 3/4bpw, MiMo and GLM packs are impractical on 32 GB.

## Performance (last verified 2026-10-10)

| Recipe | Decode cold | Decode warm | Prefill |
|---|---|---|---|
| `18 GiB / 66k` (documented reliable) | 14.2–16.5 tok/s | ~15.8 tok/s | ~101 tok/s |
| `22 GiB / 32k` + 2 GiB wired margin (short chats) | 15.9 tok/s | **21.8 tok/s** | 133 tok/s |

The author's claims (~20–24 typical / ~28 max / ~200 prefill on v1.2.0-dev2)
are in the right range; the 22 GiB/32k row is the fast short-chat path, not
the agent default.

## Caveats

- **Disk**: the pack is ~65 GiB; keep ≥ 70 GiB free before pulling. The pack is
  not currently on disk; `setup.sh` checks home free space and aborts below 70 GiB.
- **`iogpu.wired_limit_mb` resets at reboot** — re-set it before serving, or the
  load may be refused. This host currently runs 29,696 MB.
- **Speed is SSD-limited**: other heavy disk I/O (downloads, backups) directly
  slows generation. Close big apps while serving; the plan comes within ~1 GiB
  of the GPU wired limit (`--wired-margin-gib` tunes this).
- **Sushi packs only**: this engine runs its own EXL3-Affine quants; it does not
  load GGUF, and the pack does not load in transformers/vLLM/mlx-lm/Ollama.
- **Lossy flag**: with `--expert-pick-tolerance`, outputs differ from a resident
  load. Drop it when exactness matters (evals, diffs).
- **Context**: 32k kills agent sessions (400 on a 34k prompt). Use 66k for
  agents. `22 GiB / 66k` is refused. Practical session ceiling is ~50–65k:
  a long browser-chat session eventually returns `400 prompt exceeds
  ctx_size`; raising ctx further hits the prefill admission wall before the
  model's 1M window. Start a fresh chat or compact-and-continue (summarize the
  session, paste into a new chat; the SSD prefix cache makes re-prefill cheap).
  Routinely needing 60k+ sessions is the hardware limit; the fix is more RAM.
- **Ollama** is installed but has no models; don't run big model loads
  concurrently. The servers use different ports (11434 vs 12345).