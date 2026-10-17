extends SceneTree
var failures: Array[String] = []
var mesh_count := 0
var triangles := 0
var bounds := AABB()
var has_bounds := false

func require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	call_deferred("validate")

func inspect_node(node: Node) -> void:
	if node is MeshInstance3D:
		mesh_count += 1
		var mesh: Mesh = node.mesh
		require(mesh != null, "Mesh resource must exist")
		if mesh != null:
			var transformed: AABB = node.global_transform * mesh.get_aabb()
			bounds = bounds.merge(transformed) if has_bounds else transformed
			has_bounds = true
			for surface in mesh.get_surface_count():
				require(mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES, "Triangle surface required")
				var arrays := mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				triangles += (indices.size() if not indices.is_empty() else vertices.size()) / 3
				require(node.get_active_material(surface) != null, "Material imported")
				require(arrays[Mesh.ARRAY_TEX_UV] != null and not arrays[Mesh.ARRAY_TEX_UV].is_empty(), "UVs imported")
	for child in node.get_children():
		inspect_node(child)

func validate() -> void:
	var expected = JSON.parse_string(FileAccess.get_file_as_string("res://asset_expected.json"))
	if not expected is Dictionary:
		push_error("Missing expected asset specification")
		quit(1)
		return
	var packed = load("res://" + expected.asset_file)
	require(packed is PackedScene, "GLB imports as PackedScene")
	if not packed is PackedScene:
		quit(1)
		return
	var fixture := Node3D.new()
	fixture.name = "AssetPreview"
	root.add_child(fixture)
	var asset: Node = packed.instantiate()
	fixture.add_child(asset)
	asset.owner = fixture
	# Godot may insert a file-name wrapper and rename it to avoid a name clash.
	var named_asset: Node = asset if str(asset.name) == expected.root_name else asset.find_child(expected.root_name, true, false)
	require(named_asset != null, "Named Blender asset node preserved beneath optional importer wrapper")
	if named_asset != null:
		require(named_asset.get_child_count() == 5, "Named gate has five direct parts")
	inspect_node(asset)
	var size_expected := Vector3(expected.size_m[0], expected.size_m[1], expected.size_m[2])
	var min_expected := Vector3(expected.min_m[0], expected.min_m[1], expected.min_m[2])
	require(mesh_count == int(expected.mesh_count), "Five expected mesh parts")
	require(triangles == int(expected.triangles), "Expected low polygon budget")
	require(bounds.size.distance_to(size_expected) < 0.005, "Metre scale and Y-up dimensions")
	require(bounds.position.distance_to(min_expected) < 0.005, "Ground-centred origin")
	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	fixture.add_child(camera)
	camera.owner = fixture
	camera.position = Vector3(size_expected.x, size_expected.y, size_expected.x * 2)
	camera.look_at(Vector3(0, size_expected.y / 2, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.name = "PreviewLight"
	fixture.add_child(light)
	light.owner = fixture
	light.rotation_degrees = Vector3(-40, -30, 0)
	var scene := PackedScene.new()
	require(scene.pack(fixture) == OK, "Fixture scene can be packed")
	require(ResourceSaver.save(scene, "res://asset_preview.tscn") == OK, "Fixture scene saved")
	ProjectSettings.set_setting("application/run/main_scene", "res://asset_preview.tscn")
	require(ProjectSettings.save() == OK, "Fixture startup scene configured after creation")
	var report := {"status": "PASS" if failures.is_empty() else "FAIL", "mesh_count": mesh_count, "triangles": triangles, "size_m": [bounds.size.x, bounds.size.y, bounds.size.z], "failures": failures}
	var file := FileAccess.open("res://asset_report.json", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write asset report")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	if failures.is_empty():
		print("PASS: Godot asset geometry and fixture")
	fixture.queue_free()
	quit(0 if failures.is_empty() else 1)
