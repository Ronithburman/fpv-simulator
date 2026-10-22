# Stage 7B — radio calibration and profiles

Launch scenes/diagnostics/radio_calibration.tscn with F6. This isolated scene
inherits Stage 7A detection, device selection, metadata, polling and hotplug logic.
No flight scene, radio arming, button assignment or Stage 7C routing is present.
Use mouse/keyboard for UI; joystick events are consumed by the diagnostic base.
Scroll down to reach preview, Save/Cancel/Reset and profile controls at 720p.

## Beginner workflow (Boxer, then Pocket)

1. Put the powered radio in its supported USB joystick mode, connect a data cable,
   and launch with F6. The device picker starts at No device selected. Select the
   Boxer by name/runtime ID. Its name/GUID/available metadata and raw axes appear.
   Type a profile name, for example Boxer Mode 2. No profile is automatically used.
2. Choose Throttle. Press Begin axis detection, then move ONLY the left vertical
   stick through its travel. Candidate should show the changing axis index.
   The user verified Boxer reference is throttle2, yaw3, roll0, pitch1; this is
   informational and not applied by code. Pocket/firmware mappings may differ.
3. Press Confirm candidate axis. If multiple axes moved similarly or an axis is
   already used, confirmation is rejected: Begin again and isolate one movement.
4. AFTER confirmation, slowly sweep the assigned stick fully to BOTH endpoints.
   Captured min/max should separate by at least0.2 raw units. Throttle does not
   need a released center; put it at minimum afterward. Press Finish channel.
5. Choose Yaw. Begin, move left-horizontal only, Confirm, then sweep BOTH ends.
   Release to the normal center and press Capture released stick center. Press
   Finish channel. Repeat Roll (right-horizontal) and Pitch (right-vertical).
   Signed channels need at least0.1 raw travel on EACH side of captured center.
6. A complete profile name and all four channels produce a calibrated numeric
   preview. Before that, INVALID explains missing data. Verify throttle is0 at
   physical low and1 at high. If backwards, select Throttle and check Reverse.
   Do not use Capture center on throttle; its deadzone remains zero.
7. For signed axes, released sticks should show0. Right roll and right yaw should
   show positive values; left negative. Pitch stick forward (nose-down) should be
   positive, back negative. Select that channel and use Reverse as needed. No
   universal sign convention for raw radio axes is assumed. The centered deadzone
   defaults to0.02 and is adjustable0–0.2; it is applied after asymmetric scaling.
8. Press Save new profile revision. Status shows the user:// filename. It creates
   a NEW immutable revision every time and preserves old saved versions. Save
   rejects incomplete/invalid calibration. No controller becomes a flight source.
9. Close and reopen F6. Explicitly select the connected device. In the saved
   profiles dropdown, select the desired name/revision suffix and click Load
   selected profile for explicitly selected device. This button explicitly binds
   that profile for preview only; verify ALL directions/ranges on this device.
   Names/GUIDs are hints, not a proof that the profile belongs to that radio.
10. Disconnect while moving a stick: active selection, draft channels and output
    must clear. Reconnect must stay unselected. Select the device and explicitly
    load again. Cancel clears the draft and selection; Reset clears only the draft.
    Neither deletes saved profiles. Repeat the procedure independently for Pocket,
    using a different profile name. With both radios connected select each manually.

The user's earlier Boxer detection/mapping observation is accepted as reference.
This new calibration workflow has NOT been manually hardware-verified. Single
center samples require a still stick; no averaging, hysteresis or automated jitter
measurement is implemented. Endpoint capture observes travel only after Confirm.
Starting Begin on a completed channel invalidates that draft channel until Finish.

## Normalization and validity

RadioProfile.errors validates version/name/device hints, four unique integral axis
indices within Godot's exposed slots, finite min/center/max/deadzone, plausible raw
ranges and nonzero spans. A corrupt/missing/incompatible profile is rejected.
RadioProfile.normalize returns {valid:false, reason:...} with NO values on disconnect,
missing samples or bad data. Valid zero and disconnected are distinct.

Throttle = clamp((raw-min)/(max-min),0,1), reversed as1-value when requested.
Signed axes scale independently by max-center or center-min. Clamp to[-1,1], then
rescale outside deadzone d: sign(x)*max(0,abs(x)-d)/(1-d). Reversal negates the
result. No smoothing, expo/rates or PID changes occur. Positive logical roll-right,
pitch-down, yaw-right match existing FlightConventions (-pitch,-yaw,-roll), but
Stage 7B does not call that flight conversion or connect to any motor/controller.

## Storage

Default directory: user://controller_profiles, normally
%APPDATA%\Godot\app_userdata\THRUSTARC\controller_profiles on this Windows project.
The OS/project user-data settings determine the actual absolute location.
Files have random128-bit revision names, not device IDs or editable profile names.
Schema version1:

```json
{
  "version": 1,
  "name": "User editable name",
  "device_hint": {"name":"...", "guid":"...", "vendor_id":1234},
  "channels": {
    "throttle": {"axis":2,"min":-1,"max":1,"center":0,"reverse":false,"deadzone":0},
    "yaw": {"axis":3,"min":-1,"max":1,"center":0,"reverse":false,"deadzone":0.02},
    "roll": {"axis":0,"min":-1,"max":1,"center":0,"reverse":false,"deadzone":0.02},
    "pitch": {"axis":1,"min":-1,"max":1,"center":0,"reverse":true,"deadzone":0.02}
  }
}
```

Example indices are illustrative, not built-in defaults. Throttle center is stored
for schema uniformity and not used. Optional hint fields include raw_name,
product_id and serial_number only when exposed; no runtime IDs are persisted.
Profiles never auto-match/auto-select or establish flight readiness. Duplicate
profile names remain selectable by revision suffix; old revisions aren't pruned.

Writes use full-precision JSON, flush/check a unique .tmp file, then rename it in
the same directory to a new .json revision. Existing files are never replaced.
This reduces partial-write risk but is not a guarantee against hardware/power-loss
corruption. Failed writes may leave ignored .tmp files. Reads are capped at64 KiB,
use a quiet parser and canonicalize validated integer fields after JSON parsing.

## Validation and next stage

.\tools\dev.ps1 -Task Validate includes radio_calibration_tests.gd. Automated tests
use simulated values and disposable generated/automation/profile-test-* directories,
not the user's saved profiles. They cover asymmetric centers, noncentering throttle,
reversal/deadzone, invalid data, duplicate assignment, hotplug, ambiguous identities,
profile revisions/corruption and UI preview invalidation on disconnect.

Stage 7C, after manual review, should introduce an explicit source-selection and
validity interface, pass logical normalized commands through existing arming safety,
and disarm immediately on invalid/disconnected input. Keep keyboard smoothing
exclusive to keyboard. Require explicit radio/device/profile confirmation and
manual safe-throttle arming; do not restore arming after reconnect or profile load.
