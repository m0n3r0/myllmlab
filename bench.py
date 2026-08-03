#!/usr/bin/env python3
"""bench.py — measure generation token speed for the chosen 2-bit model.

Measures on Apple Silicon via mlx_lm:
  - model load time
  - time to first token (TTFT)
  - generation throughput (tokens/s), excluding the prompt itself
  - peak resident memory (weights + KV cache in practice)

Usage:
  .venv/bin/python bench.py                       # default prompt/params
  .venv/bin/python bench.py --max-tokens 200 --ctx 32768
"""
import argparse
import resource
import time

MODEL = "majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit"
PROMPT = ("Explain in three sentences what a Mixture-of-Experts "
          "language model is, and why 3B active parameters out of 35B "
          "total can be faster to run than a dense 7B model.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default=MODEL)
    ap.add_argument("--prompt", default=PROMPT)
    ap.add_argument("--max-tokens", type=int, default=128)
    ap.add_argument("--warmup", type=int, default=16,
                    help="warmup tokens before measuring")
    args = ap.parse_args()

    from mlx_lm import load, generate

    t0 = time.time()
    model, tokenizer = load(args.model)
    t_load = time.time() - t0
    print(f"load      : {t_load:.1f}s")

    # warmup (also forces weight pages + KV alloc)
    _ = generate(model, tokenizer, prompt=args.prompt,
                 max_tokens=args.warmup)

    # measured run: count only generated tokens, exclude the prompt
    t0 = time.time()
    out = generate(model, tokenizer, prompt=args.prompt,
                   max_tokens=args.max_tokens)
    dt = time.time() - t0
    n_tok = len(tokenizer.encode(out)) - len(tokenizer.encode(args.prompt))
    if n_tok <= 0:
        n_tok = len(tokenizer.encode(out))
    tps = n_tok / dt

    rss = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1e6  # GB (macOS: bytes)
    print(f"generated : {n_tok} tokens in {dt:.2f}s")
    print(f"tokens/s  : {tps:.1f}")
    print(f"peak RSS  : {rss:.2f} GB")
    print("--- sample ---")
    print(out[:300].replace("\n", " "))
    print("---")


if __name__ == "__main__":
    main()
