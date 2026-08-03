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

Ollama runs quietly in the background like a waiter. Check:

```bash
curl -s http://127.0.0.1:11434/api/version
```

Expected: `{"version":"0.31.1"}` (any version number is fine).

If you get nothing (error), start it:

```bash
ollama serve
```

Leave that window open. Open a **second** Terminal window for the next
steps.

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
can be compressed to use less. Set these before running (Step 3):

```bash
export OLLAMA_KV_CACHE_TYPE=q8_0
export OLLAMA_FLASH_ATTENTION=1
```

Then run Step 3 again. This roughly halves the memory the chat uses for
long conversations, with almost no quality loss. (The model's own
documentation recommends exactly these settings.)

---

## Step 5 — Measure your speed properly (optional)

If you want a real number (not the rough one from Step 3), the repo has a
benchmark script. From the `llm-lab` folder:

```bash
cd ~/llm-lab
.venv/bin/python bench.py
```

It loads the model, does a warm-up, then measures:
- load time (seconds)
- tokens per second (your speed — higher is better)
- peak memory used

Run it on the Huihui model too if you like (edit `bench.py`'s `MODEL`
line, or add a `--model` flag — see the README).

---

## Troubleshooting — the 3 things that can go wrong

| Symptom | Cause | Fix |
|---|---|---|
| `command not found: ollama` | Ollama not installed | Step 0 |
| Download stuck at 0% | Internet hiccup | `Ctrl+C`, then re-run Step 2 (it resumes from where it stopped) |
| First message takes 30+ s | Model loading into RAM | Wait — normal. Later messages are fast |
| `out of memory` / crash | Too much memory used | Close apps, or use Q3_K (17 GB, still fits) / Q4_K (21 GB, tight) |

---

## Cheat sheet (all commands in one place)

```bash
ollama --version                                   # Step 0: check installed
curl -s http://127.0.0.1:11434/api/version        # Step 1: server alive?
ollama serve                                       # Step 1: start server (keep window)
ollama pull hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K   # Step 2: download once
export OLLAMA_KV_CACHE_TYPE=q8_0                   # Step 4: cheaper memory
export OLLAMA_FLASH_ATTENTION=1                    # Step 4: cheaper memory
ollama run hf.co/huihui-ai/Huihui-Qwen3.6-35B-A3B-Claude-4.7-Opus-abliterated-MTP-GGUF:Q2_K    # Step 3/4: chat
/bye                                               # inside chat: exit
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
  GPU. Bigger models are slower; that's physics.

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
