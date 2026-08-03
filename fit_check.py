#!/usr/bin/env python3
"""fit_check.py — memory fit calculator for 1/2-bit LLMs on this host.

Reproduces the numbers in README.md: weights + KV cache + runtime vs the
32 GB unified-memory budget. Edit the MODEL dict for a different model.

Usage:
  python3 fit_check.py                # default: chosen Qwen 2-bit model
  python3 fit_check.py --ctx 131072   # evaluate a specific context length
"""
import argparse

# Host budget (from the repo README)
TOTAL_GB = 32.0
OS_RUNTIME_GB = 3.0   # macOS + mlx runtime + tokenizer + misc

# ---- Model profile: Qwen3.6-35B-A3B (2-bit RotorQuant) ----
# config.json values (verified 2026-08-03):
#   40 layers, full_attention_interval 4 -> 10 full-attention layers
#   hidden 2048, num_kv_heads 2, head_dim 256
MODEL = {
    "name": "majentik/Qwen3.6-35B-A3B-RotorQuant-MLX-2bit",
    "bits": 2,
    "weights_gb": 11.74,          # HF tree total (README claims ~9 GB)
    "full_attn_layers": 10,
    "num_kv_heads": 2,
    "head_dim": 256,
}


def kv_per_token_bytes(m):
    return 2 * m["num_kv_heads"] * m["head_dim"] * 2 * m["full_attn_layers"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ctx", type=int, default=131072)
    ap.add_argument("--kv-bits", type=int, default=8,
                    help="KV cache quantization (16 = fp16, 8 = q8_0)")
    args = ap.parse_args()

    m = MODEL
    kv_b = kv_per_token_bytes(m)          # fp16 (2 bytes/element) per token
    kv_gb = kv_b * args.ctx / 1e9 * (args.kv_bits / 16)   # scale for q-bits
    total = m["weights_gb"] + kv_gb + OS_RUNTIME_GB
    print(f"model : {m['name']}  ({m['bits']}-bit weights)")
    print(f"ctx   : {args.ctx:,} tokens, KV {args.kv_bits}-bit "
          f"({kv_b/1024:.1f} KB/token)")
    print(f"weights : {m['weights_gb']:>7.2f} GB")
    print(f"KV cache: {kv_gb:>7.2f} GB")
    print(f"runtime : {OS_RUNTIME_GB:>7.2f} GB (OS + mlx)")
    print(f"total   : {total:>7.2f} GB / {TOTAL_GB} GB budget")
    print(f"verdict : {'FITS' if total < TOTAL_GB else 'DOES NOT FIT'}")
    if total < TOTAL_GB:
        print(f"headroom: {TOTAL_GB - total:.2f} GB free")
    return 0 if total < TOTAL_GB else 1


if __name__ == "__main__":
    raise SystemExit(main())
