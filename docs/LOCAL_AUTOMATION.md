# Local development automation

This is an on-demand CLI, not an autonomous agent. Commands execute locally and
stop after a bounded task. There are no model calls, paid APIs, downloads, scheduled
jobs, external libraries, or production scene changes.

## Quick start (PowerShell 7)

From `C:\projects\fpv-simulator`:

```powershell
.\tools\dev.ps1 -Task Doctor
.\tools\dev.ps1 -Task Validate
.\tools\dev.ps1 -Task Asset
.\tests\automation_smoke.ps1
.\tools\dev.ps1 -Task Asset -Spec tools/automation/specs/racing_gate.json -AssetName practice_gate -OutputDirectory generated/automation/gates
```

If tools are not on PATH, standard local paths are checked. Explicit overrides:

```powershell
.\tools\dev.ps1 -Task Asset -GodotPath 'C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe' -BlenderPath 'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe'
```

Godot must report version 4.7.2. Blender is detected, its version logged, and the
actual export is tested; this setup was developed against Blender 5.2.2 LTS.
No standalone Python installation is required: Python runs inside Blender.

## Reuse and isolation

Validate runs the existing `tests/validate.ps1` unchanged and saves its stdout,
stderr and warnings. That suite imports the project and executes menu and Stage 1
math tests. Run it directly for a quick check without retaining pipeline logs.

Asset runs a JSON specification through a factory-startup Blender process, GLB
byte checks, a fresh disposable Godot import, and geometry validation. Each run
gets a unique timestamp/identifier folder under `generated/automation/`. An
alternate output folder must remain below this repository's `generated/` directory;
linked/junction output paths are rejected. Existing runs are never overwritten.

`generated/.gdignore` excludes the entire tree from production project import.
The fixture is explicitly launched as its own Godot project, with Compatibility
rendering. Source templates under `tools/automation/` also have `.gdignore`.
Generated files are Git-ignored. They are not automatically copied to `assets/`.

## Gate specification

Copy the example JSON and change only these supported keys:

| Key | Meaning |
|---|---|
| asset_name | Lowercase identifier, up to 48 characters, no path or reserved device name |
| opening_width_m | Clear distance between posts |
| opening_height_m | Ground to underside of top beam |
| beam_m | Square beam width/depth |
| foot_depth_m | Front-to-back depth of each foot, at least beam_m |
| preview | Boolean: render a CPU preview PNG when true |

Dimensions must be finite, positive and at most 20 m; beams must be smaller than
half the opening dimensions. Unknown keys and invalid configuration fail before
Blender generation. The demo is a 3 m x 2.5 m opening, 0.12 m beams, 0.6 m feet.
There are five boxes, two materials, 60 triangles, UVs, and no external textures.
The feet overlap the post bases deliberately; this is disposable visual geometry,
not collision geometry or a mechanically engineered gate.

Blender uses metres, X right, Y forward, Z up; glTF export converts to Y-up for
Godot. Expected Godot outer dimensions are 3.24 x 2.62 x 0.6 m for the demo,
with origin centred on the ground. No arbitrary scale correction is applied.

## Artifacts and reviews

Each run contains `SUMMARY.md`, `report.json`, executable-version logs and per-step
stdout/stderr/warning logs. Asset runs additionally contain `spec.json` and:

```text
godot_fixture/
  project.godot
  <asset_name>.glb
  authoring/source.blend       # .gdignore prevents Blender-source auto-import
  preview.png                 # only when requested
  blender_report.json         # GLB bytes, triangles, mesh/material counts
  asset_expected.json         # independently checked dimensions/structure
  asset_report.json           # actual Godot geometry results
  asset_preview.tscn          # isolated camera/light/asset test scene
  validate_asset.gd
```

The GLB check verifies magic/version/length, embedded chunks and buffer ranges,
mesh/material counts, triangles, and UV attributes. Godot independently loads the
imported scene, traverses meshes, checks materials/UVs, world-space bounds and
ground origin within 5 mm, then saves the fixture. No race or gameplay code is added.

Inspect `preview.png` and open `authoring/source.blend` for Blender presentation. Import the
isolated `godot_fixture/project.godot`, then run its `asset_preview.tscn` for Godot
presentation. Never assume these editor checks passed from the JSON report alone.
Successful automation stops with a manual-review requirement; it cannot approve
the asset for production. Preview objects/lights are excluded from GLB export.

Existing menu captures remain available without changing the pipeline:

```powershell
& 'C:\Apps\Godot\Godot_v4.7.2-stable_win64.exe' --path . --script res://tests/main_menu_smoke.gd -- --capture
```

For an isolated asset fixture, the underlying commands are equivalent to:

```powershell
& $GodotPath --headless --path $FixturePath --editor --import
& $GodotPath --headless --path $FixturePath --script res://validate_asset.gd
```

## Failure policy and limits

- Missing tools/spec errors stop immediately. A failed command cannot become PASS.
- Processes have bounded timeouts: versions 30 s, Blender 180 s, asset import 120 s,
  asset checks 60 s, existing validation suite 240 s. Timed-out process trees stop.
- Only pre-launch OS sharing/lock violations (32/33) get up to two retries.
  There is no retry of started generation, parse failures, invalid geometry or timeout.
- Exit codes, engine errors and explicit success markers are checked. Warnings are
  retained separately and in JSON; warnings are not silently called failures or hidden.
- Re-run a failed task after fixing its specific cause; it creates a fresh run.
  Old outputs are retained for comparison. Nothing automatically deletes them.
- The GLB parser is a narrow check for this generator, not a general glTF conformance
  validator. No arbitrary asset types, textures, animation or collision generation yet.
- In a restricted Codex sandbox, Godot may require approval to access its standard
  user-data/editor-settings folders. Do not bypass those permissions.

For usage efficiency, run commands locally first. Give Codex a focused task with
the run's SUMMARY.md and relevant failing log tail, not the full repository/log tree.
Use the handoff document and three task templates to avoid repeating project context.

The automation smoke test verifies argument boundaries, exit-code failure, error
diagnostics despite exit zero, timeout termination, missing success markers,
warning retention, missing executables, output confinement and invalid specs.
Its intentional failures are contained test cases, not pipeline failures.
The OS lock retry path is implemented but not forced in tests; successful proof
runs needed zero retries. GPU rendering in the Godot editor remains a manual check.
