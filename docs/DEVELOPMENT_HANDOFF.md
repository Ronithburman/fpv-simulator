# Development handoff

- Milestone: M2 Stage 2 isolated Jolt integration complete, awaiting review.
- Starting state: clean feature/main-menu. No commit/push performed.
- Uncommitted scope: new drone adapter/graybox/body and isolated rig scenes,
  integration tests, 120 Hz project setting, validation-suite extension and docs.
- Preserved: Stage 1 modules/parameters, main menu, GL Compatibility and Jolt.
- Last validation: Godot 4.7.2 import, menu regression, 2,186 math checks,
  1,237 integration checks PASS; standalone rig headless launch PASS.
- Reproduce: `.\tools\dev.ps1 -Task Validate`.
- Logs/measurements: generated/automation/20261018-025810-e8f9d45e/;
  standalone scene logs: generated/automation/stage2-rig-scene-check.*.log.
- Hover: 10 s, 0.0 m drift at float precision; vertical velocity 7.34e-6 m/s.
- Known failures: none outstanding. Initial sandbox validation failed on Windows
  settings/certificate access; authorized run passed. Reset force timing and
  local graybox arm orientation issues were investigated and fixed (FLIGHT_MODEL).
- Manual: open scenes/flight/isolated_drone_rig.tscn and F6 to inspect disarmed
  graybox drop onto slab. F5 still opens main menu. No flight controls available.
- Next: review Stage 2 before approving Stage 3 rate controller, mixer feedback
  and arming supervisor. No keyboard/radio adapter or menu connection yet.
