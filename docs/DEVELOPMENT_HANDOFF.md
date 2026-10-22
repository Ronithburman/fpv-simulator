# Development handoff

- Milestone: Stage 7B calibration, normalization and versioned local profiles
  implemented; waiting for manual hardware verification. No Stage 7C.
- Starting state: clean feature/main-menu; user confirms Stage 7A real Boxer test.
  Reference mapping yaw3/throttle2/roll0/pitch1 is documented, not hardcoded.
- New: scripts/input/calibration/{radio_profile,radio_calibration,
  radio_profile_store,radio_calibration_view}.gd (+UIDs),
  scenes/diagnostics/radio_calibration.tscn, tests/radio_calibration_tests.gd (+UID),
  docs/RADIO_CALIBRATION.md. Modified tests/validate.ps1 and this handoff.
- Reuses Stage 7A scene script by inheritance; original detection/keyboard/flight,
  arming, physics, gains, main menu, Jolt and renderer unchanged. No commit/push.
- Launch calibration scene F6; choose device and profile name, then each channel:
  Begin/move one axis/Confirm/sweep endpoints/Capture signed center/Finish.
  Verify Reverse/deadzone and normalized preview; scroll for Save/Cancel/Reset/load.
- Profiles: user://controller_profiles, schema1 JSON, unique immutable revisions
  via flushed temp+rename. Explicit device and profile load; no identity auto-match.
- Validation: tools/dev.ps1 -Task Validate PASS, headless import and Stage 1–7A
  regressions plus45 simulated 7B checks. Logs:
  generated/automation/20261022-212231-9cf4ab6b/SUMMARY.md.
- Final presentation-only changes retested with rendered45-check run, zero
  warnings; logs generated/automation/stage7b-final-ui.*.log. 720p/1080p captures
  inspected at generated/automation/calibration-<resolution>.png. Diff check PASS.
- Resolved: JSON integer fields reload as floats (canonicalized after validation),
  and corrupted JSON convenience parser logged errors (quiet parser now used).
- Manual pending: Boxer endpoint/center/direction workflow, persistence/reload,
  unplug/reconnect and both-device ambiguity. Pocket when available. The new
  calibration workflow is NOT hardware-verified despite prior Boxer detection.
- Limitations: single center sample, observed travel only after Confirm, scrolling
  UI, no profile pruning/overwrite, no stable physical identity guaranteed.
- Next: follow RADIO_CALIBRATION.md hardware guide and review before approving
  Stage 7C's explicit source selection and integration through existing arming gate.
