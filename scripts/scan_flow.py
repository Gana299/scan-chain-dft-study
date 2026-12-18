#!/usr/bin/env python3
"""
Scan-chain DFT study helper.

  python3 scripts/scan_flow.py gen [N]   -> writes patterns.txt  (N random patterns, default 8)
  python3 scripts/scan_flow.py compare   -> reads results.txt (from the Verilog simulation),
                                            compares EXPECTED (Python golden model) vs OBSERVED
                                            (simulation) and reports stuck-at fault detection.

Pattern word = 5 bits {din, q3, q2, q1, q0}.
"""
import random
import sys

SEED = 2024

# fault id -> (net, stuck value), same numbering as rtl/seq_scan.v
FAULTS = {
    1: ("d0", 0), 2: ("d0", 1),
    3: ("d1", 0), 4: ("d1", 1),
    5: ("d2", 0), 6: ("d2", 1),
    7: ("d3", 0), 8: ("d3", 1),
    9: ("dout", 0), 10: ("dout", 1),
}


def model(word, fault=0):
    """Golden model of: load state, apply din, observe dout, capture one clock.
    Returns (dout, captured_state_as_4bit_int with q3 as MSB)."""
    din = (word >> 4) & 1
    q = word & 0xF
    q0, q1, q2, q3 = q & 1, (q >> 1) & 1, (q >> 2) & 1, (q >> 3) & 1

    d0 = din ^ q3
    d1 = q0 & din
    d2 = q1 ^ q0
    d3 = q2 | (q1 & din)
    dout = q3 ^ q1

    if fault in FAULTS:
        net, val = FAULTS[fault]
        if net == "d0":
            d0 = val
        elif net == "d1":
            d1 = val
        elif net == "d2":
            d2 = val
        elif net == "d3":
            d3 = val
        elif net == "dout":
            dout = val

    new_state = (d3 << 3) | (d2 << 2) | (d1 << 1) | d0
    return dout, new_state


def gen(n=8):
    random.seed(SEED)
    words = random.sample(range(32), n)   # n distinct patterns out of the 32 possible
    with open("patterns.txt", "w") as f:
        f.write("// {din, q3, q2, q1, q0}\n")
        for w in words:
            f.write(format(w, "05b") + "\n")
    print(f"Wrote patterns.txt with {n} patterns:")
    print(" ", " ".join(format(w, "05b") for w in words))


def load_patterns():
    words = []
    with open("patterns.txt") as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("//"):
                words.append(int(line, 2))
    return words


def compare():
    words = load_patterns()
    obs = {}   # (fault, pattern index) -> (dout, state)
    with open("results.txt") as f:
        for line in f:
            if not line.strip():
                continue
            fault, p, po, st = line.split()
            obs[(int(fault), int(p))] = (int(po), int(st, 2))

    # 1) fault-free chain must match the golden model exactly
    bad = 0
    for i, w in enumerate(words):
        exp = model(w, 0)
        got = obs[(0, i)]
        status = "OK " if exp == got else "BAD"
        if exp != got:
            bad += 1
        print(f"[fault-free] pattern {format(w,'05b')}  expected dout={exp[0]} state={exp[1]:04b}"
              f"  observed dout={got[0]} state={got[1]:04b}  {status}")
    print("Fault-free scan chain:", "PASS" if bad == 0 else "FAIL")
    print()

    # 2) stuck-at faults: detected if observed response differs from the fault-free expected response
    detected = 0
    print(f"{'fault':<6}{'net':<6}{'stuck':<7}{'detected by pattern(s)':<56}{'model agrees'}")
    for fid, (net, val) in FAULTS.items():
        hits = []
        for i, w in enumerate(words):
            if obs[(fid, i)] != model(w, 0):
                hits.append(format(w, "05b"))
        model_hits = [format(w, "05b") for w in words if model(w, fid) != model(w, 0)]
        agree = "yes" if hits == model_hits else "NO"
        if hits:
            detected += 1
        print(f"{fid:<6}{net:<6}SA{val:<5}{(','.join(hits) if hits else 'NOT detected'):<56}{agree}")
    total = len(FAULTS)
    print(f"\nStuck-at fault coverage: {detected}/{total} = {100.0*detected/total:.1f}%")


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("gen", "compare"):
        print(__doc__)
        sys.exit(1)
    if sys.argv[1] == "gen":
        gen(int(sys.argv[2]) if len(sys.argv) > 2 else 8)
    else:
        compare()
