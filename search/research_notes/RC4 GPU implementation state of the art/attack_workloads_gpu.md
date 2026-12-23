# GPU-Accelerated RC4 Cryptanalysis Workloads and Their Throughput Demands

*Scope note for the report writer:* These notes cover the **application context** that motivates fast RC4 on GPUs — i.e., who runs RC4 at scale, on what data, and what rate they need. One framing correction matters up front and is substantiated in §1: **the GPU-accelerated WPA/WPA2-PSK "key recovery" literature is almost entirely a PBKDF2/HMAC-SHA1 workload, not an RC4 workload.** RC4 throughput becomes the binding constraint only in (a) raw RC4 exhaustive search, (b) bias-estimation / plaintext-recovery pipelines that must generate enormous keystream volumes, and (c) post-recovery bulk TKIP/WEP frame decryption. Sources are tagged as **peer-reviewed**, **standard/regulatory**, or **grey literature (tool docs/benchmarks/talks)**.

---

## 1. WEP and WPA/WPA2-TKIP key recovery: where RC4 actually sits in the pipeline

### Takeaway
WEP key recovery (FMS→KoreK→PTW) is a per-packet related-key attack whose total RC4 work is small enough that GPUs were never the enabling technology; WPA/WPA2-PSK recovery is a PBKDF2-HMAC-SHA1 problem (16,386 SHA-1 compressions per candidate) in which RC4 does not appear at all during the search, only afterwards when TKIP frames are decrypted. Published GPU "WPA key rates" are therefore **password-guess rates, not RC4 keystream rates**, and should not be used as RC4 throughput figures.

### Cited Findings
- WPA/WPA2-Personal derives the PMK as `PBKDF2(HMAC-SHA1, passphrase, SSID, 4096, 256)`; because 256 bits of output are needed, two PBKDF2 blocks are run, giving **16,386 SHA-1 iterations per password candidate**, plus 5 SHA-1 iterations for the KCK/PTK PRF and 5 for the EAPOL MIC — i.e. **16,396 SHA-1 compressions per guess, with zero RC4 invocations** — [Kammerstetter et al., CHES 2016, §3.2–3.4](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed).
- pyrit's own framing of the cost model: "Attacking WPA/WPA2 by brute-force boils down to computing *Pairwise Master Keys* as fast as possible. Every *Pairwise Master Key* is 'worth' exactly one megabyte of data getting pushed through PBKDF2-HMAC-SHA1. In turn, computing 10,000 PMKs per second is equivalent to hashing 9.8 gigabyte of data with SHA1 in one second" — [pyrit README](https://github.com/JPaulMora/Pyrit/blob/master/README.md) (grey literature, primary tool doc).
- pyrit is described as exploiting "many-core- and GPGPU-platforms to create massive databases, pre-computing part of the WPA/WPA2-PSK authentication phase", with backends for ATI-Stream, CUDA and OpenCL — [pyrit manpage](https://manpages.ubuntu.com/manpages/trusty/man1/pyrit.1.html), [pyrit README](https://github.com/JPaulMora/Pyrit/blob/master/README.md).
- **Measured GPU password-guess rates (RTX 4090, hashcat mode 22000 "WPA-PBKDF2-PMKID+EAPOL", 4095 iterations): 2,656.2 kH/s** with hashcat v7.0.0 / CUDA 12.6 — [hashcat forum benchmark thread](https://hashcat.net/forum/thread-13338.html) (grey literature, vendor-adjacent primary benchmark). Independent aggregations report **2,533.3 kH/s** (v6.2.6-class) and **2.26 MH/s** — [govcracker RTX 4090 table](https://www.govcracker.com/benchmark.html), [onlinehashcrack RTX 4090 benchmark](https://www.onlinehashcrack.com/tools-benchmark-hashcat-nvidia-rtx-4090.php) (grey literature).
- **Measured GPU password-guess rates (2016 generation, cudaHashcat 1.36): GTX 750 Ti = 52,446 pwd/s at 106 W (495 pwd/s/W); GTX 770 OC = 62,420 pwd/s at 184 W (339 pwd/s/W); AWS EC2 GRID K520 = 30,370 pwd/s, 4×K520 = 109,073 pwd/s** — [Kammerstetter et al., CHES 2016, Table 2](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed, with measured wall power).
- coWPAtty is an offline dictionary attack that "computes and compares the PMK" and ships a precomputation companion (`genpmk`) producing per-SSID PMK tables — [coWPAtty project page](https://www.willhackforsushi.com/resources/cowpatty/) (grey literature). This is the earliest widely used CPU implementation of the same SHA-1-bound search.
- WEP's practical break is a *related-key* attack, not a key search: PTW recovers a 104-bit WEP key from **<40,000 frames with 50% success probability**, in **under 60 seconds** of computation — [Tews, Weinmann & Pyshkin, ePrint 2007/120](https://eprint.iacr.org/2007/120.pdf) (peer-reviewed, WISA 2007). The compute step is ~40k × 13 key-byte positions × ≤256 candidates ≈ 10^8 short KSA/PRGA evaluations — small enough for one CPU core, which is why no GPU WEP ecosystem emerged.
- TKIP's RC4 usage is *per-packet*: "TKIP implements a key mixing function that combines the secret root key with the initialization vector before passing it to the RC4 initialization", so each frame needs a fresh KSA — [Wikipedia: TKIP](https://en.wikipedia.org/wiki/Temporal_Key_Integrity_Protocol) (tertiary, consistent with IEEE 802.11i-2004).
- TKIP's integrity layer (Michael) is keyed separately; the Beck–Tews attack recovers the **MIC key** (not the PMK/PTK) and can inject 3–7 packets of ≤28 bytes after ~12 minutes of guessing 12 bytes — [Wikipedia: TKIP, citing Beck & Tews 2008](https://en.wikipedia.org/wiki/Temporal_Key_Integrity_Protocol); [Beck & Tews, "Practical attacks against WEP and WPA"](https://dl.aircrack-ng.org/breakingwepandwpa.pdf) (conference paper).

### Inferences
- The widely quoted "hashcat does X million WPA/s" figures are SHA-1 figures. Converting them into "RC4 keys/s" is dimensionally wrong. A report that cites them as RC4 throughput will be criticized.
- WPA/WPA2-PSK is an *anti*-motivation for fast RC4: the scheme was deliberately made RC4-irrelevant to offline search by fronting it with 4,096 PBKDF2 iterations. TKIP's RC4 layer only becomes the attacker's problem *after* the PMK falls, at which point the workload is "decrypt a capture", i.e. one KSA per frame, trivially parallel and bandwidth-bound rather than FLOP-bound.
- Consequently the RC4-on-GPU literature that actually exists is driven by (i) raw/unknown-key RC4 brute force, (ii) statistical bias campaigns, and (iii) generic password-cracking plumbing where RC4 is one of many inner ciphers.

### Gaps
- **The "3072-byte RC4-drop" premise.** I could not find any primary standard text (IEEE 802.11i-2004, WPA spec, or RFC) that places an `RC4-drop[3072]` inside WEP or WPA/TKIP key derivation, nor any tool that implements one as part of WPA key search. The only substantive hits for "RC4-drop[3072]" are **countermeasure** discussions — i.e. "hash IV‖key instead of concatenating, and discard 3,072 bytes" as a *repair* for WEP — [Matthew Green, "A Few Thoughts on Cryptographic Engineering"](https://blog.cryptographyengineering.com/category/ciphers/) (grey literature, expert blog). The premise in the assignment appears to conflate that prophylactic variant with deployed WPA. I recommend the report either drop the claim or state it explicitly as a hypothetical/hardened variant (see §5 for its cost arithmetic). I did not have budget to check the paywalled IEEE 802.11i-2004 text directly.
- No source found that reports GPU RC4 keystream throughput *for the WEP PTW stage specifically*. I believe none exists at scale; aircrack-ng's PTW is CPU-only, but I did not find an explicit statement of "no GPU port" to cite.

---

## 2. RC4 biases used in attacks: which are GPU-accelerated, and what keystream volume each consumes

### Takeaway
Of the bias families, only the *statistical estimation* stage (and the candidate-keystream enumeration inside plaintext recovery) is compute-heavy, and that stage is embarrassingly parallel over keys — the natural GPU fit. The attacks themselves (FMS, KoreK, PTW, NOMORE, Bar Mitzvah) are predominantly **data-bound** (packet/session collection), not RC4-throughput-bound; WPA-TKIP NOMORE runs in ~1 hour and TLS NOMORE in ~75 hours, both dominated by traffic generation and candidate enumeration rather than by raw RC4 speed.

### Cited Findings
- **Fluhrer–McGrew (FM) 2000** identified twelve strong correlations between consecutive keystream bytes, enabling distinguishers from roughly a gigabyte of output — [Wikipedia: RC4 §Security](https://en.wikipedia.org/wiki/RC4) (tertiary); original in FSE 2000. AlFardan et al. later **experimentally confirmed the FM biases for 128-bit keys**, analysing the output of 2^10 RC4 instances over ~2^40 keystream bytes — [AlFardan, Bernstein, Paterson, Poettering & Schuldt, "On the Security of RC4 in TLS and WPA", USENIX Security 2013](https://cr.yp.to/streamciphers/rc4biases-20130708.pdf) (peer-reviewed; the 2^10 / 2^40 figures are from the paper text as indexed by search, full PDF not machine-readable to me — see Gaps).
- **Fluhrer–Mantin–Shamir (FMS) 2001** is the original WEP key-recovery result exploiting KSA weaknesses for weak IVs — [Fluhrer, Mantin & Shamir, "Weaknesses in the Key Scheduling Algorithm of RC4", SAC 2001](https://www.cs.cornell.edu/people/egs/615/rc4_ksaproc.pdf) (peer-reviewed).
- **Mantin's broadcast attack (FSE 2001/2002)** exploits the invariant that the first few keystream bytes are non-uniform across many keys encrypting the same plaintext — cited as the foundational broadcast weakness in [RFC 7465 §1](https://www.rfc-editor.org/rfc/rfc7465.txt) (standard) and used as the basis for the TLS attack chain in [Vanhoef & Piessens, USENIX Security 2015](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef).
- **KoreK (2004)** is a non-academic refinement of FMS over 17 "KoreK" correlations; it, FMS and PTW are treated together as the WEP attack lineage in [Beck & Tews, "Practical attacks against WEP and WPA"](https://dl.aircrack-ng.org/breakingwepandwpa.pdf) (conference paper; KoreK itself is unpublished grey literature — correctly described as such there).
- **PTW (Tews–Weinmann–Pyshkin, 2007)** replaced per-IV guessing with a per-key-byte scoring over all captured IVs, cutting the requirement to <40,000 frames and <60 s — [ePrint 2007/120](https://eprint.iacr.org/2007/120.pdf) (peer-reviewed). This is a *reduction in* RC4 compute per attack, and is the main reason WEP never needed GPUs.
- **ABSAB / NOMORE (Vanhoef & Piessens, USENIX Security 2015)**: new initial-byte and long-term biases found by statistical hypothesis testing; TLS cookie decryption succeeds 94% of the time using **9·2^27 ciphertexts** and completes in **75 hours**; the WPA-TKIP break "can be executed within an hour" and yields the TKIP MIC key, enabling injection and decryption — [USENIX Security 2015 programme entry and abstract](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef) (peer-reviewed, Best Student Paper); [rc4nomore.com](https://www.rc4nomore.com/).
- **"Big Bias Hunting in Amazonia" (Asiacrypt 2014)** is the canonical large-scale bias-measurement campaign: the keystream distribution computations were run on **Amazon EC2** — [Paterson et al., Asiacrypt 2014, record](https://www.researchgate.net/publication/278660154_Big_Bias_Hunting_in_Amazonia_Large-Scale_Computation_and_Exploitation_of_RC4_Biases_Invited_Paper) (peer-reviewed; the EC2 detail is corroborated by citing papers, e.g. [Proving TLS-attack related open biases of RC4](https://www.researchgate.net/publication/271738393_Proving_TLS-attack_related_open_biases_of_RC4)). Note: **EC2, i.e. CPUs/VMs, not GPUs** — this is a real gap in the literature rather than a GPU datapoint.
- **Bar Mitzvah (Mantin, Black Hat Asia 2015, CVE-2015-2808)** exploits weak/related RC4 keys (e.g. low-entropy or repeating keys) to recover plaintext from SSL/TLS sessions; it is a *key-quality* attack requiring many trial decryptions per captured session, not a key search — [Mantin, "Bar Mitzvah Attack: Breaking SSL with a 13-Year-Old RC4 Weakness", Black Hat Asia 2015 whitepaper](https://blackhat.com/docs/asia-15/materials/asia-15-Mantin-Bar-Mitzvah-Attack-Breaking-SSL-With-13-Year-Old-RC4-Weakness-wp.pdf) (grey literature, conference talk).
- Regulatory pressure created by these biases: RFC 7465 states the 2013 results "are on the verge of becoming practically exploitable; currently, they require **2^26 sessions or 13×2^30 encryptions**", and consequently mandates that TLS clients and servers **MUST NOT** negotiate any RC4 suite — [RFC 7465, §1–2](https://www.rfc-editor.org/rfc/rfc7465.txt) (standard).

### Inferences
- The bias literature's compute demand is best expressed in **keystream bytes generated**, not keys/second: 2^40 bytes ≈ 1.1 TB per measurement campaign is the order of magnitude for experimentally validating a bias, and the "13×2^30 encryptions" figure from RFC 7465 is ~1.4×10^10 RC4 blocks for a *victim-side* attacker. A GPU RC4 engine measured in GB/s of keystream is therefore the right yardstick for this workload — and at, say, 20 GB/s a 2^40-byte campaign takes ~55 s, whereas the *statistics* (sorting/histogramming 2^40 samples) dominate.
- NOMORE's "1 hour for WPA-TKIP" and "75 hours for TLS" are dominated by packet generation and candidate-list pruning, not by RC4 evaluation, so faster RC4 does not meaningfully shorten these attacks. This is a good counterpoint for the related-work section: implementation speed matters for *throughput-shaped* workloads (campaigns, brute force, bulk decryption), not for *data-shaped* ones.
- Bar Mitzvah is the one bias attack where per-session trial decryption count is high enough that a fast RC4 kernel would help; I found no GPU implementation of it.

### Gaps
- No published GPU implementation of the NOMORE/WPA-TKIP candidate-enumeration stage was found; the papers describe the attack as feasible on ordinary hardware without specifying GPU use.
- I could not verify the exact 2^10-instances / 2^40-bytes figure against the full AlFardan et al. text (PDF retrieval returned an unsupported content type; the number comes from indexed page text). Treat as "reported, not independently verified".

---

## 3. Exhaustive/partial key search and rainbow-table precomputation on GPUs for RC4-based schemes

### Takeaway
Two distinct GPU workloads exist: (i) **space–time tradeoff precomputation** of WPA PMKs (pyrit, coWPAtty/genpmk, hashcat's PMK modes) — large, well-documented, and SHA-1-bound; and (ii) **raw RC4 exhaustive key search** (GB-RC4), the only work that treats RC4 itself as the GPU kernel of interest. The literature on (ii) is thin — essentially one 2016 paper — which is precisely the gap a "fast RC4 on GPU" contribution would fill.

### Cited Findings
- pyrit's design goal is explicitly a space–time tradeoff: "create massive databases of pre-computed WPA/WPA2-PSK authentication phase", with multiple compute nodes sharing one MySQL/PostgreSQL store or RPC-accessible storage — [pyrit README](https://github.com/JPaulMora/Pyrit/blob/master/README.md), [pyrit manpage](https://manpages.ubuntu.com/manpages/trusty/man1/pyrit.1.html) (grey literature, primary).
- The tradeoff is viable because the SSID is the only salt: an attacker who knows the SSID can precompute `passphrase → PMK` once and reuse it for every network with that SSID, which is why per-SSID tables (coWPAtty `genpmk`, pyrit databases) are the standard artefact — [coWPAtty project page](https://www.willhackforsushi.com/resources/cowpatty/); salt/reuse analysis in [Kammerstetter et al. §3.1](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed).
- hashcat's model separates the two costs: mode 22000 re-runs PBKDF2 per candidate, while PMK-precomputed modes (16800-class) skip straight to the HMAC-SHA1 MIC check — reflected in the benchmark structure of [hashcat mode 22000](https://hashcat.net/forum/thread-13338.html) (grey literature).
- **GB-RC4 (Xue, Li, Dong, Pei et al., IGCC 2016, DOI 10.1109/IGCC.2016.7892594)** is the one paper squarely on "GPU RC4 brute force": it "revised RC4 algorithm to make it easier to parallelize on a GPU", used **constant memory and shared memory** to hold S-boxes/keys, and explicitly "solved the bank conflict problem" — [IEEE Xplore record](https://ieeexplore.ieee.org/document/7892594/), [Semantic Scholar record](https://www.semanticscholar.org/paper/GB-RC4%3A-Effective-brute-force-attacks-on-RC4-using-Xue-Li/1986ebebc20ed5e669cb8094841c2fb6d83d784b) (peer-reviewed). Venue is a *green/sustainable computing* conference, which is worth noting: the framing is energy-efficiency of the attack, not cryptanalytic novelty.
- Earlier FPGA precedent exists for the same problem: "Effective Uses of FPGAs for Brute-Force Attack on RC4 Ciphers" — [record](https://www.researchgate.net/publication/3338206_Effective_Uses_of_FPGAs_for_Brute-Force_Attack_on_RC4_Ciphers) (peer-reviewed), cited by GB-RC4 as prior art.
- GPU space–time tradeoffs have been benchmarked at cluster scale for WPA2 across generations, with a documented CPU→GPU→FPGA progression and per-GPU speed tables — summarised in [Kammerstetter et al. §2](https://ar5iv.labs.arxiv.org/html/1605.07819) citing Visan's GPU survey (peer-reviewed secondary).

### Inferences
- The "rainbow table" framing is slightly misleading for WPA: because the SSID is a known salt and PMKs are only 32 bytes, the practical structure is a **dense/lookup table of PMKs per SSID**, not a Hellman/rainbow chain — rainbow chains are discussed in the FPGA paper only as general background ([§3.1](https://ar5iv.labs.arxiv.org/html/1605.07819)). A related-work section should say "precomputed PMK tables (space–time tradeoff)" rather than "rainbow tables".
- For raw RC4 search, the architectural bottleneck is well defined and citable: the KSA is 256 *sequential* byte swaps with data-dependent indices into a 256-byte S-box, so GPU ports must fight (a) shared-memory bank conflicts, (b) 256 B of private state per thread (occupancy), and (c) the serial dependency chain inside each thread. GB-RC4's three named fixes map exactly onto these.

### Gaps
- **No throughput number obtained for GB-RC4.** The abstract and index records describe the optimizations but not the measured keys/s or speedup; the IEEE PDF is paywalled and Semantic Scholar's API rate-limited me (HTTP 429). This is the single most important missing datapoint for a quantitative related-work claim about GPU RC4 key-search rate.
- No recent (2017–2026) GPU raw-RC4 brute-force paper surfaced; the area appears dormant, superseded by the observation that RC4's practical breaks are bias-based rather than search-based.

---

## 4. Academic measurements of GPU RC4 throughput inside an attack pipeline (cost per key, energy)

### Takeaway
I found **no peer-reviewed paper that reports GPU RC4 keystream throughput as a first-class measurement inside an attack pipeline**. The closest quantitative anchors are (a) the CHES 2016 WPA2 study, which measures **passwords/s and passwords/s/W for GPUs vs FPGAs** on a SHA-1 workload, and (b) RFC 7465's encryption-count budget. Any claim that "attackers need N GB/s of RC4" must therefore be *derived*, not cited — and the derivation should be shown explicitly.

### Cited Findings
- **Energy/efficiency comparison, measured:** FPGA Artix-7 XC7A200T-2 achieves **87,737 pwd/s at 11.04 W = 7,947 pwd/s/W**, versus **495 pwd/s/W (GTX 750 Ti)** and **339 pwd/s/W (GTX 770 OC)** — i.e. **GPUs are >10× worse in guesses per joule, at roughly equal absolute throughput to a low-cost FPGA** — [Kammerstetter et al., CHES 2016, Tables 1–2 and §6.2](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed; measured at the wall, idle-subtracted).
- **Cluster scaling, measured:** 36× Spartan-6 XC6SLX150T across 9 second-hand mining boards = **741,200 pwd/s at 254 W (2,918 pwd/s/W)**; 48× Kintex-7 XC7K410T projected at **10,117,584 pwd/s** — [ibid., Table 1](https://ar5iv.labs.arxiv.org/html/1605.07819).
- **Commercial baseline:** Elcomsoft/PicoComputing 48×XC7K410T cluster rated **1,988,360 pwd/s**, which the authors claim to beat by >5× on identical hardware — [ibid., §6.1](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed, comparing against vendor figures).
- **Cost-per-attack, measured:** breaking one of 166,988 real-world networks with 8-character uppercase-only defaults (26^8 ≈ 2.1×10^11 candidates) takes **≤33 days at 790,436 pwd/s** on the low-cost cluster, or **5.7 hours** on the 48-FPGA commercial-class cluster — [ibid., §6.3](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed). Cloud alternative was priced: "our combined experiments ... no longer than an hour" cost **US$14.92** on EC2 GPU nodes — [ibid., §6.2](https://ar5iv.labs.arxiv.org/html/1605.07819).
- **Encryption-count budget for a bias attack:** 2^26 sessions or **13×2^30 encryptions** (≈1.4×10^10 RC4 blocks) — [RFC 7465 §1](https://www.rfc-editor.org/rfc/rfc7465.txt) (standard, consensus text).
- **Ciphertext-count budget:** 9·2^27 ≈ 1.2×10^9 TLS records for a 94%-success cookie recovery in 75 hours — [Vanhoef & Piessens, USENIX Security 2015](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef) (peer-reviewed).
- **Bias-campaign volume:** ~2^40 keystream bytes from 2^10 keys used to confirm FM biases at 128-bit keys — [AlFardan et al., USENIX Security 2013](https://cr.yp.to/streamciphers/rc4biases-20130708.pdf) (peer-reviewed; figure as indexed, see Gaps).

### Inferences
- Derivable per-candidate RC4 cost, for the report's own arithmetic (label as author's calculation, not a citation): a KSA is 256 iterations and PRGA costs 1 iteration/byte, so **cost ≈ 256 + N steps per candidate key** for N output bytes. For N=16 → 272 steps; for a full 1,500-byte TKIP frame → ~1,756 steps (**6.5×**); for an `RC4-drop[3072]` variant → ~3,328 steps (**12× vs. a 16-byte output**). This is why a "drop-N" design decision is a direct multiplier on brute-force cost — the point the report should make about why drop length is not free.
- Energy per RC4 byte is *not* published anywhere I could find; the only defensible energy statement is comparative (FPGA ≫ GPU in pwd/s/W on the SHA-1-bound WPA workload), and it should be attributed to the WPA2 study, not generalized to RC4.
- The 2016→2025 GPU improvement (62 k → 2,656 k pwd/s on a single card, ≈43×) is the cleanest "orders of magnitude" trend available, and it is a PBKDF2 trend. Presenting it as an RC4 trend would be wrong.

### Gaps
- No measurement of **J/byte of RC4 keystream on a GPU**; no GPU RC4 microbenchmark with energy figures. GB-RC4's venue suggests such data exist in that paper, but I could not access it.
- No comparison of GPU RC4 against AES-NI-class CPU RC4 or against dedicated RC4 ASIC/FPGA designs in an attack context.
- "Big Bias Hunting in Amazonia" reports EC2 usage but I found no published core-hours or cost figure.

---

## 5. Throughput/latency requirements modern attack research assumes; where RC4 speed is the bottleneck

### Takeaway
Modern RC4 attack research implicitly assumes roughly **10^9–10^10 RC4 evaluations per campaign** (bias estimation, candidate enumeration) and **10^11–10^12 candidate keys** for search-shaped attacks — i.e. it assumes an RC4 engine in the **10^9–10^10 keys/s** class at cluster scale, which single-GPU RC4 kernels do not reach because of the KSA's serial, bank-conflicting structure. RC4 implementation speed is the binding constraint in three places: per-candidate KSA cost in search, keystream *volume* in bias estimation, and per-frame KSA cost in bulk TKIP/WEP decryption.

### Cited Findings
- The stated feasibility threshold for RC4 in TLS in 2015 was 2^26 sessions / 13×2^30 encryptions — an explicitly *compute-budget* argument used to justify a standards prohibition — [RFC 7465 §1](https://www.rfc-editor.org/rfc/rfc7465.txt) (standard).
- Attack runtimes actually claimed: **≤1 hour** (WPA-TKIP, full packet injection/decryption) and **75 hours** (TLS cookie, 94% success) — [Vanhoef & Piessens, USENIX 2015](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef) (peer-reviewed).
- Attack runtimes in the WEP lineage: **<60 seconds** of computation once ≤40,000 frames are captured — [PTW, ePrint 2007/120](https://eprint.iacr.org/2007/120.pdf) (peer-reviewed). The latency constraint is *capture*, not compute.
- Search-shaped workload sizing: 26^8 ≈ 2.1×10^11 candidates per network at 790,436 pwd/s = 33 days; 5.7 h on a 48-FPGA cluster — [Kammerstetter et al. §6.3](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed).
- GPU-side ceiling for the SHA-1-bound search: ~2.66×10^6 pwd/s per RTX 4090 in 2025 — [hashcat benchmark](https://hashcat.net/forum/thread-13338.html) (grey literature).
- Architectural statement of the RC4 bottleneck on GPUs: parallelization requires reworking the algorithm, exploiting **constant + shared memory** for S-box/key residency and **resolving bank conflicts** — [GB-RC4, IEEE IGCC 2016](https://ieeexplore.ieee.org/document/7892594/) (peer-reviewed).
- TKIP requires a fresh RC4 key per frame (key mixing with the IV/TSC before the RC4 KSA), so bulk decryption has **no KSA amortization across frames** — [Wikipedia: TKIP](https://en.wikipedia.org/wiki/Temporal_Key_Integrity_Protocol) (tertiary; consistent with 802.11i) and [Beck & Tews](https://dl.aircrack-ng.org/breakingwepandwpa.pdf).
- Deprecation context that sets the "why bother" bar: TKIP was resolved deprecated by IEEE in **January 2009**, formally deprecated in the **2012** revision of 802.11, and 802.11n caps TKIP traffic at 54 Mbps — [Wikipedia: TKIP](https://en.wikipedia.org/wiki/Temporal_Key_Integrity_Protocol); WEP was superseded by 802.11i/WPA2 in 2004 — [Wikipedia: WEP](https://en.wikipedia.org/wiki/Wired_Equivalent_Privacy); TLS RC4 prohibited by [RFC 7465 (2015)](https://www.rfc-editor.org/rfc/rfc7465.txt).

### Inferences
- The honest framing for a related-work section: RC4 is *legacy* in every deployed protocol (WEP dead 2004–2006, TKIP deprecated 2009/2012, TLS RC4 prohibited 2015), so the throughput demand comes from **forensic/retrospective analysis of captured legacy traffic and from research campaigns that need to characterize the cipher**, not from live interception. That framing is also what makes the work publishable.
- A defensible requirement statement: to make bias-campaign work interactive, an implementation needs **10^1–10^2 GB/s of keystream** (2^40 bytes in seconds-to-minutes); to make raw RC4 search competitive with SHA-1-bound tools it would need **10^9–10^10 KSA/s**, which is 2–3 orders of magnitude above what a single GPU RC4 kernel plausibly achieves given 256 dependent byte-swaps per key. That gap is the research opportunity.
- Where RC4 speed *is not* the bottleneck: NOMORE (data-bound), PTW (capture-bound), WPA2-PSK (SHA-1-bound), and any attack whose cost is statistics rather than cipher evaluation. The report should say so explicitly to avoid over-claiming.

### Gaps
- No citable source states a target "RC4 keys/s" or "GB/s" requirement for GPU attack pipelines; the numbers above are my derivations from cited budgets and must be presented as such.
- No measurement of achieved GPU RC4 KSA/s in any attack pipeline (see §4 gaps) — so "2–3 orders of magnitude short" is an estimate, not a measured deficit.

---

## 6. Ethical/legal framing typical in this literature

### Takeaway
The field's standard justification is **defensive**: demonstrate practical breaks to force protocol deprecation, publish after vendor/CERT coordination, and release tooling as auditable open source for network owners testing their own deployments. Concrete, citable instances of this framing exist in the primary sources (ISP/CERT reporting in the FPGA paper, GPL + explicit non-endorsement in pyrit, standards-track prohibition citing the academic results in RFC 7465).

### Cited Findings
- pyrit's README carries an explicit non-endorsement disclaimer alongside a copyleft licence: "The author does not encourage or support using *Pyrit* for the infringement of peoples' communication-privacy. The exploration and realization of the technology discussed here motivate as a purpose of their own; this is documented by the open development, strictly sourcecode-based distribution and 'copyleft'-licensing." — [pyrit README](https://github.com/JPaulMora/Pyrit/blob/master/README.md) (grey literature, primary tool doc).
- The CHES 2016 WPA2 paper frames its real-world impact study as coordinated disclosure: "Due to the severe security implications and the high number of private networks involved, we already reported the problem to the ISP and are currently in the process of reporting it to the national CERT team as well." — [Kammerstetter et al., §6.3](https://ar5iv.labs.arxiv.org/html/1605.07819) (peer-reviewed).
- The same paper justifies publishing full internals ("we believe that we are the first to present the internals of a highly optimized and fully pipelined FPGA WPA2 password recovery system") on the grounds that the fastest prior system was proprietary and therefore unauditable — [abstract](https://eprint.iacr.org/2016/547) (peer-reviewed).
- Standards bodies absorb the academic results as the formal justification for prohibition: RFC 7465's Introduction cites the bias papers and converts them into a MUST NOT — [RFC 7465](https://www.rfc-editor.org/rfc/rfc7465.txt) (standard).
- Deprecation timeline that the attack literature claims credit for: WEP→802.11i/WPA2 (2004), IEEE deprecation resolution for TKIP (Jan 2009), formal 802.11 deprecation (2012), TLS RC4 prohibition (2015) — [Wikipedia: TKIP](https://en.wikipedia.org/wiki/Temporal_Key_Integrity_Protocol), [Wikipedia: WEP](https://en.wikipedia.org/wiki/Wired_Equivalent_Privacy), [RFC 7465](https://www.rfc-editor.org/rfc/rfc7465.txt).
- Venue norms: USENIX Security/NDSS/CCS papers on wireless attacks routinely carry disclosure statements; the NOMORE work was published with an accompanying site and slide deck aimed at operators — [rc4nomore.com](https://www.rc4nomore.com/), [USENIX 2015 entry](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef) (grey literature + peer-reviewed).
- Dual-use tooling is discussed in the literature as an accepted artefact class, with academic papers citing tools (aircrack-ng, pyrit, oclHashcat/hashcat) as legitimate prior work rather than as neutral utilities — e.g. [Kammerstetter et al. §2](https://ar5iv.labs.arxiv.org/html/1605.07819) cites aircrack-ng, pyrit, oclHashcat and Elcomsoft EWSA in the related-work section.

### Inferences
- The reusable formula for an implementation-paper ethics statement: (1) all schemes attacked are already deprecated/prohibited, so the work cannot weaken a live deployment; (2) the contribution is throughput characterization of a legacy primitive, useful defensively for audit and for retirement decisions; (3) artefacts are open source under copyleft with an explicit non-endorsement clause; (4) any real-world exposure found is reported to the operator and national CERT before publication.
- Papers avoid operational detail in the *narrative* while publishing code; the split is "method described, weaponized automation in the repository". A literature-review treatment should mirror that: describe cost models, not procedures.

### Gaps
- No source found that surveys **legal** treatment (CFAA/EU Directive 2013/40, wiretap statutes) of RC4 attack tooling; the field's papers discuss ethics/disclosure but not jurisdiction-specific legality. If the report needs a legal paragraph it must cite separate legal scholarship, which I did not cover.
- No quantitative study of whether publishing these tools measurably increased attacks; any claim of harm or benefit would be unsupported.

---

**Cross-cutting notes for the report writer** (not a findings section)

1. **Do not equate WPA guess rates with RC4 rates.** Use hashcat/CHES numbers for the PBKDF2 pipeline and keep them in a separate sentence from any RC4 throughput claim.
2. **The strongest quantitative spine** available: 16,396 SHA-1 compressions/candidate → 62 k pwd/s on a GTX 770 (2016) → 2.66 M pwd/s on an RTX 4090 (2025) → 790 k pwd/s on a 36-FPGA cluster at 254 W → 33 days/network for 26^8. All from two sources ([CHES 2016](https://ar5iv.labs.arxiv.org/html/1605.07819), [hashcat 2025](https://hashcat.net/forum/thread-13338.html)).
3. **Strongest RC4-specific citations** are thin: [GB-RC4 (IGCC 2016)](https://ieeexplore.ieee.org/document/7892594/) for GPU kernel design, [RFC 7465](https://www.rfc-editor.org/rfc/rfc7465.txt) for the compute budget, [AlFardan et al. 2013](https://cr.yp.to/streamciphers/rc4biases-20130708.pdf) and [Vanhoef & Piessens 2015](https://www.usenix.org/conference/usenixsecurity15/technical-sessions/presentation/vanhoef) for bias-campaign scale. Say plainly that measured GPU RC4 throughput in an attack pipeline is unpublished.
4. **Correct the 3072-byte-drop premise** gently but explicitly (see §1 Gaps). Suggested wording: "Hardened RC4 variants that discard the first 3,072 keystream bytes have been proposed as WEP repairs [Green]; no deployed WPA/TKIP key-search pipeline performs such a drop, and the standard WPA-PSK search invokes no RC4 at all."
5. **Grey literature to label as such:** hashcat benchmarks, pyrit docs, coWPAtty page, Bar Mitzvah Black Hat whitepaper, rc4nomore.com, Matthew Green's blog.
