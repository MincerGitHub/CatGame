extends Node3D
## 玩具盒的取景与拍摄。照片和隐藏任务记录保存在用户目录。

signal status_changed(message: String)
signal framing_changed(active: bool)

const ASSISTANT_PHOTO := ".assistant-photo"
const INTERACTION_HINT_LAYER := 1 << 17
const CAT_POINTS := [Vector3(0, 0.42, -0.31), Vector3(0, 0.27, 0)]
const ASSISTANT_POINTS := [Vector3(0, 1.37, 0), Vector3(0, 0.88, 0)]

var player: CharacterBody3D
var assistant: CharacterBody3D
var save_directory := "user://cat_toy_box/photos"
var _active := false
var _selfie := false
var _queued := false
var _saving := false
var _view_camera: Camera3D
var _previous_camera: Camera3D
var _capture_viewport: SubViewport
var _capture_camera: Camera3D


func _ready() -> void:
	_view_camera = Camera3D.new()
	_view_camera.near = 0.04
	_view_camera.fov = 61.0
	add_child(_view_camera)
	_capture_viewport = SubViewport.new()
	_capture_viewport.world_3d = get_world_3d()
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_capture_viewport)
	_capture_camera = Camera3D.new()
	_capture_viewport.add_child(_capture_camera)
	_capture_camera.make_current()


## 处理拍立得已拿起时的快门和取景输入。
func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P or event.physical_keycode == KEY_P:
			if _active:
				close()
			elif can_take_photo():
				_active = true
				_previous_camera = get_viewport().get_camera_3d()
				framing_changed.emit(true)
			else:
				return false
			return true
		if _active and event.keycode == KEY_ESCAPE:
			close()
			return true
		if _active and (event.keycode == KEY_V or event.physical_keycode == KEY_V):
			_selfie = not _selfie
			if not _selfie:
				_restore_camera()
			return true
	if _active and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not _saving:
			_queued = true
		return true
	return false


## 取景只在玩家持有控制权时有效。传送、抓捕和答题均由关卡接管镜头。
func can_take_photo() -> bool:
	return (
		is_instance_valid(player) and player.get("controls_enabled") == true
		and player.get("hiding") != true and not player.get_meta(&"cat_portal_in_transit", false)
		and not get_tree().paused
	)


func close() -> void:
	if not _active:
		return
	_active = false
	_selfie = false
	_queued = false
	_restore_camera()
	framing_changed.emit(false)


func _physics_process(_delta: float) -> void:
	if not _active:
		# 上游传送可能在演出结束时恢复进入传送前的自拍相机。
		_restore_camera()
		return
	if not can_take_photo():
		close()
		return
	if _selfie:
		_update_selfie()
		if not _view_camera.is_current():
			_view_camera.make_current()
	if _queued:
		_queued = false
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			_capture(camera)


func _update_selfie() -> void:
	var visual := player.get_node_or_null(^"CatVisual") as Node3D
	if visual == null:
		return
	var face := visual.to_global(Vector3(0, 0.42, -0.30))
	var origin := visual.to_global(Vector3(0.38, 0.88, -2.25))
	var ray := PhysicsRayQueryParameters3D.create(face, origin, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		origin = wall["position"] + wall["normal"] * 0.09
	if origin.distance_to(face) > 0.12:
		_view_camera.look_at_from_position(origin, face)


func _restore_camera() -> void:
	if is_instance_valid(_view_camera) and _view_camera.is_inside_tree() and _view_camera.is_current():
		if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
			_previous_camera.make_current()
		else:
			_view_camera.clear_current()


func _capture(source: Camera3D) -> void:
	_saving = true
	var view_size := get_viewport().get_visible_rect().size
	var output_size := Vector2i((view_size * minf(1.0, 1600.0 / maxf(view_size.x, view_size.y))).round())
	_capture_viewport.size = output_size
	_capture_camera.global_transform = source.global_transform
	_capture_camera.projection = source.projection
	_capture_camera.keep_aspect = source.keep_aspect
	_capture_camera.fov = source.fov
	_capture_camera.size = source.size
	_capture_camera.near = source.near
	_capture_camera.far = source.far
	_capture_camera.cull_mask = source.cull_mask & ~INTERACTION_HINT_LAYER
	_capture_camera.environment = source.environment
	var qualifies := _has_assistant_portrait(source, view_size)
	# 单独渲染同一个世界，取景框、任务面板和鼠标都留在主视口。
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_saving = false
	if not is_inside_tree() or not can_take_photo():
		return
	var image := _capture_viewport.get_texture().get_image()
	if image == null or image.is_empty():
		status_changed.emit("拍摄失败")
		return
	_save_photo(image, qualifies)


func _has_assistant_portrait(camera: Camera3D, screen_size: Vector2) -> bool:
	var game := get_node_or_null(^"/root/GameState")
	if game == null or game.get("match_active") != true or not is_instance_valid(assistant):
		return false
	return _actor_in_frame(player, CAT_POINTS, camera, screen_size) and _actor_in_frame(
		assistant, ASSISTANT_POINTS, camera, screen_size
	)


func _actor_in_frame(actor: CharacterBody3D, samples: Array, camera: Camera3D, screen_size: Vector2) -> bool:
	if not actor.is_visible_in_tree():
		return false
	var frame := Rect2(Vector2.ZERO, screen_size).grow(-12.0)
	var collision_mask := 1 | player.collision_layer | assistant.collision_layer
	var visual := actor.get_node_or_null(^"CatVisual") as Node3D if actor == player else actor
	if visual == null:
		visual = actor
	for offset: Vector3 in samples:
		var point := visual.to_global(offset)
		if camera.is_position_behind(point):
			return false
		var pixel := camera.unproject_position(point)
		if not frame.has_point(pixel):
			return false
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, collision_mask)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			# 正式助教的导入模型包含碰撞子节点，击中自己的模型算作可见。
			var collider := hit.get("collider") as Node
			if collider == null or (collider != actor and not actor.is_ancestor_of(collider)):
				return false
	# 头身采样点在俯视时可能重叠。用角色的大致画面宽度过滤过远的合影。
	var center := visual.to_global(samples[0])
	var radius := 0.16 if actor == player else 0.26
	var extent := camera.global_basis.x * radius
	var left := camera.unproject_position(center - extent)
	var right := camera.unproject_position(center + extent)
	return left.distance_to(right) >= minf(screen_size.x, screen_size.y) * 0.013


func _save_photo(image: Image, qualifies: bool) -> void:
	if not DirAccess.dir_exists_absolute(save_directory) and DirAccess.make_dir_recursive_absolute(save_directory) != OK:
		status_changed.emit("无法创建照片目录")
		return
	var time := Time.get_datetime_string_from_system().replace(":", "-")
	var file_name := "%s-%d.png" % [time, Time.get_ticks_usec()]
	if image.save_png(save_directory.path_join(file_name)) != OK:
		status_changed.emit("照片保存失败")
		return
	var marker := save_directory.path_join(ASSISTANT_PHOTO)
	if qualifies and not FileAccess.file_exists(marker):
		var unlock := FileAccess.open(marker, FileAccess.WRITE)
		if unlock != null:
			unlock.store_line(file_name)
			unlock.close()
			status_changed.emit("隐藏任务解锁 · 和助教合个影")
			return
	status_changed.emit("照片已保存 · " + file_name)


func _exit_tree() -> void:
	_restore_camera()
