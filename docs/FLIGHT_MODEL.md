# THRUSTARC flight model — Milestone 2, Stages 1–5

Stage 1 baseline (historical; Stage 2 additions and results below): no flight scene, controller,
arming gate, engine force integration, or measured flight realism exists yet.
Modules are independent of Node, camera, HUD, menu, input devices and render time.
DroneParameters is an editable Resource; the other modules are stateless RefCounted
helpers. Rotor state belongs to the future simulation caller, not a shared Resource.

## Units and coordinates

One Godot unit is one metre. Use kg, m, s, N, N.m, kg.m^2 and rad/s internally.
The right-handed body frame is +X right, +Y up, -Z forward; origin is the assumed
centre of mass. No transform scale may be used to change a future rigid body.

Positive pilot roll-right, pitch-down, yaw-right map to body angular vectors
`(-pitch, -yaw, -roll)`. The sign checks use angular velocity cross position:
right roll lowers the right arm; pitch-down lowers the nose; right yaw moves the
nose right. Camera tilt must never change these axes.

Motor order and positions, with a = diagonal / (2 sqrt(2)):

| Index | Motor | Position, m | Body reaction sign about +Y |
|---|---|---|---|
| 0 | Front left | (-a, 0, -a) | +1 |
| 1 | Front right | (+a, 0, -a) | -1 |
| 2 | Rear right | (+a, 0, +a) | +1 |
| 3 | Rear left | (-a, 0, +a) | -1 |

Reaction signs describe torque ON THE BODY, not rotor angular velocity. Positive
reaction motors have clockwise rotors viewed from above (+Y looking downward);
the other diagonal rotates oppositely. This is a declared convention, not a
claim about a particular flight-controller motor numbering standard.

## Reference parameters: assumed versus derived

`data/drones/prototype_5_inch.tres` contains the provisional reference values.
Nothing in this table is measured from a real drone.

| Quantity | Value | Provenance / rationale |
|---|---|---|
| All-up mass | 0.650 kg | Approved generic assumption including battery |
| Opposite motor-centre diagonal | 0.220 m | Approved generic square Quad-X geometry |
| Prop diameter | 0.127 m | Exact conversion of the approved 5-inch class |
| Inertia X/Y/Z | 0.0020 / 0.0035 / 0.0016 kg.m^2 | Provisional principal moments: pitch/yaw/roll |
| Centre of mass | (0,0,0) m | Symmetric mass-distribution assumption |
| Maximum motor thrust | 8 N each | Assumed fixed-voltage thrust capacity |
| Reaction torque/thrust coefficient | 0.012 m | Assumed effective Q/T coefficient |
| Speed response time constant | 0.040 s rising; 0.060 s falling | Assumed first-order dynamics |
| Air density | 1.225 kg/m^3 | Reference atmosphere assumption |
| CdA X/Y/Z | 0.012 / 0.025 / 0.010 m^2 | Assumed effective drag areas, NOT geometric areas alone |
| Angular drag X/Y/Z | 0.0002 each N.m.s/rad | Provisional linear rotational resistance |
| Motor offset a | 0.0777817 m | Derived from diagonal |
| Adjacent motor spacing | 0.1555635 m | diagonal / sqrt(2) |
| Prop-tip span X/Z | 0.2825635 m | Adjacent spacing + prop diameter |
| Weight at g=9.81 m/s^2 | 6.3765 N | mass * gravity |
| Hover thrust per rotor | 1.594125 N | weight / 4, level stationary attitude |
| Total maximum thrust / weight | 32 N / 5.0184 | Derived capacity / thrust-to-weight ratio |
| Hover collective fraction | 0.1992656 | weight / total maximum thrust |
| Hover normalized rotor speed | approximately 0.446392 | sqrt(hover thrust / maximum motor thrust) |

Inertia is a rough mass-distribution estimate, not the inertia of the future
collision shape: four 45 g masses at the motor positions plus a 470 g central
box approximately 0.10 x 0.045 x 0.15 m yield similar moments. Resource validation
requires positive finite moments satisfying the principal-moment triangle
inequalities. It also rejects overlapping prop disks, invalid motor response,
negative drag, and nonfinite values. Do not tune inertia to conceal controller bugs.

## Collective, rotor speed and thrust

These quantities are distinct:

1. Throttle is a normalized pilot collective request t in [0,1]. The initial
   explicit mapping is requested collective = t * 4 * Tmax. No hover-assist curve.
2. Mixer outputs are desired individual thrusts Ti in N.
3. A motor speed target is sqrt(clamp(Ti/Tmax, 0, 1)).
4. Actual normalized speed s follows its own response dynamics.
5. Actual thrust is Tmax * s^2, not the instantaneous mixer demand.

Normalized speed is a surrogate for rotor angular speed divided by an unknown
maximum. It is not throttle, a measured RPM, ESC duty cycle, or a voltage model.
Thrust and speed are clamped to their physical nonnegative limits.

For a constant target over dt, motor response is:

    s_next = target + (s_current - target) * exp(-dt / tau)

Use the rising tau when target > current, otherwise the falling tau. This exact
first-order step remains monotonic for any nonnegative dt. Reaction torque is
`sign * kQ * T` about body +Y. The model omits rotor acceleration reaction torque,
rotor gyroscopic effects, battery sag, inflow, ground effect and propwash.

## Force, torque and mixer derivation

Each rotor applies Fi = (0, Ti, 0) at position ri. With the origin at the COM:

    F = sum(Fi)
    torque = sum(ri cross Fi) + (0, kQ * sum(sign_i * Ti), 0)
    ri cross Fi = (-ri.z * Ti, 0, ri.x * Ti)

Thus mixer column i is `[1, -ri.z, sign_i*kQ, ri.x]`, mapping rotor thrust to
`[collective, torque_x, torque_y, torque_z]`. For the square geometry:

    x = torque_x / (4a); z = torque_z / (4a); y = torque_y / (4kQ)
    differential = [x-z+y, x+z-y, -x+z+y, -x-z-y]
    thrust_i = collective / 4 + differential_i

The inverse is specialized to this square Quad-X. Changing to arbitrary motor
positions requires replacing the allocation inverse; do not silently reuse it.
The forward wrench independently uses the positions and cross products.

### Saturation policy

Allocation deliberately prioritizes torque direction over collective:

1. Compute the zero-sum differential thrust vector.
2. If its range exceeds Tmax, scale the entire vector by Tmax / range.
3. Clamp collective-per-motor into [-min(differential), Tmax-max(differential)].
4. Clamp final outputs for roundoff and recompute the achieved wrench.

The result reports `valid`, `saturated`, `thrusts_n`, `torque_scale`, achieved
collective/torque, and requested-minus-achieved residuals. Saturation detection
uses 1e-6 N and N.m numerical thresholds. Requested collective may be negative
or exceed capacity: finite impossible requests are allocated and reported, not
mistaken for valid realizations. Nonfinite requests or invalid parameters return
`valid=false`, saturated, and zero outputs; residuals are not meaningful then.

IMPORTANT: a zero collective with nonzero torque can produce positive thrust.
This allocator is NOT an arming or safety gate. Future disarmed handling must
bypass allocation and command zero motor targets. Normal disarm permits spool-down;
restart explicitly clears all rotor state. Future controller anti-windup must use
achieved torque/residuals; motor lag can also cause error even without saturation.

## Aerodynamic drag

For body-frame velocity relative to the air, per axis:

    F_drag_i = -0.5 * rho * CdA_i * abs(v_i) * v_i
    torque_drag_i = -angular_coefficient_i * omega_i

These remove energy and vanish at zero velocity. Future integration must transform
world relative velocity into body axes and transform the calculated force/torque
back to world axes. Replace inherited engine damping with zero for this drone to
avoid counting drag twice. These aerodynamic coefficients remain tuning assumptions.

## Time, failure handling and validation

Tests use dt=1/120 s (`DroneParameters.TEST_STEP_S`). All functions accept explicit
inputs and have no render-time dependencies. `project.godot` remains unchanged in
Stage 1; explicitly configure the 120 Hz engine tick when adding the rigid body.
Do not apply an extra dt multiplier to forces in the later engine integration.

Validate parameters before simulation. Invalid scalar motor inputs fail closed to
zero, and invalid drag inputs/overflow return zero rather than propagating NaNs.
This is defensive containment, not a usable simulation of invalid parameters.
The later integration boundary must report invalid configuration/state and disarm.

Run `.\tests\validate.ps1` from the project root. This performs headless import,
existing menu regression tests, and `tests/flight_math_tests.gd`. The latter checks
resource validation, coordinate signs, independent rotor torque signs, hover force
balance, mixer reconstruction and saturation, seeded allocation cases, analytic
spooling, timestep partition invariance, and drag magnitude/energy dissipation.

These tests establish algebraic hover balance only. Gravity trajectories, flight
stability, rate-controller tracking, collision response and reset behavior require
Stage 2 or later Jolt integration tests. No cross-platform bitwise physics
determinism or flight realism is claimed.

## Stage 1 integration plan (completed in Stage 2 below)

Configure 120 Hz and add an isolated Jolt RigidBody3D test rig with explicit mass,
COM and inertia. Apply these rotor forces and drag once per physics tick, leaving
native gravity/integration enabled. Verify gravity, pre-spooled hover, single-axis
torque response, bounded state and atomic reset before adding Acro feedback or
playable input. Preserve the main menu and renderer throughout.

## Stage 2 — isolated Jolt integration

Implemented in `scripts/flight/drone_rigid_body.gd`, with a reusable body scene
and `scenes/flight/isolated_drone_rig.tscn` for F6 inspection. Startup is disarmed;
the drone falls onto a small test slab. There are no flight inputs or controller.
The main menu remains the project startup scene.

`project.godot` explicitly sets 120 physics ticks/s. Jolt and GL Compatibility are
unchanged. Jolt uses the existing project default gravity, **9.8 m/s^2**, so test
hover demand is mass * actual gravity / 4 = 1.5925 N per motor. The Stage 1 table's
9.81 example remains an illustrative calculation, not a changed engine setting.
Mass, principal inertia and motor geometry come from a private startup snapshot
of DroneParameters. Collision hull size and graybox dimensions are independent;
changing collision geometry does not silently recompute inertia. Edit dimensions
in SI units, never scale the rigid body. Current inertia remains provisional.

In `_integrate_forces`, for rotation R, each rotor applies world force
R*(0,T,0) at world-axis offset R*r (NOT the absolute world position). The engine
computes the lever-arm torque. Only reaction torque is added separately, avoiding
double-counting r cross F. Body drag uses R-transpose * world velocity and returns
through R. Native gravity and integration remain enabled; engine damping is
replaced with zero. No force is multiplied by dt. There is no leveling or feedback.
See Godot's RigidBody3D apply_force / _integrate_forces API documentation:
https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html

Motor demand is clamped thrust in N, distinct from normalized rotor speed. The
existing MotorModel advances that speed using state.step. Disarm clears demands
and **immediately gates thrust and reaction torque to zero**, while residual rotor
speed decays. This deliberately overrides Stage 1's proposed residual-thrust
spool-down policy to meet Stage 2's strict disarmed force gate. Aerodynamic drag,
gravity and contacts remain active. No parameters were changed to pass tests.

Only `request_test_reset` replaces pose/velocity and motor state. Reset always
disarms, clears demand and permits explicit pre-spooling as a test initial
condition. The sampled signal observes the start of a step after any reset and
before force application; synchronous test commands apply to that same step.
Configuration is fixed at startup; live Resource edits are not supported.

### Validation and observations

Run `.\tools\dev.ps1 -Task Validate` for import, menu regressions, Stage 1 math and
Stage 2 tests. The existing pipeline retains stdout/stderr and JSON measurements
in generated/automation/<run>/project-validation.stdout.log.

Tests use actual solver callbacks at 120 Hz: gravity with drag, pre-spooled hover
(10 s, tolerance 5 mm), symmetric thrust, +/- all torque axes from a rotated pose,
90-degree tilted thrust, analytic spool up/down, bounds/disarm, atomic reset,
body-space drag, and tilted drop/contact settling (5 s). They also check the
engine's inverse inertia, finite state and reset after contact. Torque response
must agree with torque/inertia within 12% over 0.1 s (including angular drag).
Positive pilot roll-right uses -Z, pitch-down -X and yaw-right -Y. Both signs
were measured through Jolt, including rotated lever arms and reaction torque.

Initial failure: reset skipped force application for one tick, imparting a
9.8/120 = 0.08167 m/s downward velocity before hover. This produced 0.809 m drift
in 10 s. Moving observations/commands to the start-of-step boundary removed the
unpowered tick; parameters and tolerances were unchanged. Drag assertions then
observed their intended complete integration interval. A local/world graybox arm
orientation mismatch was also corrected and covered with geometry assertions.

Measured after correction: hover altitude drift 0.0 m at engine float precision,
final vertical velocity 7.34e-6 m/s over 10 s. This is equilibrium under ideal
symmetric conditions, not stability or flight realism. At +/-0.01 N.m for 0.1 s,
body rates were +/-0.49771 X, +/-0.28497 Y, +/-0.62143 Z rad/s. Tilted collision
settled at COM height 0.02030 m (hull half-height 0.0225 m; solver contact tolerance)
with negligible residual velocity. No floor tunneling/nonfinite state observed.

Limitations: simplified box collider, no prop collisions, unmeasured physical
parameters, no rotor gyro/inflow/battery/ground effect, no cross-platform bitwise
determinism, no controlled flight. GUI appearance still needs manual review.

Stage 3 proposal (requires approval): a pure rate controller consuming body angular
velocity and rate targets, torque allocation through QuadMotorMixer with saturation
feedback/anti-windup, separate demand provider and arming supervisor. Test rate
steps and saturation before adding any keyboard/radio adapters or menu routing.

## Stage 3 — Acro rate control and arming supervisor

Implemented as four modules under scripts/flight/control/: AcroSettings Resource,
AcroRateController (pure stateful math), ArmingSupervisor (pure control/safety
pipeline), and DroneControlAdapter (Node connection to the isolated rig). The
base Stage 2 body scene remains usable without a controller. The isolated rig
contains an adapter, starts disarmed, and has no keyboard/radio input or autostart.

### Fixed-step ordering and units

At each start-of-step sample, after any explicit body reset:

1. The adapter reads body rates omega = R-transpose * world angular velocity,
   normalized test sticks (roll, pitch, yaw), throttle, availability, one-shot
   arm/disarm requests and current normalized rotor speeds.
2. The supervisor validates commands/configuration/feedback and the 1/120 s step.
   Disarmed, unavailable or rejected inputs return four exact zero targets before
   evaluating either controller or mixer. Counters make this bypass testable.
3. The controller maps each stick s through max_rate*((1-expo)*s + expo*s^3),
   then uses body (-pitch, -yaw, -roll) rad/s targets. It never reads attitude.
4. P + stored I + measured-rate D produces raw body torque in N.m. Clamp against
   configured limits and individual-axis physical maxima: 2*a*Tmax for X/Z,
   2*kQ*Tmax for Y. Coupled requests are still subject to mixer allocation.
5. QuadMotorMixer returns allocated thrust, achieved torque, saturation and torque
   residual. Predict one MotorModel step from current rotor speeds with this
   allocated demand and state.step, then derive the predicted motor torque via
   the forward wrench. These are post-spool forces for the UPCOMING interval,
   not algebraic mixer capability and not stale torque from an unrelated request.
6. Update I for the next controller evaluation using matching same-step feedback.
   Send targets to the original body's force gate. The body advances its actual
   rotor state exactly once and applies forces/torques to Jolt as before.

Prediction does not mutate rotor state. Tests compare predicted thrust against
both independently advanced pure motors and physically applied thrust next sample.
Telemetry exposes raw/requested torque, allocated torque, predicted motor torque,
D and I separately. Rotor/wrench feedback is modeled, not a real motor measurement.
Parameters and settings are copied at adapter startup, so live source Resource
edits do not retune a running session.

### Derivative-on-measurement

    acceleration_raw = (omega_now - omega_previous) / dt
    alpha = 1 - exp(-2*pi*cutoff_hz*dt)
    acceleration_filtered += alpha*(acceleration_raw - acceleration_filtered)
    D = -Kd * acceleration_filtered

The first measurement after startup/reset seeds history with zero acceleration.
No target or rate-error derivative is taken. The exact first-order low-pass
coefficient stays between zero and one for positive finite dt. Default cutoff is
20 Hz; configured values must be positive and below the 120 Hz Nyquist limit.
Step/reversal targets with unchanged measured omega produce zero D kick. This
reduces derivative kick; it does NOT guarantee zero closed-loop overshoot.

### Anti-windup

Let u_raw be unclamped PID torque, u_req the bounded torque request, u_alloc the
mixer torque, u_motor the same-step post-spool prediction. Per body axis:

    unavailable = (u_raw - u_req) + mixer_torque_residual
    lag = u_alloc - u_motor
    growth = Ki * rate_error

Use the mixer residual only when its saturated flag is true. Torque residuals
within 1e-6 N.m are treated as numerical zero, matching Stage 1's mixer tolerance.
Collective-only saturation does not by itself prevent torque integration.
If growth pushes farther into unavailable torque, suppress it. Otherwise, if
growth pushes farther into lag, multiply it by L/(L+abs(lag)), default L=0.005 N.m.
This positive continuous factor reduces large-lag growth without freezing normal
attainable changes or blocking integral unwind on reversal. As lag decays,
ordinary persistent rate error integrates at full Ki. There is no timer declaring
all tracking error to be lag: allocation and motor response provide the distinction.

Add bounded saturation back-calculation:

    correction = clamp(-Kaw*unavailable, -correction_limit, correction_limit)
    I_next = clamp(I + dt*(growth+correction), -I_limit, I_limit)

Defaults Kaw=5/s, correction_limit=0.2 N.m/s, I_limit=0.04 N.m each axis.
Ki=0 disables that axis's integral including back-calculation. Lag reduction and
explicit I bounds limit modeled actuator transients; saturation back-calculation
also unwinds stored I. This cannot identify unmodeled motor failure or all external
disturbances. Long motor lag can slow bias rejection. No hardware-realism claim.

### Arming and reset

States are DISARMED and ARMED. An explicit one-shot arm request with throttle
<=0.05, valid data and availability is required to enter ARMED. Higher throttle
rejects the request without evaluating PID/mixer. No pending request is retained.
Disarm, availability loss (test representation of focus/device loss), invalid
input, or reset returns DISARMED, clears PID/history and demands. Reconnection
alone cannot arm. Disarm takes priority over simultaneous arm. Availability is
an explicit test input; this stage installs no OS input/focus handlers.

The original Stage 2 physical gate remains the final boundary: residual spinning
motors produce no motor thrust/torque while disarmed. They may spool down. An
explicit test reset additionally clears rotor speeds and pose/velocity through
Stage 2's existing reset API. A new test_reset_applied signal synchronizes the
supervisor even when reset is requested directly on the body. No normal-flight
position, orientation or velocity is assigned by Stage 3.

### Provisional tuning and validation

No Stage 1 physical parameter changed. Default control assumptions, body X/Y/Z:

| Parameter | X (pitch) | Y (yaw) | Z (roll) | Units |
|---|---:|---:|---:|---|
| Kp | 0.025 | 0.035 | 0.020 | N.m.s/rad |
| Ki | 0.012 | 0.016 | 0.010 | N.m/rad |
| Kd | 0.0004 | 0.0006 | 0.00032 | N.m.s^2/rad |
| Torque limit | 0.12 | 0.06 | 0.12 | N.m |

Pilot maximum rates are roll=6, pitch=6, yaw=4 rad/s; expo=0.3 each. Gains are a
first-pass controller for the provisional inertia/spool model, not measured FC
settings. Stress tests deliberately override gains/limits to exercise real mixer
saturation without changing normal tuning or physics.

Run `.\tools\dev.ps1 -Task Validate`. It includes tests/acro_control_tests.gd and
tests/acro_integration_tests.gd after all existing regressions. Pure tests cover
setpoint kick, noise/filter coefficient, reset, every saturation sign/axis,
lag/reversal, available-authority integration, real coupled allocation, command
rejection, bypass counters, and exact modeled motor prediction. Jolt tests cover
both signs on all pilot axes from a rotated pose, zero-rate stopping without
leveling, physical force gates, reset synchronization and predicted/applied thrust.

Automated two-second rate steps at throttle 0.2 and stick +/-0.35 produced:

| Axis | Target magnitude rad/s | 10–90% rise s | Peak overshoot | 5% settling s | Error at 2 s rad/s |
|---|---:|---:|---:|---:|---:|
| Roll | 1.54717 | 0.1417 | 4.14% | 0.200 | -0.01233 |
| Pitch | 1.54717 | 0.1417 | 4.12% | 0.200 | -0.01263 |
| Yaw | 1.03145 | 0.1750 | 3.51% | 0.250 | -0.01338 |

Both signs were essentially symmetric. Signed error here is target magnitude
minus direction-projected rate. These are finite-window errors, not proven
asymptotic steady-state errors. Settling is the last exit from the 5% band within
the two-second observation; step timestamps include sampled command latency.
Tests require 90% response within 0.8 s, final error <0.08 rad/s, overshoot <50%,
and arrested total body rate <0.08 rad/s after 1.5 s. No manual flight verification
has occurred, and there are no playable controls in this milestone.

Failures investigated: initial sandbox Windows settings/certificate access;
GDScript type inference on a Variant loop value and Array.back(); a regression
showing tiny mixer residuals could suppress I during collective-only saturation.
These were corrected at their source. Physical parameters and default gains were
not tuned in response to failures.

Next, after review: approve a small Stage 4 test-command/input adapter and flight
session lifecycle (explicit arming/disarming, reset, focus-loss safety), then a
simple camera/telemetry view. Keep device calibration and menu routing separately
scoped. Do not treat headless controller tests as manually verified flight feel.

## Stage 4 — standalone playable engineering session

Open scenes/flight/playable_flight_session.tscn and press F6. F5 still opens the
main menu. This scene reuses the Stage 2 body and Stage 3 control adapter unchanged.
KeyboardFlightInput, PlayableFlightSession, FlightCameras and test_field scripts
under scripts/flight/session/ provide input, lifecycle, presentation and graybox
field. There are no radio inputs or gameplay connections to Free Flight yet.

Controls: W/S retained throttle at 0.3/s; arrows roll and pitch (Up nose-down);
A/D yaw; Space arm/disarm; R restart; C camera; [/] tilt in 2.5 degree steps;
Escape pause/resume. Pause provides Resume, Restart and Close Test Session buttons.
Closing an F6 session stops that game process and leaves the editor available.
Keyboard rotational commands use an exponential 0.12 s response, solely in the
keyboard adapter. Future analog inputs should bypass this keyboard smoothing.

Keyboard arming requires throttle zero (within 1e-6), stricter than the Stage 3
supervisor threshold. Reset, pause and focus loss disarm and clear throttle/sticks.
Previously held flight keys must release before they can command again. Focus
return stays paused and disarmed. Pause freezes the physics tree; session/UI
remain active. Explicit reset is the only pose replacement and clears the body,
rotor/PID/arming state through the existing API. Normal flight remains force-driven.

FPV is rigidly mounted near the nose with 20 degrees upward tilt, adjustable
0–45 degrees. Godot KEEP_HEIGHT is used: FOV is vertical, default 75 degrees,
configurable on FlightCameras. There is no horizon stabilization. The debug
camera follows with a bounded exponential interpolation toward a world-axis offset;
it is for observation, not a cinematic collision-aware chase camera.

The 200x200 m flat field has 10 m grid lines, spawn patch and reference blocks at
10/25/50 m forward distances (labels report forward-axis distance). Ground ends
at 100 m from center; there is no flight-boundary or out-of-bounds recovery.
No downloaded assets, textures, shadows or extra dependencies are required.
HUD altitude is COM height above the y=0 ground, not terrain-following telemetry.
Speed and angular rates come from the actual body; no battery/GPS data is invented.

Run tools/dev.ps1 -Task Validate; tests/flight_session_smoke.gd checks mappings,
throttle limits/timing, held-key safety, arming, reset, pause, focus loss and camera
isolation. Rendered execution of that test also saves 720p/1080p screenshots into
generated/automation/. Manual flight feel, OS focus transitions, button/controller
usability and target-hardware frame times require human review. Keyboard testing
cannot validate analog FPV radio behavior.

## Stage 5 — main menu integration

Free Flight now replaces the menu with playable_flight_session.tscn through
SceneTree.change_scene_to_file. A local transition guard rejects duplicate
activation; the operation is deferred out of button/input callbacks. No autoload
or persistent session manager is added. The menu and its input handlers are freed.
Other destinations retain their existing placeholders, status and focus behavior.

Escape pauses flight. Return to Main Menu first disables session input, clears
held commands/throttle, disarms and resets PID history through the control adapter,
clears residual rotor speeds, freezes the departing body and unpauses the tree.
Scene replacement frees the drone, cameras, field and UI. Late focus events are
ignored once leaving begins. A newly instantiated menu focuses Free Flight using
its existing focus logic. Re-entry creates a fresh body/controller/keyboard state.
Resume, Restart and Close Test Session remain available. Normal flight physics,
physical constants and PID gains are unchanged.

Run tools/dev.ps1 -Task Validate, which includes tests/menu_flight_lifecycle.gd.
This test injects actual GUI mouse/keyboard input and explicitly flushes Godot's
buffered input before immediate assertions. It covers three round trips, duplicate
activation, pause/resume, restart, departure while armed, cleanup before teardown,
freed scene instances, zero leftover rigid bodies, and fresh state on re-entry.
The existing menu smoke test covers the remaining placeholder destinations,
controller status, focus and viewport layout. Free Flight's old placeholder
assertion was replaced by the real lifecycle test.
