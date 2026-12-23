#!/usr/bin/env python3
"""Repeated, interleaved benchmark for the paper's Tables 2 and 4.

GPU implementations run round-robin (one run of each per round) so that
thermal and clock drift spreads evenly across them. Every run is sampled
with nvidia-smi at ~5 Hz for SM clock, power and utilization.
Results are appended as JSON lines to results.jsonl.
"""
import json, os, re, subprocess, sys, threading, time

# Paths: binaries are expected in $RC4_BENCH_DIR/bin (default: this directory).
B = os.environ.get("RC4_BENCH_DIR", os.path.dirname(os.path.abspath(__file__)))
HASHCAT = os.environ.get("HASHCAT", "hashcat")  # patched hashcat binary
OUT = os.environ.get("RC4_BENCH_OUT", f"{B}/results.jsonl")
KEYS = 2**32
ROUNDS = int(sys.argv[1]) if len(sys.argv) > 1 else 10
CPU_REPS = int(sys.argv[2]) if len(sys.argv) > 2 else 10

TIME_RE = re.compile(r"Time:\s*([0-9.]+)\s*seconds")

def rate_from_time(out):
    m = TIME_RE.search(out)
    return KEYS / float(m.group(1)) / 1e6 if m else None

def rate_morning(out):
    m = re.search(r"The time we used was:([0-9.]+)s", out)
    return KEYS / float(m.group(1)) / 1e6 if m else None

def rate_hashcat(out):
    ms = re.findall(r"Speed\.#01\.*:\s*([0-9.]+)\s*MH/s", out)
    ok = "Exhausted" in out and "4294967296/4294967296" in out
    return float(ms[-1]) if ms and ok else None

def rate_office(out):
    lines = [l for l in out.splitlines() if l.strip().startswith("{")]
    return json.loads(lines[-1])["Mkeys_s"] if lines else None

def rate_mt(out):
    m = re.search(r"Elapsed time:\s*([0-9.]+)\s*seconds", out)
    return KEYS / float(m.group(1)) / 1e6 if m else None

def rate_openssl(out):
    # last line: "RC4  <rate>k" in 1000s of bytes/s; report G output bytes/s
    for l in out.splitlines()[::-1]:
        m = re.match(r"\s*rc4\s+([0-9.]+)k", l, re.I)
        if m:
            return float(m.group(1)) * 1e3 / 1e9
    return None

GPU = [
    ("stage1", [f"{B}/bin/stage1"], rate_from_time),
    ("stage2", [f"{B}/bin/stage2"], rate_from_time),
    ("stage3", [f"{B}/bin/stage3"], rate_from_time),
    ("stage4", [f"{B}/bin/stage4"], rate_from_time),
    ("stage5", [f"{B}/bin/stage5"], rate_from_time),
    ("main_T1", [f"{B}/bin/main_T1"], rate_from_time),
    ("main_T2", [f"{B}/bin/main_T2"], rate_from_time),
    ("main_T3", [f"{B}/bin/main_T3"], rate_from_time),
    ("hashcat_T1", [HASHCAT, "-m", "33500", "-a", "3",
                    f"{B}/hashcat/hc4_T1.hash", "?b?b?b?b", "-d", "1",
                    "--potfile-disable", "-w", "3", "--status",
                    "--status-timer=1"], rate_hashcat),
    ("office_T1", ["python3", f"{B}/ports/office4.py", "full", "32", "10", "1"],
     rate_office),
    ("morning_T1", [f"{B}/bin/morning_T1"], rate_morning),
]
# hashcat looks for its OpenCL/ directory relative to the working directory
CWD = {"hashcat_T1": os.path.dirname(os.path.abspath(HASHCAT)) if os.sep in HASHCAT else None}

CPU = [
    ("multithread_T1", [f"{B}/bin/multithread_T1"], rate_mt),
    ("openssl_rc4_20t", ["openssl", "speed", "-evp", "rc4", "-provider", "legacy",
                         "-provider", "default", "-multi", "20", "-seconds", "3",
                         "-bytes", "16384"], rate_openssl),
]

class Sampler(threading.Thread):
    def __init__(self):
        super().__init__(daemon=True)
        self.samples, self.stop = [], threading.Event()
    def run(self):
        while not self.stop.is_set():
            try:
                o = subprocess.check_output(
                    ["nvidia-smi", "--query-gpu=clocks.sm,power.draw,utilization.gpu,temperature.gpu",
                     "--format=csv,noheader,nounits"], text=True, timeout=3).strip()
                a = [x.strip() for x in o.split(",")]
                self.samples.append((time.time(), int(a[0]), float(a[1]), int(a[2]), int(a[3])))
            except Exception:
                pass
            time.sleep(0.2)

def run_one(label, cmd, parse, rnd):
    s = Sampler(); s.start()
    t0 = time.time()
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=1800, cwd=CWD.get(label))
    wall = time.time() - t0
    s.stop.set(); s.join()
    out = p.stdout + p.stderr
    rate = parse(out)
    busy = [x for x in s.samples if x[3] >= 90]
    rec = {"label": label, "round": rnd, "rate": rate, "wall_s": round(wall, 3),
           "rc": p.returncode,
           "n_busy": len(busy),
           "sm_mhz": [x[1] for x in busy], "power_w": [x[2] for x in busy],
           "temp_c": [x[4] for x in busy]}
    if rate is None:
        rec["tail"] = out[-600:]
    with open(OUT, "a") as f:
        f.write(json.dumps(rec) + "\n")
    print(f"r{rnd} {label:16s} {rate if rate is None else round(rate, 2)}  "
          f"busy={len(busy)} wall={wall:.1f}s", flush=True)

def power_phase(label, cmd, min_s=20.0, skip_s=3.0):
    """Keep the GPU continuously loaded with back-to-back runs for at least
    min_s seconds and average the steady-state samples (first skip_s seconds
    dropped, only samples at full clock with high utilization kept)."""
    s = Sampler(); s.start()
    t0 = time.time(); n = 0
    while time.time() - t0 < min_s:
        subprocess.run(cmd, capture_output=True, text=True, timeout=1800, cwd=CWD.get(label))
        n += 1
    t1 = time.time()
    s.stop.set(); s.join()
    ok = [x for x in s.samples if t0 + skip_s <= x[0] <= t1 and x[1] >= 2500 and x[3] >= 90]
    rec = {"label": label, "phase": "power", "runs": n, "span_s": round(t1 - t0, 1),
           "n_samples": len(ok), "sm_mhz": [x[1] for x in ok],
           "power_w": [x[2] for x in ok], "temp_c": [x[4] for x in ok]}
    with open(OUT, "a") as f:
        f.write(json.dumps(rec) + "\n")
    pw = rec["power_w"]
    print(f"power {label:16s} runs={n} samples={len(ok)} "
          f"mean={sum(pw)/len(pw) if pw else float('nan'):.1f} W", flush=True)

def main():
    # warm-up, not recorded
    subprocess.run([f"{B}/bin/main_T1"], capture_output=True)
    for rnd in range(1, ROUNDS + 1):
        for label, cmd, parse in GPU:
            run_one(label, cmd, parse, rnd)
    for label, cmd, parse in GPU:
        if label in ("main_T1", "hashcat_T1", "office_T1", "morning_T1"):
            power_phase(label, cmd)
    for rnd in range(1, CPU_REPS + 1):
        for label, cmd, parse in CPU:
            run_one(label, cmd, parse, rnd)
    print("DONE", flush=True)

if __name__ == "__main__":
    main()
