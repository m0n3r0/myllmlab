# ELI5: Run the Local LLM on Your Mac — Step by Step

A plain-language guide. No jargon you can't look up in 10 seconds. If you
can copy-paste a command, you can do this. Every command is safe to run
and can be stopped with `Ctrl+C`.

---

## What are we doing?

You are downloading a large language model (an "AI brain") onto your Mac
and running it **entirely on your own computer**. No internet needed
after the download. Your text never leaves the machine.

The model: **Huihui-Qwen3.6-35B-A3B** (Q2_K, ~13 GB download).
- "35B" = it has 35 billion knobs (parameters). Bigger = smarter, roughly.
- "A3B" = only 3 billion of them are active at any moment (a trick called
  MoE) — that's why it's fast enough for your M1 Max.
- "Q2_K" = the "compressed" version. The brain is squished to ~1/8th size
  so it fits in your 32 GB of memory. Slightly less precise, way faster.

---

## Step 0 — Check you have the tools

Open **Terminal** (Spotlight → type "Terminal" → Enter).

Run this and you should see a version number, not an error:

```bash
ollama --version
```

Expected: something like `ollama version 0.31.1`.
If it says "command not found", install Ollama from https://ollama.com
(the big blue download button), then reopen Terminal and retry.

---

## Step 1 — Make sure Ollama is running

Ollama's server is the "waiter" that delivers model answers. Normally the
Ollama app starts it for you at login — but on a headless / SSH / remote
session it often is NOT running, and then everything below fails with
"connection refused". Check:

```bash
curl -s http://127.0.0.1:11434/api/version
```

Expected: `{"version":"0.31.1"}` (any version number is fine).

If you get nothing (error), start the server yourself **in this same
window** — and keep this window open for as long as you want to use the
model:

```bash
ollama serve
```

> Tip: `ollama serve` dies when you close that window (or log out). To
> make it survive reboots, install Ollama via Homebrew (`brew install
> ollama`) and run `brew services start ollama` — then the waiter is
> always on. With the plain app install you must re-run `ollama serve`
> after every boot.

Open a **second** Terminal window for the next steps.

---

## Step 2 — Download the model (once, ~13 GB, takes a while)

In the second Terminal window:

```bash
ollama pull hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K
```

What you'll see: a progress bar (`13 GB ▕████▏`). It takes 20 minutes to
2+ hours depending on your internet. **Let it finish.** Do not close the
window. When done you'll see `success`.

> Tip: if it's slow, it's the internet, not you. You only do this once —
> after this, the model lives on your disk permanently.

---

## Step 3 — Talk to it (your first test)

```bash
ollama run hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K
```

You're now in a chat. Type something simple:

```
Explain quantum computing like I'm five.
```

Press Enter. The model "thinks" and streams its answer word by word.
You'll see a line like `total duration ... eval rate: 12.34 tokens/s`
when it finishes — that number is your **speed**. More is better.

To leave the chat: type `/bye` and Enter.

> First reply is slow (10-30 s) — the model is loading itself into
> memory. After that it's fast. This is normal.

---

## Step 4 — Make it a little faster (optional but recommended)

Your Mac has limited memory (32 GB). The model's "scratchpad" (KV cache)
can be compressed to use less. **Important:** these are *server* settings
— they must be set on the `ollama serve` command, BEFORE the server
starts. Setting them in a different window later does nothing (the server
already read its settings).

If your server is already running from Step 1: stop it (`Ctrl+C` in that
window), then start it again with the settings:

```bash
OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1 ollama serve
```

(Or, if you use Homebrew services: `brew services stop ollama` then
`brew services start ollama` after adding the two variables — the brew
service file passes them through if exported in your shell.)

Then run Step 3 again. This roughly halves the memory the chat uses for
long conversations, with almost no quality loss. (The model's own
documentation recommends exactly these settings.)

You can confirm the settings took effect:

```bash
curl -s http://127.0.0.1:11434/api/version   # server still alive
```

---

## Step 5 — Measure your speed properly (optional)

The repo has a ready-made test for THIS model (`smoke_test.sh`) — it
checks the download, sends a real prompt, and reports tokens/s. From the
`llm-lab` folder:

```bash
cd ~/llm-lab
./smoke_test.sh
```

What you'll see:
- confirmation the model is downloaded (`ollama list`)
- a timed first prompt (slow — it's loading)
- the `eval rate` line with your tokens/s (higher is better)

There is also `bench.py` (`.venv/bin/python bench.py`) — but note it
benchmarks the **MLX 2-bit build** (`majentik/...-MLX-2bit`, a different
runtime that is NOT downloaded yet), not the Huihui Ollama model. Skip it
unless you later want to compare runtimes.

---

## Troubleshooting — the 4 things that can go wrong

| Symptom | Cause | Fix |
|---|---|---|
| `command not found: ollama` | Ollama not installed | Step 0 |
| `curl` to 11434 returns nothing / "connection refused" / Hermes says "APIConnectionError" | Server not running (headless/SSH session, or after reboot) | Step 1: `ollama serve` in its own window |
| Download stuck at 0% | Internet hiccup | `Ctrl+C`, then re-run Step 2 (it resumes from where it stopped) |
| First message takes 30+ s | Model loading into RAM | Wait — normal. Later messages are fast |
| `out of memory` / crash | Too much memory used | Close apps, or use Q3_K (17 GB, still fits) / Q4_K (21 GB, tight) |
| "model 'qwen-3.6' not found" | Typo'd model name | Model names are exact. This machine has `qwen3.6:27b` (Ollama library) and the Huihui `hf.co/huihui-ai/...Q2_K`. Check with `ollama list` |

---

## Cheat sheet (all commands in one place)

```bash
ollama --version                                   # Step 0: check installed
curl -s http://127.0.0.1:11434/api/version        # Step 1: server alive?
ollama serve                                       # Step 1: start server (keep window)
OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_FLASH_ATTENTION=1 ollama serve   # Step 4: server with cheaper memory
ollama pull hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K   # Step 2: download once
ollama run hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K    # Step 3/4: chat
/bye                                               # inside chat: exit
cd ~/llm-lab && ./smoke_test.sh                    # Step 5: verify + measure speed
ollama list                                        # see every installed model (exact names)
```

## Facts worth knowing (so you're not surprised)

- **It's fully offline.** Once downloaded, disconnect Wi-Fi and it still
  works. Your prompts never leave your Mac.
- **It's "abliterated"** — the "please refuse" safety filter was removed
  by the model's creator. It's legal to run; just be aware it answers
  everything, which is why some people like it and some don't.
- **It's a different model from the cloud DeepSeek you use in chat apps.**
  This one is a Qwen model fine-tuned to reason like Claude 4.7 Opus.
  Same idea, different brain.
- **Speed expectation:** measured on this exact Mac (M1 Max, 2026-08-03):
  **~47 tokens/s** generation (~150-200 words per minute — about as fast
  as you can read), prompt ingestion 118-676 tokens/s, 14 GB RAM, 100%
  GPU, with the q8_0 KV-cache + flash-attention settings from Step 4.
  Bigger models are slower; that's physics.
- **Hermes can use it too.** The local server speaks the same API as
  cloud providers, so you can point Hermes at it instead of (or in
  addition to) the cloud model. See the next section.

## Bonus — use this local model from Hermes

Hermes accepts any OpenAI-compatible endpoint. Point it at Ollama:

```bash
hermes model
# choose "Custom endpoint (self-hosted / VLLM / etc.)"
# base URL: http://localhost:11434/v1
# API key:  (leave empty — Ollama needs none)
# model:    qwen3.6:27b   (or the Huihui tag from Step 2)
```

Or set it in `~/.hermes/config.yaml` directly:

```yaml
model:
  default: qwen3.6:27b
  provider: custom
  base_url: http://localhost:11434/v1
  api_key: ""
```

Then in a Hermes chat: `/model custom` (auto-detect) or
`/model custom:qwen3.6:27b`. Settings apply to new sessions; use `/model`
to switch live. Make sure `ollama serve` (Step 1) is running first —
otherwise Hermes logs "APIConnectionError on custom".

---

## What "it works" looks like

```text
$ ollama run ...GGUF:Q2_K
>>> Explain quantum computing like I'm five.
Imagine a coin that is both heads AND tails at the same time,
until you look at it...
[answer streams out]
```

If you got a coherent answer — congratulations, you're running a local
LLM. That's the whole thing.
