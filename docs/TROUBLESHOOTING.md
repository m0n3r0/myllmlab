# Troubleshooting — every failure mode hit so far (and the fix)

Symptom → cause → fix. All of these were reproduced on this host (Ollama
0.32.5, brew-managed, single instance on :11434).

## Ollama / Hermes request errors

### HTTP 400: "does not support thinking"
- **Cause**: `reasoning_effort: high` sent to a model whose GGUF template has
  no thinking markers (e.g. the unsloth Qwen3-Coder GGUF). Ollama refuses any
  thinking level (`high/medium/low/max`) for such models.
- **Fix**: per-model override to `none` in Hermes
  (`agent.reasoning_overrides`). For Qwen3.6-35B-A3B (which DOES think) set
  `high`. A model either thinks or it doesn't — no middle ground.

### HTTP 400: "invalid reasoning value: 'xhigh'"
- **Cause**: Ollama accepts only `high/medium/low/max/none`; Hermes' global
  default is `xhigh` (fine for the Nous cloud provider, invalid for Ollama).
- **Fix**: `reasoning_overrides` per local model (huihui → high, 27b → high,
  qwen36-35b-a3b:q3kxl → high, coder → none).

### HTTP 400: "Cannot have 2 or more assistant messages at the end of the list"
- **Cause**: Ollama 0.32.5 requires strict role alternation. Hermes' "prefill
  to continue" recovery (appended when a model returns empty/thinking-only
  content) produces two trailing assistant messages → hard 400, session
  abort. This was the original "local LLM is WORST" killer with the huihui
  Q2_K model (degenerate thinking loops → empty content → prefill → 400).
- **Fix**: fix the empty-content source: adequate token budget for thinking
  models, sane quants (Q2_K MoE is degenerate), hardened Modelfiles
  (clean stop tokens, `repeat_penalty 1.1`, `temperature 0.6`).

### Empty content after tool calls / long thinking
- **Cause**: thinking consumed the entire `max_tokens` budget (reproduced
  with curl caps of 400–4000 on Qwen3.6; content came back fine at 6000).
- **Fix**: don't cap `max_tokens` for local models (Hermes doesn't), or use
  ≥ 6000 in manual tests.

### Stale reasoning config after `/model` switch
- **Cause**: Hermes resolves `reasoning_config` once at startup for the
  *startup* model. Switching to a local model mid-session can keep the old
  resolution (e.g. xhigh for the cloud model) → 400s.
- **Fix**: session-scoped `/reasoning none` (always wins), or start the
  session with the local model (`hermes -m … --provider "Local (…)"`) so
  startup resolution applies the config override.

## Template / tool-calling quirks

### Tool calls come back unparsed (`<tools>…</tools>` instead of `tool_calls`)
- **Cause**: model loaded via the converted *go-template* path, whose tool
  format doesn't match the model's trained output.
- **Fix** (coder model): rebuild the wrapper with a **minimal go-template**
  (no `.Tools` reference). Ollama then selects the GGUF's embedded Jinja
  template (`gguf_chat_template` — check the server log line
  `template selection … selected=gguf_chat_template`), where tool parsing
  works. Qwen3.6-35B-A3B (bartowski) needs no such hack — works as-is.

### `RENDERER qwen3.5` breaks a non-Qwen3.5 model
- **Cause**: the qwen3.5 renderer is built for the Qwen3.5/3.6 arch; forcing
  it onto the Qwen3-Coder GGUF produced empty responses and an ancient tool
  format.
- **Fix**: revert to the GGUF's own template.

## Download / registry

### CDN throttles to ~4 MB/s (per-IP)
- **Cause**: huggingface CDN throttles this line regardless of connection
  count (aria2 -x16 ≈ hf_transfer ≈ ollama pull ≈ 3–4.5 MB/s).
- **Fix**: accept it; `ollama pull` / `hf download` are resumable. 18 GB ≈
  70–90 min. Sparse-preallocated `-partial` blobs show full apparent size —
  measure real progress with `du -sk`.

### Pull dies at the tail: "part … failed: EOF, retrying"
- **Cause**: CDN drops connections on the last parts (seen on parts 16–18,
  attempts 2–5 with backoff, then abort).
- **Fix**: just re-run `ollama pull` — it resumes from the partial blob.

### "Error: context deadline exceeded" with all blobs at 100 %
- **Cause**: the ollama server's outbound HTTP to `hf.co/v2/…/blobs/…` for a
  tiny 490-byte config blob times out (4+ attempts, 30 s each) while shell
  `curl` reaches hf.co in <1 s. Server-side connection wedge; no proxy vars
  set.
- **Fix (works)**: bypass the registry — `ollama create` FROM the
  already-downloaded blob file (see QWEN36-35B-A3B-SETUP.md). For a lasting
  fix, restart the server process (kill → launchd restarts it; do NOT use
  `brew services restart` — it regenerates the plist and wipes env edits).

## Environment

### Two Ollama instances fighting for VRAM
- **Cause**: Ollama.app orphan + brew `ollama serve` both resident.
- **Fix**: kill the extra; keep exactly one on :11434.

### `brew services restart ollama` wipes plist env edits
- **Cause**: restart regenerates the plist from the formula template.
- **Fix**: re-patch `~/Library/LaunchAgents/homebrew.mxcl.ollama.plist`
  (`OLLAMA_FLASH_ATTENTION=1`, `OLLAMA_KV_CACHE_TYPE=q8_0`,
  `OLLAMA_CONTEXT_LENGTH=65536`), or reload via
  `launchctl unload/load` instead of brew services.
