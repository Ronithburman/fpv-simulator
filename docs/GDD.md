# FPV Simulator — Game Design Document (GDD)

**Status:** Draft v0.1 — planning only  
**Date:** 2026-10-16  
**Project name:** FPVSimulator (working name; branding to be decided)  
**Platforms:** Windows 10/11, 64-bit  
**Distribution:** Free, open-source, offline-first

> This document describes what players experience. Nothing here should be treated as implemented yet. Changes should be reviewed before development.

## 1. Vision

A skill-focused FPV quadcopter simulator with convincing Acro flight behavior, fast restarts, distinctive motorsport-inspired UI, and reliable performance on modest PCs.

**Product promise:** Real practice, accessible hardware, no paywall.

### Design pillars
1. **Flight feel first:** Pilots must learn transferable stick control, not arcade shortcuts disguised as simulation.
2. **Low-end friendly:** Target 8 GB RAM and entry-level GPUs, starting with 720p Lite mode.
3. **Approachable depth:** Guided onboarding for beginners; direct access to detailed tuning for experienced pilots.
4. **Craft over content volume:** Three purposeful environments are better than dozens of unfinished maps.
5. **Respect the player:** Fast loading/reset, offline functionality, no forced account, no ads.

## 2. Audience

- **New FPV pilot:** Has never flown Acro, needs a clear path from calibration to first controlled flight.
- **Practicing pilot:** Owns or plans to own a radio, wants familiar rates and repeatable drills.
- **FPV racer/freestyler:** Wants low-latency controls, tracks, telemetry, and plausible flight dynamics.

**Not our priority at launch:** Photorealistic exploration, multiplayer competition, VR, or full component-level drone assembly.

## 3. Competitive positioning

Reference products: VelociDrone (racing), Liftoff (broad feature set), Uncrashed (environments), FPV SkyDive (free training). Product features and requirements must be rechecked before public comparison.

**Differentiation to prove, not merely claim:** Measurably credible physics, a polished onboarding experience, efficient renderer, open source, and no paywalls.

## 4. MVP scope (Version 0.1 alpha)

### Core flying
- One configurable 5-inch quadcopter preset with documented parameters.
- Acro/rate mode; Angle mode as an optional beginner aid.
- Throttle, pitch, roll, yaw; camera angle and field of view settings.
- Gravity, thrust, torque, drag, inertia, motor response; basic collision/reset.
- Fast restart at a selected spawn point.

### Controls
- Keyboard for smoke tests and basic access, gamepad, and USB FPV transmitter where recognized by Windows/Godot.
- Axis assignment, calibration, inversion, dead zone, and a **safe throttle check** before arming.
- Persistent local controller profiles. No blanket compatibility promises until device testing.

### Game modes
- **Free Flight:** Fly without score pressure.
- **Flight School:** Calibration, throttle basics, Angle handling, Acro fundamentals, controlled turns, gates.
- **Time Trial:** Gates, lap timer, missed-gate feedback, local personal bests.

### Maps
1. **Training Field:** Clean sightlines, simple landing markers, safe open area.
2. **Race Circuit:** Readable gates, progressive turns, clear course direction.
3. **Industrial Playground:** Compact, modular freestyle obstacles; efficient draw calls.

### Interface
- Home, Mode Select, Map Select, Drone Setup, Controller Setup, Settings, Pause, In-Flight HUD, Results.
- Optional HUD elements: mode, throttle, speed, lap/time, FPS, input visualization.
- Mouse and keyboard navigation first; controller menu navigation after tested.

### Settings
- Lite / Balanced / High quality; independent render resolution scaling where supported.
- Graphics options for shadows, foliage, view distance, and post-processing.
- Sound, camera, controls, and simulator preferences stored locally.

## 5. Experience flows

### Beginner first launch
Launch -> select beginner path -> connect/calibrate controller -> safety check -> Training Field -> guided first takeoff -> practice -> instant retry.

### Experienced first launch
Launch -> skip tutorial -> choose Acro preset -> load controller profile / calibrate -> tune rates and camera -> Free Flight or Time Trial.

**Usability goal:** A first-time user with a supported radio can reach a flying session without outside help in five minutes or less.

## 6. Game feel and audiovisual identity

### Art direction: technical motorsport + restrained stylized 3D
- Dark carbon/graphite menus, clear white typography, one bright accent color.
- Initial exploratory palette: Carbon `#141A20`, Graphite `#293641`, Chalk `#F1F4F5`, Volt `#C8F566`, Signal `#F27A55`. **Not final.**
- World palettes remain natural; gates and hazards must be readable at speed.
- Avoid anonymous AI-made icon mixes, random asset packs, excessive neon, unexplained glass panels, and motion-heavy menus.
- Create a Figma design system (type, spacing, components, state variants) *before* final UI build. Choose open-licensed fonts and verify redistribution rights.

### Sound and feedback
- Responsive motor tone based on rotor speed/load, collision feedback, restrained countdown and lap sounds.
- Crisp UI navigation feedback; mute and volume controls.
- No excessive artificial camera shake; optional FPV lens effects only.
- Animations should feel tight and quick and never impede restart or input.

### Quality bar
- Every major screen is designed, reviewed, and tested at 720p and 1080p.
- UI uses consistent spacing, typography and icon style.
- Maps have clear landmarks and functional flight lines.
- Art assets have documented origin/license and do not look randomly mixed.

## 7. Performance goals (to validate)

**Development machine:** Lenovo Legion 5 15ARH05, Ryzen 5 4600H, 8 GB RAM, GTX 1650.

**Target player:** Windows PC with 8 GB RAM and entry-level GPU; exact minimum GPU to be determined by hardware testing.

- 720p Lite **at least 30 FPS**, preferably 60 FPS on the agreed low-end test machine.
- 60+ FPS targeted on the primary GTX 1650 development laptop in the training map.
- Stable frame pacing and minimal controller-to-display latency.
- Initial installed game size target under 1 GB, dependent on licensed asset and audio decisions.
- Rendering fidelity must not change simulated flight results.

Do not publish minimum requirements until hardware measurements confirm them.

## 8. Progression and rewards

No XP grind or artificial unlock system in the MVP. Celebrate improvement with locally stored completed lessons, clean laps, personal bests, and optional session summaries. All content is available from the start.

## 9. Explicitly out of scope for MVP

- Multiplayer, server accounts, cloud saves, online leaderboards.
- VR, advanced wind/weather, physically exact propeller CFD.
- Full Betaflight firmware emulation or universal radio support.
- Giant world maps, photorealistic terrain, detailed drone garage.
- Ghost laps and community track editor (good post-MVP candidates).

## 10. Milestones and player-visible deliverables

| Milestone | Deliverable | Gate |
|---|---|---|
| M0 Foundation | Organized project, docs, Git history, baseline tooling | Team agrees on scope |
| M1 First Flight | Graybox field, camera, drone and basic control | 15-minute controlled flight without instability |
| M2 Credible Acro | Rates, motor model, logs, physics tests | Automated tests + pilot evaluation |
| M3 Input and Low-End | Calibration, quality presets, profiling | Target hardware measured |
| M4 Feature Complete | 3 maps, Flight School, Time Trial, UI | Playable end-to-end without manual editing |
| M5 Public Alpha | Signed-off Windows zip/release and docs | No known critical launch/input issues |
| M6 Version 1.0 | Stable, documented free/open release | Acceptance criteria and community feedback reviewed |

## 11. Player acceptance tests

1. Fresh user can select a valid input device and reach flying within five minutes.
2. Unplugging a controller safely disarms or neutralizes controls; no unexpected full throttle.
3. Free flight, restart, pause/resume, and course completion work offline.
4. Missing gates are clearly reported and don't produce an invalid best lap.
5. Player can lower settings and see the framerate improve on a constrained test system.
6. Player can remap controls and preserve settings between sessions.
7. Experienced pilot group assesses flight realism using consistent presets and repeatable exercises.

## 12. Open-source rules

- Public source release when project content/license audit is ready; repository may remain private during initial setup.
- Proposed license: MIT for original game code (confirm dependency compatibility); separate clear licenses for artwork, fonts, and audio as needed.
- No ripped assets, proprietary game content, or copied competitor UI.
- Include README, CONTRIBUTING, third-party credits/licenses, and an issue template.

## 13. Open decisions

- Final product name and logo.
- Licensed font pairing and final visual palette.
- Minimum GPU model and whether integrated graphics will be officially supported.
- Reference 5-inch drone's real mass, motor/prop profile, and tuning source.
- Radio hardware available for testing and independent pilot testers.
- Engine release pin after installation verified.
