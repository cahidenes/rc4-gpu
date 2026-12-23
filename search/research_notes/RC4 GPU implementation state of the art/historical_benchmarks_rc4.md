# RC4 on GPUs — Historical Lineage and Quantitative Benchmark Record (c. 2005–2026)

Scope note: this file covers **implementation performance** (throughput, efficiency, normalization), not attack mathematics. Coprocessor FPGA/ASIC and optimized CPU results are included as comparators. "Peer-reviewed" vs "grey/vendor" is labeled throughout.

Two distinct workloads recur and must never be conflated:

- **(A) Key search / brute force**: each candidate key pays a full KSA (256 dependent S-box steps) plus a short verification (a few PRGA bytes, or a MAC/handshake check). Reported in **keys/s**.
- **(B) Bulk encryption**: one KSA amortized over a long stream; reported in **MB/s or Gbps** of PRGA keystream.

Most "RC4 is 40× faster on GPU" claims are workload (A); most "RC4 reaches 30 Gbps" claims are workload (B). A single table mixing them is meaningless.

---

## 1. What are the earliest GPU RC4 implementations and their reported speeds?

### Takeaway
The earliest GPU RC4 work is pre-CUDA (fixed-function/SIMD GPU brute force in 1999) and then the 2007–2011 WPA/WEP cracking tool wave (pyrit, aircrack-ng CUDA), followed by the first peer-reviewed CUDA implementation papers in 2009–2016. The first widely cited *absolute* GPU RC4 key-search figure is from DROWN (2016): **515 M key-tests/s** on a single high-end Maxwell GPU.

### Cited Findings
- **1999 — PixelFlow (pre-CUDA graphics machine)**: a custom GPU architecture was used for brute-force cryptanalysis of **DES and RC4**, described as one of the earliest GPU cryptanalysis demonstrations — [Boeing, *Survey and future trends of efficient cryptographic function implementations on GPGPUs*, 6th Australian Digital Forensics Conf., 2008](https://ro.ecu.edu.au/cgi/viewcontent.cgi?article=1042&context=adf) *(peer-reviewed conference survey)*.
- **1996 — historical CPU baseline**: Ian Goldberg's student team broke 40-bit export RC4 (Netscape SSL challenge) in **8 days** on a workstation, which frames why GPU/FPGA acceleration mattered — [HPCwire, 1996](https://hpcwire.com/1996/01/12/student-using-ice-graphics-machine-breaks-export-ssl-in-8-days) *(grey/trade press)*.
- **2007–2011 — pyrit**: Lukas Lueg's pyrit is a WPA/WPA2-PSK cracker using **CUDA, ATI-Stream and OpenCL**, described as "by far the most powerful attack" of its era — [Kali Tools pyrit page](https://tools.kali.org/wireless-attacks/pyrit) *(vendor/tool doc, grey)*. **Caveat: pyrit reports PMK/s, i.e. PBKDF2-HMAC-SHA1 (4096 iterations) throughput, not RC4 throughput.** Measured examples: a Quadro NVS 140M did **515.6 PMK/s** (CUDA) vs 393.8 PMK/s (CPU SSE2) — [blog benchmark, 2012](https://chimera40.wordpress.com/2012/02/01/cracking-wpa-using-pyrit-and-or-aircrack-ng) *(grey)*; a Tesla-class node reached **~45,000–50,000 PMK/s** — [Tom's Hardware, *Wi-Fi Security: Cracking WPA With CPUs, GPUs, And The Cloud*](https://tomshardware.com/reviews/wireless-security-hack,2981-9.html) *(grey/trade press)*. These numbers belong to WPA-PBKDF2, **not** to an RC4 benchmark.
- **WEP-specific GPU tools (grey, anecdotal)**: aircrack-ng's CUDA/OpenCL path is reported by users at roughly **30,000 keys/s on an NVIDIA Quadro vs 5,000 keys/s on a Xeon** — [Security StackExchange answer](https://security.stackexchange.com/questions/161158/does-aircrack-ng-use-gpu-cuda-capabilities) *(forum anecdote, unverified)*. Independent WEP CPU rates of **20,000–30,000 keys/s** are reported on the hashcat forum — [hashcat forum](https://hashcat.net/forum/thread-2356.html) *(grey)*. These are the only WEP-specific RC4 rates found, and they are ~4 orders of magnitude below the DROWN GPU key-search rate, consistent with a naive per-key implementation.
- **2009 — first peer-reviewed CUDA MD5+RC4 paper**: Li, Wu, Chen, Li, Guo, *Efficient implementation for MD5-RC4 encryption using GPU with CUDA*, ICASID 2009, used an **NVIDIA GeForce 9800 GTX** and reported **~3×–5× speedup over the CPU implementation** for MD5-RC4 encryption — [IEEE Xplore 5276924](https://ieeexplore.ieee.org/document/5276924), [DOI](https://doi.org/10.1109/icasid.2009.5276924), corroborated in [ACM DL citation](https://dl.acm.org/doi/10.1145/2908446.2908491) *(peer-reviewed)*. Absolute MB/s not stated in the accessible abstract.
- **2016 — GB-RC4**: Xue et al., *GB-RC4: Effective brute force attacks on RC4 algorithm using GPU*, IEEE IGSC 2016 — a CUDA parallel algorithm for **40-bit RC4 brute force**, using **constant memory** for keys and **shared memory** with bank-conflict avoidance; reports **up to 39.3× runtime speedup** for full 40-bit key-space search vs a CPU baseline — [IEEE Xplore 7892594](https://ieeexplore.ieee.org/document/7892594), [DOI 10.1109/IGCC.2016.7892594](https://doi.org/10.1109/igcc.2016.7892594) *(peer-reviewed)*. (Note the venue acronym inconsistency: Xplore lists IGSC, the DOI string says IGCC.)
- **2016 — DROWN**: Aviram et al., *DROWN: Breaking TLS using SSLv2*, USENIX Security 2016 — built a highly optimized GPU brute-forcer for the **40-bit export symmetric key** (RC4/RC2 export suites). Naïve CUDA version: **26 MH/s** (million key-tests/s); optimized: **515 MH/s**, a **19.8×** speedup. Used 40 GPUs (32× GTX 980, 8× R9 290X). Optimizations: generate key candidates **on the GPU** (remove PCIe bottleneck) and put candidate keys + the RC2 permutation table in **constant memory** — [paper PDF](https://www.usenix.org/system/files/conference/usenixsecurity16/sec16_paper_aviram.pdf), [full-text transcription](https://doczz.net/doc/8635464/drown--breaking-tls-using-sslv2) *(peer-reviewed, top-tier)*.
- **Hashcat (2016–present)** is the direct descendant: DROWN co-author Jens Steube is the hashcat author, and hashcat's **mode 7500 / 13100 / 18200 (Kerberos 5 etype 23, RC4-HMAC-MD5)** are the practical, continuously benchmarked RC4-based key-search kernels — [hashcat benchmark thread](https://hashcat.net/forum/thread-11277.html) *(vendor/tool doc, grey but widely reproduced)*.

### Inferences
- The lineage is: fixed-function GPU proof-of-concept (1999) → WPA/WEP cracking tools (2007–2011, but PBKDF2-bound, not RC4-bound) → first CUDA RC4 encryption paper (2009) → first serious CUDA RC4 **key-search** results (GB-RC4 2016, DROWN 2016).
- **The "GPU RC4" literature before ~2015 is thin and mostly grey.** The strongest early quantitative anchor is DROWN, not the tool ecosystem.

### Gaps
- No accessible absolute throughput (keys/s or MB/s) from GB-RC4's abstract; the 39.3× is a *relative* figure. Full text is paywalled.
- No peer-reviewed GPU RC4 paper from 2005–2008 was found; that window is dominated by AES/DES GPU work.
- No measured WEP-specific GPU RC4 rate from a primary source; only forum anecdotes (see the WEP bullet above).

---

## 2. Key published papers with numbers (authors, venue, hardware, method, throughput, what was measured)

### Takeaway
There are only a handful of peer-reviewed RC4 implementation papers with usable absolute numbers. The GPU literature clusters at **key search** (GB-RC4, DROWN), while the FPGA/ASIC literature clusters at **bulk keystream** (Gbps). Very few papers report both, and almost none report energy.

### Master comparison table (workload-separated)

| Year | Work (venue) | Hardware | Method | Reported rate | Workload / what was measured | Source quality |
|---|---|---|---|---|---|---|
| 2003 | Matthews, RC4 hardware design | ASIC | 3-stage, 1 byte / 3 clocks (paper text elsewhere calls it "3 bytes in 1 clock" — ambiguous) | ~1 byte/3 clk | PRGA (+KSA), bulk | peer-reviewed (cited in [Paul et al. 2016](https://ar5iv.labs.arxiv.org/html/1609.01389)) |
| 2004 | Kitsos et al., FPGA RC4 | FPGA | 3 RAMs for S[i], S[j], S[t]; 1 byte / 3 clocks (same ambiguity) | ~1 byte/3 clk | PRGA, bulk | peer-reviewed (cited in [Paul et al. 2016](https://ar5iv.labs.arxiv.org/html/1609.01389)) |
| 2008 | Kwok & Lam, *Effective Uses of FPGAs for Brute-Force Attack on RC4 Ciphers*, IEEE TVLSI | Xilinx **XC2VP20-5**, 47 MHz | Many parallel key-search units in on-chip RAM/BRAM | **1.07×10⁷ keys/s** | 40-bit key search (KSA + verify); full 2⁴⁰ in **~28.5 h** | peer-reviewed |
| 2009 | Mencer et al., *Cube: A 512-FPGA cluster*, SPL | **512 FPGAs** (Cube) | RC4 key-search engine, one engine per FPGA | **6.024×10⁹ keys/s** | 40-bit key search; full 2⁴⁰ in **~3 min** | peer-reviewed |
| 2009 | Li et al., MD5-RC4 on CUDA, ICASID | GeForce **9800 GTX** | Thread-parallel MD5+RC4 over data objects | **3–5× vs CPU** (absolute not public) | Bulk MD5-RC4 encryption | peer-reviewed |
| 2013 | Sengupta et al., *High-Performance Hardware Implementation for RC4 Stream Cipher*, IEEE Trans. Computers | ASIC 130/90/65 nm | Loop unrolling + 2-byte/clock pipeline | **10 / 21.92 / 30.72 Gbps** at **625 MHz / 1.37 GHz / 1.92 GHz** | PRGA keystream, bulk | peer-reviewed |
| 2014 | Handa & Kapoor, *PARC4*, ICROIT | Multi-core CPU | Parallel RC4 over large data + Amdahl analysis | **1.3× on 2 cores, 1.8× on 8 cores** (for 50% parallel fraction) | Bulk encryption | peer-reviewed |
| 2016 | Xue et al., *GB-RC4*, IEEE IGSC | CUDA GPU (model not in abstract) | Constant memory keys, shared-memory S-box, bank-conflict removal | **39.3×** vs CPU; absolute keys/s not public | 40-bit full key-space search | peer-reviewed |
| 2016 | Aviram et al., *DROWN*, USENIX Security | 32× **GTX 980** + 8× **R9 290X** | On-GPU candidate generation, constant-memory S-box/permtab | **515 M key-tests/s** (naïve 26 M/s; 19.8×) | 40-bit export key test (MD5 key derivation + RC4/RC2 schedule + ServerVerify decrypt) | peer-reviewed, top-tier |
| 2009 | Stefan, FPGA stream-cipher hardware | FPGA | Direct + interleaved designs | **9.16 Gbps** (568 slices); **25.62 Gbps** interleaved (1163 slices) | Bulk (reported in stream-cipher survey context) | peer-reviewed (PDF) |
| 2016 | Paul et al., *Seven FPGA designs up to 8 byte/clock*, arXiv:1609.01389 | Xilinx **Virtex-5 LX110T**, 65 nm, 200/194 MHz | Multi-coprocessor, 2 bytes/clock/coprocessor, MUX-DEMUX swap, PKRS | **5.96 Gbps (D6, implemented)**, **11.57 Gbps (D7, simulated)** | PRGA keystream, bulk | preprint (peer-review status unclear) |
| 2023 | *A high-speed and low-latency hardware implementation of RC4* | FPGA/ASIC | 4 S-box swaps/clock; KSA in **64 cycles** | not extracted | Bulk + KSA latency | peer-reviewed (ResearchGate record) |

Additional quantitative anchors:
- **Kwok & Lam detail**: XC2VP20-5 has 9,280 slices, 4,640 TBufs, 88 BRAMs; at **47 MHz** the design achieves **1.07×10⁷ keys/s**, stated as the fastest single-FPGA RC4 key searcher at the time — [IEEE Xplore 4570477](https://ieeexplore.ieee.org/document/4570477), [DOI 10.1109/TVLSI.2008.2000670](https://doi.org/10.1109/tvlsi.2008.2000670).
- **Cube detail**: 512-FPGA cluster; full 40-bit search in ~3 min at **6.024 billion keys/s** — [IEEE Xplore 4914907](https://ieeexplore.ieee.org/document/4914907); the figure is repeated verbatim in a peer-reviewed TCHES survey — [TCHES A5/3 FPGA paper](https://tches.iacr.org/index.php/TCHES/article/download/12220/12027/14437).
- **CPU SIMD baseline (OpenSSL assembly, cycles/byte, lower is better)**: Pentium **10.2**, Pentium III **7.8**, Pentium 4 **7.5**, Opteron **6.1**, Core2 **5.3**, Westmere **5.1**, Sandy Bridge **5.0**, Atom **12.6**, Ivy Bridge **4.9**, Bulldozer **4.9** — [OpenSSL `rc4-586.pl` source comments](https://cgit.freebsd.org/src/plain/crypto/openssl/crypto/rc4/asm/rc4-586.pl) *(primary source: vendor implementation)*.
- **FPGA power/throughput (Virtex-5, 65 nm)**: design D3 (2 bytes/clock) = **1,432.88 mW** total at 194 MHz; D7 (8 bytes/clock) = **2,237.28 mW** at 194 MHz; D6 = **5.96 Gbps**, D7 = **11.57 Gbps** — [Paul et al. 2016, Tables 2–4](https://ar5iv.labs.arxiv.org/html/1609.01389).
- **ASIC vs FPGA framing**: the fastest 65 nm ASIC designs reach **14.8 Gbps (1 byte/clock @1.85 GHz)** and **30.72 Gbps (2 bytes/clock @1.92 GHz)**; the best Virtex-5 FPGA reaches **11.57 Gbps** at only **194 MHz**, i.e. ASIC uses ~9× the clock for ~2.5× the throughput — [Paul et al. 2016, §4.2](https://ar5iv.labs.arxiv.org/html/1609.01389). (There is a minor internal inconsistency in this paper: it elsewhere quotes 10/21.92/30.72 Gbps for 130/90/65 nm, matching [Sengupta et al. 2013](https://souravsengupta.com/publications/2013_ieeetc.pdf).)

### Hashcat practical figures (grey, but the de-facto reproducible benchmark)
Mode **7500** = Kerberos 5 AS-REQ pre-auth, etype 23 = **RC4-HMAC-MD5** (so per-candidate cost includes MD4 + HMAC-MD5 + RC4, i.e. an *upper bound* on pure-RC4 cost, not a pure RC4 kernel):

| GPU (generation) | Rate (MH/s) | Source |
|---|---|---|
| GTX 580 (Fermi) | **31.06** | [hashcat 6.2.6 OpenCL gist](https://gist.github.com/KiralyCraft/50877d899c7f5ae18a1a6d84687c0b50) |
| GTX 980 (Maxwell) | **160 (mode 7500) / 194 (mode 13100)** | [hashcat forum](https://hashcat.net/forum/thread-4410.html), [GTX 980 gist](https://gist.github.com/soxrok2212/52df2d6e45764591eeb614ed4fc25bc5) |
| GTX 980 Ti (Maxwell) | **178–185** | [8× GTX 980 Ti cudaHashcat benchmark](https://github.com/siseci/hashcat-benchmark-comparison/blob/master/8x%20GTX%20980%20Ti%20cudaHashcat%20Benchmark) |
| GTX 1080 Ti (Pascal) | **469.5** | [hashcat 6.2.5 gist](https://gist.github.com/matrix/01e24d45fffa18a6fef65bff1bf76621) |
| RTX 2080 Ti (Turing) | **~646** | [RadiantSec AS-REQ roasting doc](https://radiantsec.io/docs/kerberos/asreqroast) (grey) |
| RTX 3090 (Ampere) | **1451–1544** | [hashcat 6.1.1 gist](https://gist.github.com/Chick3nman/e4fcee00cb6d82874dace72106d73fef), [2×3090 gist](https://gist.github.com/infosecconsultant/7487a17b0b73f33d7c0f7249e494a431) |
| RTX 4090 (Ada) | **3370–3599** | [hashcat forum](https://hashcat.net/forum/thread-11277.html), [GovCracker table](https://govcracker.com/benchmark.html) |
| RTX 5090 (Blackwell) | **3789–4152** | [hashcat forum](https://hashcat.net/forum/thread-12487.html), [5090 gist](https://github.com/0x3444/hashcat_benchmarks) |

### Inferences
- **Per-device, a 2016 GPU beats a 2008 single FPGA by ~44×** (515 M/s vs 11.8 M/s), while a 512-FPGA Cube beats one GPU by ~12× — but at ~512× the chips.
- **Cross-validation**: Cube's 6.024 G keys/s ÷ 512 FPGAs = **11.8 M keys/s per FPGA**, within ~10% of Kwok & Lam's independent **10.7 M keys/s** on a single XC2VP20-5. Two independent sources therefore agree on per-FPGA RC4 key-search rate circa 2008–2009 — a useful sanity anchor.
- **GPU encryption throughput is poorly documented.** Only relative speedups (3–5×) exist for CUDA RC4 bulk encryption; no peer-reviewed absolute GB/s figure for a GPU RC4 *encryption* kernel was found.
- The hashcat plateau from RTX 4090 (~3.5 GH/s) to RTX 5090 (~4.0 GH/s) despite a much larger FP32/INT jump indicates mode 7500 is **latency/ILP-bound on the dependent S-box chain**, not FLOP-bound. This is a key architectural insight for the related-work table.

### Gaps
- GB-RC4 absolute throughput (keys/s) and GPU model unavailable without paywall.
- No peer-reviewed energy-per-key measurement for any GPU RC4 implementation.
- No absolute MB/s for Li et al. 2009.
- PARC4's abstract reports only Amdahl-model speedups, not measured MB/s.
- Volta (V100), Hopper (H100), and data-center Blackwell (B200) mode-7500 numbers were not found in public benchmark sets.

---

## 3. How do GPU results compare with FPGA, ASIC, and optimized CPU (speed and energy/efficiency)?

### Takeaway
For **key search**, GPUs dominate per device and per dollar by 1–2 orders of magnitude over single FPGAs; only large FPGA clusters beat a single GPU, and not per watt or per dollar. For **bulk keystream**, ASIC > FPGA > CPU >> GPU-with-per-thread-S-box, because RC4's serial dependency starves GPU SIMT lanes; GPUs win bulk throughput only by running many independent streams.

### Cited Findings
- **Key search, per device**: single FPGA (XC2VP20-5, 2008) **10.7 M keys/s** vs single GPU (GTX 980-class, 2016) **515 M keys/s** — [Kwok & Lam](https://ieeexplore.ieee.org/document/4570477), [DROWN](https://www.usenix.org/system/files/conference/usenixsecurity16/sec16_paper_aviram.pdf). Ratio ≈ **48×** in the GPU's favor, 8 years later.
- **Key search, per cluster**: Cube (512 FPGAs) **6.024 G keys/s** — [Cube](https://ieeexplore.ieee.org/document/4914907); DROWN's 40-GPU cluster would be ~**20.6 G keys/s** if 515 M/s scaled linearly (derived), i.e. the GPU cluster is ~3.4× faster on 40 GPUs vs 512 FPGAs.
- **Bulk keystream**: ASIC **30.72 Gbps** (65 nm, 1.92 GHz, 2 bytes/clock) > FPGA **11.57 Gbps** (Virtex-5, 194 MHz) > CPU **~0.7 GB/s** single core at 4.9 cycles/byte on Ivy Bridge (derived: 3.4 GHz ÷ 4.9 B/cycle ≈ 0.69 GB/s) — [Sengupta 2013](https://souravsengupta.com/publications/2013_ieeetc.pdf), [Paul 2016](https://ar5iv.labs.arxiv.org/html/1609.01389), [OpenSSL rc4-586.pl](https://cgit.freebsd.org/src/plain/crypto/openssl/crypto/rc4/asm/rc4-586.pl).
- **CPU cache/SIMD reality**: OpenSSL's tuned scalar/MMX RC4 manages only **4.9–5.3 cycles/byte** on Core2 through Ivy Bridge, and **10–12.6 cycles/byte** on Pentium/Atom — [OpenSSL source](https://cgit.freebsd.org/src/plain/crypto/openssl/crypto/rc4/asm/rc4-586.pl). RC4 resists SIMD vectorization because each byte depends on the previous S-box state; "SIMD RC4" is therefore usually *multi-stream* (independent keys/packets), not intra-stream.
- **Multicore CPU parallel RC4** gives only modest gains because of the same dependency: **1.3× on 2 cores / 1.8× on 8 cores** for a 50%-parallelizable formulation, per Amdahl — [PARC4, ICROIT 2014](https://ieeexplore.ieee.org/document/6798339).
- **Energy, FPGA**: Virtex-5 D3 (2 B/clk, 194 MHz ⇒ ~388 MB/s) dissipates **1.43 W** total ⇒ **~3.7 nJ/byte** (derived from Table 2); D7 (8 B/clk, simulated) 2.24 W at ~1.55 GB/s ⇒ **~1.4 nJ/byte** (derived) — [Paul 2016](https://ar5iv.labs.arxiv.org/html/1609.01389). Static power dominates at low throughput.
- **Energy, GPU key search**: GTX 980 TDP 165 W at 515 M key-tests/s ⇒ **~320 nJ/key-test** (derived from TDP, not measured); RTX 3090 (350 W, 1.5 G/s) ⇒ ~233 nJ/key; RTX 4090 (450 W, 3.5 G/s) ⇒ ~129 nJ/key; RTX 5090 (575 W, 4.0 G/s) ⇒ ~144 nJ/key (all derived, TDP-based approximations) — GPU TDPs from vendor specs, rates from §2 table.
- **Energy, CPU key search**: aircrack-ng on CPU is reported at **20,000–30,000 keys/s** for WEP — [hashcat forum thread](https://hashcat.net/forum/thread-2356.html) — vs 515 M/s on GPU, i.e. **~4 orders of magnitude**; at ~65 W this is ~2–3 mJ/key (derived), ~10,000× worse than GPU per key.
- **ASIC energy** was not reported in the accessible sources; this is a real gap for the comparison.

### Inferences
- **GPUs are the right tool for key search, not for bulk RC4 encryption.** The GPU advantage comes from hiding the 256-step dependent S-box latency across thousands of independent candidate keys (thread-per-key), not from raw ALU throughput.
- **FPGAs are the right tool for bulk keystream** (and for very high absolute key-search rates only when massively clustered). Per chip, an FPGA is ~1–2 orders slower than a GPU at key search.
- Energy-per-key on GPU has improved only ~2.4× from Maxwell (2016) to Ada/Blackwell (2022–2025), far less than speed, because RC4 key search is memory/latency-bound and the S-box working set is tiny (256 B) but access is serialized.
- **A fair "efficiency" comparison must state the workload**: nJ/key (key search) and nJ/byte (bulk) are not interchangeable; converting requires the KSA/PRGA ratio (≈256 steps vs. payload length).

### Gaps
- No measured (as opposed to TDP-derived) GPU power for an RC4 kernel.
- No ASIC power/energy figures for the 30.72 Gbps design.
- No head-to-head study running the *same* RC4 workload on GPU, FPGA and CPU with measured energy.

---

## 4. What normalization problems exist, and how should results be compared fairly?

### Takeaway
Seven confounders dominate the literature: (1) keys/s vs bytes/s, (2) KSA amortization, (3) drop-N length, (4) key length and verification work, (5) composite primitives (MD5/HMAC/PBKDF2) counted as "RC4", (6) clock/technology/per-device vs per-cluster, and (7) tool/hashcat version drift. A fair table must publish a **workload contract** alongside every number.

### Cited Findings (each confounder, with evidence)
1. **keys/s vs bytes/s.** Kwok/Cube/GB-RC4/DROWN report **keys/s**; Sengupta/Paul/ASIC report **Gbps**. There is no published conversion; the ratio is set by KSA (256 steps) + verification length. DROWN explicitly defines "MH/s" as "the time required for testing one million possible values of mksecret" — [DROWN](https://doczz.net/doc/8635464/drown--breaking-tls-using-sslv2) — i.e. it is *not* a keystream byte rate.
2. **KSA amortization.** Bulk-encryption papers measure steady-state PRGA and often **exclude or separately report KSA** (e.g. Paul 2016 notes KSA takes 257 clocks and PRGA has a 2-clock lag; D3's KSA is unrolled to 128 clocks) — [Paul 2016](https://ar5iv.labs.arxiv.org/html/1609.01389). Key-search papers pay KSA **per candidate**. Comparing "Gbps" to "keys/s" without this is invalid.
3. **Drop-N.** RC4-drop-N discards the first N keystream bytes (N typically a multiple of 256, e.g. 768 or 1024; SCAN's default is 768) — [Wikipedia RC4](https://en.wikipedia.org/wiki/RC4). A **drop-3072** key test costs 256 (KSA) + 3072 (drop) + 16 (verify) = **3,344 steps vs ~272** for a no-drop KSA+16-byte test, i.e. **~12.3× more work per key** (derived). Papers rarely state the drop; WEP uses no drop, while hardened deployments use 768–3072. **Any keys/s figure without a stated drop is underspecified by up to an order of magnitude.**
4. **Key length / verification work.** 40-bit (export/WEP) vs 104-bit (WEP) vs 128/256-bit keys change only the KSA input, but verification can be a single keystream-byte compare (cheap) or a full MAC/handshake check (DROWN: MD5 key derivation + RC4/RC2 schedule + ServerVerify decryption) — [DROWN](https://www.usenix.org/system/files/conference/usenixsecurity16/sec16_paper_aviram.pdf). DROWN's 515 M/s is therefore a **composite MD5+RC4** rate, likely slower than a pure-RC4 KSA loop.
5. **Composite primitives mislabeled as RC4.** Hashcat mode 7500 is **RC4-HMAC-MD5** (MD4 + HMAC-MD5 + RC4) — [hashcat](https://hashcat.net/forum/thread-11277.html) — and pyrit/WPA "PMK/s" is **PBKDF2-HMAC-SHA1 with 4096 iterations**, which contains no RC4 at all — [pyrit/Kali](https://tools.kali.org/wireless-attacks/pyrit). Reporting either as "RC4 throughput" inflates or deflates the number by a large, workload-dependent factor.
6. **Clock, technology, device vs cluster.** Sengupta's ASIC reaches 30.72 Gbps at 1.92 GHz in 65 nm; Paul's FPGA reaches 11.57 Gbps at 194 MHz in 65 nm — same node, ~10× clock difference — [Sengupta](https://souravsengupta.com/publications/2013_ieeetc.pdf), [Paul](https://ar5iv.labs.arxiv.org/html/1609.01389). Cube's 6.024 G keys/s is **512 chips**, not one — [Cube](https://ieeexplore.ieee.org/document/4914907). Always report per-device, per-watt, per-dollar, and per-mm² if possible.
7. **Tool/version drift.** Hashcat 8.1.0 changed the Kerberos etype-23 kernels (pure kernels now handle up to 27 ASCII chars, staged rejection) and explicitly reports speed changes on RTX 4090 — [hashcat 8.1.0 release notes](https://hashcat.net/files/releases_notes_v8.1.0.pdf). Cross-version hashcat numbers are not comparable; DROWN's own 26→515 MH/s (19.8×) is a *code* improvement, not a hardware one.

### Proposed fair-comparison protocol
Report a **workload contract** with every number:
- **Primitive**: pure RC4 / RC4-HMAC-MD5 / MD5+RC4 / RC4+verify. State exactly.
- **Phase**: KSA-only, KSA+verify (state verify bytes), steady-state PRGA (state drop N), or end-to-end protocol.
- **Key length** and **drop length N** (0, 256, 768, 1024, 3072).
- **Unit**: keys/s *and* derived "S-box steps/s" (= keys/s × (256 + N + verify_bytes)) so key search and bulk rates become commensurable; plus bytes/s for bulk.
- **Hardware**: exact model, clock, process node, device count, measured power (not TDP), and price at time of publication.
- **Efficiency**: nJ/key and nJ/byte; keys/s/W and Gbps/W; optionally keys/s/$.
- **Software**: hashcat version/kernel, compiler, drop setting, and whether KSA was amortized.
- **Reproducibility**: code/commit or benchmark command.

A minimal headline metric that is comparable across all four hardware classes: **S-box steps per second per watt**, where S-box steps/s = key-tests/s × (256 + N + V) for key search, or = bytes/s for bulk PRGA.

### Inferences
- Many "GPU is N× faster" claims collapse or shrink once drop and composite-primitive costs are equalized. Conversely, GPU key-search leads *grow* when the CPU baseline is a naive per-key KSA loop, because GPUs hide latency.
- The single most under-reported parameter is **drop-N**; the second is **whether KSA is amortized**.

### Gaps
- No paper was found that reports the same RC4 workload across GPU/FPGA/CPU/ASIC with all of the above metadata.
- No standard benchmark suite for RC4 implementations exists (unlike, e.g., SUPERCOP for hash/sig).

---

## 5. Which benchmark claims have been independently reproduced or contradicted?

### Takeaway
Hashcat mode-7500 numbers are **independently reproduced** across many users and are consistent within ~5–10%. DROWN's 515 MH/s is reported on two platforms but shows an **internal ~10× tension** with its own EC2 throughput figure. FPGA per-chip rates cross-validate well (Kwok vs Cube). GB-RC4's 39.3× is **not independently reproduced** in accessible literature.

### Cited Findings
- **Reproduced — hashcat mode 7500 (Ampere)**: independent gists report **1451.6, 1479.3, 1544.4, 1527.6 MH/s** on RTX 3090 — [gist A](https://gist.github.com/Chick3nman/e4fcee00cb6d82874dace72106d73fef), [gist B](https://gist.github.com/infosecconsultant/7487a17b0b73f33d7c0f7249e494a431), [qberty](https://qberty.com/nvidia-rtx-3090-hashcat-benchmark). Spread ≈ 6%.
- **Reproduced — hashcat mode 7500 (Ada)**: **3598.4, 3599.6, 3517.0, 3370.6, 3194.7 MH/s** across independent RTX 4090 runs — [hashcat forum](https://hashcat.net/forum/thread-11277.html), [GovCracker](https://govcracker.com/benchmark.html), [PHCS gist](https://raw.githubusercontent.com/PHCS-gh/Hashcat-benchmark/main/NVIDIA/Nvidia%20RTX%204090%2024%20GB%2C%20128MCU), [hashpwn](https://forum.hashpwn.net/post/311). Spread ≈ 12% (clock/`-O`/version differences).
- **Reproduced — hashcat mode 7500 (Blackwell)**: **3789.4 / 4076.3 / 4136.6 / 4152.5 MH/s** on RTX 5090 — [hashcat forum](https://hashcat.net/forum/thread-12395-page-2.html), [8×5090 gist](https://gist.github.com/ZephrFish/086b1700912cfedd9800405373a210fd). Spread ≈ 9%.
- **Cross-validated — FPGA per-chip key search**: Kwok & Lam **10.7 M keys/s** on one XC2VP20-5 vs Cube **6.024 G / 512 = 11.8 M keys/s per FPGA** — [Kwok](https://ieeexplore.ieee.org/document/4570477), [Cube](https://ieeexplore.ieee.org/document/4914907). Agreement within ~10% across independent groups.
- **Internal tension — DROWN**: the paper claims **515 MH/s** per optimized GPU, but also states EC2 processed **~174 billion keys per g2.2xlarge instance-hour** — [DROWN](https://doczz.net/doc/8635464/drown--breaking-tls-using-sslv2). 174×10⁹ / 3600 ≈ **48.3 M keys/s per instance**, ~**10.7× lower** than 515 M/s. Possible explanations: g2.2xlarge GPUs (K520, 1536 cores) are much slower than a GTX 980; the EC2 figure may be an end-to-end attack average (including I/O/network), not kernel peak. **The two numbers should not be quoted interchangeably.** *This is an inference from the paper's own text, not a published correction.*
- **Not reproduced — GB-RC4's 39.3×**: the claim appears in the abstract and is not corroborated by any independent benchmark found; no absolute rate is public — [GB-RC4](https://ieeexplore.ieee.org/document/7892594). Treat as a single-source relative claim.
- **Contradictory framing — 40-bit crack time**: GB-RC4's introduction says 40-bit RC4 takes **4,581 hours on a laptop or 15 hours on an FPGA** — [GB-RC4 abstract snippet](https://www.researchgate.net/publication/315852786_GB-RC4_Effective_brute_force_attacks_on_RC4_algorithm_using_GPU) — whereas Kwok & Lam measure **28.5 h** on a single 2008 FPGA — [Kwok](https://ieeexplore.ieee.org/document/4570477). The "15 h" presumably refers to a newer/larger FPGA or a partial keyspace; the discrepancy is unexplained in the accessible text.
- **Software-version caveat**: hashcat 8.1.0 explicitly notes Kerberos etype-23 speed changes, so older gist numbers (e.g. 2016 cudaHashcat GTX 980 Ti at 178 MH/s) are not directly comparable to 2024–2025 runs — [release notes](https://hashcat.net/files/releases_notes_v8.1.0.pdf).

### Inferences
- **Hashcat is the only RC4-adjacent workload with a credible multi-lab reproduction record**, which makes it the best practical anchor — provided one labels it as RC4-HMAC-MD5, not pure RC4.
- **DROWN's peak 515 M/s is probably a kernel-only best case**; its EC2 number is the realistic sustained rate. A related-work table should cite both with their contexts.
- **FPGA key-search rates are the most internally consistent** class of result (two independent groups, ~10% agreement).

### Gaps
- No independent reimplementation of GB-RC4 or of Li et al.'s CUDA MD5-RC4.
- No published erratum for the DROWN EC2-vs-peak discrepancy.
- No third-party audit of hashcat's RC4-HMAC kernel correctness/throughput beyond user-submitted benchmarks.

---

## 6. Landmark/representative results per GPU generation (Tesla → Blackwell)

### Takeaway
Public RC4-relevant numbers exist for Fermi, Maxwell, Pascal, Turing, Ampere, Ada and Blackwell (via hashcat mode 7500), and for Tesla via pyrit (but that is PBKDF2, not RC4). Kepler, Volta and Hopper are **gaps** in the public benchmark record. The generational curve rises steeply to Pascal/Ampere and then **flattens**, consistent with a latency-bound kernel.

### Cited Findings (clearly workload-labeled)

| Generation (years) | Representative GPU | RC4-relevant rate | Workload | Source |
|---|---|---|---|---|
| Tesla (2006–2010) | Tesla-class node | **~45,000–50,000 PMK/s** | WPA PBKDF2, **not RC4** | [Tom's Hardware](https://tomshardware.com/reviews/wireless-security-hack,2981-9.html) (grey) |
| Fermi (2010–2012) | GTX 580 | **31.06 MH/s** | RC4-HMAC-MD5 (mode 7500) | [hashcat 6.2.6 gist](https://gist.github.com/KiralyCraft/50877d899c7f5ae18a1a6d84687c0b50) |
| Kepler (2012–2014) | GTX 680 | **no mode-7500 figure found**; WPA ~29,000 PMK/s | WPA PBKDF2 (not RC4) | [hashcat forum PMK/s](https://hashcat.net/forum/thread-4521.html) (grey) |
| Maxwell (2014–2016) | GTX 980 / 980 Ti | **160 (7500) / 194 (13100); 980 Ti 178–185 (7500) MH/s** | RC4-HMAC-MD5 (etype 23) | [hashcat forum](https://hashcat.net/forum/thread-4410.html), [980 Ti benchmark](https://github.com/siseci/hashcat-benchmark-comparison/blob/master/8x%20GTX%20980%20Ti%20cudaHashcat%20Benchmark) |
| Maxwell — landmark absolute | GTX 980 (DROWN) | **515 M key-tests/s** | 40-bit export key search (MD5+RC4/RC2) | [DROWN](https://www.usenix.org/system/files/conference/usenixsecurity16/sec16_paper_aviram.pdf) |
| Pascal (2016–2018) | GTX 1080 Ti | **469.5 MH/s** | RC4-HMAC-MD5 (mode 7500) | [hashcat 6.2.5 gist](https://gist.github.com/matrix/01e24d45fffa18a6fef65bff1bf76621) |
| Volta (2017–2018) | V100 | **no mode-7500 figure found** | — | gap |
| Turing (2018–2020) | RTX 2080 Ti | **~646 MH/s** | RC4-HMAC-MD5 (mode 7500) | [RadiantSec doc](https://radiantsec.io/docs/kerberos/asreqroast) (grey) |
| Ampere (2020–2022) | RTX 3090 | **1451–1544 MH/s** | RC4-HMAC-MD5 (mode 7500) | [gist](https://gist.github.com/Chick3nman/e4fcee00cb6d82874dace72106d73fef) |
| Ada (2022–2024) | RTX 4090 | **3370–3599 MH/s** | RC4-HMAC-MD5 (mode 7500) | [hashcat forum](https://hashcat.net/forum/thread-11277.html) |
| Hopper (2022–2024) | H100 | **no mode-7500 figure found** | — | gap |
| Blackwell (2024–2026) | RTX 5090 | **3789–4152 MH/s** | RC4-HMAC-MD5 (mode 7500) | [hashcat forum](https://hashcat.net/forum/thread-12487.html), [gist](https://github.com/0x3444/hashcat_benchmarks) |

### Inferences
- **Normalized generational growth (mode 7500, per flagship consumer card)**: Fermi 31 → Maxwell ~160–185 (≈5–6×) → Pascal ~470 (≈2.6×) → Turing ~646 (≈1.4×) → Ampere ~1500 (≈2.3×) → Ada ~3500 (≈2.3×) → Blackwell ~4000 (≈1.15×). The **Ada→Blackwell plateau** is the clearest evidence that RC4 key search is no longer FLOP-limited.
- **Tesla and Kepler cannot be placed on the RC4 curve** with public data; any table row for them would be either PBKDF2 (wrong primitive) or absent. Better to mark "n/a" than to borrow a WPA number.
- **DROWN's 515 M key-tests/s on a 2016 GTX 980 is still the highest published single-GPU RC4 *key-search* figure** (though its per-candidate work is MD5+RC4/RC2, not pure RC4); hashcat's 4 GH/s is a composite RC4-HMAC rate over a different keyspace and is not directly comparable.

### Gaps
- Kepler, Volta and Hopper mode-7500 benchmarks: not found. (Kepler predates mode 7500's popularity; V100/H100 are data-center parts rarely run through full hashcat suites.)
- No per-generation energy measurements.
- No public RC4 benchmark on data-center Blackwell (B200/GB200).

---

## Source-quality summary for the report writer

**Peer-reviewed / primary (safe for the main table):**
Kwok & Lam IEEE TVLSI 2008; Mencer et al. Cube SPL 2009; Sengupta et al. IEEE TC 2013; Li et al. ICASID 2009; PARC4 ICROIT 2014; GB-RC4 IEEE IGSC 2016; DROWN USENIX Security 2016; OpenSSL `rc4-586.pl` (vendor primary).

**Preprint / needs a caveat:**
Paul et al. arXiv:1609.01389 (FPGA designs; peer-review status unclear); Stefan (2009) FPGA report.

**Grey / tool-derived (label explicitly, do not mix into peer-reviewed table without a marker):**
Hashcat benchmark gists and forum posts; pyrit/Kali docs; Tom's Hardware; RadiantSec; GovCracker; security.stackexchange; blog benchmarks.

**Do not use as RC4 throughput:**
pyrit/WPA "PMK/s" (PBKDF2-HMAC-SHA1), hashcat mode 2500 (WPA), any "passwords/s" from WPA tools. Hashcat mode 7500/13100/18200 may be used **only** with the label "RC4-HMAC-MD5 composite".

## Highest-value open questions for the next researcher
1. Get GB-RC4 full text for absolute keys/s and GPU model (IEEE paywall).
2. Find a Volta/Hopper/Blackwell-datacenter mode-7500 or pure-RC4 kernel benchmark.
3. Find any *measured* power for a GPU RC4 kernel (not TDP).
4. Locate the 2023 "high-speed low-latency RC4" paper's absolute throughput/area/power.
5. Check whether any WEP-specific GPU cracker (aircrack-ng CUDA/OpenCL) published a primary benchmark; current evidence is forum anecdote only.
