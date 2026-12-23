# Paper TODO

## Profiler evidence (Nsight Compute)
Back the claims in Sect. 4.2, 4.3 and 4.5 with measured counters, for the kernel before and after each relevant optimization:
- [x] Achieved occupancy after moving the state to shared memory: 22.9% measured on the final kernel (Sect. 6.2, Table 5).
- [ ] (final vertical layout done in Sect. 6.2; thread-major and padded still unprofiled) Shared-memory bank conflicts (`l1tex__data_bank_conflicts_pipe_lsu_mem_shared`) for the thread-major, padded and vertical layouts.
- [ ] Warp stall reasons and issue rate before and after the two-step ILP transformation, to show the shorter dependency chain.
- [ ] Optionally, the SASS of the KSA loop body before and after Optimization 6.

## Statistics
- [x] Report the number of repeats for every value in Tables 2 and 4 (n=10, interleaved rounds; raw data in search/reports/stats-2026-12-22/).
- [x] Add standard deviation or min/max for Tables 2 and 4.
- [x] CPU power for `multithread.c` in Table 4: measured with RAPL (perf stat, 3 runs): 214 W package, 1209 nJ/key. The old ~28 W was GPU idle power.

## Front matter
- [ ] Fill in `\author`, `\authorrunning` and `\institute`.
