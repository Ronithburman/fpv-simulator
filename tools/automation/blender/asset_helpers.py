"""Small Blender-only helpers. Metres, X right, Y forward, Z up; GLB converts Y-up."""
import json
import math
import struct
from pathlib import Path

import bpy
from mathutils import Vector


def material(name, rgba):
    result = bpy.data.materials.new(name)
    result.diffuse_color = rgba
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Roughness"].default_value = 0.8
    return result


def transform_mesh(obj, dimensions, location, rotation=(0, 0, 0)):
    """Apply dimensional scale to vertices; rotation/location remain explicit."""
    obj.dimensions = dimensions
    obj.location = location
    obj.rotation_euler = rotation
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)


def cube(name, dimensions, location, surface, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1, calc_uvs=True)
    obj = bpy.context.object
    obj.name = name
    transform_mesh(obj, dimensions, location)
    obj.data.materials.append(surface)
    obj.parent = parent
    return obj


def unwrap(obj):
    """Optional UV operation for later simple assets; no textures are downloaded."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def export_glb(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                              use_selection=True, export_yup=True,
                              export_cameras=False, export_lights=False)


def validate_glb(path, expected_meshes):
    """Validate actual GLB bytes, not merely a successful exporter return value."""
    raw = Path(path).read_bytes()
    if len(raw) < 20:
        raise ValueError("GLB is empty/truncated")
    magic, version, total = struct.unpack_from("<4sII", raw)
    if magic != b"glTF" or version != 2 or total != len(raw):
        raise ValueError("Invalid GLB header/length")
    offset, chunks = 12, []
    while offset < len(raw):
        if offset + 8 > len(raw):
            raise ValueError("Truncated chunk header")
        length, kind = struct.unpack_from("<II", raw, offset)
        offset += 8
        if length % 4 or offset + length > len(raw):
            raise ValueError("Invalid GLB chunk bounds/alignment")
        chunks.append((kind, raw[offset:offset + length]))
        offset += length
    if len(chunks) != 2 or chunks[0][0] != 0x4E4F534A or chunks[1][0] != 0x004E4942:
        raise ValueError("Expected embedded JSON and BIN chunks")
    data = json.loads(chunks[0][1])
    if len(data.get("meshes", [])) != expected_meshes or len(data.get("materials", [])) != 2:
        raise ValueError("Unexpected GLB mesh/material count")
    buffers = data.get("buffers", [])
    if len(buffers) != 1 or "uri" in buffers[0] or buffers[0]["byteLength"] > len(chunks[1][1]):
        raise ValueError("Expected one valid embedded buffer")
    for view in data.get("bufferViews", []):
        if view.get("buffer", 0) != 0 or view.get("byteOffset", 0) + view["byteLength"] > buffers[0]["byteLength"]:
            raise ValueError("Buffer view exceeds embedded buffer")
    triangles = 0
    for mesh in data["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4 or "POSITION" not in primitive["attributes"] or "TEXCOORD_0" not in primitive["attributes"]:
                raise ValueError("Expected triangle meshes with positions and UVs")
            count = data["accessors"][primitive["indices"]]["count"]
            if count % 3:
                raise ValueError("Invalid triangle indices")
            triangles += count // 3
    if triangles != 60:
        raise ValueError(f"Expected 60 triangles, got {triangles}")
    return {"bytes": len(raw), "meshes": expected_meshes, "materials": 2,
            "triangles": triangles, "glb_version": version}


def aim_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
