# Stage 8 performance comparison

Revision e5340db53b458998653231cb389a55cb38a9ddac; 2026-10-22.

Six sequential rendered measurements, three per resolution, using unchanged tools/benchmark.ps1:
`-Resolution 720` or `1080`, `-Seconds 20`. Each has a 1 s warm-up plus 0.05 s arm wait,
five menu roundtrips, fifteen restarts and simulated pause/focus checks. Sample workload:
keyboard-source armed 20% throttle, zero rate demand, not manual radio flight.
Godot 4.7.2, Jolt 120 Hz, GL Compatibility, windowed, vsync mode 1,
Ryzen 5 4600H / GTX 1650 reported by Godot. Power plan, AC state, editor activity
and actual refresh rate were not recorded; comparison is indicative, not controlled certification.

Two initial 720p runs (225156-4d3a1f03 and 225221-e2b5b9b5) overlapped validation
and are excluded. Validation ended at 22:52:33, before the first included run at 22:52:46.

| Resolution/run | FPS | Mean ms | p95 ms | p99 ms | 1% low FPS | Physics mean ms | WS / private / peak MiB |
|---|---:|---:|---:|---:|---:|---:|---|
| (1280, 720)/225246 | 120.000 | 8.333 | 9.060 | 9.354 | 104.129 | 1.043 | 234.21 / 288.16 / 234.70 |
| (1920, 1080)/225310 | 120.000 | 8.333 | 9.136 | 9.418 | 105.241 | 1.014 | 258.74 / 329.21 / 259.22 |
| (1920, 1080)/225335 | 120.000 | 8.333 | 9.152 | 9.400 | 105.024 | 0.998 | 258.24 / 329.62 / 258.92 |
| (1920, 1080)/225400 | 120.000 | 8.333 | 9.121 | 9.474 | 104.089 | 1.012 | 257.49 / 327.66 / 257.97 |
| (1280, 720)/225432 | 120.000 | 8.333 | 9.058 | 9.379 | 105.119 | 1.044 | 234.89 / 289.08 / 235.75 |
| (1280, 720)/225457 | 120.000 | 8.333 | 9.092 | 9.492 | 103.071 | 1.074 | 235.77 / 289.53 / 236.38 |

Comparison below uses the arithmetic mean of three per-run statistics (not pooled percentiles).

| Metric | Stage 6 720p | Stage 8 720p | Stage 6 1080p | Stage 8 1080p |
|---|---:|---:|---:|---:|
| Engine FPS | 120.000 | 120.000 | 120.000 | 120.000 |
| Mean ms | 8.333 | 8.333 | 8.333 | 8.333 |
| p95 ms | 9.127 | 9.070 | 9.139 | 9.136 |
| p99 ms | 9.402 | 9.408 | 9.484 | 9.431 |
| Estimated 1% low FPS | 104.430 | 104.106 | 103.840 | 104.785 |
| Physics mean ms | 1.102 | 1.054 | 1.076 | 1.008 |
| Working set MiB | 228.720 | 234.956 | 252.380 | 258.155 |
| Peak WS MiB | 232.610 | 235.608 | 256.230 | 258.706 |

Stage 6 reference is the single-run table in PERFORMANCE_VALIDATION.md, not a three-run distribution.
No sustained engine frame-time regression is indicated at this cap. Small changes cannot be
attributed to flight code under these measurement conditions. Process memory differs from
Stage 6; these endpoint snapshots cannot establish a leak or its cause. Current tracked
flight population is 97 nodes / one rigid body per checkpoint, invariant across five cycles
(Stage 6 was 87 nodes). Later input-selection UI adds scene objects; no progressive growth.
No nonfinite state or lifecycle failure occurred. No retuning or optimization is justified.

Engine process-frame wall intervals are not GPU timings or display presentation.
1% low is 1000/mean(slowest 1% intervals), with about 2400 samples/run.
Physics monitor is sampled per render callback. Windows memory is a single post-sample
process snapshot; peak includes startup. CPU/GPU utilization, VRAM and display-presented
FPS are unavailable. Manual turns, radio latency, long sessions and thermal behavior remain
separate checks. If a reproducible stutter or memory-growth trend appears, profile that
specific sequence before changing rendering, allocations or flight settings.

Raw reports (Git-ignored):
- generated/automation/benchmark-20261022-225246-356e2a6f/report.json
- generated/automation/benchmark-20261022-225310-1e5f3b55/report.json
- generated/automation/benchmark-20261022-225335-a285bb3f/report.json
- generated/automation/benchmark-20261022-225400-f2f1991e/report.json
- generated/automation/benchmark-20261022-225432-898acebb/report.json
- generated/automation/benchmark-20261022-225457-2ab52ee3/report.json
