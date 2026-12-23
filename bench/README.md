# Benchmark artifacts for the paper

Everything needed to reproduce Tables 2 and 4 of the paper
(4-byte key, all 2^32 keys, drop 0, 10-symbol target, early exit).

## Contents

| Path | What it is | Paper |
|---|---|---|
| `kernels/stage1.cu` … `stage5.cu` | The kernel after Optimizations 1–5 | Table 2, rows 1–5 |
| `kernels/main_T1.cu`, `main_T2.cu`, `main_T3.cu` | `../main.cu` with `PRINT` off and target T1/T2/T3; row 6 of Table 2 and the `main.cu` row of Table 4 | Tables 2, 4 |
| `hashcat/hashcat-v8.1.0-m33500-32bit.patch` | Patch that makes hashcat mode 33500 search a 32-bit key space | Table 4 |
| `hashcat/hc4_T*.hash`, `known32.hash` | Non-matching targets and a control record (key `hash`) | Table 4 |
| `ports/office4.py` | Pure-RC4 port of the `gpu-rc4-40-office` OpenCL kernel (MD5/Excel parts removed) | Table 4 |
| `ports/rc4_crack_cuda-kernel.patch` | Patch adapting `rc4_crack_cuda`'s `kernel.cu` to the 4-byte key and 10-symbol target | Table 4 |
| `cpu/multithread_T1.c` | `../multithread.c` with drop 0 and target T1 | Table 4 |
| `run_stats.py` | Benchmark driver: 10 interleaved rounds, power phase, CPU runs | Tables 2, 4 |

Targets (10 keystream bytes, unreachable by any 4-byte key):

- T1 = `de ad be ef 01 23 45 67 89 ab`
- T2 = `13 37 c0 de 5a 5a a5 a5 42 42`
- T3 = `9e 37 79 b9 7f 4a 7c 15 8d 6f`

## Build

```sh
mkdir -p bin
for s in stage1 stage2 stage3 stage4 stage5 main_T1 main_T2 main_T3; do
  nvcc kernels/$s.cu -o bin/$s -O3 -arch=native
done
clang cpu/multithread_T1.c -march=native -O3 -o bin/multithread_T1 -lm -lpthread
```

**hashcat** (v8.1.0, commit `9907c5c`):

```sh
git clone https://github.com/hashcat/hashcat && cd hashcat
git checkout 9907c5c1748b4a5bafd1323004712c72b60de15d
git apply ../bench/hashcat/hashcat-v8.1.0-m33500-32bit.patch
make
```

**rc4_crack_cuda**: clone <https://github.com/morningForever/rc4_crack_cuda>,
apply `ports/rc4_crack_cuda-kernel.patch` to its `kernel.cu`, then build it
into `bin/morning_T1` with `nvcc kernel.cu -o bin/morning_T1 -O3 -arch=native`.
Only the patch is included here, because the upstream license is not stated.

**gpu-rc4-40-office**: clone <https://github.com/duanfeihongo/gpu-rc4-40-office>
(MIT) and point `GPU_RC4_OFFICE_DIR` at it; `ports/office4.py` uses its
`excelrc4.opencl` launcher. Requires PyOpenCL.

## Run

```sh
HASHCAT=/path/to/hashcat/hashcat GPU_RC4_OFFICE_DIR=/path/to/gpu-rc4-40-office \
  python3 run_stats.py 10 10     # 10 GPU rounds, 10 CPU repeats (~35 min)
```

Each run is appended to `results.jsonl` as one JSON line (rate in Mkeys/s,
or G output bytes/s for OpenSSL, plus `nvidia-smi` samples). The power phase
runs each GPU implementation back to back for at least 20 s and keeps the
steady-state samples.

CPU package power was measured separately with RAPL (needs root):

```sh
sudo perf stat -a -e power/energy-pkg/ -r 3 bin/multithread_T1
```

The raw data behind the published tables is in
`../search/reports/stats-2026-12-22/`.
