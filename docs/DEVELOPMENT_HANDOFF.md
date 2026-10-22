# Development handoff

- Milestone: Stage 8 flight-quality baseline documented and verified. Stop for review;
  no Stage 9, commits or pushes. Starting Git state clean feature/main-menu at
  e5340db53b458998653231cb389a55cb38a9ddac.
- User confirms real Boxer flight successful: good throttle, predictable axes,
  comfortable FPV camera. New systematic pilot checklist remains unperformed.
- Created docs/FLIGHT_BASELINE.md, FLIGHT_BASELINE_PERFORMANCE.md and
  FLIGHT_PILOT_TEST.md. Updated this handoff only. No production, parameter,
  controller, camera, physics, project configuration, test or automation edits.
- Existing test coverage satisfies all requested flight regressions; no duplicate
  tests added. tools/dev.ps1 -Task Validate PASS: headless import, menu, Stage 1-7C
  including zero-rate arrest/no leveling, signs, anti-windup, radio safety/lifecycle,
  keyboard/camera and finite sustained state. Zero failures/engine warnings.
  Logs: generated/automation/20261022-225131-fae509ff/SUMMARY.md.
- Benchmarks: six included sequential rendered20s runs (three per resolution),
  existing warm-up/workload. Two preliminary720p runs overlapped validation and
  were excluded/replaced. All runs completed; included report paths and conditions
  are in FLIGHT_BASELINE_PERFORMANCE.md. No persistent processes created.
- Three-run means 720p/1080p: engine120/120FPS, frame8.333/8.333ms,
  p99 9.408/9.431ms, estimated1%low104.106/104.785FPS,
  physics1.054/1.008ms, working set234.956/258.155MiB. Near Stage6 timing;
  memory snapshots ~6MiB higher. Counts97nodes/1body remain constant per cycle.
- Limits: engine timing is not presented/GPU FPS; utilization/VRAM unavailable.
  Power/AC/editor/refresh conditions not recorded. No driver-heartbeat guarantee,
  radio latency measurement, long-session leak conclusion or new realism claim.
- Reproduce: .\tools\dev.ps1 -Task Validate; sequential
  .\tools\benchmark.ps1 -Resolution 720 -Seconds 20 and -Resolution 1080 -Seconds 20,
  three times each after validation finishes. git diff --check PASS.
- Known new gameplay problems: none observed. No tuning justified. Next: review
  documentation and complete FLIGHT_PILOT_TEST.md with Boxer, especially real
  Alt-Tab/unplug and longer-session checks. Preserve baseline pending evidence.
