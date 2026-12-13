extends Node3D
## Four campus errands. Inventory persists across portals and capture; a new match resets it.
const HOLD_SECONDS := {"cable": 2.0, "repair": 4.0}
const LAB_IDS := {"mouse": "west_south_104", "key": "west_north", "repair": "computer_lab_110"}
const LABELS := {
	"mouse": "按 E 叼起鼠标，带回猫窝",
	"delivery": "按 E 将鼠标放进猫窝收纳垫",
	"key": "按 E 拾取服务器室钥匙",
	"cable": "按住 E 咬断服务器电线",
	"repair": "按住 E 维修教务系统",
	"bell": "按 E 敲响下课铃"
}
var game: Node3D
var state: Node
var cat: CharacterBody3D
var server_door: Node3D
var mouse_visual: Node3D
var prompt: Label
var inventory: Label
var hold_elapsed := 0.0
var hold_target := ""
var lab_ids := LAB_IDS.duplicate()

func setup(level: Node3D) -> void:
	game = level
	state = game.game_state
	cat = game.cat
	server_door = game.get_node("LevelGeometry/WoodDoors/WoodDoor_25")
	mouse_visual = load("res://scenes/objects/quest_mouse.tscn").instantiate()
	mouse_visual.name = "CarriedQuestMouse"
	mouse_visual.position = Vector3(0, 0.30, -0.62)
	mouse_visual.rotation.y = PI / 2.0
	cat.visual.add_child(mouse_visual)
	var hud := game.get_node("HUD")
	prompt = Label.new()
	prompt.add_theme_color_override("font_color", Color("#fff4d9"))
	prompt.add_theme_color_override("font_outline_color", Color("#492618"))
	prompt.add_theme_constant_override("outline_size", 6)
	prompt.name = "QuestPrompt"
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left = -330
	prompt.offset_right = 330
	prompt.offset_top = -62
	prompt.offset_bottom = -24
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt)
	inventory = Label.new()
	inventory.name = "QuestInventory"
	inventory.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	inventory.offset_left = -230
	inventory.offset_right = 230
	inventory.offset_top = 20
	inventory.offset_bottom = 48
	inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory.add_theme_font_size_override("font_size", 18)
	inventory.add_theme_color_override("font_color", Color("#ffda99"))
	inventory.add_theme_color_override("font_shadow_color", Color("#492618"))
	inventory.add_theme_constant_override("shadow_outline_size", 4)
	inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(inventory)
	refresh_state()

func active() -> bool:
	return is_instance_valid(game) and state.match_active and not game.finished and not game.capturing and not game.cage_quiz.active and cat.controls_enabled and not cat.get_meta("cat_portal_in_transit", false) and not cat.hiding

func refresh_state() -> void:
	if not is_instance_valid(game):
		return
	mouse_visual.visible = state.carrying_mouse
	$mouse.visible = not state.carrying_mouse and not state.completed.has("mouse")
	$key.visible = not state.has_server_key
	$delivery/DeliveredMouse.visible = state.completed.has("mouse")
	$cable/Visual.visible = not state.completed.has("cable")
	$cable/Label.text = "电源线已咬断" if state.completed.has("cable") else "服务器电源线\n按住 E 咬断"
	$bell/Label.text = "下课铃已响" if state.completed.has("bell") else "下课铃 · 按 E"
	$repair/Visual/TerminalHint.text = "系统运行正常" if state.completed.has("repair") else "按住 E 恢复服务"
	var lock_changed: bool = server_door.locked == state.server_unlocked
	server_door.locked = not state.server_unlocked
	if lock_changed:
		server_door.navigation_changed.emit(server_door)
	if not state.server_unlocked:
		server_door.set_open(false)
	$ServerDoorSign/Label.text = "服务器室"
	$repair/Visual/Status.text = "教务系统\n已恢复运行" if state.completed.has("repair") else "教务系统\n连接中断"
	$repair/Visual/Status.modulate = Color("#94edbc") if state.completed.has("repair") else Color("#ffb987")
	var carried: Array[String] = []
	if state.carrying_mouse:
		carried.append("鼠标 → 带回猫窝")
	if state.has_server_key:
		carried.append("服务器室钥匙")
	inventory.text = "携带：" + "  /  ".join(carried) if not carried.is_empty() else ""
	game.update_task_panel()

func target_node(key: String) -> Node3D:
	if key == "server_door":
		return $ServerDoorTarget
	return get_node_or_null(key) as Node3D

func can_reach(target: Node3D) -> bool:
	if target == null or not is_instance_valid(cat):
		return false
	var delta := target.global_position - cat.global_position
	if absf(delta.y) > 1.35 or Vector2(delta.x, delta.z).length() > 1.45:
		return false
	var height := maxf(cat.global_position.y + 0.45, target.global_position.y + 0.12)
	var from := Vector3(cat.global_position.x, height, cat.global_position.z)
	var to := Vector3(target.global_position.x, height, target.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Node = hit.collider
	if target == $ServerDoorTarget:
		return server_door.is_ancestor_of(collider)
	# A server's own simple collider may be hit at the cable's surface.
	return $Server.is_ancestor_of(collider) and target == $cable

func update_target() -> void:
	game.current_target = ""
	if not active():
		return
	var candidates: Array[String] = []
	if state.carrying_mouse and not state.completed.has("mouse"):
		candidates.append("delivery")
	elif not state.completed.has("mouse"):
		candidates.append("mouse")
	if not state.has_server_key:
		candidates.append("key")
	if not state.server_unlocked:
		candidates.append("server_door")
	for key in ["cable", "repair", "bell"]:
		if not state.completed.has(key) and (key != "cable" or state.server_unlocked):
			candidates.append(key)
	var best := INF
	for key in candidates:
		var target := target_node(key)
		if can_reach(target):
			var distance := cat.global_position.distance_to(target.global_position)
			if distance < best:
				best = distance
				game.current_target = key

func tick(delta: float) -> void:
	update_target()
	advance_hold(delta, Input.is_physical_key_pressed(KEY_E))
	prompt.visible = not game.current_target.is_empty() and active()
	inventory.visible = not game.finished and not game.capturing and not game.cage_quiz.active
	if not prompt.visible:
		return
	if game.current_target == "server_door":
		prompt.text = "按 E 用钥匙打开服务器室" if state.has_server_key else "服务器室上锁了：先到西北实验室找钥匙"
	else:
		prompt.text = str(LABELS.get(game.current_target, ""))

func suspend_interaction() -> void:
	hold_elapsed = 0.0
	hold_target = ""
	if prompt != null:
		prompt.hide()
	if inventory != null and (game.finished or game.capturing or game.cage_quiz.active):
		inventory.hide()

func advance_hold(delta: float, pressed: bool) -> void:
	var key: String = game.current_target
	if not active() or not pressed or not HOLD_SECONDS.has(key) or not can_reach(target_node(key)) or (key == "cable" and not state.server_unlocked):
		hold_elapsed = 0.0
		hold_target = ""
		return
	if key != hold_target:
		hold_target = key
		hold_elapsed = 0.0
	hold_elapsed += maxf(delta, 0.0)
	var progress: ProgressBar = game.get_node("HUD/ChewProgress")
	progress.max_value = HOLD_SECONDS[key]
	progress.value = hold_elapsed
	var point := target_node(key).global_position + Vector3.UP * 0.4
	var camera := game.get_viewport().get_camera_3d()
	progress.position = camera.unproject_position(point) - Vector2(progress.size.x * 0.5, progress.size.y)
	progress.visible = not camera.is_position_behind(point)
	if key == "cable":
		game.chew_noise_timer -= delta
		if game.chew_noise_timer <= 0:
			game.play_sound(preload("res://assets/audio/chew.wav"), point)
			game.emit_noise(point, 4.5)
			game.chew_noise_timer = 0.7
	if hold_elapsed >= float(HOLD_SECONDS[key]):
		game.complete_objective(key)
		hold_elapsed = 0.0
		hold_target = ""
		progress.hide()

func interact() -> void:
	if not active():
		return
	update_target()
	match game.current_target:
		"mouse": pickup_mouse()
		"delivery": deliver_mouse()
		"key": pickup_key()
		"server_door": unlock_server()
		"bell": game.complete_objective("bell")

func pickup_mouse() -> bool:
	if not active() or state.carrying_mouse or state.completed.has("mouse") or not can_reach($mouse):
		return false
	state.carrying_mouse = true
	game.play_sound(preload("res://assets/audio/pickup.wav"), $mouse.global_position)
	refresh_state()
	return true

func deliver_mouse() -> bool:
	if not active() or not state.carrying_mouse or not can_reach($delivery):
		return false
	state.carrying_mouse = false
	game.complete_objective("mouse")
	return true

func pickup_key() -> bool:
	if not active() or state.has_server_key or not can_reach($key):
		return false
	state.has_server_key = true
	game.play_sound(preload("res://assets/audio/pickup.wav"), $key.global_position)
	refresh_state()
	return true

func unlock_server() -> bool:
	if not active() or not state.has_server_key or state.server_unlocked or not can_reach($ServerDoorTarget):
		return false
	state.server_unlocked = true
	server_door.locked = false
	server_door.set_open(true)
	refresh_state()
	return true

func mark_completed(key: String) -> void:
	if key == "mouse":
		state.carrying_mouse = false
	refresh_state()
