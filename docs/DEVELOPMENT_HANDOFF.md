# Development handoff

- Milestone: M2 Stage 3 Acro rate controller and arming supervisor implemented;
  awaiting review. Stage 4 has not started.
- Starting state: clean feature/main-menu; Stage 1/2 already committed by user.
- Uncommitted scope: four scripts under scripts/flight/control/ (+UIDs), two
  Stage 3 test scripts (+UIDs), isolated rig adapter wiring, body reset signal,
  validation-suite extension, FLIGHT_MODEL and this handoff. No commit/push.
- Preserved: main menu, Stage 1 parameters/math, Stage 2 force/motor integration,
  GL Compatibility, Jolt and 120 Hz settings. No keyboard/radio/playable flight.
- Reproduce: `.\tools\dev.ps1 -Task Validate` from project root.
- Final logs: generated/automation/20261018-164725-f60c7300/SUMMARY.md and
  project-validation.stdout.log (includes JSON measurements).
- PASS: headless import, main-menu regressions, 2,186 Stage 1 checks,
  1,237 Stage 2 checks, 5,105 Stage 3 pure checks, 2,912 Stage 3 Jolt checks.
- Standalone rig headless check PASS, zero warnings; logs:
  generated/automation/stage3-isolated-scene.*.log.
- Measured +/-0.35 stick steps (2 s): roll/pitch 10-90% rise 0.142 s,
  yaw 0.175 s; overshoot 4.14/4.12/3.51%; 5% settling 0.20/0.20/0.25 s.
  Final errors about -0.0123/-0.0126/-0.0134 rad/s, not asymptotic claims.
- Known failures: none outstanding. Fixed test-script type inference issues and
  an anti-windup roundoff edge case; earlier sandbox Windows access failure was
  resolved through authorized validation. Default gains/physics were not retuned.
- Manual review pending: isolated rig scene (F6), settings, code and docs. Rig
  stays disarmed without explicit test commands. No manual flight-feel claim.
- Next action: review Stage 3 before approving Stage 4 input/session lifecycle,
  safe arming/reset/focus-loss policy, and simple camera/telemetry. Do not connect
  gameplay to the main menu or implement calibration without explicit scope.
