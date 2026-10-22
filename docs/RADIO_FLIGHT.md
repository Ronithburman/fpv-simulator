# Stage 7C — calibrated radio flight

## Launch and select

1. Connect the calibrated Boxer in USB joystick mode. Use the same radio model,
   USB configuration and channel setup used for Stage 7B calibration.
2. Open the project in Godot and press F5. Choose Free Flight. It starts DISARMED
   with Keyboard selected on every entry; previous sessions do not choose a radio.
3. Press Escape. In the right-hand pause panel, click Refresh devices / profiles.
   Select the connected radio and the saved Boxer calibration, then click
   Use selected radio + profile. No device or profile is automatically chosen.
   If names repeat, inspect runtime IDs and profile revision suffixes.
4. Resume. The HUD must say Input: Radio, your device/profile, Connected and a
   live calibrated throttle value. While paused, live input is deliberately
   unavailable. Selecting/loading alone never arms the drone.
5. Before arming, lower throttle fully: the HUD should read approximately 0%.
   Raise/lower it while disarmed to verify the range, then return to minimum.
   Space arms only with a valid current sample and throttle <=0.005 (0.5% travel).
   This noise tolerance is stricter than the unchanged Stage 3 supervisor's 5%.
   An attempt above this threshold is discarded; lowering later does not arm.
6. Press Space once, then gently raise throttle. Small right-roll/right-yaw stick
   inputs must turn right; forward pitch must tip the nose down. This is Acro:
   release requests zero angular rate, not automatic leveling. Space disarms.
   R restarts disarmed; C changes camera; brackets change camera tilt.
7. Test Escape/pause/resume and Alt-Tab/focus return. Each must leave the drone
   disarmed. A new Space action at low throttle is required. The physical throttle
   is read afresh after resume/restart; it is never replaced by retained keyboard
   throttle. Lower the physical stick before attempting to arm again.
8. While armed in the simulator, unplug USB. Confirm DISARMED, disconnected status,
   unavailable calibrated throttle and no powered thrust. Reconnect: there must
   be no automatic fallback, selection or rearming. Pause, Refresh, explicitly
   reselect device AND profile, Resume, lower throttle and manually arm.
9. Return to Main Menu and enter Free Flight again: Keyboard, disarmed, fresh PID
   and motor state. To switch back within a session, pause and click Use keyboard.
   Test keyboard W/S, arrows, A/D and Space as before.
10. Record radio firmware/model, profile revision, USB setup, direction/throttle
    observations, disconnect outcome and any errors. Repeat on Pocket when available.

Stop and recalibrate in the isolated Stage 7B scene if any direction or endpoint is
wrong. No switch/button arming is implemented. Hardware flight verification remains
manual; the automated suite uses synthetic snapshots, not a USB radio emulator.

## Data and safety architecture

RadioFlightInput reuses RadioDiagnosticState selection/hotplug state and
RadioProfile.normalize. Profiles are explicitly loaded through RadioProfileStore
from user://controller_profiles (version 1, unchanged). Invalid/corrupt revisions
are excluded from the picker and revalidated at application. A known nonempty GUID
mismatch is rejected. Matching GUID/name is only a device-type hint: it cannot
establish physical identity or correct channel setup. Missing GUIDs require user
confirmation through explicit device/profile selection. No identity auto-match.

For Radio, body.sampled invokes the session sampler before DroneControlAdapter's
existing callback, once per 120 Hz physical step. It polls get_connected_joypads
and get_joy_axis, normalizes, and supplies throttle plus Vector3(roll,pitch,yaw).
Positive pilot signs remain roll-right, pitch-down, yaw-right; existing rates/expo
map these to body (-pitch,-yaw,-roll). No new smoothing, gains, physics or rates.
Keyboard remains in its existing physics-process path and is exclusive with Radio.
Joystick motion/button events are consumed in flight so they cannot activate UI.

Selection clears commands and queues disarm. A manual arm on the same step waits
for that disarm to be consumed, with valid low throttle still required. Invalid,
missing, nonfinite or reused/out-of-tick snapshots invalidate command validity,
call set_available(false)/request_disarm, clear PID and motor demands and engage
the existing rigid-body force gate. Invalid input is not a valid zero-throttle
sample. Disconnect notification does this synchronously, before another sample;
missing devices found by polling do the same. Reconnect requires explicit selection,
including when Windows reuses the runtime ID. No keyboard fallback is automatic.
Pause/focus loss/restart/teardown clear pending arm requests and live command state.
Normal disarm retains modeled rotor spool-down but the force gate supplies zero
thrust immediately. Explicit reset/teardown clear rotor state as before.

## Measurement limits

Godot Input returns cached OS/driver axis state, not raw USB packets, channel counts
or report timestamps. Polling at 120 Hz does not prove USB reports arrive at 120 Hz.
The tick check prevents stale adapter snapshot reuse; a silent driver freeze that
continues reporting a connected device cannot be reliably detected through this
API. Unchanged sticks must not be treated as disconnects. OS/Godot-reported
connection loss is supported; there is no invented HID watchdog guarantee.
No radio-source preference persists between flight sessions. The selector only
reads saved profiles; it never edits calibration or writes profile files.

## Validation

Run .\tools\dev.ps1 -Task Validate. It includes headless import, existing Stage 1-7B
regressions and tests/radio_flight_tests.gd. Tests check simulated mapping, saturation,
reversal, signs through actual Acro targets, source exclusivity, invalid profiles,
stale/missing/nonfinite samples, arming, disconnect/reselection, pause/focus/reset
and scene reentry. No PID or physical constants were changed to satisfy tests.
Rendered checks use the same script without --headless and save 720p/1080p captures
under generated/automation/stage7c-<resolution>.png; they also check UI bounds.

After real Boxer flight and safety verification, review this bounded Stage 7C diff.
Only then decide the next milestone; no Stage 8 or radio-switch arming is included.
