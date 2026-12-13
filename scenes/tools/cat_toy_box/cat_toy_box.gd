extends Node3D
## 猫窝里的玩具盒。通过路径接入当前关卡的小猫与助教。

const ToyPhoto = preload("res://scenes/tools/cat_toy_box/toy_photo.gd")

const HIGHLIGHT_TRAVEL := 0.27

enum View { WORLD, LIST, WAND }

@export var player_path: NodePath
@export var start_sign_path: NodePath
@export var assistant_path: NodePath
@export var interaction_distance := 1.4

@onready var _player := get_node_or_null(player_path) as CharacterBody3D
@onready var _start_sign := get_node_or_null(start_sign_path) if not start_sign_path.is_empty() else null
@onready var _visual := _player.get_node_or_null(^"CatVisual") as Node3D if _player != null else null
@onready var _left_highlight := _visual.get_node_or_null(^"LeftEye/LeftHighlight") as Node3D if _visual != null else null
@onready var _right_highlight := _visual.get_node_or_null(^"RightEye/RightHighlight") as Node3D if _visual != null else null
@onready var _prompt: Label3D = $Prompt
@onready var _camera: Camera3D = $WandCamera
@onready var _wand: Node3D = $Wand
@onready var _panel: PanelContainer = %Panel
@onready var _heading: Label = %Heading
@onready var _wand_button: Button = %WandButton
@onready var _photo_button: Button = %PhotoButton
@onready var _close_button: Button = %CloseButton
@onready var _photo: ToyPhoto = $Photo
@onready var _camera_prop: Node3D = $CameraProp
@onready var _viewfinder: ReferenceRect = %Viewfinder
@onready var _photo_hint: Label = %PhotoHint
@onready var _photo_status: Label = %PhotoStatus
@onready var _status_timer: Timer = $PhotoStatusTimer

var _view := View.WORLD
var _previous_camera: Camera3D
var _saved_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _owns_pause := false
var _left_rest := Vector3.ZERO
var _right_rest := Vector3.ZERO
var _gaze := Vector2.ZERO
var _gaze_applied := false
var _camera_held := false


func _ready() -> void:
	_prompt.layers = ToyPhoto.INTERACTION_HINT_LAYER
	if _highlights_available():
		_left_rest = _left_highlight.position
		_right_rest = _right_highlight.position
	_wand_button.pressed.connect(_toggle_wand)
	_photo_button.pressed.connect(_toggle_photo)
	_close_button.pressed.connect(_close_box)
	_photo.player = _player
	_photo.assistant = get_node_or_null(assistant_path) as CharacterBody3D if not assistant_path.is_empty() else null
	_photo.framing_changed.connect(_on_framing_changed)
	_photo.status_changed.connect(_show_photo_status)
	_status_timer.timeout.connect(_photo_status.hide)


func _process(_delta: float) -> void:
	_prompt.visible = _view == View.WORLD and _can_open_box()
	_photo_hint.visible = _view == View.WORLD and _camera_held and _photo.can_take_photo()
	if _view == View.WAND and _highlights_available():
		_aim_wand(get_viewport().get_mouse_position())


func _input(event: InputEvent) -> void:
	if _view == View.WORLD and _camera_held and _photo.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F or event.keycode == KEY_F:
		if _view == View.WAND:
			_put_down_wand()
		elif _view == View.LIST:
			_close_box()
		elif _can_open_box():
			_open_box()
		else:
			return
	elif event.keycode == KEY_ESCAPE and _view != View.WORLD:
		_close_box()
	else:
		return
	get_viewport().set_input_as_handled()


func _can_open_box() -> bool:
	return (
		is_instance_valid(_player) and _player.get("controls_enabled") == true
		and _player.get("hiding") != true and not _player.get_meta(&"cat_portal_in_transit", false)
		and not get_tree().paused and (_start_sign == null or _start_sign.get("busy") != true)
		and global_position.distance_squared_to(_player.global_position) <= interaction_distance * interaction_distance
	)


func _open_box() -> void:
	_photo.close()
	_saved_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	_owns_pause = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_prompt.hide()
	_view = View.LIST
	_show_panel()


func _show_panel() -> void:
	_heading.text = "逗猫棒" if _view == View.WAND else "玩具盒"
	_wand_button.text = "F  放下逗猫棒" if _view == View.WAND else "拿起逗猫棒"
	_wand_button.disabled = not _highlights_available()
	_photo_button.visible = _view == View.LIST
	_photo_button.text = "放下拍立得" if _camera_held else "拿起拍立得"
	_close_button.visible = _view == View.LIST
	_panel.show()


func _toggle_wand() -> void:
	if _view == View.WAND:
		_put_down_wand()
	elif _view == View.LIST and _highlights_available():
		_set_camera_held(false)
		_pick_up_wand()


func _toggle_photo() -> void:
	if _view != View.LIST:
		return
	_set_camera_held(not _camera_held)
	if _camera_held:
		_close_box()
	else:
		_show_panel()


func _set_camera_held(held: bool) -> void:
	_camera_held = held
	_camera_prop.visible = not held


func _on_framing_changed(active: bool) -> void:
	_viewfinder.visible = active
	_photo_hint.text = "左键 拍照    V 切换自拍    Esc 退出取景" if active else "P  取景"


func _show_photo_status(message: String) -> void:
	_photo_status.text = message
	_photo_status.show()
	_status_timer.start()


func _pick_up_wand() -> void:
	var face := _visual.to_global(Vector3(0.0, 0.41, -0.40))
	var camera_origin := _visual.to_global(Vector3(0.12, 0.70, -1.58))
	var ray := PhysicsRayQueryParameters3D.create(face, camera_origin, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		camera_origin = wall["position"] + wall["normal"] * 0.08
	if camera_origin.distance_to(face) < 0.32:
		camera_origin = _visual.to_global(Vector3(0.0, 0.92, -0.62))
	_previous_camera = get_viewport().get_camera_3d()
	_camera.look_at_from_position(camera_origin, face)
	_camera.make_current()
	_wand.show()
	_view = View.WAND
	_show_panel()


func _aim_wand(cursor: Vector2) -> void:
	if _panel.get_global_rect().has_point(cursor):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var from_center := (cursor / viewport_size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	var face := _visual.to_global(Vector3(0.0, 0.41, -0.49))
	var origin := _camera.project_ray_origin(cursor)
	var direction := _camera.project_ray_normal(cursor)
	var plane := Plane(_camera.global_basis.z, face + _camera.global_basis.z * 0.38)
	var aim: Variant = plane.intersects_ray(origin, direction)
	if aim == null:
		return
	_wand.global_position = aim
	_wand.global_basis = _camera.global_basis
	# 白点宽约 0.42，中心限制在眼黑局部坐标的 ±0.27 内，保留一点边距。
	_gaze = -from_center.limit_length() * HIGHLIGHT_TRAVEL
	_gaze_applied = true
	_left_highlight.position = _highlight_at(_left_rest)
	_right_highlight.position = _highlight_at(_right_rest)


func _highlight_at(rest: Vector3) -> Vector3:
	return Vector3(_gaze.x, _gaze.y, rest.z)


func _put_down_wand() -> void:
	_wand.hide()
	_restore_camera()
	# 白点停在最后一次有效位置，直到再次拿起逗猫棒。
	_view = View.LIST
	_show_panel()


func _close_box() -> void:
	if _view == View.WAND:
		_put_down_wand()
	_view = View.WORLD
	_panel.hide()
	_release_pause()


func _restore_camera() -> void:
	if is_instance_valid(_camera) and _camera.is_inside_tree() and _camera.is_current():
		if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
			_previous_camera.make_current()
		else:
			_camera.clear_current()
	_previous_camera = null


func _release_pause() -> void:
	if _owns_pause:
		_owns_pause = false
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = _saved_mouse_mode
		get_tree().paused = false


func _highlights_available() -> bool:
	return is_instance_valid(_left_highlight) and is_instance_valid(_right_highlight)


func _exit_tree() -> void:
	_restore_camera()
	_release_pause()
	if _gaze_applied:
		if is_instance_valid(_left_highlight) and _left_highlight.position.is_equal_approx(_highlight_at(_left_rest)):
			_left_highlight.position = _left_rest
		if is_instance_valid(_right_highlight) and _right_highlight.position.is_equal_approx(_highlight_at(_right_rest)):
			_right_highlight.position = _right_rest
