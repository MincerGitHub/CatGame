extends Node3D

@export var passcode := "1024"
var discovered := false
var keypad_retired := false

func _ready() -> void:
	$Keypad.hide()
	$Keypad/HUD/Prompt.hide()

func reveal_keypad() -> void:
	if discovered or keypad_retired:
		return
	discovered = true
	$Keypad.show()
	$Panel/WatchingEye.reveal_eye()
@onready var sensor: Area3D = $CatSensor
@onready var panel: Node3D = $Panel
@onready var collider: CollisionShape3D = $Panel/Body/Collision
@onready var display: Label3D = $Keypad/Display
@onready var prompt: Label = $Keypad/HUD/Prompt
var open_amount := 0.0
var hold_time := 0.0
var entering := false
var digits := ""
var rejected := false

func _input(event: InputEvent) -> void:
	if not discovered or not prompt.visible or hold_time > 0.0:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_E or event.physical_keycode == KEY_E:
		entering = true
	elif not entering:
		return
	elif key == KEY_ESCAPE:
		_reset_input()
	elif key == KEY_BACKSPACE:
		digits = digits.left(maxi(0, digits.length() - 1))
		rejected = false
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		if digits == passcode and not digits.is_empty():
			hold_time = 3.0
			_reset_input()
		else:
			digits = ""
			rejected = true
	elif (key >= KEY_0 and key <= KEY_9) or (key >= KEY_KP_0 and key <= KEY_KP_9):
		if digits.length() < passcode.length():
			digits += str(key - (KEY_KP_0 if key >= KEY_KP_0 else KEY_0))
			rejected = false
	else:
		return
	get_viewport().set_input_as_handled()

func retire_keypad() -> void:
	keypad_retired = true
	discovered = false
	$Keypad.hide()
	$Panel/WatchingEye.hide()
	$Panel/WatchingEye.set_process(false)
	prompt.hide()
	_reset_input()

func _reset_input() -> void:
	entering = false
	digits = ""
	rejected = false

func _physics_process(delta: float) -> void:
	var outside := false
	hold_time = maxf(0.0, hold_time - delta)
	for cat in sensor.get_overlapping_bodies():
		if not cat.has_signal("interact_pressed"):
			continue
		var offset := to_local(cat.global_position)
		if offset.z > 0.0 or (open_amount > 0.0 and absf(offset.z) < 0.7):
			hold_time = maxf(hold_time, 1.0)
		elif discovered and cat.controls_enabled and not cat.hiding:
			outside = true
	if not outside:
		_reset_input()
	var opening := hold_time > 0.0
	open_amount = move_toward(open_amount, 1.0 if opening else 0.0, delta * 3.0)
	panel.position.y = 0.375 + open_amount * 0.82
	collider.disabled = open_amount >= 0.95
	display.text = "OPEN" if opening else ("ERROR" if rejected else "LOCKED")
	display.modulate = Color("65ffbd") if opening else Color("ff8154")
	prompt.visible = outside
	if outside:
		if opening:
			prompt.text = "已解锁"
		elif entering:
			var title := "密码错误，请重试" if rejected else "电子密码锁"
			prompt.text = title + "   " + digits.rpad(passcode.length(), "_") + "\nEnter 确认    Backspace 删除    Esc 取消"
		else:
			prompt.text = "E  输入密码"
