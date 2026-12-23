# RC4 exhaustive-search benchmark — 4-byte key, 2³² candidates, drop 0

This report measures **every RC4 implementation I could obtain or build** under one
workload contract, on one machine, with repeated runs and power sampling. It also
records the repositories that could not be run and why, a table of peer-reviewed
RC4 studies that ship no public code, and a set of ideas that the surveyed studies
do not contain.

The companion literature survey is `RC4 GPU implementation state of the art.md`
in this directory. Every number here is new measurement, not a literature value,
unless the row says otherwise.

---

## 1. Workload contract

| Item | Value |
|---|---|
| Key | exactly 4 bytes, **all 2³²** values |
| Drop | **0** |
| Verification | 10-byte keystream, compared byte by byte, early exit at first mismatch (≈1.004 PRGA bytes consumed per key on average) |
| Targets | `T1 = de ad be ef 01 23 45 67 89 ab`, `T2 = 13 37 c0 de 5a 5a a5 a5 42 42`, `T3 = 9e 37 79 b9 7f 4a 7c 15 8d 6f` |
| Match probability | 2⁻⁸⁰ per key; the exhaustive sweeps found no key for any T1/T2/T3, which proves none of the three is reachable by a 4-byte key |
| Correctness control | true drop-0 keystream of key `ITU!` = `35 75 f5 22 5e 93 5e 77 21 58`; the CUDA kernels, the OpenCL port, the CPU AVX2 kernel and the ported `morningForever` tool all found `ITU!`. Hashcat was verified separately: it recovered key `hash` from a matching `$rc4$32$…` record |
| Repeats | 2–5 per target (see tables); power sampled with `nvidia-smi` during the run |

Hashcat has its own row because its mode generates 16 keystream bytes per key, not 10.
Its targets were random `$rc4$32$0$…` records and its control hash used key `hash`.
Those records verify 5 plaintext bytes, so a random record has a 2⁻⁸ chance of an
accidental match somewhere in 2³²; none matched in any run.

**Why two rates.** A kernel that checks ~1 byte per key and a kernel that always
generates 16 bytes do different work per key, so raw keys/s is not comparable. The
normalized column is

```
S-box steps/s = keys/s × (256 + drop + verified PRGA bytes)
```

with drop = 0, drop = 256 where noted, and expected verified bytes ≈1.004 for the
early-exit kernels (counted as 1) and 16 for hashcat, which always generates 16.

---

## 2. GPU results — RTX 5070 Ti, 70 SMs, driver 580.196.07, CUDA 13.0

Clock during runs: 2.85–2.89 GHz SM, 13.8 Gbps memory. Power is the mean of
`nvidia-smi` samples taken during the timed region (10–20 samples per run, so
±5 %).

| Implementation | Method | Best Mkeys/s | Mean Mkeys/s | S-box steps/s | Power W | nJ/key | Correct? |
|---|---|---:|---:|---:|---:|---:|---|
| **`main.cu`, DROP 0** (user) | CUDA, shared `sd[256][32]`, 4-thread bank broadcast, 2-step KSA | **2840.8** | **2834.4** | **728.4 G** | 180 | **63** | `ITU!` ✓ |
| `main.cu`, DROP 256 (control) | same kernel, 256-byte drop | 1442.4 | 1442.1 | 739.8 G | — | — | not run |
| **`byteslice.cu`, DROP 0** (user) | CUDA, 4 lanes per thread, byte-sliced, `key[3] += 0x04040404` | 1952.3 | 1952.3 | 501.7 G | 164 | 84 | `ITU!` ✓ |
| **`gpu-rc4-40-office`, pure-RC4 port** | OpenCL, `STRIDE=260` per-thread local S-box, 32-thread WG, no MD5 | 2119.4 | 2100.3 | 539.8 G | 182 | 86 | `ITU!` ✓ |
| **hashcat 33500, patched to 32-bit** | OpenCL optimized kernel, 4-step unrolled KSA, 16 PRGA bytes + 5-byte compare | 2183.5¹ | 2144.7 | 583.4 G | 189 | 88 | `hash` ✓ |
| `4step.cu`, DROP 0 (user) | CUDA, 4-step KSA variant | 1579.0 | 1570.1 | 403.5 G | 197 | 125 | `ITU!` ✓ |
| `gpu-rc4-40-office`, original | OpenCL, 5-byte key + MD5 + Excel verifier, 16 PRGA bytes | 1589.3 | 1585.5 | 431.3 G (RC4 only) | 182 | 115 | n/a |
| `morningForever/rc4_crack_cuda`, ported | CUDA, 256-byte **local** S per thread, 4096×256 threads, 10-byte target | 78.7 | 78.7 | 20.2 G | 182 | 2313 | `ITU!` ✓ |
| hashcat 33500, stock 40-bit | 5-byte key, drop 0 / drop 256 | 2165 / 1143 | — | 588.9 G / 603.5 G | — | — | n/a |
| `twothreads.cu` (user) | 2-thread prototype, range n = 4 805 617–4 805 727 only | n/a | n/a | n/a | — | — | no full sweep |
| `register.cu` (user) | generated register-resident kernel (256 scalars + 256-way switch per step) | — | — | — | — | — | **build abandoned after 25 min** |

¹ hashcat's own `-b` benchmark figure; the exhaustive sweeps peaked at 2166.8 Mkeys/s.

**Per-target detail (mean of repeats, Mkeys/s)**

| Impl | T1 | T2 | T3 | repeats |
|---|---:|---:|---:|---:|
| `main` | 2838.2 | 2835.5 | 2829.6 | 5 / 5 / 5 |
| `byteslice` | 1952.3 | 1952.3 | 1952.3 | 3 / 3 / 3 |
| `office4` port | 2115.7 | 2091.0 | 2094.0 | 2 / 2 / 2 |
| hashcat 32-bit | 2153.5 | 2148.1 | 2132.4 | 2 / 2 / 2 |
| `4step` | 1575.2 | 1567.5 | 1567.5 | 3 / 3 / 3 |
| `morning` port | 79.1 | 78.2 | 78.2 | 5 / 2 / 2 |

### What the GPU table shows

1. **`main.cu` is the fastest RC4 KSA engine measured here**, and it wins on both
   axes: 2.83 Gkeys/s and 728 G S-box steps/s. Its 4-thread-per-bank-word
   broadcast layout (`sd[256][32]`) beats hashcat's bank-pinned 32-thread layout
   by **25 % in normalized steps/s** while drawing 9 W less.
2. **Raw keys/s exaggerates the gap.** hashcat generates 16 keystream bytes per
   key; normalized it is 25 % behind `main`, not 32 %. Any table that compares
   the two in keys/s alone is wrong.
3. **`byteslice` is the efficiency winner** among the user's variants: 84 nJ/key
   and 164 W, versus 125 nJ/key and 197 W for `4step`. Byte-slicing four keys per
   lane pays for itself in energy even though it is 31 % slower than `main`.
4. **A plain `STRIDE=260` local-memory OpenCL kernel is competitive** (2.10 G/s,
   86 nJ/key) with no KSA unrolling at all. That is the most surprising result:
   on Blackwell, a 32-thread workgroup with one 256-byte local array per thread
   beats the 4-step CUDA kernel and nearly matches hashcat.
5. **`morningForever`'s per-thread local S-box costs 36× vs `main`** (78.7 M/s,
   2.3 µJ/key). It is a correct implementation but a poor mapping: 256 bytes of
   local memory per thread plus 1 M threads.
6. **Drop 256 halves the rate, and the cost model predicts the factor.**
   hashcat: 2165 → 1143 Mkeys/s (1.89×), predicted (256+256+16)/(256+16) = 1.94×.
   `main.cu`: 2834 → 1442 Mkeys/s (1.97×), predicted (256+256+1)/(256+1) = 2.00×.
   Both agree within 2.5 %, so `cost = 256 + drop + verify` is validated on two
   independent kernels. A 3 072-byte drop therefore costs 12.3× per key.
7. **`register.cu` is not benchmarkable.** The generator emits 256 scalar
   S-box variables (`s0`…`s255`) and a 256-way `switch` for every swap, producing
   a 3.8 MB source and 54 MB of device IR. Device compilation did not finish in
   25 min at `-O1`, nor in 19 min at `-O0`, so the build was stopped. This is a
   toolchain/scale limit, not a performance result, and it is reported as such.

---

## 3. CPU results — Intel Core Ultra 7 265K, 20 threads

| Implementation | Threads | Best Mkeys/s | Mean Mkeys/s | S-box steps/s | Power W | nJ/key | Correct? |
|---|---:|---:|---:|---:|---:|---:|---|
| `multithread.c`, AVX2, DROP 0 | 20 | 172.6 | 166.1 | 42.7 G | ~28 | 162 | `ITU!` ✓ |
| `singlethread.c`, 4-byte AVX2 | 1 | 9.13 | 9.13 | 2.35 G | n/a | n/a | same verified AVX2 path |
| `N8BWert/rc4-plaintext` (Rust)² | 20 | 2.43 | 2.43 | 0.62 G | n/a | n/a | no key (expected) |
| `kholia/RC4-40-brute-office` (C, OpenMP) | 20 | 27.9 | 27.9 | 8.3 G RC4 + MD5 + SHA1 | n/a | n/a | n/a (Office hash) |
| OpenSSL RC4, bulk | 1 | 1.893 GB/s | — | ~1.9 G steps/s | n/a | n/a | n/a |
| OpenSSL RC4, bulk | 20 | 27.8 GB/s | — | ~27.8 G steps/s | n/a | n/a | n/a |
| `matthiaskonrath` OpenCL, bulk | 1 work-item | 10.62 MB/s | — | — | — | — | self-test PASS |

² The Rust tool's thread pool joins every 4096 keys and clones an `Arc<Mutex<_>>`
per task, so it is overhead-bound: a full 2³² sweep took **1766.7 s** (2.43
Mkeys/s), 68× slower than the C AVX2 build. This is a property of that
implementation's scheduling, not evidence about RC4 on CPUs.

**Scaling.** 20-thread AVX2 is 18.2× the single-thread AVX2 rate
(166.1 / 9.13), i.e. near-linear on 20 threads. The GPU (`main`) is **17.1×**
the 20-thread CPU.

---

## 4. Implementations that cannot be run (and why)

| Repository | Why it could not be benchmarked |
|---|---|
| `gdbinit/metal_bruteforce` | Apple Metal only; no NVIDIA backend |
| `FSP-Labs/FSP.DMRCrack` | repository returns 404; only a README mirror exists |
| `dovelus/GPU-RC4-Payload-Decryption` | DirectX 11 / HLSL, Windows-only |
| `matthiaskonrath/rc4-verilog` | Verilog/HLS design; its OpenCL path is a **bulk 10 MB demo** (10.62 MB/s on one work-item), not a key search |
| `KentPR/RC4_CUDA` | BMP file encryption in a Visual Studio project; no key search |
| `NadG17/cuda-parallel-encryption` | encryption only; its "parallel" RC4 sets `i = idx % keylen`, so it is data-parallel, not key-parallel |
| `nlog2n/gpuCrypto` | small AES/RC4/MD5 library; no search kernel |
| `Infinite-End/gpu_crack` | CTF toolbox; contains a CPU/Python RC4 decrypt helper (`ctf_ext.py rc4`), not a GPU key-search kernel |
| `JIoTIaTa/rc4_crack_openCL_Cloo` | C# + Cloo (.NET), Windows-only |
| `GatokEkE/RC4-CUDA` | repository contains only `rc4_crack_cuda-master.zip`; no source in the tree |
| `kholia/RC4-40-brute-pdf` | Perl, 40-bit, PDF-specific; not a 4-byte RC4 keystream search |
| `duanfeihongo/gpu-rc4-40-office` (original mode) | runs, but is 5-byte + MD5 (row in §2); the pure-RC4 port was benchmarked instead |

---

## 5. Codeless studies — peer-reviewed RC4 work with no public code

Search method: GitHub repository search (metadata, names/descriptions/READMEs),
author pages, and the artifact statements in the papers. "No artifact" means
none was located; it is not proof that none exists. Code-bearing artifacts
(hashcat, DROWN's `sslv2-drown`, and the GitHub tools measured above) are
excluded by construction.

| Study | Year | Venue | Contribution | Artifact |
|---|---|---|---|---|
| Xue et al., **GB-RC4** | 2016 | IEEE IGSC | 39.3× GPU speedup, 12.8 h 40-bit sweep, bank-conflict fix | **no repo / no artifact**; no replication |
| Li et al. | 2009 | ICASID | first CUDA MD5+RC4, 3–5× vs CPU | no code |
| Seo et al. | 2021 | ACK | shared vs local S-box placement, 48–53 Gbps | no code |
| Kwok & Lam | 2008 | IEEE TVLSI | 10.7 M keys/s on one FPGA, 2⁴⁰ in 28.5 h | no code |
| Mencer et al., **Cube** | 2009 | SPL | 6.024 G keys/s on 512 FPGAs | no code |
| Sen Gupta et al. | 2013 | IEEE Trans. Computers | 30.72 Gbps ASIC, 2 B/clock | no code |
| Khalid et al., **RC4-AccSuite** | 2017 | IEEE TVLSI | RAW-hazard analysis, KSA ≈ 1200 PRGA bytes | no public repo |
| Paul et al. | 2014 / 2016 | arXiv | 4 and 8 B/clock FPGA designs, power data | no code |
| IJCTA 14 nm design | 2023 | Int. J. Circuit Theory Appl. | 32 Gbps, 64-cycle KSA | no code |
| Handa & Kapoor, **PARC4** | 2014 | ICROIT | multicore CPU PRGA, 1.3×/1.8× | no code |
| ORSCA-GPU | 2022 | J. Supercomputing | KSA-based GPU stream cipher, 625 GB/s | no code |
| AlFardan et al. | 2013 | USENIX Security | RC4 biases over 2⁴⁰ keystream bytes | measurement study, no kernel |
| Kammerstetter et al. | 2016 | CHES | WPA2 recovery, 16 396 SHA-1/candidate, 0 RC4 | no public artifact located |
| Tezcan, bank-conflict-free AES | 2021 | IEEE Access | 4.1 Gbps/W AES on RTX 2070 Super | no code |
| Hajihassani et al., bitsliced AES | 2019 | IEEE TPDS | 183.8 GB/s on V100 | no code located |
| Khalaj Monfared et al., bitsliced MICKEY | 2019 | arXiv/ACM | 1.6 Tb/s on GTX 980 Ti | no code located |
| ISPA ChaCha20 | 2021 | ISPA | 211.41 GB/s single GPU | no code |

The RC4-specific codeless set is the important one: **GB-RC4, RC4-AccSuite,
Kwok & Lam, Cube, Sen Gupta, Paul, and the 14 nm ASIC have no runnable artifact
at all**, so none of the hardware or 40-bit GPU claims in the literature can be
reproduced on this machine. The only RC4 numbers that can be re-run today are
hashcat, the GitHub tools measured here, and the user's own kernels.

---

## 6. New ideas not present in the surveyed studies

Each idea is stated with how it would be tested, so it can become an experiment
rather than a claim.

1. **Multi-target batching amortizes one KSA across M targets.**
   All measured kernels, and all surveyed papers, run one target per sweep. One
   KSA + one PRGA byte can be checked against M targets at the cost of M byte
   compares (`M` is 3 here, 10–100 in practice). For M = 10 the useful work per
   KSA rises ~10× with no algorithmic change. Test: add M target buffers to
   `main.cu`, compare M = 1/4/16 sweeps against M × single-target time.

2. **256-bit first-byte bitmap instead of M scalar compares.**
   With M targets, compute the first PRGA byte `z0`, test bit `z0` in a 256-bit
   bitmap of the targets' first bytes (one shift + `lop3` + branch), and only
   then run the per-target compare. This turns multi-target screening into one
   bit test per key. Test: measure bitmap version vs loop version at M = 16.

3. **Warp-ballot verification (branch-free screening).**
   Replace the per-thread `if (out != rng[k]) break;` with `match = (out == rng[k])`
   and one `__ballot_sync` per byte; the warp advances only if any lane matches.
   In the common case all 32 lanes miss, so the warp executes one predicate and
   one uniform branch instead of 32 per-lane break paths. The gain is small if
   the compiler already merges those paths, which is why it needs an A/B test in
   `main.cu` (SASS branch count and steps/s). No surveyed kernel does this.

4. **JIT-specialized target constants.**
   The 10 target bytes are fixed for a run. Compiling them as `#define`/`constexpr`
   removes constant-memory loads from the hot loop and lets the compiler fold the
   compare; with only ~1 PRGA byte before exit, those loads are a measurable
   fraction of the loop. Test: generate the `.cu` per target and compare to the
   runtime-array build. (hashcat loads the salt into registers once; it does not
   specialize the kernel.)

5. **Cross-key software pipeline inside one enumeration step.**
   `main.cu` walks `key[3]` serially. Hold two S-boxes per thread and interleave
   the KSA of `key[3]+1` with the verification of `key[3]`, so the dependent-swap
   latency of one key is hidden by the other. This is not the same as hashcat's
   multi-state ILP: the two states are adjacent points of the *same* enumeration
   dimension, so the schedules share only the first 3 steps (key[3] enters at
   step 3); the win must come from latency hiding, not from shared work. Test:
   2-deep variant of `main.cu`, measure steps/s and register pressure.

6. **KSA prefix sharing — quantified and rejected.**
   For a 4-byte key the KSA repeats the key every 4 steps, so enumerating a
   `p`-byte prefix shares only the first `p` steps; the saving is `p/256`
   (1.2 % for a 3-byte prefix, 0.8 % for 2). This is worth stating as a negative
   result so nobody builds a prefix-caching engine expecting a win. Test: the
   arithmetic above, confirmed by timing a 3-byte-prefix kernel.

7. **Pack the S-box as 128 16-bit words and extract with `prmt`/`byte_perm`.**
   `register.cu` gives each of 256 bytes its own scalar variable, which the
   compiler must hold in 256 32-bit registers (and spills). Packing the table as
   128 16-bit words in 64 registers cuts the register footprint 4×; a lookup is
   then a half-word select on `i >> 1` plus a `prmt` byte select on `i & 1`. This
   is a register-resident variant, not a bitsliced one, and no surveyed paper
   measures it. Test: register count, spill bytes, and steps/s vs `main.cu`.

8. **Persistent per-SM work queue for the 2³² grid.**
   `main.cu` launches 2²⁴ blocks; the last wave is a tail. A persistent kernel
   with 70 SM-owned ranges and a single atomic counter removes the tail and the
   `key[3]` serial loop, at the cost of one atomic per chunk. hashcat uses a
   fixed grid with Accel/Loops, not per-SM work stealing. Test: tail fraction at
   2³² and steps/s.

9. **Energy-first kernel selection.**
   The data above show a 2.0× spread in nJ/key (63 for `main`, 125 for `4step`).
   Ranking variants by **nJ per 2³² keys** rather than keys/s makes `byteslice`
   (84 nJ) look 1.5× better than `4step` (125 nJ) even though both are mid-pack;
   a table of keys/s alone cannot express that trade-off. No surveyed RC4 paper
   reports energy. Test: the harness in `/tmp/rc4bench/power_run.py` already does
   this.

10. **Use the measured cost model to predict drop-N campaigns.**
    The hashcat drop-0/drop-256 ratio (1.89× measured vs 1.94× predicted)
    validates `cost = 256 + N + verify`. That makes it possible to budget a 3 072-byte-drop
    sweep (12.3× per key) before running it, and to choose drop-0 vs drop-N
    hardware accordingly. This is a measurement contribution, not a new kernel,
    but no surveyed paper states the validated ratio.

---

## 7. Reproduction

- All experimental sources and binaries: `/tmp/rc4bench/` (`local/`, `cpu/`,
  `morning/`, `office4.py`, `run_gpu.py`, `power_run.py`, `run_hashcat.py`).
- Hashcat 32-bit patch: `/tmp/hashcat-src/` — `rc4_init_32` added to
  `OpenCL/inc_cipher_rc4.cl`, `RC4_KEY_BITS 32` in `src/modules/module_33500.c`,
  `rc4_init_32` used in the four `m33500_a*-optimized.cl` kernels.
- Builds: `nvcc -O3 -arch=native <file>.cu`; CPU
  `clang -O3 -march=native <file>.c -lm -lpthread`; OpenCL via the
  `gpu-rc4-40-office` ctypes runner.
- No file in the user's repository was modified; all adaptations live under `/tmp`.

### Caveats

- S-box steps/s treats a KSA swap and a PRGA/drop swap as equal cost. A KSA step
  also mixes a key byte, so it is slightly more expensive; this is why the
  drop-256 prediction (2.00×) is ~2 % pessimistic against the measured 1.97×.
- One GPU, one CPU, one driver; absolute rates will differ on other hardware.
- Power is `nvidia-smi` board power sampled at 5 Hz, not rail-level energy.
- `register.cu` timing is absent because compilation did not finish; that is a
  missing data point, not a slow result.
- The Rust `N8BWert` tool is measured as-is (2.43 Mkeys/s); its per-task
  `Arc<Mutex<_>>` clone plus `join` every 4096 keys is the bottleneck, not RC4.
- hashcat's 5-byte and 32-bit rows use different key lengths; compare them by
  S-box steps/s, not keys/s. Their near-identical steps/s (589 vs 583) is the
  best evidence that the normalization is sound.
