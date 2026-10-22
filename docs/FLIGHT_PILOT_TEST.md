# Boxer pilot check — Stage 8 (manual results pending)

Allow 15–20 minutes, then optionally a longer session. Record Git revision, radio
firmware, calibration revision, resolution, camera tilt, power mode and test date.
Prior successful flight feedback does not establish that every check here passed.

1. F5 -> Free Flight -> Escape. Refresh and explicitly select Boxer and its saved
   calibration; Apply, Resume. Confirm Radio/Connected and minimum throttle near 0%.
2. Press Space at minimum; raise throttle gently for takeoff. Try holding altitude
   for 30 seconds using small adjustments. No altitude assist is provided. Record
   whether response is controllable; do not expect a retained keyboard throttle.
3. At safe virtual altitude, give small roll, pitch, then yaw commands separately.
   Right roll lowers the right side, forward pitch lowers the nose, right yaw turns
   the nose right. Release each stick: rotation should stop while attitude remains
   tilted. Counter-command to return level. Record overshoot or oscillation.
4. Fly gentle turns for two minutes. Note FPV comfort, judder and stutters. C toggles
   debug view; brackets change tilt. Camera changes should not kick the drone.
5. Try a collision, then R. Expect fresh disarmed motion/motor state. Lower physical
   throttle before Space. Repeat restart three times and confirm predictable recovery.
6. Escape while flying: paused/disarmed. Resume remains disarmed. Repeat Alt-Tab away
   and back: paused/disarmed with no automatic arm. Manually resume and arm at minimum.
7. Unplug USB during simulated powered flight. Expect immediate disarm, unavailable
   input and disconnected status. Reconnect must require explicit device/profile
   selection; no automatic keyboard fallback. Lower throttle and arm manually.
8. Return to menu and reenter three times: Keyboard/disarmed each time. Verify basic
   keyboard W/S, arrows, A/D, Space, then reselect radio explicitly to continue.
9. Continue flying for 10–15 minutes if comfortable. Note crashes, stuck controls,
   camera stutters and Task Manager working-set/commit values at start/end. A single
   memory increase is not proof of a leak; record reproduction steps.

Report each item Pass / Fail / Not tested, any stick-direction issue, throttle
values, camera settings, duration, error text and reproduction steps. For stutter
include benchmark report paths from PERFORMANCE_VALIDATION.md. Stop at a fault;
retain the working settings and investigate before proposing retuning.
