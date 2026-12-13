extends MeshInstance3D
## A wall mark revealed after reading the letter; closes its eyelids periodically.
var active := false
var elapsed := 0.0
var reveal_amount := 0.0
var openness := 1.0
var ink: ShaderMaterial

func _ready() -> void:
	ink = material_override.duplicate() as ShaderMaterial
	material_override = ink
	hide()
	set_process(false)

func reveal_eye() -> void:
	if active:
		return
	active = true
	elapsed = 0.0
	show()
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	reveal_amount = move_toward(reveal_amount, 1.0, delta / 0.9)
	var blink_phase := fmod(elapsed + 2.4, 4.2)
	openness = 1.0 - sin(blink_phase / 0.26 * PI) if blink_phase < 0.26 else 1.0
	ink.set_shader_parameter("reveal", reveal_amount)
	ink.set_shader_parameter("openness", openness)
