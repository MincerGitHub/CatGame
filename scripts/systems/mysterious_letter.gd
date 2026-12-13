extends Node3D
## The checkpoint attempt unlocks discovery, once per level visit.
var triggered := false
var reading := false
var letter_read := false
var previous_paused := false
var previous_mouse_mode := Input.MOUSE_MODE_CAPTURED
var cat: CharacterBody3D
var door: Node3D
@onready var letter: Node3D = $Letter
@onready var prompt: Label = $HUD/Prompt
@onready var page: Control = $HUD/Page

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	letter.hide()
	prompt.hide()
	page.hide()
	cat = get_tree().current_scene.get_node_or_null("Cat") as CharacterBody3D
	door = get_parent().get_node_or_null("Walls/@MeshInstance3D@301/SecretTunnel/HiddenDoor")
	$HUD/Page/Panel/Margin/Rows/Close.pressed.connect(_close_letter)
	if is_instance_valid(cat):
		cat.checkpoint_blocked.connect(_on_checkpoint_blocked)

func _on_checkpoint_blocked() -> void:
	if triggered:
		return
	triggered = true
	var behind := cat.global_position + Vector3(-1.6, 0.0, 0.0)
	var ray := PhysicsRayQueryParameters3D.create(behind + Vector3.UP, behind - Vector3.UP * 2.0, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	if not ground.is_empty():
		behind.y = ground.position.y
	letter.global_position = behind + Vector3(0.0, 0.025, 0.0)
	letter.show()

func _process(_delta: float) -> void:
	if not triggered or reading or not is_instance_valid(cat) or get_tree().paused:
		prompt.hide()
		return
	var offset := letter.global_position - cat.global_position
	offset.y = 0.0
	var visual := cat.get_node("CatVisual") as Node3D
	var facing := -visual.global_basis.z
	prompt.visible = cat.controls_enabled and not cat.hiding and offset.length() < 2.2 and (offset.length() < 0.3 or facing.dot(offset.normalized()) > 0.15)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if reading and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_E):
		_close_letter()
		get_viewport().set_input_as_handled()
	elif not reading and prompt.visible and event.physical_keycode == KEY_E:
		_open_letter()
		get_viewport().set_input_as_handled()

func _open_letter() -> void:
	if reading or not triggered or not cat.controls_enabled:
		return
	reading = true
	letter_read = true
	previous_paused = get_tree().paused
	previous_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	prompt.hide()
	page.show()
	$HUD/Page/Panel/Margin/Rows/Close.grab_focus()

func _close_letter() -> void:
	if not reading:
		return
	reading = false
	page.hide()
	if letter_read:
		door.reveal_keypad()
	get_tree().paused = previous_paused
	Input.mouse_mode = previous_mouse_mode

func _exit_tree() -> void:
	if reading:
		get_tree().paused = previous_paused
		Input.mouse_mode = previous_mouse_mode
