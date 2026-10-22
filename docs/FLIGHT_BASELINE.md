# Flight baseline — Stage 8

Baseline revision: e5340db53b458998653231cb389a55cb38a9ddac, feature/main-menu.
The user reports successful real Boxer flight: good throttle response, predictable
roll/pitch/yaw, comfortable FPV camera and promising overall feel. This is qualitative
pilot feedback, not measured aerodynamic fidelity or completion of the guide below.
Preserve this implementation until a reproducible problem justifies a change.

## Implemented configuration

Values read from data/drones/prototype_5_inch.tres, AcroSettings defaults,
AcroRateController, FlightCameras, DroneRigidBody and project.godot. The playable
session constructs the default control adapter with no AcroSettings override.
All physical parameters below are provisional assumptions, not measured hardware.

| Quantity | Implemented value |
|---|---|
| Mass | 0.650 kg |
| Principal inertia, body X/Y/Z | (0.0020, 0.0035, 0.0016) kg m² |
| Motor-centre diagonal / prop diameter | 0.220 / 0.127 m |
| Derived Quad-X arm coordinates | a = diagonal/(2 sqrt(2)) = 0.0777817 m |
| Motor positions FL/FR/RR/RL | (-a,0,-a), (+a,0,-a), (+a,0,+a), (-a,0,+a) |
| Body COM | (0,0,0); explicit custom inertia, independent of collision hull |
| Collision box | 0.18 x 0.045 x 0.18 m |
| Maximum thrust | 8 N/motor, 32 N total |
| Reaction Q/T / body Y signs | 0.012 m; +,-,+,- |
| Spool time constants | 0.040 s up, 0.060 s down |
| Air density / CdA body XYZ | 1.225 kg/m³ / (0.012,0.025,0.010) m² |
| Angular drag XYZ | (0.0002,0.0002,0.0002) N m s/rad |
| Engine linear/angular damping | Both zero, replace mode; explicit aerodynamic drag |
| Physics | Jolt, 120 Hz, dt = 1/120 s; GL Compatibility |
| Pilot roll/pitch/yaw rate limits | (6,6,4) rad/s, derived (343.775,343.775,229.183) deg/s |
| Expo roll/pitch/yaw | (0.3,0.3,0.3) |
| PID Kp, BODY XYZ | (0.025,0.035,0.020) N m per rad/s |
| PID Ki, BODY XYZ | (0.012,0.016,0.010) N m per rad |
| PID Kd, BODY XYZ | (0.0004,0.0006,0.00032) N m per rad/s² |
| Derivative low-pass | 20 Hz; alpha = 1-exp(-2 pi f dt); derivative on measurement |
| Requested torque limit XYZ | (0.12,0.06,0.12) N m, also bounded by physical authority |
| Integral torque limit XYZ | (0.04,0.04,0.04) N m |
| Anti-windup back calculation | 5/s, correction bounded to 0.2 N m/s |
| Motor lag allowance | 0.005 N m; growth attenuation L/(L+abs(lag)) |
| Mixer residual tolerance | 1e-6 N m for anti-windup unavailable torque |
| FPV camera | Tilt 20 degrees up, adjustable 0–45; vertical FOV 75 degrees |
| FPV mount / near clip | (0,0.025,-0.07) m / 0.02 m, KEEP_HEIGHT |
| Debug chase camera | World offset (0,1.2,2.5) m, near 0.05 m; Camera3D default FOV |
| Chase smoothing | 1-exp(-min(dt,0.1)*8), presentation only |

SI units; body +X right, +Y up, -Z forward. Positive pilot roll-right,
pitch-down, yaw-right become body (-pitch,-yaw,-roll). Expo maps each stick s to
rate_max*((1-expo)*s + expo*s³). There is no attitude/level target.
Thrust = Tmax*speed²; throttle requests a linear fraction of total thrust capacity,
not rotor speed. Gravity is the engine default (not overridden in project.godot);
Stage 2 previously observed 9.8 m/s², distinct from the 9.81 illustrative derivation
in FLIGHT_MODEL.md. No new gravity or realism measurement is claimed here.

Anti-windup suppresses outward integral growth under clipping/mixer saturation,
tracks achieved torque, attenuates growth against motor lag and clamps integral.
The mixer prioritizes torque direction with explicit collective adjustment and
reports saturation. Zero throttle alone is not a force gate; disarm bypasses it.

## Safety and input baseline

- Fresh sessions start Keyboard/disarmed. Source changes require disarm; radio
  device and version-1 profile selection are explicit and local to the session.
- Radio normalization: throttle [0,1], roll/pitch/yaw [-1,1], asymmetric calibrated
  ranges, reversal/deadzones, no keyboard smoothing; body-step sampling at 120 Hz.
- Space manually arms/disarms. Radio arm <=0.005 throttle, keyboard <=0.000001;
  unchanged supervisor also requires <=0.05 plus valid/available data.
- Invalid/nonfinite/stale adapter samples and active USB disconnect invalidate
  input and disarm. No keyboard fallback or reconnect rearm/selection.
- Pause/focus loss clear commands/PID and disarm; resume stays disarmed. Reset
  clears motion/motor/PID state. Menu teardown frees the scene and clears motors;
  reentry is fresh. Normal disarm gates forces while modeled rotors spool down.
- Godot has no USB-report heartbeat timestamp: a connected driver silently returning
  frozen cached values cannot reliably be distinguished from stationary sticks.

## Existing coverage reused

| Requirement | Existing tests |
|---|---|
| Normalized radio channels, reversal, unsafe arm, disconnect | radio_calibration_tests, radio_flight_tests |
| Pilot signs, zero-rate arrest without leveling | flight_math_tests, acro_integration_tests |
| Saturation, anti-windup bounds | flight_math_tests, acro_control_tests, acro_integration_tests |
| Pause/focus/reset, stale input, menu reentry | flight_session_smoke, menu_flight_lifecycle, radio_flight_tests |
| Keyboard, camera switch preserves physical state | flight_session_smoke |
| Finite sustained state, repeated restarts/transitions | performance_diagnostics, flight_integration_tests |

No new tests or production changes are needed for this coverage. See
FLIGHT_BASELINE_PERFORMANCE.md for new measurements and FLIGHT_PILOT_TEST.md
for the manual checklist still to be completed.
