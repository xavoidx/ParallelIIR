"""Golden model + stimulus generator for top_tb.vhd.

Writes two files:
  top_in.txt   one line per input beat, P space-separated lane values
  top_exp.txt  one line per output beat, P space-separated lane values

Input layout (warm-up-first stream): group g, beat t in [0, H+L), lane i
carries x[(g*P + i)*L - H + t], with x[n] = 0 for n < 0.
Output layout: group g, beat t in [0, L), lane i carries y[(g*P + i)*L + t].

--layout serial (for top_unrolled): beat t, lane i carries x[t*P + i] in, y[t*P + i] out.
Same signal and the same number of output beats (groups*L) as the parallel layout.

Golden recurrence (matches serial_executor.vhd):
  y[n] = (A*y[n-1] + m*x[n] + rho) >> log2(D),  m = D - A,  y[-1] = 0
"""
import argparse
import random
from pathlib import Path


def golden(x, A, D, rho, s0=0):
    m = D - A
    s = s0
    y = []
    for xn in x:
        s = (A * s + m * xn + rho) // D
        y.append(s)
    return y


def cert_horizon(A, D, BITS):
    """Smallest H with rail gap <= R for every input.
    Gap bound: g' <= ceil(A*g/D), independent of input."""
    m = D - A
    R = (D - 1) // m
    g = 2**BITS - 1
    H = 0
    while g > R:
        g = -(-A * g // D)
        H += 1
    return H, R


def stimulus(n, BITS, rng):
    top = 2**BITS - 1
    x = []
    kinds = ["random", "fullscale_square", "dc_max", "dc_zero", "steps", "random_extremes"]
    while len(x) < n:
        kind = rng.choice(kinds)
        seg = rng.randint(1, 3 * max(1, n // 20))
        if kind == "random":
            x += [rng.randint(0, top) for _ in range(seg)]
        elif kind == "fullscale_square":
            half = rng.randint(1, 64)
            x += [top if (k // half) % 2 else 0 for k in range(seg)]
        elif kind == "dc_max":
            x += [top] * seg
        elif kind == "dc_zero":
            x += [0] * seg
        elif kind == "steps":
            x += [rng.randint(0, top)] * seg
        else:
            x += [rng.choice([0, top]) for _ in range(seg)]
    return x[:n]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--P", type=int, required=True)
    ap.add_argument("--L", type=int, required=True)
    ap.add_argument("--H", type=int, required=True)
    ap.add_argument("--BITS", type=int, required=True)
    ap.add_argument("--A", type=int, required=True)
    ap.add_argument("--D", type=int, required=True)
    ap.add_argument("--groups", type=int, default=8)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--layout", choices=["parallel", "serial"], default="parallel")
    ap.add_argument("--outdir", type=str, default=str(Path(__file__).resolve().parent / "vectors"))
    a = ap.parse_args()

    assert a.D & (a.D - 1) == 0, "D must be a power of two"
    Hmin, R = cert_horizon(a.A, a.D, a.BITS)
    if a.H < Hmin:
        raise SystemExit(f"H={a.H} is below the certified horizon {Hmin} (R={R}) for A/D={a.A}/{a.D}, BITS={a.BITS}")

    rho = a.D // 2
    rng = random.Random(a.seed)
    N = a.groups * a.P * a.L
    x = stimulus(N, a.BITS, rng)
    y = golden(x, a.A, a.D, rho)

    def xs(n):
        return x[n] if n >= 0 else 0

    out = Path(a.outdir)
    out.mkdir(parents=True, exist_ok=True)
    if a.layout == "serial":
        with open(out / "top_in.txt", "w") as f:
            for t in range(N // a.P):
                f.write(" ".join(str(x[t * a.P + i]) for i in range(a.P)) + "\n")
        with open(out / "top_exp.txt", "w") as f:
            for t in range(N // a.P):
                f.write(" ".join(str(y[t * a.P + i]) for i in range(a.P)) + "\n")
        print(f"serial layout: U={a.P} BITS={a.BITS} A/D={a.A}/{a.D} samples={N} -> {out}")
        return
    with open(out / "top_in.txt", "w") as f:
        for g in range(a.groups):
            for t in range(a.H + a.L):
                f.write(" ".join(str(xs((g * a.P + i) * a.L - a.H + t)) for i in range(a.P)) + "\n")
    with open(out / "top_exp.txt", "w") as f:
        for g in range(a.groups):
            for t in range(a.L):
                f.write(" ".join(str(y[(g * a.P + i) * a.L + t]) for i in range(a.P)) + "\n")

    print(f"P={a.P} L={a.L} H={a.H} (certified min {Hmin}, R={R}) BITS={a.BITS} A/D={a.A}/{a.D} "
          f"groups={a.groups} samples={N} -> {out}")


if __name__ == "__main__":
    main()
