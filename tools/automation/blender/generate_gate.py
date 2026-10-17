"""Disposable five-piece FPV gate; runs only in a fresh background Blender."""
import argparse
import json
import math
import re
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from asset_helpers import aim_at, cube, export_glb, material, unwrap, validate_glb


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--spec", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8-sig"))
    keys = {"asset_name", "opening_width_m", "opening_height_m", "beam_m", "foot_depth_m", "preview"}
    if set(spec) != keys or not isinstance(spec["asset_name"], str) or not re.fullmatch(r"[a-z][a-z0-9_]{0,47}", spec["asset_name"]):
        raise ValueError("Invalid asset specification keys/name")
    for key in keys - {"asset_name", "preview"}:
        value = spec[key]
        if type(value) not in (int, float) or not math.isfinite(value) or not 0 < value <= 20:
            raise ValueError(f"Invalid dimension: {key}")
    w, h, b, depth = [spec[key] for key in ("opening_width_m", "opening_height_m", "beam_m", "foot_depth_m")]
    if b >= min(w, h) / 2 or depth < b or type(spec["preview"]) is not bool:
        raise ValueError("Invalid beam/feet/preview")
    output = Path(args.output).resolve()
    generated = Path(__file__).resolve().parents[3] / "generated"
    output.relative_to(generated.resolve())  # refuses output outside generated/
    output.mkdir(parents=True, exist_ok=True)
    glb = output / (spec["asset_name"] + ".glb")
    if any((output / name).exists() for name in [glb.name, "asset_expected.json", "blender_report.json", "preview.png", "authoring"]):
        raise FileExistsError("Refusing to overwrite an existing asset run")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)  # only factory-startup scratch scene
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    lime = material("GateLime", (0.56, 0.75, 0.15, 1))
    graphite = material("GateGraphite", (0.055, 0.075, 0.085, 1))
    root = bpy.data.objects.new(spec["asset_name"], None)
    scene.collection.objects.link(root)
    parts = []
    for sign, label in [(-1, "Left"), (1, "Right")]:
        x = sign * (w + b) / 2
        parts.append(cube(label + "Post", (b, b, h), (x, 0, h / 2), lime, root))
        parts.append(cube(label + "Foot", (b, depth, b), (x, 0, b / 2), graphite, root))
    parts.append(cube("TopBeam", (w + 2 * b, b, b), (0, 0, h + b / 2), lime, root))
    for part in parts:
        unwrap(part)
    export_glb(glb, [root] + parts)
    report = validate_glb(glb, 5)
    report["blender_version"] = bpy.app.version_string
    # Expected axes AFTER Blender's glTF Y-up conversion.
    expected = {"asset_file": glb.name, "root_name": spec["asset_name"],
                "size_m": [w + 2 * b, h + b, depth],
                "min_m": [-(w + 2 * b) / 2, 0, -depth / 2],
                "mesh_count": 5, "triangles": 60}
    (output / "asset_expected.json").write_text(json.dumps(expected, indent=2), encoding="utf-8")
    (output / "blender_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    if spec["preview"]:
        ground = material("PreviewGround", (0.12, 0.14, 0.15, 1))
        cube("PreviewGround", (30, 30, 0.1), (0, 0, -0.06), ground)
        bpy.ops.object.camera_add(location=(w * 1.3, -w * 2, h * 1.2))
        camera = bpy.context.object
        aim_at(camera, (0, 0, h / 2))
        camera.data.type = "ORTHO"
        camera.data.ortho_scale = max(w, h) * 1.65
        scene.camera = camera
        bpy.ops.object.light_add(type="AREA", location=(1, -4, 7))
        lamp = bpy.context.object
        lamp.data.energy = 1600
        lamp.data.shape = "DISK"
        lamp.data.size = 6
        aim_at(lamp, (0, 0, h / 2))
        scene.world.color = (0.2, 0.2, 0.2)
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 16
        scene.render.resolution_x = 640
        scene.render.resolution_y = 480
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.render.filepath = str(output / "preview.png")
        bpy.ops.render.render(write_still=True)
        if not (output / "preview.png").is_file():
            raise RuntimeError("Preview render missing")
    authoring = output / "authoring"
    authoring.mkdir()
    (authoring / ".gdignore").write_text("", encoding="utf-8")
    bpy.ops.wm.save_as_mainfile(filepath=str(authoring / "source.blend"))
    print("PASS: Blender asset export and GLB checks")


if __name__ == "__main__":
    main()
