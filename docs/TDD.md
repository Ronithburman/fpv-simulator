# FPV Simulator — Technical Design Document (TDD)

**Status:** Draft v0.1 — architecture proposal, no implementation  
**Date:** 2026-10-16  
**Working stack:** Godot 4.x (standard/GDScript); Compatibility renderer; Blender for models; Git/GitHub Desktop

> This describes *how* the simulator should be built. Prefer the smallest testable implementation. Do not generate the whole game in one prompt.

## 1. Constraints and principles

- Windows 10/11 64-bit, offline-first, 8 GB RAM target and entry-level GPU.
- Performance and realistic response take precedence over photorealistic presentation.
- Flight-state computation must not rely on render frame rate.
- Physics parameters use SI units: m, kg, s, N, rad/s internally.
- Maintain a working build after each small feature; commit after passing checks.
- Godot 4.x project renderer: Compatibility to start. Pin actual engine version in project docs once installed.

## 2. System overview

```text
USB radio / gamepad / keyboard
        |
Input device adapter -> calibration -> normalized control commands
        |
Flight mode + controller (Acro / Angle)
        |
Motor mixer -> rotor dynamics -> total thrust and moments
        |
Rigid-body integration + gravity + drag + collisions
        |
Drone state / telemetry
        |                    |                   |
    FPV camera          Race / lessons       HUD / audio / logs
        |
Renderer (independent refresh and adjustable quality)
```

## 3. Initial project layout

```text
FPVSimulator/
  project.godot
  scenes/           # maps, drone scenes, menus
  scripts/          # input, controllers, motor model, state, gameplay
  assets/           # models, textures, sound, licensed material
  ui/               # themes, HUD components, menu widgets
  data/             # drone profiles, rate curves, preferences
  tests/            # physics regression and integration tests
  docs/             # GDD.md and TDD.md
```

Introduce subdirectories only when files exist. Keep module interfaces documented; avoid duplicating scripts for each map.

## 4. Core flight data model

### Drone parameters
- Body mass and center of mass; inertia tensor.
- Motor positions and rotation direction (quad-X).
- Propeller thrust and reaction torque coefficients or measured tables.
- Motor time constant, min/max RPM, optional battery voltage model.
- Linear and angular drag coefficients, optional simplified prop wash.

### Live state
- World position, orientation (quaternion), velocity, angular velocity.
- Rotor speeds, flight mode, armed/disarmed state, contact state.
- Inputs and commanded rates; simulation timestamp.

### Control path
1. Poll device at available update rate; validate inputs and handle disconnects.
2. Calibrate axes to normalized stick commands; clamp values to legal range.
3. Transform sticks into desired angular rates (Acro) or desired attitude (Angle).
4. Rate controller calculates required body torques.
5. Mixer produces rotor targets; motor dynamics approximate lag.
6. Rotor forces/moments drive rigid-body integration.
7. Sample telemetry for the HUD and test logging.

### Flight controller
Start with a documented PID rate controller using configurable rates and expo. It should not be branded as Betaflight-equivalent until curves and response are independently validated. Angle mode is a separate outer attitude loop over rate control.

## 5. Timing and numerical behavior

- Prototype fixed physics timing at **120 Hz**; benchmark alternative flight-solver rates such as 240 Hz after correctness tests.
- Use a deterministic fixed timestep for the flight calculations where feasible; render and UI updates consume the latest state.
- Avoid multiplying forces incorrectly by frame time; verify units in each formula.
- Log position/orientation snapshots and compare across render frame rates.
- If collision and motor/control calculations need different frequencies, separate them with explicit scheduling and tests.
- Keep telemetry recording bounded to avoid memory growth.

## 6. Physics model and validation

### First iteration
- Gravity and basic translational motion.
- Four motor thrust vectors and reaction torques.
- Rotational inertia and angular motion.
- Simple linear/quadratic drag approximation.
- Stable collisions and respawn.

### Later refinements
- Motor spool-up behavior and nonlinear thrust response.
- Battery voltage sag and thrust ceiling.
- Ground effect and prop wash approximations with explicitly documented limitations.
- Optional wind as a future feature after baseline tests are stable.

### Required automated tests
1. No thrust -> gravitational acceleration near 9.81 m/s² ignoring drag.
2. Symmetric thrust through center -> negligible net body torque.
3. Constant balanced thrust -> near-hover within expected numeric tolerance.
4. Isolated roll/pitch/yaw commands -> correct rotation axis/sign.
5. No NaN/Inf in repeated maneuver tests.
6. Rate controller steady-state accuracy target within 5% under a defined test setup.
7. Similar simulated trajectories at render caps of 30/60/120 FPS within defined error margins.
8. Restart resets state, motor commands and integrators safely.
9. Disconnect, loss of focus and invalid input do not issue dangerous throttle commands.

**Realism validation:** Calibrate against documented real flight logs or repeatable instrumented maneuvers; record differences. Expert feedback supplements measurements, not replaces them.

## 7. Input system

- Define device-independent commands: throttle, yaw, pitch, roll, arm, reset, pause.
- Support keyboard and common gamepads first; add USB transmitter HID support with mapping UI and per-device profile storage.
- Detect wrong/reversed axis movement in a guided calibration step.
- On disconnect: enter a safe disarmed or no-thrust state; show clear feedback.
- On resume/reconnect: recheck throttle before allowing arming.
- Log device vendor/product IDs for optional compatibility reports, without collecting personal user data.

## 8. Rendering and art pipeline

- Begin with graybox training field and a primitive quad shape *inside Godot*. Blender not required for the physics prototype.
- Blender later: modular buildings, props, gates, and an optimized 5-inch quadcopter mesh.
- Export as `.glb` (glTF 2.0) with correct scale/origin and simplified materials.
- Avoid high-poly meshes, many transparent layers, huge textures, and expensive shaders.
- Define three presets: Lite (simple shadows off, low detail), Balanced, High.
- Test readability of gates and obstacles at high drone speed and 720p.
- Establish Figma source files, UI component library, motion rules, and icon/font licenses prior to final UI implementation.

## 9. Main systems and boundaries

| System | Responsibilities | Exclusions |
|---|---|---|
| InputAdapter | Detection, remapping, calibration | Flight equations |
| FlightController | Modes, rates, PID outputs | Rendering |
| MotorModel | RPM/thrust/torque estimates | Menus |
| DronePhysics | Integrate forces, collisions, state | Asset generation |
| SessionManager | Spawn, reset, pause, scene flow | PID tuning |
| CourseManager | Gates, lap validity, time trial | Network rankings |
| LessonManager | Beginner exercises, pass conditions | Source of physics truth |
| SettingsStore | User profiles and quality settings | Tracking accounts |
| HUD and Audio | Present telemetry and feedback | Authoritative state mutation |

## 10. Performance plan

**Reference laptop:** Ryzen 5 4600H / 8 GB RAM / GTX 1650. Do not confuse this with the promised minimum spec.

Measure per build: average FPS, 1% low FPS, CPU frame time, GPU frame time if available, memory, and load times. Use same map, spawn, flight script, and graphics settings for fair comparisons.

Targets (subject to confirmation on separate low-end machine): 720p Lite >=30 FPS worst acceptable; 60 FPS preferred. Reference GTX 1650 should aim for 60+ FPS in training map. Focus on consistent frame pacing and measured input latency rather than headline FPS alone.

Optimization sequence:
1. Profile first; identify whether GPU, draw calls, simulation, scripts, or asset loading is bottleneck.
2. Reduce shadow/transparent effects; use efficient meshes/materials.
3. Use mesh instancing for repeated props; LOD/culling where necessary.
4. Reduce texture footprints and unnecessary runtime allocations.
5. Consider optimized native modules only if profiling justifies complexity.

## 11. Persistence and offline behavior

- Store user settings, controller calibrations and local personal bests in Godot's user-data path, not in version-controlled assets.
- Save formats should have a schema version for future migration.
- Core flying must require no network; no mandatory analytics or account.

## 12. Test and release gates

- All physics regression checks pass.
- Start a flight, pause/resume, restart, and exit without crash.
- Validated mapped gamepad and at least one real FPV radio; label compatibility list honestly.
- 30-minute typical flight and 60-minute stress session without memory leak or crash.
- Start and fly while fully offline.
- Benchmark screenshots/logs captured for each supported hardware tier.
- Windows export on clean test machine starts without the Godot editor installed.
- Third-party asset credits/license inventory is complete.

## 13. AI-assisted development rules

- Every coding request should specify the current milestone, exact files to change, expected behavior, and acceptance test.
- Do not change unrelated files or replace functioning systems without approval.
- Explain architectural changes in plain language before large refactors.
- Keep code modular, use meaningful names, and prefer tests to undocumented assumptions.
- After each small feature: run the game, inspect console output, execute tests, commit a working revision.
- Never paste proprietary assets or secret keys into prompts or Git.

## 14. Immediate next tasks (no code in this planning phase)

1. Approve GDD/TDD v0.1, including open decisions.
2. Establish name/visual direction references in Figma.
3. Record Godot version and project renderer actually in use.
4. Identify at least one USB FPV radio and one weaker GPU for testing.
5. Choose a measurable real-world 5-inch drone configuration for physics calibration.
6. Only then start Milestone 1: graybox training field and flight prototype.
