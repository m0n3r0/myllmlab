# Qwen3.6-35B-A3B — Setup & Runbook (bartowski Q3_K_XL)

Current local coding model on this Mac Studio (M1 Max, 32 GB), replacing the
Qwen3-Coder-30B-A3B Q4_K_M era. Verified working 2026-08-04.

## What it is

| Property | Value |
|---|---|
| Model | Qwen3.6-35B-A3B (official `Qwen/Qwen3.6-35B-A3B`, Apr 2026) |
| Arch | `qwen3_5_moe` — 35B total / 3B active per token, 256 experts / 8 active |
| Context | 262 144 native; we run it at 65 536 |
| Thinking | **YES** (official template — `reasoning_effort` works, unlike the coder model) |
| Tools | **YES**, out of the box (proper JSON `tool_calls`, no template hacks) |
| License | Apache-2.0 |
| Quant | bartowski `Q3_K_XL` (3-bit-class, imatrix-calibrated), 18.2 GB |
| GGUF source | `bartowski/Qwen_Qwen3.6-35B-A3B-GGUF:Q3_K_XL` (427K downloads) |
| Ollama tag | `qwen36-35b-a3b:q3kxl` |

Why Q3_K_XL instead of Q4_K_M: same speed class (3B-active MoE), and the
18.2 GB weights leave room for a 64K context in the 29 GB usable unified
memory. Measured load: **19 GB total at 65 536 ctx, 100 % GPU**.

## How to run

```bash
# Ollama CLI
ollama run qwen36-35b-a3b:q3kxl

# Hermes (this repo's purpose)
hermes -m qwen36-35b-a3b:q3kxl --provider "Local (localhost:11434)"
# or inside a session: /model qwen36-35b-a3b:q3kxl
```

Hermes config wiring (already applied to `~/.hermes/config.yaml`):

```yaml
custom_providers:
  - name: Local (localhost:11434)
    base_url: http://localhost:11434/v1
    model: qwen3-coder:64k            # default unchanged
    models:
      qwen3-coder:64k:                { context_length: 65536 }
      qwen36-35b-a3b:q3kxl:           { context_length: 65536 }
agent:
  reasoning_overrides:
    "qwen36-35b-a3b:q3kxl": high      # thinking works — do NOT set "none"
```

## Verified results (curl against http://localhost:11434/v1)

| Test | Result |
|---|---|
| Load | 65 536 ctx, 100 % GPU, 19 GB |
| Thinking | `reasoning_effort: high` accepted; reasoned 17×23 = 391 |
| Tools | `get_weather` → proper `tool_calls` JSON, `finish: tool_calls` |
| Coding | `prime_factors(n)` executed, all test cases pass |
| Speed | same class as the coder model (3B-active MoE on M1 Max) |

## Caveats

- **Thinking length variance**: with thinking on, the model sometimes "thinks"
  for thousands of tokens before answering. It needs a generous token budget.
  Hermes does not cap `max_tokens` for this provider, so real sessions are
  fine — but short curl tests with `max_tokens` 400–4000 returned *empty
  content* (thinking consumed the whole budget). Use ≥ 6000 for manual tests.
- **Vision projector NOT attached**: the repo also ships `mmproj-…-f16.gguf`
  (899 MB, the multimodal tower). The offline import below skipped it —
  irrelevant for coding. See Troubleshooting if vision is ever needed.
- **No registry tag**: only the local `qwen36-35b-a3b:q3kxl` tag exists, not
  `hf.co/bartowski/…:Q3_K_XL`. The registry pull is wedged server-side (see
  Troubleshooting) but nothing depends on it.

## How it was installed (offline path — the important workaround)

The plain `ollama pull hf.co/bartowski/…:Q3_K_XL` downloads both blobs
(18.2 GB weights + 899 MB mmproj) then fails fetching a **490-byte config
blob** from hf.co with `context deadline exceeded` — the ollama server's
outbound HTTP to that one URL is wedged while shell `curl` works fine.
Workaround: import the already-downloaded blob directly, no registry:

```bash
# The blob is the complete GGUF (content-addressed by its sha256 name):
cat > /tmp/Modelfile.qwen36 <<'EOF'
FROM /Users/user/.ollama/models/blobs/sha256-1451710903a99bfe99edb7b4de3f12ae80e0ef4d90cd6c64c774a4bde8b7f8ad
PARAMETER num_ctx 65536
EOF
ollama create qwen36-35b-a3b:q3kxl -f /tmp/Modelfile.qwen36
# -> "writing manifest / success"
```

Copy of this Modelfile lives in `scripts/Modelfile.qwen36-q3kxl`.
