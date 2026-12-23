# RC4 on GPUs (2018–2026): Recent Work, Modern Architecture Effects, Baselines, and Gaps

*Scope and method (search date: December 2026).* Targeted searches of OpenAlex title/abstract/fulltext indexes, the arXiv API, GitHub's repository API, publisher pages (Springer, IEEE, ACM, MDPI), IETF datatracker, and NVIDIA documentation. Emphasis is 2018–2026, with older work included where it is the only baseline. Evidence labels: **[PR]** peer-reviewed, **[PP]** preprint, **[V]** vendor documentation, **[G]** grey literature (theses, GitHub, low-tier venues). Google Scholar and Semantic Scholar were not usable in this session (bot challenge / HTTP 429), so very recent or locally indexed non-English work may be missing; this is called out in the gaps.

---

## 1. 2018–2026 RC4 GPU papers, theses, and serious open-source projects (including negative results and replication)

### Takeaway
There is **no peer-reviewed 2018–2026 paper that implements or optimizes the RC4 PRGA for bulk encryption on a modern GPU**. The peer-reviewed RC4-on-GPU literature effectively stops at a 2016 brute-force/key-search paper; the closest recent design, ORSCA-GPU (2022), borrows RC4's KSA only to generate S-boxes and does not run RC4's keystream generator. Post-2018 activity is almost entirely grey-market key-recovery code and RC4 cryptanalysis/enhancement papers that do not touch GPUs.

### Cited Findings

**What the search actually returns**

- An OpenAlex `title_and_abstract.search:RC4 GPU` query restricted to 2015–2026 returned only 8 records. Of these, the only peer-reviewed RC4+GPU paper is GB-RC4 (2016); the remainder are a 2017 Indonesian CUDA RC4+MD5 PDF-encryption paper, a 2015 Indonesian GPU brute-force thesis, and unrelated records (ChaCha20, password recovery, an RC4 review reply, and a 2026 unrelated software record) — [OpenAlex query](https://api.openalex.org/works?filter=title_and_abstract.search:RC4%20GPU,from_publication_date:2015-01-01).
- A `title_and_abstract.search:RC4 CUDA` query returned exactly one record, the 2017 Indonesian paper — [OpenAlex query](https://api.openalex.org/works?filter=title_and_abstract.search:RC4%20CUDA).
- A simple arXiv API query for `all:"RC4" AND all:"GPU"` returned **zero** results — [arXiv API](http://export.arxiv.org/api/query?search_query=all:%22RC4%22+AND+all:%22GPU%22).
- An OpenAlex `type:dissertation` + RC4 search returned 151 records, but the top 20 contain no 2018–2026 GPU implementation; the nearest are a 2025 FPGA RC4 thesis and a 2018 "weak states" thesis — [OpenAlex dissertations query](https://api.openalex.org/works?filter=type:dissertation,title_and_abstract.search:RC4&per-page=20).

**The peer-reviewed RC4-GPU baseline (all pre-2018)**

- **GB-RC4 (2016)** is a brute-force **key-search** engine, not a bulk-encryption kernel. It modifies RC4 to make key search more parallel, uses constant and shared memory, and explicitly reports solving bank conflicts; it claims a full 40-bit key space in **12.8 hours** — [GB-RC4, IGSC 2016](https://doi.org/10.1109/igcc.2016.7892594). This is the most directly relevant peer-reviewed RC4-on-GPU work found, and it is a decade old.
- **MD5-RC4 on CUDA (2009)** implemented MD5+RC4 on a GeForce 9800GTX and reported only a **3–5× speedup over a CPU**, with no absolute throughput — [MD5-RC4, ASID 2009](https://doi.org/10.1109/icasid.2009.5276924). It is not a usable modern baseline.
- **PARC4 (2014)** parallelizes the RC4 PRGA, but across **multi-core CPUs**, not GPUs — [PARC4, ICRoIT 2014](https://doi.org/10.1109/icroit.2014.6798339).
- **Parallel RC4 for cloud (2023)** uses four parallel encryption pipelines and reports only about a **3.7% average improvement**; it is a CPU/cloud architecture paper, not a GPU kernel — [Computing Open 2023](https://doi.org/10.1142/s2972370123500022).
- A 2017 Indonesian journal paper implements RC4+MD5 PDF encryption with CUDA, but provides no modern GPU, throughput, or energy data — [JSI 2017](https://doi.org/10.36706/jsi.v9i2.7989). Treat as low-tier/grey.

**The nearest recent design: ORSCA-GPU (2022)**

- ORSCA is a one-round, dynamic-key stream cipher designed for GPUs. It reports **>5 Tb/s (≈625 GB/s) on a Tesla A100**, which the authors compare against AES, Speck, Simon, and ESSENCE in CTR mode — [ORSCA-GPU, J. Supercomputing 2022](https://link.springer.com/article/10.1007/s11227-022-04335-4).
- Critically, ORSCA does **not** implement RC4's PRGA. It uses the **RC4 KSA** to construct two 256-byte substitution tables from sub-keys; the tables are generated on the **CPU** and copied to the GPU. The GPU kernel then runs SplitMix64 plus byte substitution, not RC4's `i/j/S` swap chain — [ORSCA-GPU](https://link.springer.com/article/10.1007/s11227-022-04335-4).
- ORSCA's comparison table cites 878.6 Gbps AES-128 on an RTX 2070 as the AES reference — [ORSCA-GPU](https://link.springer.com/article/10.1007/s11227-022-04335-4); the original is [Tezcan, IEEE Access 2021](https://doi.org/10.1109/access.2021.3077551).

**Recent RC4 work is cryptanalysis/enhancement, not GPU**

- **New weak keys with parity patterns (2024)** presents a new KSA weakness; it calls RC4 "the most extensively studied stream cipher of the past two decades" and argues vulnerabilities "complicate its practical implementation" — [MDPI Cryptography 2024](https://doi.org/10.3390/cryptography8040054).
- **RC4X (2025)** proposes an RC4 enhancement for security — [IJICT 2025](https://doi.org/10.31987/ijict.8.3.355).
- **Chaos + RC4 for optical communications (2025)** uses RC4 in a high-speed optical link — [Optics Express 2025](https://doi.org/10.1364/oe.545721). None of these report GPU kernels.
- **WPA-TKIP side-channel attacks (2019)** is relevant to motivation, not implementation: it measures that **44.81% of protected Wi-Fi networks still supported WPA-TKIP**, and recovers the Michael key in **1–4 minutes** — [AsiaCCS 2019](https://doi.org/10.1145/3321705.3329832).

**Grey literature / open source (unverified)**

- `morningForever/rc4_crack_cuda` — CUDA RC4 key cracker, ~10 GitHub stars, last updated December 2025; README is only "crack rc4 key with cuda", with no benchmark or paper — [GitHub](https://github.com/morningForever/rc4_crack_cuda).
- `duanfeihongo/gpu-rc4-40-office` — OpenCL 1.2+ tool that enumerates the full 2^40 RC4 key for Excel 97-2003; the README claims a "普通游戏显卡" (ordinary gaming GPU) can finish in **three hours**, but gives no reproducible benchmark, GPU model, or clock — [GitHub](https://github.com/duanfeihongo/gpu-rc4-40-office).
- `nlog2n/gpuCrypto` — small CUDA crypto collection including AES, RC4, MD5, SHA-1; ~2 stars, last updated 2020, no benchmark — [GitHub](https://github.com/nlog2n/gpuCrypto).
- `Infinite-End/gpu_crack` — 2026 CTF/forensics toolkit with batch ChaCha20/RC4/AES-CTR kernels; useful as evidence that RC4 batch kernels exist in grey code, not as a performance baseline — [GitHub](https://github.com/Infinite-End/gpu_crack).

**Negative results and replication**

- No paper was found that reports a *negative* result ("RC4 on GPU is not worth it"), and no replication of GB-RC4 or the 2009 MD5-RC4 CUDA work was found. OpenAlex's citing lists for GB-RC4 (6 citing works) and MD5-RC4 (37 citing works) contain no GPU replication or modern re-evaluation; the citing work is mostly password cracking, RC4 variants, or unrelated — [GB-RC4 citing works](https://api.openalex.org/works?filter=cites:W2604641861); [MD5-RC4 citing works](https://api.openalex.org/works?filter=cites:W2129770968).
- ORSCA's own evaluation does not include RC4 as a comparison cipher; it compares AES, Speck, Simon, and ESSENCE — [ORSCA-GPU](https://link.springer.com/article/10.1007/s11227-022-04335-4). This is indirect evidence that RC4 is not treated as a credible high-throughput GPU baseline by recent authors.

### Inferences
- The RC4-GPU literature is **stalled, not active**: the newest peer-reviewed RC4 PRGA-on-GPU work is 2016, and it is a key-search engine rather than an encryption kernel.
- The reason is structural: RC4's per-stream PRGA is a serial dependent chain, while GPUs need many independent streams. Key search is easy to parallelize (one key per thread); bulk encryption with one key is not, unless many packets/connections are batched.
- ORSCA's design is telling: it keeps RC4's KSA as a cheap S-box generator but avoids RC4's PRGA entirely. That is a de facto admission that the PRGA is the GPU-unfriendly part.
- The grey-market projects are key-recovery tools; they do not establish a bulk-encryption throughput baseline and are not peer-reviewed.

### Gaps
- No measured RC4 PRGA throughput on any NVIDIA GPU newer than 2016 (no Pascal, Volta, Turing, Ampere, Ada, Hopper, or Blackwell evaluation).
- No public artifact, Docker image, or reproduction package for GB-RC4; its 12.8-hour 40-bit result cannot be independently checked.
- No explicit negative result documenting *why* RC4 bulk encryption is slow on GPUs (latency-bound vs occupancy-bound vs bank-conflict-bound).
- Search coverage limitation: Google Scholar/Scopus/IEEE Xplore direct search was unavailable; non-English local journals and theses may contain additional work not indexed by OpenAlex/arXiv.

---

## 2. Modern NVIDIA GPU features and their effect on RC4-style irregular, table-lookup-bound kernels

### Takeaway
Hopper and Blackwell add hardware for **bulk, regular data movement** (TMA, clusters, DSMEM, larger L2), not for **per-thread random byte lookups**. The features that matter for RC4 are the ones that change where the 256-byte S-box lives and how its random accesses are serviced: shared-memory capacity/banking, the register file, warp shuffle, L1/L2 capacity, and occupancy. No published work measures any of these specifically for RC4; the evidence below is architecture-level plus generic irregular-memory characterization.

### Cited Findings

**Hopper resources and new units (vendor)**

- H100 SXM5: 132 SMs, **228 KB shared memory per SM** (configurable), **256 KB register file per SM**, max **255 registers/thread**, **50 MB L2**, **3 TB/s HBM3**, 80 GB — [NVIDIA Hopper Architecture In-Depth](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- Hopper adds **thread-block clusters** (up to 16 blocks per cluster), **distributed shared memory (DSMEM)** with direct SM-to-SM loads/stores/atomics, and hardware-accelerated cluster barriers — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- NVIDIA states DSMEM "accelerates data exchange between thread blocks by about **7×**" versus going through global memory — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- Hopper's **Tensor Memory Accelerator (TMA)** transfers large blocks and **1D–5D tensors** between global and shared memory using a copy descriptor; a single elected thread issues the copy, and hardware handles address generation, strides, offsets, and bounds — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- Hopper adds **asynchronous transaction barriers** that count bytes/transactions, not just thread arrivals, and let waiting threads sleep rather than spin — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- H100's L2 has **residency controls** that let software select data to remain cached or be evicted — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).

**TMA is not a random-lookup accelerator (peer-reviewed characterization)**

- A 2026 workload-grounded study of TMA on H100 finds that expert kernels use TMA **selectively**: "expert kernel developers in CUTLASS, FlashAttention-3, and FlashInfer apply TMA to some tensor operands within a kernel but fall back to cp.async, direct global loads, or distributed shared memory (DSM) for others" — [When and Why to Use TMA, IISWC 2026](https://doi.org/10.1109/iiswc71020.2026.00039).
- The same study characterizes transfer-size crossovers and multicast scaling, and derives rules of thumb for when TMA pays off; the qualitative rules carry from Hopper to Blackwell (SM100/B200), with absolute crossovers shifting — [IISWC 2026](https://doi.org/10.1109/iiswc71020.2026.00039).

**Blackwell/GB203 microbenchmarks (preprint + peer-reviewed versions)**

- Blackwell GB203 (RTX 5080) has **256 KB register file/SM**, **128 KB unified L1**, **65 MB L2**, versus GH100's 256 KB register file/SM, 256 KB unified L1/shared, 50 MB L2 — [Jarmusch et al., arXiv 2507.10789](https://arxiv.org/abs/2507.10789).
- The Blackwell microbenchmark uses a **pointer-chase** with random serialized accesses: L1 hit latency is **30–40 cycles** on both GH100 and GB203 — [arXiv 2507.10789](https://arxiv.org/abs/2507.10789).
- Shared-memory latency is "highly sensitive to warp count and access stride, particularly on GB203 where bank conflicts scale more aggressively"; L1 is less stride-sensitive but still affected by access skew — [arXiv 2507.10789](https://arxiv.org/abs/2507.10789).
- The peer-reviewed Blackwell microbenchmark (B200) focuses on 5th-gen tensor cores, TMEM, decompression, dual-die design, and energy efficiency (1.85× ResNet-50, 1.55× GPT-1.3B, 32% better energy efficiency than H200) — [IPDPS 2026](https://doi.org/10.1109/ipdps65963.2026.00087). It does not evaluate cryptographic table lookups.
- The Hopper microbenchmark paper covers memory hierarchy, DPX, DSMEM, and TMA; TMA's async model gives 1.5× in matrix multiplication, and DSMEM is characterized for inter-SM communication — [IPDPS 2024](https://doi.org/10.1109/ipdps57955.2024.00064); extended version [ACM TOCS 2026](https://doi.org/10.1145/3856813).

**Generic evidence on irregular/dependent memory access**

- The **MDM (GPU Memory Divergence Model)** explicitly models memory divergence for irregular GPU workloads and is a peer-reviewed MICRO 2020 paper — [MDM, MICRO 2020](https://doi.org/10.1109/micro50266.2020.00085).
- **Spatter** is a benchmark/tool for evaluating gather/scatter performance on GPUs and is the standard way to characterize irregular access patterns — [Spatter, arXiv 2018](https://doi.org/10.48550/arxiv.1811.03743).
- "Microarchitectural performance characterization of irregular GPU kernels" (IISWC 2014) documents the latency-hiding limits of irregular kernels — [IISWC 2014](https://doi.org/10.1109/iiswc.2014.6983052).
- "Exposing Memory Access Patterns to Improve Instruction and Memory Efficiency in GPUs" (TACO 2018) discusses exposing access patterns for memory-efficiency optimization — [TACO 2018](https://doi.org/10.1145/3280851).

**Warp shuffle and independent thread scheduling**

- Warp shuffle is a CUDA warp-level primitive for exchanging data between threads without shared memory; it has been used to replace shared-memory communication in irregular/string workloads — [NVIDIA CUDA Programming Guide](https://docs.nvidia.com/cuda/cuda-c-programming-guide/); [PLoS ONE 2017 warp-shuffle string matching](https://doi.org/10.1371/journal.pone.0186251).
- Independent Thread Scheduling (ITS), introduced with Volta, gives each thread its own program counter and call stack and enables fine-grained divergence; a 2018 paper explicitly leverages ITS for a divergent Jaccard-weights kernel — [NVIDIA Volta whitepaper](https://images.nvidia.com/content/volta-architecture/pdf/volta-architecture-whitepaper.pdf); [SBAC-PAD 2018](https://doi.org/10.1109/cahpc.2018.8645946).

### Inferences (RC4-specific; not directly measured in the cited work)

- **RC4's inner loop is a dependency chain, not a throughput stream.** Each output byte performs `S[i]`, `S[j]`, a swap, and `S[(S[i]+S[j]) mod 256]`; the next iteration depends on the updated `S` and `j`. Per-thread ILP is therefore about 1, so latency hiding must come from many warps, not from instruction-level parallelism. The algorithm is described in the standard RC4 survey — [A Survey on RC4 Stream Cipher, 2015](https://doi.org/10.5815/ijcnis.2015.07.05).
- **A 256-byte S-box is 64 32-bit registers, but GPUs cannot dynamically index registers.** A private `uint8_t S[256]` indexed by data-dependent `i`/`j` is generally lowered to **local memory** (L1/L2-backed), not held in registers, unless the compiler can fully unroll and predicate every access. This is the central implementation obstacle and is not addressed by the RC4-GPU papers found. The CUDA guide documents local memory and dynamic indexing behavior — [NVIDIA CUDA Programming Guide](https://docs.nvidia.com/cuda/cuda-c-programming-guide/).
- **Occupancy math (inference).** If the S-box is a per-thread local array, the working set is 256 B/thread. A 256-thread block needs 64 KB; H100's 228 KB/SM allows 3 such blocks (768 threads/SM, ≈37.5% of 2048). If the S-box is instead kept in shared memory, the same 64 KB/block limit applies. If a compiler could keep 64 S-box registers plus ~20 overhead registers, 65,536 registers/SM ÷ ~84 ≈ 780 threads/SM (≈38%). All three naive mappings land at roughly 38% occupancy. This is a derived estimate, not a measurement.
- **Warp-distributed S-box is the most promising unexplored mapping (inference).** A 256-byte table is 64 32-bit words; distributing it across a warp costs only **2 registers/lane**. A lookup becomes: compute owner lane (`index >> 3`), shuffle the relevant word, select the byte. This preserves full occupancy and avoids shared-memory bank conflicts, but adds shuffle instructions to an already serial per-byte chain. Whether it beats shared memory is an open measurement question. No RC4 paper using this mapping was found.
- **TMA can overlap bulk plaintext/ciphertext movement, but cannot service the S-box.** TMA is descriptor-based and regular; RC4's lookups are 1-byte random accesses. The 2026 TMA study's finding that experts fall back to direct loads/DSM for irregular operands is consistent with this — [IISWC 2026](https://doi.org/10.1109/iiswc71020.2026.00039).
- **DSMEM can amortize KSA, not PRGA.** If many streams share a key (e.g., many packets under one WPA-TKIP key, or many TLS records under one connection key), a cluster could compute the KSA once and broadcast the initial S-box to blocks via DSMEM, which NVIDIA says is ~7× faster than global for block-to-block exchange. But once PRGA starts, each stream's S-box diverges, so DSMEM cannot share the evolving state — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/).
- **L2 persistence is a plausible but unproven lever.** If S-boxes spill to local memory, the aggregate working set is `threads × 256 B`. H100's 50 MB L2 holds 204,800 thread states, i.e. 1,551 threads/SM across 132 SMs—below the 2,048-thread maximum. At full occupancy the working set (≈69 MB) exceeds L2; at ~75% occupancy it fits. Whether the L2 residency controls actually help a random-access local-memory array has not been measured. This is a derived capacity argument, not a cited result.
- **ITS is unlikely to help RC4's hot loop much.** RC4's control flow is uniform; the data-dependent part is addresses, not branches. ITS matters for divergent kernels, not for a branch-free byte loop. This is an inference from the ITS description — [NVIDIA Volta whitepaper](https://images.nvidia.com/content/volta-architecture/pdf/volta-architecture-whitepaper.pdf).
- **The register file has not grown per SM.** H100 and GB203 both report 256 KB/SM, and the per-thread maximum remains 255 registers. The relevant generational changes are larger shared-memory/L1 carveouts and larger L2, not a larger register file — [NVIDIA Hopper](https://developer.nvidia.com/blog/nvidia-hopper-architecture-in-depth/); [arXiv 2507.10789](https://arxiv.org/abs/2507.10789).

### Gaps
- No measured bank-conflict rate, shared-memory latency, or local-memory spill rate for an RC4 S-box on Ampere, Hopper, or Blackwell.
- No evaluation of TMA, cluster multicast, DSMEM, or L2 persistence for RC4; the TMA and DSMEM evidence is from other workloads.
- No published warp-shuffle or register-distributed S-box RC4 kernel, and no comparison of shuffle cost vs shared-memory bank conflicts.
- No analytical model that predicts RC4 GPU throughput from occupancy, state placement, and bank-conflict probability.
- Generic pointer-chasing and gather/scatter guidance exists (MDM, Spatter), but no cipher-specific guidance or microbenchmark.

---

## 3. GPU performance baselines for comparable ciphers

### Takeaway
Modern AES-CTR and ChaCha20 on data-center GPUs run at roughly **180–210 GB/s** (≈1.5–1.7 Tb/s); Salsa20 reached **43.4 GB/s** on 2013 hardware; ORSCA self-reports **625 GB/s** on A100. RC4 has **no comparable GPU number**: the only GPU figures are a 2009 relative speedup and a 2016 key-search time, while RC4 ASICs reach only **~4 GB/s**. Any claim that RC4 is "fast on GPUs" is therefore unsupported by the current literature.

### Baseline table (reported numbers, not normalized unless noted)

| Cipher / mode | Work (type) | GPU / platform | Reported throughput | Notes |
|---|---|---|---|---|
| AES-128 CTR, bitsliced | [Hajihassani et al., TPDS 2019](https://doi.org/10.1109/tpds.2019.2911278) **[PR]** | Tesla V100 | **1.47 Tb/s ≈ 183.8 GB/s** | 6 CUDA GPUs tested; 32 blocks per parallel unit |
| AES-128 | [Tezcan, IEEE Access 2021](https://doi.org/10.1109/access.2021.3077551) **[PR]** | RTX 2070 Super | **878.6 Gbps ≈ 109.8 GB/s**, **4.1 Gbps/W** | Bank-conflict-free shared-memory optimization; 2.56× prior best; 60 Gbps AES-256 on MX250 |
| AES-CTR / ECB | [TCAS-II 2022](https://doi.org/10.1109/tcsii.2022.3164089) **[PR]** | V100 / T4 / RTX 3080 | **11,428 / 3,969 / 9,998 ×10^6 enc/s** (≈183 / 63.5 / 160 GB/s if 16 B/block) | 9% CTR / 7% ECB over prior bitsliced SOTA; no round keys embedded |
| AES-CTR / ECB, bitsliced | [IEEE ESL 2024](https://doi.org/10.1109/les.2024.3409725) **[PR]** | RTX 3080; Jetson Orin Nano | 2.6% ECB / 9% CTR faster than table-based SOTA; **60 Gb/s ≈ 7.5 GB/s on Orin** | New speed record; embedded GPU result |
| ChaCha20 | [ISPA 2021](https://doi.org/10.1109/ispa-bdcloud-socialcom-sustaincom52081.2021.00161) **[PR]** | Single GPU (model not stated in abstract) | **211.41 GB/s peak** | Hybrid CPU/GPU scheme; this is the single-GPU peak. Authors claim better than any prior ChaCha20 or AES GPU implementation; first detailed GPU optimization |
| Salsa20/12 | [Khalid et al., AFRICACRYPT 2013](https://doi.org/10.1007/978-3-642-38553-7_11) **[PR]** | GeForce GTX 590 | **43.44 GB/s without transfers; 2.7 GB/s with transfers** | Autotuned; explicitly reports both numbers, a fair-baseline example |
| ORSCA (one-round dynamic stream cipher; RC4 KSA used for S-boxes) | [J. Supercomputing 2022](https://link.springer.com/article/10.1007/s11227-022-04335-4) **[PR]** | Tesla A100 | **>5 Tb/s ≈ 625 GB/s** (self-reported) | Not RC4 PRGA; dynamic tables generated on CPU |
| RC4 (ASIC, 2 bytes/clock) | [IEEE Trans. Computers 2012](https://doi.org/10.1109/tc.2012.19) **[PR]** | 65 nm ASIC, 1.92 GHz | **30.72 Gbps ≈ 3.84 GB/s** | Fastest known architecture at the time |
| RC4 (ASIC, 4 bytes/clock) | [IJCTA 2023](https://doi.org/10.1002/cta.3769) **[PR]** | SMIC 14 nm, 1 GHz | **32 Gbps = 4 GB/s** | KSA in 64 cycles; 74-cycle latency; DPA countermeasure |
| RC4 + MD5 | [ASID 2009](https://doi.org/10.1109/icasid.2009.5276924) **[PR]** | GeForce 9800GTX | **3–5× over CPU** (no absolute) | Ancient GPU; not a modern baseline |
| RC4 key search | [IGSC 2016](https://doi.org/10.1109/igcc.2016.7892594) **[PR]** | GPU (model not in abstract) | **2^40 keys in 12.8 h** | Brute force, not bulk encryption |
| Trivium | [Cube attack, AFRICACRYPT 2017](https://doi.org/10.1007/978-3-319-61204-1_10) **[PR]**; [Kite attack, J. Crypto Eng. 2019](https://doi.org/10.1007/s13389-019-00217-3) **[PR]** | GPU | No bulk-encryption GB/s found | GPU work is cryptanalysis (cube/maxterm search), not encryption |
| SNOW 3G | [Cube attack / Kite attack](https://doi.org/10.1007/s13389-019-00217-3) **[PR]** | GPU | No bulk-encryption GB/s found | Same: cryptanalysis, not throughput |

### Cited Findings

- AES-128 CTR bitsliced reaches **1.47 Tb/s** on V100 and was evaluated on six CUDA GPUs; this is a peer-reviewed TPDS result — [TPDS 2019](https://doi.org/10.1109/tpds.2019.2911278).
- Tezcan's AES optimization removes shared-memory bank conflicts and reports **878.6 Gbps** and **4.1 Gbps/W** on an RTX 2070 Super, more than **2.56×** the best prior GPU result, and also beats AES-NI CPUs and legacy FPGA clusters — [IEEE Access 2021](https://doi.org/10.1109/access.2021.3077551). This is one of the few GPU crypto papers with an explicit **energy** metric.
- The 2022 AES brief reports **9% (CTR) / 7% (ECB)** over the prior bitsliced SOTA and gives absolute encryptions/s on V100, T4, and RTX 3080, plus FrodoKEM key-exchange rates — [TCAS-II 2022](https://doi.org/10.1109/tcsii.2022.3164089).
- The 2024 AES brief sets a new speed record, **2.6% (ECB) / 9% (CTR)** over the state-of-the-art table-based implementation on RTX 3080, and reports **60 Gb/s** on Jetson Orin Nano — [IEEE ESL 2024](https://doi.org/10.1109/les.2024.3409725).
- A hybrid CPU/GPU ChaCha20 scheme reaches **211.41 GB/s** peak on a single GPU; the authors state it is "better than any previous implementation of ChaCha20 and AES algorithms on GPU" at the time — [ISPA 2021](https://doi.org/10.1109/ispa-bdcloud-socialcom-sustaincom52081.2021.00161).
- Salsa20/12 reaches **43.44 GB/s without memory transfers** and **2.7 GB/s with transfers** on a GTX 590; the paper explicitly separates kernel throughput from end-to-end throughput — [AFRICACRYPT 2013](https://doi.org/10.1007/978-3-642-38553-7_11).
- ORSCA reports **>5 Tb/s** on A100 and compares against AES, Speck, Simon, and ESSENCE in CTR mode across five GPUs — [J. Supercomputing 2022](https://link.springer.com/article/10.1007/s11227-022-04335-4). Treat the number as self-reported and not independently replicated.
- RC4 ASIC implementations reach **30.72 Gbps** (2012, 65 nm) and **32 Gbps** (2023, 14 nm); the 2023 paper explicitly identifies "the swapping operation of S-box" as the throughput limiter — [IEEE TC 2012](https://doi.org/10.1109/tc.2012.19); [IJCTA 2023](https://doi.org/10.1002/cta.3769).
- RC4-AccSuite (2016) is an ASIP/ASIC accelerator for RC4 and eight variants, including Spritz; it reports area savings up to 41% and uses state replication for throughput — [IEEE TVLSI 2016](https://doi.org/10.1109/tvlsi.2016.2606554). No GPU port.
- A 2016 arXiv design claims up to **8 bytes/clock** RC4 across seven FPGA designs — [arXiv 1609.01389](https://doi.org/10.48550/arxiv.1609.01389) **[PP]**. This is an FPGA claim, not a GPU result.
- Trivium and SNOW 3G GPU work is cryptanalytic (cube/Kite attacks), not bulk encryption; no GB/s baseline was found — [AFRICACRYPT 2017](https://doi.org/10.1007/978-3-319-61204-1_10); [J. Cryptographic Engineering 2019](https://doi.org/10.1007/s13389-019-00217-3).
- HC-128/HC-256 and QUAD have GPU implementations from the same 2013 era, but they are not modern baselines — [HC series, ICISC 2012](https://doi.org/10.1007/978-3-642-37682-5_21); [QUAD, ComSIS 2013](https://doi.org/10.2298/csis121102040t).

### Inferences
- **RC4 is not in the same performance class as ARX or bitsliced ciphers on GPUs.** AES-CTR/ChaCha20 are 180–210 GB/s; RC4 ASICs are ~4 GB/s, and the 2009 GPU result is only a 3–5× CPU speedup. The gap is roughly one to two orders of magnitude, though no modern GPU RC4 measurement exists to make the comparison exact.
- **The fair comparison for RC4 is not bitsliced AES.** Bitsliced AES eliminates table lookups; RC4 cannot, because its S-box access is data-dependent. Fairer comparisons are table-based AES, ChaCha20/Salsa20 per byte, or RC4 ASIC/FPGA implementations.
- **ORSCA's 625 GB/s is an existence proof of what avoiding per-byte table lookup buys.** It uses RC4's KSA only for table setup and then runs a one-round SplitMix64+substitution kernel; that is not an RC4 performance result.
- **Reported throughput is often not comparable.** Salsa20's 43.44 vs 2.7 GB/s shows the effect of including PCIe transfers; AES papers mix encryptions/s and Gb/s; some report kernel-only, some end-to-end. A related-work table must normalize units and state the measurement boundary.

### Gaps
- No head-to-head RC4 vs ChaCha20 vs AES-CTR measurement on the same GPU, same data size, same transfer mode, and same metric.
- No Trivium/SNOW 3G bulk-encryption GPU throughput baseline; only cryptanalysis kernels.
- No energy-per-byte or Gbps/W figure for RC4 on any GPU; AES has 4.1 Gbps/W, RC4 has nothing comparable.
- No standard GPU stream-cipher benchmark suite; SUPERCOP/eBACS is CPU-oriented — [eBACS](https://bench.cr.yp.to/).

---

## 4. Gaps in the RC4-on-GPU literature

### Takeaway
The gaps are systemic, not incremental: there is no modern-GPU evaluation, no reproducible artifact, no energy measurement, no RC4-specific analytical model, no standard benchmark, no bit-sliced/warp-collaborative mapping, and no negative result or replication. This is an unusually clean opening for a characterization-and-open-artifact contribution rather than a "faster RC4" paper.

### Cited Findings

| Gap | Current evidence | What is missing |
|---|---|---|
| **No modern-GPU evaluation** | Newest peer-reviewed RC4 PRGA-on-GPU work is GB-RC4 (2016); ORSCA (2022) uses only the KSA and runs on A100 — [GB-RC4](https://doi.org/10.1109/igcc.2016.7892594); [ORSCA](https://link.springer.com/article/10.1007/s11227-022-04335-4) | No Ampere/Ada/Hopper/Blackwell RC4 PRGA measurements |
| **No reproducibility** | No artifact/Docker/repo for GB-RC4; GitHub RC4 GPU repos are small and benchmark-free — [morningForever/rc4_crack_cuda](https://github.com/morningForever/rc4_crack_cuda); [nlog2n/gpuCrypto](https://github.com/nlog2n/gpuCrypto) | Open kernel, build script, input vectors, timing harness, GPU/clock disclosure |
| **No energy measurements** | AES has 4.1 Gbps/W — [Tezcan 2021](https://doi.org/10.1109/access.2021.3077551); Blackwell microbenchmarks include power/energy methodology — [arXiv 2507.10789](https://arxiv.org/abs/2507.10789) | No RC4 Gbps/W, joules/byte, or energy-vs-occupancy curve |
| **No analytical model** | Generic GPU memory-divergence model MDM — [MICRO 2020](https://doi.org/10.1109/micro50266.2020.00085); AES CPU–GPU workflow model — [Applied Sciences 2025](https://doi.org/10.3390/app15073863) | No model predicting RC4 throughput from occupancy, S-box placement, bank conflicts, and stream count |
| **No bit-sliced/warp-collaborative RC4** | No paper found; classical bitslicing is a poor fit because RC4's S-box lookup is data-dependent — [RC4 survey](https://doi.org/10.5815/ijcnis.2015.07.05) | Warp-distributed S-box, register-resident table, shuffle-based lookup, and a fair comparison against shared memory |
| **No standard GPU stream-cipher benchmark** | Papers use custom harnesses; Salsa20 reports 43.44 vs 2.7 GB/s depending on transfers — [AFRICACRYPT 2013](https://doi.org/10.1007/978-3-642-38553-7_11); eBACS is CPU-oriented — [eBACS](https://bench.cr.yp.to/) | A GPU benchmark suite with fixed data sizes, transfer modes, metrics, and energy |
| **No negative results or replications** | GB-RC4's citing works contain no replication — [citing works](https://api.openalex.org/works?filter=cites:W2604641861) | A paper reporting where RC4-on-GPU loses and why |
| **No side-channel study of RC4 on GPUs** | Table-based AES on GPUs has been studied for bank-conflict/cache timing — [Scatter-and-Gather Revisited, 2019](https://doi.org/10.1145/3300053.3319415) | Whether RC4's S-box access leaks through GPU shared-memory bank conflicts or L1/L2 timing |
| **No latency/QoS data** | All GPU crypto work reports aggregate throughput; none reports per-stream latency for TLS/WPA-TKIP-style batching | Per-packet latency, batching factor, and throughput-vs-latency curves for RC4 |

### Inferences
- **The strongest novelty is characterization, not raw speed.** A paper that measures RC4 on Hopper/Blackwell, explains the bottleneck (dependency chain vs bank conflicts vs local-memory spills), and releases an artifact fills a real hole. A paper that merely reports "faster RC4" without a modern baseline is easy to dismiss.
- **The bit-sliced gap is real but should be framed correctly.** RC4 is not naturally bitsliceable because the S-box is a data-dependent permutation; the interesting alternative is **state-representation engineering** (warp-distributed S-box, register packing, shared-memory layout/padding), not classical bitslicing. A related-work section should say this explicitly rather than claiming "no one bitsliced RC4" as a criticism.
- **Energy and analytical modeling are differentiators.** AES has a Gbps/W number and a recent CPU–GPU workflow model; RC4 has neither. Even a simple roofline/occupancy model calibrated on two GPU generations would be new.
- **A negative result on TMA is publishable.** If TMA cannot help the S-box chain (only the bulk I/O), that is a useful architecture-level finding, especially with the 2026 TMA characterization showing selective TMA use.
- **Side channels are an under-explored angle.** RC4 is table-based, and GPU table-based AES has known timing-channel concerns; a study of RC4's bank-conflict leakage would connect performance and security.

### Gaps
- No data on whether RC4 on modern GPUs is latency-bound, occupancy-bound, bank-conflict-bound, or local-memory-bandwidth-bound.
- No data on power/energy, no data on per-stream latency, no data on multi-stream scaling.
- No evidence on whether L2 persistence or DSMEM actually helps RC4 in practice.

---

## 5. Surveys, relevance, and how recent papers justify studying RC4

### Takeaway
RC4 is **no longer acceptable for new secure deployments** (TLS prohibits it; TLS 1.3 has no non-AEAD/legacy ciphers), but it remains a legitimate object of study for **legacy interoperability, forensics, WPA-TKIP security, cryptanalysis, education, and as a worst-case irregular-lookup benchmark**. No survey of stream ciphers on GPUs exists; the nearest GPU survey is block-cipher-only, and the newest stream-cipher survey omits RC4 entirely.

### Cited Findings

**Policy and deployment status**

- RFC 7465 (2015) requires TLS clients and servers to **never negotiate RC4** cipher suites, for all TLS versions — [RFC 7465](https://datatracker.ietf.org/doc/html/rfc7465).
- TLS 1.3 (RFC 9846, July 2026, obsoleting RFC 8446) prunes "all algorithms that are considered legacy"; the remaining symmetric algorithms are all **AEAD**, which excludes RC4 — [RFC 9846](https://datatracker.ietf.org/doc/rfc9846/).
- In 2016, ChaCha20 was selected by Google to replace "the now obsolete RC4" in Chrome and Android — [SACI 2016](https://doi.org/10.1109/saci.2016.7507408).
- Despite this, **44.81% of protected Wi-Fi networks still supported WPA-TKIP** in the 2019 measurement study, and practical side-channel key recovery took **1–4 minutes** — [AsiaCCS 2019](https://doi.org/10.1145/3321705.3329832).
- A longitudinal TLS study (319.3B connections, full IPv4 scans) finds clients/browsers adopt new algorithms quickly but are **slow to drop old ones**, and significant client software still offers unsafe ciphers — [IMC 2018](https://doi.org/10.1145/3278532.3278568).
- A 2021 IoT TLS study finds many consumer IoT devices use **old/insecure protocol versions and ciphersuites** and are poorly maintained — [IMC 2021](https://doi.org/10.1145/3487552.3487830).

**Cryptanalytic and design interest**

- The 2024 parity-pattern weak-key paper calls RC4 "the most extensively studied stream cipher of the past two decades" and frames its contribution as a new KSA weakness — [MDPI Cryptography 2024](https://doi.org/10.3390/cryptography8040054).
- A 2015 survey documents RC4 weaknesses and enhancements and concludes it "still offers a plethora of research issues" in state/keystream bias — [IJCNIS 2015](https://doi.org/10.5815/ijcnis.2015.07.05).
- 2018–2020 work continues to find RC4 key correlations and WPA-TKIP plaintext-recovery improvements — [FSE 2018](https://doi.org/10.1007/978-3-319-93638-3_10); [IEICE 2020](https://doi.org/10.1587/transfun.2020cip0006).
- 2025 papers still propose RC4 enhancements (RC4X) and RC4-based optical chaos encryption — [IJICT 2025](https://doi.org/10.31987/ijict.8.3.355); [Optics Express 2025](https://doi.org/10.1364/oe.545721). These are design/application papers, not evidence of modern security.

**Surveys**

- **No survey of stream ciphers on GPUs was found.** The closest is a 2025 "Survey of Symmetric Encryption Techniques Implemented over GPU Platforms", which is explicitly about **block ciphers** and does not cover RC4 — [J. Intelligent Informatics Networking and Cybersecurity 2025](https://doi.org/10.65445/3106-1192.1001).
- A 2026 survey of modern stream ciphers covers Salsa20, ChaCha20, HC-128, HC-256, Rabbit, Grain, Trivium, MICKEY 2.0, SNOW 3G, ZUC, and SOSEMANUK — **RC4 is absent** — [Journal Port Science Research 2026](https://doi.org/10.36371/port.2026.3.5).
- A 2024 exhaustive stream-cipher review covers hardware/software performance and eSTREAM ciphers but does not focus on GPUs — [IJRES 2024](https://doi.org/10.11591/ijres.v13.i2.pp360-371).
- The 2023 ACM Computing Surveys "Optimization Techniques for GPU Programming" covers 450 articles over 14 years but is general GPU optimization, not cryptographic acceleration — [ACM CSUR 2023](https://doi.org/10.1145/3570638).
- A 2018 "Survey of Techniques for Improving Security of GPUs" is about GPU security, not crypto throughput — [J. Hardware and Systems Security 2018](https://doi.org/10.1007/s41635-018-0039-0).

### Inferences
- **How to justify RC4 academically in 2026:** (1) legacy interoperability and forensics (Office 97-2003, PDF, WEP/WPA-TKIP, PPTP, older TLS stacks); (2) cryptanalytic testbed (new biases/weak keys still appear); (3) education (simplest stream cipher); (4) worst-case benchmark for irregular, table-lookup-bound GPU kernels. Do **not** justify it as a cipher for new secure communications.
- **The WPA-TKIP 44.81% figure is the strongest deployment justification.** It is concrete, peer-reviewed, and recent enough (2019) to support "legacy still matters," even though it is not a 2024–2026 measurement.
- **TLS is the weakest justification.** RC4 was prohibited in 2015 and excluded from TLS 1.3; a related-work section should mention TLS only as a historical/remnant motivation, not as a current use case.
- **The survey gap is itself a contribution opportunity.** A related-work section can state: "To our knowledge, no survey covers stream-cipher implementation on GPUs; the 2025 GPU symmetric survey is block-cipher-only, and the 2026 stream-cipher survey omits RC4." That is a defensible, well-sourced claim from this search.

### Positioning implications (candidate claims; verify against final literature search)

- **First modern-GPU RC4 characterization:** RC4 PRGA throughput/latency/occupancy on Ampere/Ada/Hopper/Blackwell, with a reproducible harness.
- **First open artifact + benchmark:** kernel, build scripts, input vectors, timing/energy methodology, and a fair comparison to AES-CTR, ChaCha20, and Salsa20 on the same GPU.
- **First energy data for RC4 on GPUs:** Gbps/W and joules/byte, comparable to Tezcan's 4.1 Gbps/W AES result.
- **First analytical model:** throughput as a function of stream count, S-box placement (local/shared/warp-distributed), bank conflicts, and occupancy; validated on at least two GPU generations.
- **First architecture study of TMA/cluster/DSMEM/L2 persistence for RC4:** including a negative result that TMA cannot help the dependent S-box chain, and a positive/negative result for DSMEM-based KSA broadcast.
- **First warp-collaborative S-box mapping:** 2 registers/lane, shuffle-based lookup, compared against shared-memory and local-memory baselines.

### Gaps
- No 2024–2026 quantitative estimate of RC4's installed base outside WPA-TKIP; TLS scans generally do not break out RC4 anymore.
- No survey specifically on GPU stream-cipher implementation; the 2025 GPU survey is block-cipher-only.
- No peer-reviewed study of RC4 side-channel leakage on GPUs (bank conflicts, L1/L2 timing), despite known table-based AES GPU timing channels.
- No evidence on whether WPA-TKIP/RC4 batching on GPUs can meet per-packet latency requirements; all GPU crypto work reports aggregate throughput.

---

## Appendix: Search strings and source-quality notes

- OpenAlex title/abstract: `RC4 GPU`, `RC4 CUDA`, `RC4 parallel`, `RC4 graphics processing unit`; fulltext: `RC4 GPU`, `RC4 OpenCL`, `RC4 CUDA`; type filter `dissertation` + `RC4`.
- arXiv API: `all:"RC4" AND all:"GPU"` (0 results); related queries for stream-cipher GPU work.
- GitHub API: `rc4 cuda`, `rc4 gpu`, `rc4 parallel cipher`, `gpu stream cipher`.
- Publisher pages: Springer (ORSCA, Salsa20, Stream ciphers), IEEE DOIs via OpenAlex metadata, MDPI, IETF datatracker, NVIDIA Hopper blog and CUDA guide.
- **Citation check:** all 41 DOIs cited in this file were resolved through OpenAlex on 2026-12-09 and matched the cited title, year, and venue; RFC 9846 was confirmed via the RFC Editor JSON record. Quoted phrases were checked against the indexed abstracts.
- **Peer-reviewed** items are marked [PR]; **preprints** [PP]; **vendor** [V]; **grey** [G]. ORSCA and the 2026 stream-cipher survey are peer-reviewed but their performance/quality claims are self-reported and not independently replicated; treat with appropriate caution.
- **Known coverage limitation:** Google Scholar and Semantic Scholar were unavailable (bot challenge / HTTP 429). OpenAlex indexes many but not all local journals and theses, especially non-English ones. A final related-work pass should re-run Google Scholar/Semantic Scholar citation searches on GB-RC4 (2016) and the 2009 MD5-RC4 paper to catch any 2024–2026 follow-ups not indexed here.
