extends Node3D
func box(size_m: Vector3, at: Vector3, color: Color, collision: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size_m
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	visual.material_override = mat
	add_child(visual)
	visual.position = at
	if collision:
		var solid := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var geometry := BoxShape3D.new()
		geometry.size = size_m
		shape.shape = geometry
		solid.add_child(shape)
		add_child(solid)
		solid.position = at

func _ready() -> void:
	box(Vector3(200,0.2,200),Vector3(0,-0.1,0),Color(0.24,0.29,0.22),true)
	for i in range(-100,101,10):
		box(Vector3(0.035,0.002,200),Vector3(i,0.002,0),Color(0.45,0.49,0.4))
		box(Vector3(200,0.002,0.035),Vector3(0,0.002,i),Color(0.45,0.49,0.4))
	for distance in [10,25,50]:
		box(Vector3(1,2,1),Vector3(5,1,-distance),Color(0.75,0.65,0.35),true)
		var label := Label3D.new()
		label.text = "%d m" % distance
		label.position = Vector3(5,2.6,-distance)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.01
		add_child(label)
	box(Vector3(0.6,0.003,0.6),Vector3(0,0.004,0),Color(0.65,0.8,0.22))
	var environment := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(0.42,0.62,0.8)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color.WHITE
	sky.ambient_light_energy = 0.65
	environment.environment = sky
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-25,0)
	add_child(sun)
