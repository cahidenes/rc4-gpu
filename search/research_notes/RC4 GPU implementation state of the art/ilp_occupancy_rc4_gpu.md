# ILP, multi-block interleaving, state packing and occupancy for RC4 on GPUs

Scope note: this is an implementation/performance review, not cryptanalysis. GPU-specific, peer-reviewed RC4 literature is **thin**; the strongest concrete engineering evidence comes from (a) a small number of IEEE/conference papers (2009-2021), (b) the production hashcat OpenCL/HIP kernel (which contains unusually explicit design commentary), (c) one 2025 practitioner write-up with profiler data, and (d) FPGA/ASIC RC4 papers, which are used here only as algorithmic analogues for k-step unrolling and state replication. Every claim below is tagged measured vs claimed where the source allows it; where I could not verify a number (paywall, no clock reported) I say so.

## 1. Where does parallelism come from: thread-per-stream, interleaved ILP, warp cooperation, or hybrid?

### Takeaway
Every credible implementation parallelizes **across independent RC4 states** (one state per thread, or a small number of states per thread for ILP); nobody has published a working *intra-state* parallelization of standard RC4 on a GPU. The reason is structural: each PRGA byte has a read-after-write dependency chain through `S[i]`, `S[j]` and the swap, so a warp cannot cooperatively advance one state without serializing on the same 256-byte structure.

### Cited Findings
- The RC4 PRGA step is a strict chain: `i = i+1; j = j+S[i]; swap(S[i],S[j]); z = S[S[i]+S[j]]`. In hardware this costs "six read accesses to S-box and four write accesses to S-box" to emit **two** bytes per cycle with replication; a single byte takes 2 cycles/byte in the best 65 nm CMOS design (5.20 Gbps at 1.3 GHz), and the authors note the best documented *software* RC4 is 7-15 cycles/byte — [Sen Gupta et al., IEEE TC 62(4), 2013](https://souravsengupta.com/publications/2013_ieeetc.pdf)
- The architectural reason state-splitting fails for RC4 is stated explicitly: "RC4 memory accesses are tied up to be sequentially performed due to possible Read After Write (RAW) hazards. To avoid these hazards, algorithm dependent extra checks for pipeline stalling would be required." The same paper notes that 2-way/4-way memory splitting gives 2x/4x throughput for HC-128 but was **not** exploited for RC4 — [Khalid, Paul, Chattopadhyay, RC4-AccSuite, IEEE TVLSI 25(3), 2017](https://pure.qub.ac.uk/ws/portalfiles/portal/158086019/RC4_R1.pdf)
- **Thread-per-key** is the dominant pattern in brute-force work: "we revised RC4 algorithm to make it easier to parallelize on a GPU," one key per thread, with the whole 40-bit space searched in 12.8 h — [Xue et al., GB-RC4, IGSC 2016](https://www.computer.org/csdl/proceedings-article/igsc/2016/07892594/12OmNAle71k)
- **Two different state-placement regimes for two different parallelization goals** are documented in a CUDA implementation: for bulk file encryption (one shared key, many threads) the 256-byte S-box is placed in shared memory and shared; for password cracking (a different key per thread) "the S-box ... [is] loaded into Local Memory instead of Shared Memory" because shared memory would force all threads onto one key — [Seo et al., ACK 2021 (Korean), PDF](https://koreascience.kr/article/CFKO202133649120992.pdf)
- **Interleaved independent streams per thread (ILP)** is real but only documented in production code, not in a paper: hashcat keeps one S-box per work item and emits 16 keystream bytes per call via a four-times-unrolled 4-byte block (`rc4_next_16`, `rc4_next_4`), packing four output bytes into one `u32` before XOR — [hashcat `OpenCL/inc_cipher_rc4.cl`](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- hashcat's own commentary confirms that the same unrolling is a register/occupancy trade: "folding a four times unrolled stream step into a kernel costs registers" — [hashcat kernel source](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- A 2025 Metal implementation uses exactly one thread per candidate key and reports ~77 MH/s initially, ~116 MH/s after workgroup reshaping, ~122 MH/s best, for 40-bit keys — [reverse.put.as, Aug 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)

### Inferences
- "Warp-cooperative PRGA on one state" is a dead end for standard RC4: a single byte of output requires only ~6 shared-memory accesses and a handful of integer ops, while a warp-cooperative version would need at least one shuffle/broadcast plus reconvergence per byte, and the address sequence is data-dependent, so lanes cannot be statically assigned to S-box regions. I found no implementation, paper, or benchmark of it (see Gaps).
- The realistic hybrid is: **many threads = many streams** for throughput, plus **k independent streams per thread** when the per-thread working set is affordable, plus **warp-uniform cooperation only for the KSA's identity initialisation** (which is data-independent and trivially vectorizable).
- For short keystreams (40-bit WEP/PVK/DMR keys, a few bytes of known plaintext) cost is dominated by KSA, not PRGA; this is the regime where thread-per-key with minimal per-thread state wins, and where interleaving several keys per thread is most attractive.

### Gaps
- No peer-reviewed paper found that measures "N interleaved streams per thread" for RC4, nor any that reports the ILP/occupancy knee. The technique appears in hashcat but with no published before/after numbers.
- No source found for a two-thread or warp-cooperative PRGA attempt, successful or failed. Absence of publication is itself weak evidence that it is not competitive; it should not be reported as a documented negative result.

## 2. Multi-block / 4-step / k-step unrolling and software pipelining of the PRGA

### Takeaway
Two distinct "unrolling" ideas get conflated in the literature. (i) **Hardware k-step unrolling** replicates the S-box/ports and speculatively resolves the i/j RAW hazards to emit 2-4 bytes per clock — an ASIC/FPGA technique. (ii) **GPU multi-block interleaving** does *not* unroll one stream; it packs 4 keystream bytes per 32-bit word and/or runs several independent states per thread. The only published GPU-side "pipelining" of the PRGA loop is hashcat's prefetch transformation, which software-pipelines the `S[a+1]` read and patches the case where the swap target aliases the prefetched index.

### Cited Findings
- 2 bytes/clock hardware RC4 by combining pipelining and loop unrolling; 2 cycles/byte; 10 / 21.92 / 30.72 Gbps at 625 MHz / 1.37 GHz / 1.92 GHz in 130/90/65 nm — [Sen Gupta et al., IEEE TC 2013](https://www.computer.org/csdl/journal/tc/2013/04/ttc2013040730/13rRUx0geeL)
- 4 bytes/clock hardware design (claimed best-known at the time) — [Paul, Chakrabarti, Ghosh, arXiv:1401.2727, 2014](https://arxiv.org/abs/1401.2727)
- State **replication** with dual-ported SRAM is how RC4-AccSuite reaches 2 cycles/byte (RC4S0: 1 write/PRGA; RC4S1: 2 writes/PRGA), and the paper is explicit that replication must keep all copies coherent — [RC4-AccSuite, TVLSI 2017](https://pure.qub.ac.uk/ws/portalfiles/portal/158086019/RC4_R1.pdf)
- GPU-side 4-byte packing: `rc4_next_16()` runs four groups of four sequential PRGA steps and assembles each group with `xor4 |= tmp << 0/8/16/24`, then `out[k] = in[k] ^ xor4` — 16 bytes per call, 4x unrolled outer loop — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- GPU-side **software pipelining with hazard fix-up**: the `RC4_NEXT_16_PREFETCH` variant keeps `s_prefetch = S[a+1]` one iteration ahead, then does `s_prefetch = (b == next) ? sa : s_next;` to repair the case where the swap wrote the byte that was prefetched — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- The same prefetch trick is applied to the KSA (`RC4_KSA_PREFETCH_STEP`: prefetch `S[idx+1]`, detect `j == idx` overlap), and the KSA is otherwise fully unrolled 16 iterations with key bytes as immediates (`rc4_init_128`) — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- Vendor-dependent payoff of that pipelining, as measured by the hashcat developers: with `RC4_INIT_128_PREFETCH`, "An RX 7900 XTX runs 13100 at two thirds of the plain schedule's speed with it, where an RTX 4090 and an Arc A770 run faster. So an AMD GPU builds the plain one." (The "13100" figure is unlabelled in the comment; treat the *direction* as the reliable claim, not the magnitude.) — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- The unrolled stream step is a register cost, not a free win: comments note that folding the 4x-unrolled step into the kernel "costs registers", and PoCL builds only fold it because a `__local` array does not survive a non-inlined call there — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)

### Inferences
- For GPUs the useful "multi-block" unit is a **32-bit word of four keystream bytes**: it amortizes the XOR/store path and gives the compiler four independent shift/or ops to schedule, but it does *not* shorten the serial `i,j,S` chain — the four steps remain strictly ordered.
- True ILP must come from **independent states** (independent keys, or independent message chunks with independently derived keystream offsets). Unrolling one stream buys instruction scheduling around the loads, not parallelism in the dependency chain.
- Software pipelining pays only when the memory system (shared or local) is the stall source; on AMD the extra predicate/select work exceeded the load-latency saving in hashcat's measurement.

### Gaps
- No published GPU paper reports a speedup number for k-step unrolling or software pipelining of the RC4 PRGA. All quantitative multi-block evidence is from hardware RC4 or from unlabelled hashcat development measurements.
- Hardware k-step designs rely on speculative reads and coherency checks; no GPU port of that scheme (e.g., 4 replicated S-boxes in shared memory + hazard detection) was found.

## 3. State placement: registers vs shared vs local vs constant; bank conflicts; occupancy

### Takeaway
The 256-byte S-box is the whole design. Placing it in **shared memory** costs 256 B/thread (8 KiB per 32-lane warp) and forces a bank-conflict-avoiding layout; placing it in **registers** costs 64 32-bit registers/thread before any working registers; placing it in **local memory** spills to L1/L2/DRAM with divergent 1-byte accesses; **constant memory** only works while all lanes read the same address. Published GPU RC4 designs use shared (same key) or local (per-thread keys); I found no peer-reviewed register-resident or constant-resident S-box RC4.

### Cited Findings
- Bank layout used in production: 32 banks x 4-byte chunks; thread `t` is pinned to bank `t & 31` so that "If a thread always access the same bank, then there are no bank conflicts"; address = `((k & 3) + ((k/4)*128) + ((t & 31)*4) + ((t/32)*8192))`; 8192 B per 32 work items; "For AMD GPU it does not [align], because native threads = 64. But we can reduce it to only 1 bank conflict per thread." — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- The same kernel gives a linear layout for CPUs, where "There are no banks to dodge", showing the layout is purely a GPU artifact — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- GB-RC4 explicitly "take[s] advantage of constant memory and shared memory" and "solve[s] the bank conflict problem in shared memory", completing a full 40-bit keyspace in 12.8 h — [GB-RC4, IGSC 2016](https://www.computer.org/csdl/proceedings-article/igsc/2016/07892594/12OmNAle71k)
- The CUDA implementation that reports 48-53 Gbps keeps the identity/initial S-box in **constant memory** and copies it per thread, uses **shared memory** for the same-key bulk path, and **local memory** for the per-key cracking path — [Seo et al., ACK 2021](https://koreascience.kr/article/CFKO202133649120992.pdf)
- Analogous S-box placement study for a 256-byte-table cipher (SM4): global memory is worst; of register/constant/shared, "when S-box is stored in constant memory, the performance of the SM4 kernel is the best", while a register-resident S-box is chosen for timing-attack resistance "although it has compromised in terms of performance" — [ICICS 2017, High-Performance Symmetric Cryptography Server with GPU Acceleration](https://zhengfangyu.github.io/assets/papers/ICICS2017.pdf)
- Practitioner measurement of the cost of per-thread state: "We need to utilize almost 300 bytes per GPU thread, along all the random memory accesses"; "The L1 cache appears to be frequently invalidated"; KSA "random accesses and writes become the primary bottleneck" — [reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- Architectural limits for the occupancy arithmetic: 64K 32-bit registers per SM, max 255 registers per thread, and shared memory ranging from 48 KB to 228 KB per SM across recent compute capabilities, with 1536-2048 resident threads/SM — [CUDA C Programming Guide, compute capabilities](https://docs.nvidia.com/cuda/cuda-c-programming-guide/index.html#compute-capabilities)
- Shared-memory bank behaviour (32 banks, 4-byte words, conflict = serialized replay; broadcast when all lanes hit one address) — [CUDA C Best Practices Guide](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#shared-memory-and-memory-banks)

### Inferences
- Occupancy arithmetic for the two placements (my calculation, not a source claim):
  - **Shared S-box**: 8 KiB per 32-thread warp. On a 164 KB/SM part (A100 class) that caps residency at 20 warps = 640 threads (~31% of 2048, ~42% of 1536); on 228 KB (H100 class) 28 warps = 896 threads. A 256-thread block would need 64 KB of shared memory, above the 48 KB default and near the per-block opt-in limit, which is why hashcat's layout wants 32-64 thread blocks.
  - **Register S-box**: 64 registers for S plus ~20-30 for i, j, temp, key schedule, output staging ≈ 85-95 registers/thread -> 65536/96 ≈ 682 threads/SM (~33-44% occupancy). This is roughly the same occupancy as the shared-memory variant but with no bank conflicts and no `__syncthreads` exposure; the risk is spills, which would be catastrophic because spill traffic is divergent byte access.
- Constant memory is only viable for the **identity permutation** at init or for the same-key bulk case where every lane reads the same S index at the same time; for per-thread keys the indices diverge and constant memory serializes per distinct address, so GB-RC4's constant-memory use must be for the initial table, not the working S-box.
- Because RC4's working set per thread (256 B + counters) is large relative to its arithmetic, occupancy is set by **state**, not by instruction count — the opposite of AES/ARX kernels where register pressure comes from unrolling.

### Gaps
- No paper reports measured occupancy, achieved warps, or bank-conflict counters for an RC4 kernel (no Nsight/nvprof numbers found). All occupancy figures above are derived, not measured.
- GB-RC4 is paywalled (6 pages); its GPU model, thread/block shape, and the actual bank-conflict fix (padding vs swizzle vs per-lane bank mapping) could not be verified.
- No source measures a register-resident S-box RC4 kernel on any GPU.

## 4. Thread coarsening, persistent kernels, batching of short keystreams, KSA and RC4-drop-n on GPU

### Takeaway
Production GPU RC4 is organised as "many short keystreams", and the dominant cost is the **KSA, not the PRGA**. Coarsening is done by batching many candidates per work item and by fully unrolling/inlining the 256-iteration KSA with key bytes as immediates. RC4-drop-n is implemented as a parameterised serial pre-loop; its cost is linear in n and cannot be hidden. No persistent-kernel RC4 implementation was found in the literature.

### Cited Findings
- Batch/coarsening parameters in the only widely used RC4 GPU mode (hashcat mode 33500, "RC4 40-bit DropN"): benchmark on an Apple M4 (10-core GPU) reports "173.1 MH/s ... @ Accel:1024 Loops:1024 Thr:32 Vec:1" — i.e. 32 threads/block, 1024 accelerator iterations, 1024 inner loops per invocation — [hashcat v7.1.2 benchmark, quoted in reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- The same 40-bit search on the same class of hardware via a hand-written Metal kernel: 77 MH/s (first working version), ~116 MH/s after switching from a 1-D max-size threadgroup to `threadExecutionWidth x (maxThreads/threadExecutionWidth)` = 32x32, and ~+6 MH/s more with 32x16 groups; best ~122 MH/s — [reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- KSA dominance is measured, not assumed: "Profiling the RC4 algorithm in segments clearly reveals that the KSA random accesses and writes become the primary bottleneck" — [reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- KSA implementation pattern: `rc4_init_128` is fully unrolled (16 outer x 16 inner steps), with key bytes extracted once (`v8a_from_v32_S(key[0])` ...) so the 256 swaps touch the S-box only; separate 40/72/104-bit variants unroll 5/9/13 steps per iteration — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- Drop-n on GPU exists as `rc4_dropN(S, &i, &j, n, lid)`: n sequential PRGA steps whose output byte is computed and discarded, with i/j carried forward — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- The brute-force use case makes the KSA/PRGA ratio explicit: GB-RC4 sweeps 2^40 keys in 12.8 h, i.e. the cost is per-key setup plus a very short known-plaintext check — [GB-RC4, IGSC 2016](https://www.computer.org/csdl/proceedings-article/igsc/2016/07892594/12OmNAle71k)
- A 2009 CUDA design pipelines a hash and RC4 per message ("MD5-RC4"), i.e. per-thread state includes a digest plus an RC4 state — [Li et al., ASID 2009](https://doi.org/10.1109/ICASID.2009.5276924) (abstract paywalled; only the pipeline structure is verifiable from the title/venue)
- CPU reference point for the same phases: KSA+IVSA 16,945 cycles (6.05 us) vs PRGA 14 cycles/byte on a Pentium 4 at 2.8 GHz, i.e. KSA ≈ 1,200 bytes' worth of PRGA — [RC4-AccSuite, TVLSI 2017, Table XIV](https://pure.qub.ac.uk/ws/portalfiles/portal/158086019/RC4_R1.pdf)

### Inferences
- A 256-byte state initialised by 256 dependent swaps costs roughly 768-1,500 shared-memory operations per key; producing 8-16 keystream bytes costs ~50-100. So for WEP/PVK/DMR-style attacks the kernel is ~90% KSA, and any optimisation that does not touch the KSA (e.g. wider PRGA unrolling) has little effect. This matches GB-RC4's and the Metal author's profiling.
- Derived rate check for GB-RC4: 2^40 keys / 12.8 h = 2^40/46,080 s ≈ 23.9 M keys/s (assuming a full, wall-clock-bounded sweep). That is ~7x slower per key than hashcat's 173 MH/s on an M4, consistent with 2016 hardware plus a 6-page design that spends effort on bank conflicts rather than on batching.
- Thread coarsening for RC4 should be **across keys** (each work item walks a strided candidate range), not across bytes of one stream; this is what hashcat's Accel/Loops and the Metal key-offset loop do.
- RC4-drop-n is the worst case for GPU RC4: n is pure serial latency with no output to amortise, so large n (TLS-style drops) destroys the KSA/PRGA balance and pushes the design toward latency hiding via more resident warps rather than more ILP.

### Gaps
- No persistent-kernel or "one launch for the whole keyspace" RC4 design found; no data on launch overhead vs kernel time for short keystreams.
- No measured breakdown of KSA vs drop-n vs PRGA cost on a GPU (the Metal post gives a qualitative profiler statement only).
- The ACK 2021 paper claims 48-51 Gbps for *file encryption* with a shared S-box but does not explain how per-chunk keystream offsets are derived; reusing one keystream across chunks would be cryptographically invalid, so the throughput number should be treated as a benchmark of the PRGA loop, not of a correct encryption mode.

## 5. CUDA vs OpenCL implementations

### Takeaway
No head-to-head CUDA-vs-OpenCL RC4 benchmark exists in the literature. What does exist is strong evidence that a *single* source (hashcat) needs vendor- and framework-specific code paths to stay fast: bank layout tuned to 32 vs 64 native width, prefetch disabled on AMD, a PoCL-specific folding workaround, and `noinline` under HIP. CUDA-only papers additionally exploit CUDA intrinsics (`__byte_perm`) that have no portable OpenCL equivalent.

### Cited Findings
- One OpenCL/HIP source with per-vendor branches: `IS_AMD_USE_HIP`/`IS_AMD_GPU` disable the prefetch KSA; `IS_POCL` forces inlining because a `__local` array "reads back as zeros in the callee"; `IS_HIP` adds `__attribute__((noinline))` — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- Bank mapping is written for 32 native lanes and degrades to "only 1 bank conflict per thread" on AMD's 64-wide execution — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- Measured vendor divergence on the pipelined KSA: RX 7900 XTX at two thirds of the plain schedule, RTX 4090 and Arc A770 faster with it — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- The CUDA 48-53 Gbps RC4 result uses the CUDA-specific `__byte_perm` intrinsic for byte extraction (in the Blowfish path) and CUDA shared/local memory semantics; no OpenCL port is reported — [Seo et al., ACK 2021](https://koreascience.kr/article/CFKO202133649120992.pdf)
- The CUDA/OpenCL comparison literature (non-RC4) finds "performance is not highly portable" and that OpenCL's runtime setup and compiler differences shift timings; this is the general backdrop for RC4 ports — [Du et al., "From CUDA to OpenCL", 2011](https://icl.utk.edu/~luszczek/pubs/parcocudaopencl.pdf)
- Newer 2026 GPU RC4 tooling ships both CUDA and ROCm/HIP backends in one project (DMR 40-bit ARC4 recovery), i.e. dual-backend is now the practical norm — [FSP.DMRCrack](https://github.com/FSP-Labs/FSP.DMRCrack)

### Inferences
- On NVIDIA, the winning combination is 32-thread blocks, one S-box per lane, bank = lane, 4-byte output packing, and (on Ada/Hopper) the prefetching KSA. On AMD, the same code must give up the prefetch and accept one conflict per thread; a native-64 layout (two lanes per bank pair) would be the principled port but I found no implementation.
- Expect CUDA to retain an edge for RC4 specifically because the byte-shuffle primitives (`__byte_perm`, `prmt`) map exactly onto RC4's 8-bit table indexing inside a 32-bit datapath.

### Gaps
- No measurement of the same RC4 kernel compiled with nvcc vs OpenCL on the same NVIDIA GPU, so the "CUDA is faster" claim cannot be quantified.
- No AMD-native (wave64-optimised) RC4 layout published; the only AMD data point is hashcat's degradation statement.

## 6. Auto-tuning, roofline and analytical performance modelling for RC4-like irregular ciphers

### Takeaway
There is **no** RC4-specific roofline or analytical model. The applicable modelling framework is the ILP-vs-occupancy trade-off (unrolling raises ILP but raises registers and lowers occupancy), plus empirical autotuning of block shape and per-thread work. RC4 is not a bandwidth-bound kernel, so a classic roofline gives the wrong answer; a latency/occupancy model over shared-memory service rate is the right abstraction.

### Cited Findings
- The ILP/occupancy trade-off is formalised for GPGPU loop unrolling: unrolling "could lead to increased ILP" but "increase in register usage ... reduces GPU occupancy", so any unroll model must model both — [Murthy, MSc thesis, Ohio State, 2009](https://etd.ohiolink.edu/acprod/odb_etd/ws/send_file/send?accession=osu1253131903&disposition=inline)
- Occupancy is set by per-thread registers and per-thread shared memory, and runtime selects it from those parameters — [Orion: A Framework for GPU Occupancy Tuning, Middleware 2016](https://people.cs.rutgers.edu/zz124/assets/pdf/middleware16.pdf)
- Latency hiding, not bandwidth, is the correct lens for kernels with long dependent chains and large per-thread state — [Volkov, "Understanding Latency Hiding on GPUs", UC Berkeley TR, 2016](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2016/Archive/EECS-2016-143.pdf)
- Empirical autotuning is what production RC4 actually uses: hashcat exposes Accel/Loops/Threads and the published RC4-40 DropN benchmark records Accel:1024 Loops:1024 Thr:32; the Metal implementation found block shape worth ~6 MH/s (32x16 vs 32x32) and ~39 MH/s from 1-D to 2-D groups — [reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- The closest thing to an analytical cost model for RC4 is the hardware cycles-per-byte accounting (6 reads + 4 writes per 2 bytes; 2 cycles/byte with replication) — [Sen Gupta et al. 2013](https://souravsengupta.com/publications/2013_ieeetc.pdf); [RC4-AccSuite 2017](https://pure.qub.ac.uk/ws/portalfiles/portal/158086019/RC4_R1.pdf)

### Inferences
- A defensible first-order GPU model for RC4 is: `time/byte ≈ (shared-memory service cycles per PRGA step) / (resident warps x issue efficiency)`, with resident warps = min(regs limit, smem limit, block limit). Roofline's FLOP/byte axes are irrelevant because the kernel moves 256 B per thread once and then performs ~10 dependent shared accesses per byte.
- Because the dependency chain is ~4-6 cycles per PRGA step and each step needs several shared accesses, RC4 needs high occupancy *and* several independent states per thread; the two compete for the same register/shared budget, which is exactly the unroll-vs-occupancy trade modelled in the 2009 thesis.
- Autotuning knobs that matter, in order: (1) S-box placement (shared vs local vs register), (2) threads/block (32 vs 64 vs 128, interacting with bank layout), (3) candidates per work item (Accel/Loops), (4) KSA prefetch on/off per vendor.

### Gaps
- No published roofline, bottleneck analysis, or performance model specifically for RC4 (or for RC4-drop-n) on any GPU generation.
- No auto-tuning study over RC4 kernel parameters; the only data are vendor-default choices in hashcat and one practitioner's block-shape experiment.

## 7. Negative and null results

### Takeaway
The negative record is consistent and useful: RC4 was tried on GPUs as early as 2004 and was **slower than the CPU**; per-thread state is large and divergent; unrolling costs registers; the vendor-specific prefetch that helps NVIDIA/Intel hurts AMD; and the KSA dominates. The only "cooperative PRGA" statement in the literature is a structural impossibility argument (RAW hazards), not a failed implementation.

### Cited Findings
- 2004, pre-CUDA pixel-pipeline GPU: "At least one stream cipher, RC4, can be implemented such that the key stream is generated within the GPU. However, the operations involved result in decreased performance compared to an implementation with a general CPU." The authors then drop RC4 from the paper — [Cook, Ioannidis, Keromytis, Luck, "CryptoGraphics", 2004](https://angelosk.github.io/Papers/2004/gc_ctrsa.pdf)
- State splitting / port replication, the obvious way to get intra-stream parallelism, is explicitly rejected for RC4 because of RAW hazards, although it works for HC-128 — [RC4-AccSuite, TVLSI 2017](https://pure.qub.ac.uk/ws/portalfiles/portal/158086019/RC4_R1.pdf)
- The prefetching KSA that helps NVIDIA and Intel is ~33% slower on an AMD RX 7900 XTX, so hashcat compiles it out on AMD — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- 4x unrolling of the stream step is not free: inlining it "costs registers", which is why it is only forced for PoCL — [hashcat kernel](https://github.com/hashcat/hashcat/blob/master/OpenCL/inc_cipher_rc4.cl)
- RC4 is characterised as fundamentally GPU-hostile by a 2025 implementer: ~300 B/thread of state, random accesses, frequent L1 invalidation, KSA-bound — [reverse.put.as 2025](https://reverse.put.as/2025/08/24/rc4bruteforce)
- The 8-bit datapath is a structural mismatch: GPUs have been 32-bit-operand machines throughout, so RC4's byte operations are inefficient, which the authors propose exploiting in reverse to design GPU-resistant ciphers — [Seo et al., ACK 2021](https://koreascience.kr/article/CFKO202133649120992.pdf)
- A weak-result data point worth flagging: a 2019 course project reports key-per-thread RC4 brute force scaling poorly at large key sizes (e.g. n=32 still ~1.6e4 ms despite 5,120 threads), i.e. naive thread-per-key does not scale when per-key work grows — [Rivera, CSE 702 slides, 2019](https://cse.buffalo.edu/faculty/miller/Courses/CSE702/John.Rivera-Fall-2019.pdf)

### Inferences
- Most published "GPU RC4" speedups are really *throughput* wins from embarrassing parallelism (many keys, many independent streams), not from making one RC4 stream faster. Papers that claim a "parallel RC4" should be read as "parallel key search" unless they show a single-stream latency improvement.
- The 2004 negative result and the 2025 Metal result are not contradictory: 2004 hardware had no general-purpose shared memory or scatter, while 2025 hardware can run ~100 MH/s of 40-bit keys. The constant across 20 years is that RC4's per-thread 256-byte state, not arithmetic, sets the cost.
- Any claim of a two-thread cooperative PRGA should be treated as unproven; the published structural argument (RAW on `S[i]`/`S[j]`, data-dependent addresses) predicts it cannot beat independent states.

### Gaps
- No documented attempt (successful or failed) at two-thread/warp-cooperative PRGA, and no negative result for interleaved multi-stream ILP (hashcat ships it without a published A/B).
- No peer-reviewed GPU RC4 paper reports profiler counters (occupancy, bank conflicts, stall reasons), so the "why it is slow" story rests on one practitioner's Instruments traces plus hardware-analogue reasoning.
- Several candidate sources could not be read: GB-RC4 (paywalled), MD5-RC4 2009 (abstract elided by publisher), and the 2024 "Parallel Implementation of RC4 ... for Cloud Computing" (stream-splitting at the application level, not a GPU kernel).
