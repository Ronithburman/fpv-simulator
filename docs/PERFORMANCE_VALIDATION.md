# Performance baseline and 15-minute manual check

From PowerShell 7 in C:\projects\fpv-simulator:

```powershell
.\tools\dev.ps1 -Task Validate
.\tools\benchmark.ps1 -Resolution 720 -Seconds 20
.\tools\benchmark.ps1 -Resolution 1080 -Seconds 20
# Separate headless stability data; never compare as GPU gameplay FPS:
.\tools\benchmark.ps1 -Headless -Seconds 3
```

Each benchmark is bounded to 110 seconds, has five menu/flight cycles and fifteen
restarts, pause/resume and simulated focus events, plus an armed steady-throttle
sample after warm-up. Seconds may be 3–30. Reports/logs have unique directories
under generated/automation/benchmark-*. No gameplay scripts are instrumented.
Run benchmarks sequentially, on AC power, with other games/benchmarks closed.
Keep the game visible and focused, avoid moving windows, and record refresh rate,
power plan, other running programs and whether an editor was open. Repeat each
resolution three times for decisions; a single sample is only an initial baseline.

Frame intervals use Time.get_ticks_usec between engine process_frame callbacks.
Average/median and nearest-rank p95/p99 are engine-loop wall times, not GPU timings
or actual monitor presentation. FPS is engine-reported. A 1% low estimate uses
1000 / mean(slowest 1% frame intervals), only with >=1000 samples; otherwise null.
Physics timing uses Performance.TIME_PHYSICS_PROCESS in milliseconds, sampled
per render callback (values may repeat; it is not a per-physics-step trace).
Simulation progress uses the drone tick counter /120 divided by elapsed wall time.
Windows WorkingSet64, PrivateMemorySize64 and PeakWorkingSet64 are read once after
the sample using Get-Process. They are process measurements, not total system RAM
or VRAM. Peak working set includes startup/transitions. Engine static memory is
separately labeled. CPU/GPU utilization, VRAM, GPU frame times and actual display
presentation are unavailable. Do not infer GPU headroom from these values.

Transition timings include scene readiness plus four process frames, and therefore
include frame pacing. Node and rigid-body counts are checked at settled flight
checkpoints and after restarts; they do not prove absence of resource/native leaks.
Focus changes in automation call the public session lifecycle API; real Windows
Alt-Tab behavior still requires the manual check below. Results are diagnostic,
not a certified 60 FPS performance acceptance test.

## Fifteen-minute check

1. Minutes 0–2: open project.godot in Godot and press F5. Choose Free Flight.
   Open Godot's Debugger > Monitors while the game is running; locate FPS,
   process/physics times and memory. The prototype HUD does not have an FPS counter.
   For standalone FPS diagnostics use the benchmark reports above. Open Windows
   Task Manager (Ctrl+Shift+Esc), Details, find the running Godot game PID (separate
   from the editor); enable Working set and Commit size columns. Note starting RAM.
2. Minutes 2–5: at zero throttle press Space to arm, increase W gently toward
   ~20% throttle. S reduces it. Arrows pitch/roll, A/D yaw. Note delayed/stuck input,
   oscillation, crashes and stutters. Keyboard behavior is not radio validation.
3. Minutes 5–8: press C to compare FPV and chase views. Turn gently and inspect
   visible judder. Adjust [/] camera tilt. Note camera, resolution and FPS when
   stutters occur; do not equate a smooth FPS average with smooth frame pacing.
4. Minutes 8–10: Escape pauses and disarms. Resume must stay disarmed. Arm again,
   Alt-Tab away and back: commands/throttle should clear, the session should stay
   paused and disarmed, and held flight keys should need release. Never expect
   automatic rearming. Verify reset with R clears motion and commands.
5. Minutes 10–13: return to Main Menu, re-enter Free Flight five times. Confirm
   Free Flight focus, fresh zero throttle and disarmed startup every time.
6. Minutes 13–15: record final RAM, close the session and check its process exits.
   Repeat at 720p and 1080p if possible. Export/save profiler information or a short
   screen recording using existing Windows facilities if a problem occurs.

Report: Git revision, Windows/Godot versions, resolution, power/refresh settings,
steps, expected/actual result, camera, approximate timestamp, FPS/RAM readings,
benchmark report path, and crash/error text. Do not paste entire logs into prompts;
attach the report and the relevant error tail. Manual review has not been automated.

## Initial local measurements (2026-10-18)

Godot 4.7.2 official development executable, Windows, GL Compatibility, Ryzen 5
4600H and GTX 1650 identified by Godot. Windowed, vsync mode 1, normal project
settings, 20 s sample after warm-up; five lifecycle cycles before each sample.
Reference system RAM is user-specified 8 GB, not queried by this tool. No utilization
or actual refresh/presentation measurement was made. Workload is an armed 20%
collective, zero-rate-command session, not an active manual flight or stress limit.

| Metric | 1280x720 | 1920x1080 |
|---|---:|---:|
| Engine-reported FPS | 120 | 120 |
| Mean frame interval ms | 8.333 | 8.333 |
| Median ms | 8.291 | 8.292 |
| p95 ms | 9.127 | 9.139 |
| p99 ms | 9.402 | 9.484 |
| Estimated 1% low engine FPS | 104.43 | 103.84 |
| Mean physics monitor ms | 1.102 | 1.076 |
| Working set snapshot MiB | 228.72 | 252.38 |
| Peak working set MiB | 232.61 | 256.23 |
| Simulation/wall ratio | 1.000044 | 1.000028 |
| Transition ready+4frames range ms | 33.32–48.37 | 33.18–44.63 |

Reports: generated/automation/benchmark-20261018-181728-c46e0038/report.json
and benchmark-20261018-181853-6cecd2b5/report.json. Both sampled about 2400
frames; five flight checkpoints each had 87 nodes and one drone body. No tracked
node growth or nonfinite state observed. Early reports also contain an irrelevant
1%-low field inside physics_process_monitor; ignore it. The runner now omits this
field from physics timing summaries. Rendering frame statistics are unaffected.

Priorities from evidence: no rendering or physics tuning is justified by this short
capped sample. First complete the manual session, repeat benchmarks, and compare
frame-time outliers during turns/camera changes. If long-run RAM grows, collect
resource/object and per-cycle process memory before proposing pooling or cleanup.
Thin grid lines visibly alias in existing captures; that is a presentation issue,
not evidence of a measured performance bottleneck. No optimization was applied.
