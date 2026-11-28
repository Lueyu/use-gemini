#!/usr/bin/env python3
"""
quota-calc.py — Estimate Gemini 429 risk for parallel subagents/workflow fan-out.

The Google AI Studio rate limit that kills agent workloads is input TPM
(tokens-per-minute), shared across all processes/subagents using the same key.
Retries resend the WHOLE input, which multiplies the burn.

Usage examples:
  python quota-calc.py --tpm 2000000 --concurrency 5 --input-tokens 500000
  python quota-calc.py --tpm 2000000 -c 2 -i 100000 --turns-per-min 2
  python quota-calc.py            # interactive prompts
"""
from __future__ import annotations

import argparse
import sys

# Windows consoles often default to GBK/cp936 and crash on emoji; force UTF-8.
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

SAFETY_MARGIN = 0.70          # keep estimated burn under 70% of TPM
RETRY_AMPLIFY = 1.5          # account for retries resending full input
TIER1_CARBON_TPM = 2_000_000  # OBSERVED Tier-1 value for gemini-4-carbon (verify in your own quota page!)


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Estimate Gemini input-TPM pressure of parallel agents.")
    p.add_argument("--tpm", type=int, default=None,
                   help="Your account input-TPM limit for the model (check AI Studio / ai.dev rate-limit page).")
    p.add_argument("-c", "--concurrency", type=int, default=None, help="Parallel Gemini subagents.")
    p.add_argument("-i", "--input-tokens", type=int, default=None,
                   help="Approx input tokens per request (one agent turn with its context).")
    p.add_argument("--turns-per-min", type=float, default=1.0,
                   help="Agent turns per agent per minute (default 1).")
    p.add_argument("--retry-amplify", type=float, default=RETRY_AMPLIFY)
    return p.parse_args()


def ask(prompt: str, default: int) -> int:
    raw = input(f"{prompt} [{default}]: ").strip()
    return int(raw) if raw else default


def main() -> int:
    a = parse_args()
    tpm = a.tpm or ask("Input-TPM limit (Tier-1 carbon observed = 2,000,000)", TIER1_CARBON_TPM)
    c = a.concurrency if a.concurrency is not None else ask("Parallel Gemini subagents", 2)
    i = a.input_tokens if a.input_tokens is not None else ask("Input tokens per request", 100_000)

    burn = c * i * a.retry_amplify * a.turns_per_min
    budget = tpm * SAFETY_MARGIN
    ratio = burn / tpm if tpm else float("inf")
    max_c = int(budget // (i * a.retry_amplify * a.turns_per_min)) if i else 0

    print()
    print(f"  concurrency × input × retry-amp × turns/min")
    print(f"  = {c} × {i:,} × {a.retry_amplify:g} × {a.turns_per_min:g}")
    print(f"  estimated input burn : {burn:,.0f} tokens/min")
    print(f"  TPM limit            : {tpm:,}")
    print(f"  safe budget (70%)    : {budget:,.0f}")
    print(f"  utilization          : {ratio:.0%}")
    print()

    if burn > tpm:
        print("  ❌ WILL 429 — estimated burn exceeds the limit.")
        rc = 2
    elif burn > budget:
        print("  ⚠️  RISKY — above the 70% safety margin (retries/main session can tip it over).")
        rc = 1
    else:
        print("  ✅ looks safe (under 70% of TPM).")
        rc = 0

    print(f"  ➡️  Max safe concurrency at this request size: {max_c}")
    if i >= 300_000:
        print("  💡 Big single request: prefer concurrency = 1 and let other models do parallel work.")
    if c > 2:
        print("  💡 Default policy for this skill: Gemini subagents <= 2 parallel (1 if tier unknown).")
    print()
    print("  NOTE: TPM differs by model/tier and changes over time. Read the real quotaValue")
    print("        from a 429 payload or https://ai.dev/rate-limit — do not trust the example blindly.")
    return rc


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\naborted")
        sys.exit(130)
