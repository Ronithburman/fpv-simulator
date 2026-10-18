# THRUSTARC flight model — Milestone 2, Stages 1–2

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
