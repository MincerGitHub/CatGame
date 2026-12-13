extends Button

var motion: Tween

func _ready() -> void:
	mouse_entered.connect(_bounce.bind(true))
	mouse_exited.connect(_bounce.bind(false))
	button_down.connect(_squash)
	button_up.connect(func(): _bounce(is_hovered()))
	visibility_changed.connect(_reset)

func _reset() -> void:
	if motion:
		motion.kill()
	scale = Vector2.ONE
	pivot_offset = size * 0.5

func _squash() -> void:
	var current := scale
	_reset()
	scale = current
	motion = create_tween()
	motion.tween_property(self, "scale", Vector2(1.015, 0.88), 0.07).set_trans(Tween.TRANS_QUAD)

func _bounce(over: bool) -> void:
	if motion:
		motion.kill()
	pivot_offset = size * 0.5
	var target := Vector2(1.025, 1.065) if over and not disabled else Vector2.ONE
	motion = create_tween()
	motion.tween_property(self, "scale", target, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
