# FPV Simulator — Art Direction & UI/UX Guide

**Document version:** 0.1 (design baseline)  
**Status:** Approved direction; individual assets and screen designs pending  
**Project:** Free and open-source Windows FPV simulator  
**Target hardware:** 8 GB RAM, entry-level dedicated GPU; 720p Lite baseline  
**Engine:** Godot 4.x; Compatibility renderer first

> **Creative thesis:** A purposeful motorsport interface wrapped around a believable, art-directed flying world. The game must feel designed by a small, thoughtful studio—not like a website, an asset flip, or a collage of AI-generated imagery.

## 1. Locked creative direction

- **Interface:** Direction B — **Professional Motorsport**. Distinctive editorial layout, racing typography, compact controls, data hierarchy and disciplined motion.
- **World:** Direction C refined to **Stylized Realism**. Realistic scale and silhouettes, simplified geometry, restrained surface detail and believable light. **Not cartoon, low-poly novelty, or photorealism at any cost.**
- **Flight:** Physics accuracy has priority over visual effects. Visual settings cannot change gate size, collision shapes, flight physics or track layout.
- **Experience:** A *native game*, not a website dashboard. Fast boot-to-flight, controller-friendly focus, meaningful sound and transitions, and no unnecessary login.

## 2. Non-negotiable design principles

1. **Readability at speed.** Track gates, poles, trees and concrete edges must remain legible in motion and at 720p.
2. **Authentic proportions.** Use real-world scale in meters; gates and obstacles must support realistic FPV practice.
3. **Restraint beats effects.** No default bloom haze, neon glows, glass cards, giant corner radii or arbitrary gradients.
4. **Consistency across screens and worlds.** Limited typography, palette, iconography and materials; document intentional exceptions.
5. **Handcrafted composition.** Layouts and environments need deliberate silhouettes, focal points, landmarks and navigation flows.
6. **Performance is visual design.** Art must remain attractive in Lite mode. Avoid relying on GPU-heavy effects to achieve a recognizable look.
7. **Accessible controls.** Keyboard, mouse and controller/radio-adjacent navigation; explicit focus indication; customizable inputs.
8. **Legally distributable assets.** Track the license/source of every external texture, model, font and sound. Never copy competitor branding or assets.

## 3. Art pillars

### Pillar A — Motorsport precision

- Flat, well-aligned planes and intentional typography; labels resemble timing sheets and paddock instruments.
- Use grid, hairline dividers, strong numeric hierarchy and small functional labels.
- Real data when displayed: do not decorate menus with fake telemetry.
- Avoid a dashboard full of equally weighted cards.

### Pillar B — Grounded locations

- Build maps as plausible places: a maintained training field, a compact race facility, a repurposed industrial yard.
- Natural imperfections, subtle age, scuffs and wear are welcome when they make sense.
- Do not scatter random props for visual density. Every prop should support route readability, practice or world identity.

### Pillar C — Lightweight character

- Recognizable palette, silhouettes, banners, signage and landmark shapes.
- Lighting and material values should carry mood even with expensive effects disabled.
- Favor modular repeatable asset families with purposeful variations.

## 4. Starter visual tokens (proposals, not irrevocable brand colors)

| Token | Hex | Usage |
|---|---|---|
| Ink / Carbon | `#151A1D` | Primary dark UI backgrounds |
| Graphite | `#252D31` | Panel surfaces |
| Slate | `#526069` | Secondary dividers and framing |
| Chalk | `#F2F0E9` | Primary text |
| Mist | `#B7C1C3` | Secondary text |
| Signal Lime | `#C7E76B` | Selection, important primary actions, race gate markers |
| Track Orange | `#DA7848` | Secondary motorsport signage; optional accent |
| Caution Red | `#D9544D` | Errors and warnings only |

**Use accent sparingly:** approximately 80% neutral surfaces, 15% light/secondary content, 5% accent in the interface. Do not enforce this ratio mechanically. Test color contrast at actual 720p resolution and support a high-contrast HUD option.

### Typography candidates

- **Display / race headers:** *Barlow Condensed* (Bold/Semibold), subject to font license review.
- **Interface / body:** *Inter* (Regular/Medium/Semibold), subject to license review.
- **Telemetry numbers:** Tabular numerals in Inter; use a separate mono font only where it improves legibility.
- Keep to two font families for v1, consistent number formatting, and a limited type scale.
- No oversized web-hero headlines or excessive all-caps body text.

### Geometry and spacing

- Design primarily for **16:9 at 1920×1080**, verify downscaled/real **1280×720**, and check other common aspect ratios.
- Align UI to an intentional 8 px spacing rhythm (exceptions where needed).
- Corners: primarily square or small (2–6 px), not pill-shaped by default.
- Use clean lines, thin separators, intentional whitespace and larger targets for controller navigation.
- Focus states must be visible even without color; do not rely solely on hover.

## 5. UI screen specifications

### A. Main menu

**Goal:** Enter a flight in three or fewer intentional steps after initial controller setup.

- Full-viewport in-engine environment or controlled replay camera, not a website hero image.
- Strong left or side-rail menu: **Free Flight**, **Race**, **Flight School**, **Drone Setup**, **Settings**, **Exit**.
- Show current drone, map and input profile as concise contextual info.
- Use restrained animated world motion; menus remain readable against changing backgrounds.
- Avoid marketing copy, pricing panels, feature cards, decorative graphs and generic SaaS components.

### B. Flight HUD

**Goal:** Useful information without obstructing flight.

- Default: flight mode, armed/disarmed state, lap time when racing, checkpoint status, optional battery simulation.
- Optional overlays: speed, stick display, drone rate readout, FPS/frame time for testing.
- Hide nonessential UI in immersive Free Flight mode.
- Ensure high contrast over sky, grass, shade and concrete; support adjustable HUD scale.
- **Critical safety/clarity:** instantly understandable pause, reset and controller-disconnect messages.
- Do not show measurements the simulation cannot meaningfully produce.

### C. Controller calibration

**Goal:** A first-time user can map their USB radio without guessing.

1. Detect available controllers; let user choose one.
2. Prompt the user to move each axis (throttle, yaw, pitch, roll) one at a time.
3. Show clear live stick bars and direction; correct inversion and dead zones.
4. Test neutral values and throttle range before enabling flight.
5. Save named profile; show connected/disconnected state and a safe input-loss response.

### D. Drone setup

- Split into **Basic** (drone preset, camera tilt, flight mode) and **Advanced** (rates, expo, response characteristics).
- Use precise units, reasonable limits, reset-to-defaults and plain-language hints.
- Avoid pretending a visual rotor/frame change alters physics unless its model actually does.

### E. Race results and training

- Prioritize best lap, current lap, penalties, checkpoint progress and personal improvement.
- Present concise skill feedback tied to logged flight data. No vague “AI coach” claims.
- Fast rematch/restart, keyboard/controller accessible.

## 6. Motion, sound and feel

- **Motion:** 100–200 ms micro-transitions as an initial guide; direct and crisp, not bouncy. Permit reduced motion.
- **Feedback:** Every selection has visual focus; major actions have subtle confirmation sound.
- **Race countdown:** Minimal graphics, strong time rhythm, clear start cue; never block a rapid restart longer than necessary.
- **Drone audio:** Pitch/load-aware motor sound, collision response and optional wind. Avoid overpowering training signals.
- **Silence is useful:** UI should not beep constantly; provide adjustable UI, drone and ambience volume.

## 7. Environment art specification

### Scale and shape

- Use Godot units consistently: **1 unit = 1 meter**.
- Model flight-critical gates, poles and gaps at documented real-world dimensions.
- Preserve collision and checkpoint geometry across Lite/Balanced/High settings.
- Simplify distant geometry first, not close flight obstacles.

### Materials

- Physically plausible base colors and roughness: painted metal, weathered concrete, grass, asphalt, carbon fiber.
- Favor clear material separation over hyper-detailed noise.
- Use texture atlases/reusable materials where beneficial; avoid unique 4K textures for small props.
- Original decals and signage should share one graphic language.

### Lighting

- Start with a legible daylight setup: one coherent sun direction, ambient fill, stable shadows when enabled.
- Lite mode must remain attractive without ambient occlusion, volumetric fog or costly postprocessing.
- Avoid extreme color grading that changes depth cues or camouflages gates.

### World set 01: Training Field

- Broad grass training area, simple terrain, a launch pad, clearly marked gate zones, scattered boundary trees and a memorable distant landmark.
- Warm neutral daylight; calm, easy-to-read spatial composition.

### World set 02: Race Circuit

- Purpose-built route, consistent gate family, turn markers, barriers, timing start/finish, recognizable track zones.
- Strong route contrast; no visual clutter at corner entries.

### World set 03: Industrial Playground

- Credible small yard: containers, pipes, bays, gantries and concrete blocks with functional routes and gaps.
- Modular pieces and restrained material palette; avoid implausible random piles of assets.

## 8. Production workflow for Blender beginners

1. **Reference board:** Gather legal reference images showing real proportions and material behavior; capture measurements where possible.
2. **Blockout in Godot:** Create simple boxes, cylinders and ramps to test flight lines before making decorative art.
3. **Asset list:** Identify the few reusable pieces needed by the blockout.
4. **Blender script-assisted models:** Use small, understandable Python scripts to generate straightforward frames, gates, crates and pipes; review and refine them manually.
5. **Export:** `.glb` via glTF; apply scale/transforms, use sensible pivots and clear names.
6. **Test in Godot:** Verify dimensions, collision, lighting, draw calls and performance.
7. **Polish selectively:** Add detail where pilots will notice it, especially landmarks and near-flight surfaces.

A scripted model is a starting point, **not final art by default**. Review silhouettes, material consistency and scene composition.

## 9. Art budgets: starting targets, to be profiled

These are guidance—not hard hardware guarantees.

| Asset class | Starting budget |
|---|---|
| Standard race gate | ~300–1,500 visible triangles |
| Small modular prop | ~100–1,500 visible triangles |
| Hero drone (visible in menus) | ~10,000–25,000 triangles, reduce if profiling requires |
| Ordinary materials | Prefer 512–1024 px textures and reuse/atlases |
| Lite rendering | 720p, reduced shadows and vegetation, little/no post-processing |
| Preferred gameplay | 60 FPS on reference GTX 1650 system; test weaker GPU separately |

Do not optimize from polygon counts alone. Profile total visible triangles, draw calls, overdraw, textures, vegetation density, CPU physics, VRAM and frame times.

## 10. AI-assisted production rules

- Never ask AI to generate the entire game's interface in one prompt.
- Specify each screen's information hierarchy, focus order, layout measurements, interaction states and responsive behavior.
- AI-generated geometry or scripts must be checked against real references, license restrictions and our style guide.
- Reject generic gradients, floating cards, mismatched icon families, oversaturated palettes and impractical sci-fi details.
- Use a single reviewed component system for panels, buttons, labels and settings.
- Take in-engine screenshots at **720p** and **1080p** during every design review.
- Maintain a `docs/ASSET_REGISTER.md` later: asset name, creator, source, license, modifications and attribution requirements.
- A design is accepted only after human review **and** a real in-game usability/performance check.

## 11. Design review checklist

Before approving any UI screen or map:

- [ ] Does it look like a cohesive racing game rather than a website dashboard?
- [ ] Can the main task be understood within a few seconds?
- [ ] Does keyboard/controller focus remain visible?
- [ ] Are small labels readable at 1280×720?
- [ ] Is color contrast usable over both bright and dark gameplay backgrounds?
- [ ] Does every displayed metric have a real meaning?
- [ ] Are world scale and collision accurate for practice?
- [ ] Do assets share believable materials and coherent art direction?
- [ ] Does Lite mode still look intentionally designed?
- [ ] Are fonts, models, textures, audio and decals legally distributable?
- [ ] Is performance measured rather than assumed?
- [ ] Would removing a purely decorative effect improve clarity? If yes, remove it.

## 12. Next design deliverables (no implementation yet)

1. A reference board with examples of desirable *layout, environmental lighting, materials and track readability* (not assets to copy).
2. Figma wireframes for **Main Menu**, **Flight HUD**, and **Controller Calibration** at 1920×1080 and checked at 1280×720.
3. A tiny interface component kit: typography styles, colors, button/focus states, separators and telemetry labels.
4. A Godot greybox for the Training Field, **after** the design documents are reviewed.
5. A first pass of original racing-gate artwork and signage, based on realistic measurements.

---

**Decision record:** Professional Motorsport UI + Stylized Realism environments is the selected direction. Any significant departure must be explicitly discussed before asset production or implementation.
