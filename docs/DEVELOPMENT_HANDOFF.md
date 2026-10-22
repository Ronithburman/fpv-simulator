# Development handoff

- Milestone: Stage 7C calibrated radio-to-Acro integration implemented; manual
  Boxer flight verification is the next required checkpoint. No Stage 8.
- Starting state: clean feature/main-menu. User confirms Stage 7A/7B real Boxer
  detection, calibration, direction, profile loading and hotplug checks passed.
- New: scripts/flight/session/radio_flight_input.gd, flight_input_selector.gd
  (+UIDs); tests/radio_flight_tests.gd (+UID); docs/RADIO_FLIGHT.md.
- Modified: playable_flight_session.gd, tests/validate.ps1, this handoff.
  No commits/pushes. Menu, keyboard adapter, arming supervisor, physics/gains,
  calibration schema, renderer/Jolt and project settings unchanged.
- Keyboard default each session. Escape exposes device/profile pickers with an
  explicit Apply action. Radio is sampled at body.sampled before existing Acro
  adapter; saved normalization feeds roll/pitch/yaw and direct throttle.
- Space arms manually at <=0.5% calibrated throttle. Invalid/disconnected input
  disarms immediately through existing gates. No fallback or automatic reconnect
  selection. Pause/focus/reset/exit clear commands and pending arm requests.
- Fixed test-discovered arm/disarm ordering at selection and immediate resume:
  clear radio availability, consume pending disarm, then accept manual arm only
  with a fresh valid low-throttle sample. No supervisor or gain changes.
- Rendered radio checks: 78 PASS, zero warnings, generated/automation/
  stage7c-resume-fixed-rendered.*.log. Existing rendered keyboard smoke: 22 PASS,
  stage7c-keyboard-rendered.*.log. Both 720p/1080p radio captures inspected;
  expanded pause selector now uses a bounded anchored panel with scrolling.
- Reproduce: .\tools\dev.ps1 -Task Validate; individual radio test:
  Godot --headless --path C:\projects\fpv-simulator --script res://tests/radio_flight_tests.gd
  Omit --headless for rendered tests. Outputs stay in generated/automation.
- Final full validation PASS: headless import, all Stage 1-7B regressions and
  72 Stage 7C checks, zero failures. Report:
  generated/automation/20261022-221854-49907b90/SUMMARY.md. git diff --check PASS.
- Manual: follow docs/RADIO_FLIGHT.md, F5 -> Free Flight -> Escape -> select
  device/profile -> Apply -> Resume -> low throttle -> Space. Check direction,
  flight, unplug while armed, explicit reconnect selection and menu reentry.
- Limits: GUID/name not unique physical identities; no USB report timestamps or
  reliable silent-driver-freeze detection in Godot Input. Runtime tick freshness
  is checked, but this is not a hardware heartbeat. No radio switch arming.
  Profile picker reads only; no automatic profile/device selection or persistence
  of active source across sessions. Real Boxer flight is NOT yet verified here.
- Next: complete manual hardware safety/flight verification and review diff
  before committing or planning any further milestone.
