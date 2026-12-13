extends Node3D

const CAT := preload("res://scenes/characters/cat_visual.tscn")
const GLOW := preload("res://scripts/systems/safe_exit_cat.gdshader")
const COLORS := [Color("65eaff"), Color("bb91ff"), Color("ff87cf"), Color("ffca83")]
const COUNT := 3

class Drift:
	var model: Node3D
	var progress: float
	var direction: Vector2
	var offset: float
	var duration: float
	var depth: float
	var spin: float
	var size: float

	func reset(angle: float) -> void:
		progress = 0.0
		direction = Vector2.from_angle(angle)
		direction /= maxf(absf(direction.x), absf(direction.y))
		offset = randf_range(-0.78, 0.78)
		duration = randf_range(7.0, 13.0)
		depth = randf_range(1.25, 2.5)
		spin = randf_range(-0.45, 0.45)
		size = randf_range(2, 5)
		model.rotation = Vector3(randf_range(-0.4, 0.4), PI + randf_range(-1.4, 1.4), randf_range(-0.8, 0.8))

var drifts: Array[Drift] = []

func _ready() -> void:
	name = "SafeExitCats"
	for i in COUNT:
		var drift := Drift.new()
		drift.model = CAT.instantiate()
		add_child(drift.model)
		var tint: Color = COLORS[i % COLORS.size()]
		tint.a = randf_range(0.32, 0.53)
		for mesh: MeshInstance3D in drift.model.find_children("*", "MeshInstance3D"):
			var material := ShaderMaterial.new()
			material.shader = GLOW
			material.set_shader_parameter("tint", tint)
			material.set_shader_parameter("brightness", mesh.mesh.material.albedo_color.v * 1.65)
			mesh.material_override = material
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drift.reset(i * TAU / COUNT)
		drift.progress = float((i * 7) % COUNT) / COUNT
		drifts.append(drift)
	_process(0.0)

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != get_parent():
		reparent(camera, false)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_height := tan(deg_to_rad(camera.fov) * 0.5)
	for drift in drifts:
		drift.progress += delta / drift.duration
		if drift.progress >= 1.0:
			drift.reset(randf() * TAU)
		var t := drift.progress
		# Screen edges are at +/-1, leaving room for each model to pass fully out of view.
		var point := drift.direction * lerpf(-1.55, 1.55, t)
		point += drift.direction.orthogonal() * (drift.offset + 0.12 * sin(TAU * t)) * sin(PI * t)
		var depth := drift.depth + 0.22 * cos(TAU * t)
		var span := half_height * depth
		drift.model.rotation.z += delta * drift.spin
		drift.model.rotation.y += delta * 0.22
		drift.model.scale = Vector3.ONE * span * drift.size
		var center := Vector3(point.x * aspect * span, point.y * span, -depth)
		drift.model.position = center - drift.model.basis.y * 0.32
