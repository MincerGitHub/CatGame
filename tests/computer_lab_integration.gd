extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func tick(frames: int) -> void:
	for i in range(frames):
		await physics_frame

func walk(cat: CharacterBody3D, from: Vector3, yaw: float, target: Vector3) -> bool:
	cat.global_position = from
	cat.velocity = Vector3.ZERO
	cat.camera_pivot.rotation.y = yaw
	cat.visual.rotation.y = yaw
	cat.update_model_collision(yaw)
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	for i in range(260):
		await physics_frame
		if Vector2(cat.global_position.x-target.x,cat.global_position.z-target.z).length() < 0.14:
			break
	key.pressed = false
	Input.parse_input_event(key)
	return Vector2(cat.global_position.x-target.x,cat.global_position.z-target.z).length() < 0.2 and absf(cat.global_position.y) < 0.1

func run() -> void:
	root.get_node("GameState").begin_match()
	var game: Node3D = load("res://scenes/levels/prototype.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await tick(4)
	var teacher: CharacterBody3D = game.get_node("Teacher")
	teacher.set_physics_process(false)
	var cat: CharacterBody3D = game.cat
	var furniture: Node3D = game.get_node("LevelGeometry/实验室/ComputerLabFurniture")
	var pending: Array[Node] = [furniture]
	var desks := 0
	var chairs := 0
	var faces := 0
	var simple := true
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is StaticBody3D:
			desks += int(str(node.name) == "Desk")
			chairs += int(str(node.name).begins_with("Chair"))
		if node is MeshInstance3D:
			faces += node.mesh.get_faces().size()/3
		if node is CollisionShape3D:
			simple = simple and node.shape is BoxShape3D
		for child in node.get_children():
			pending.append(child)
	check(desks == 48 and chairs == 51, "all 48 desks and 51 chairs retained")
	check(faces < 400000, "lab uses fewer than 400000 source triangles")
	check(simple, "lab collisions use primitive boxes")
	var world := game.get_world_3d().direct_space_state
	var desk: Node3D = furniture.get_node("Row1/LeftBank/Station01/Desk")
	var ray := PhysicsRayQueryParameters3D.create(desk.to_global(Vector3(0,1.5,0.05)),desk.to_global(Vector3(0,0,0.05)),1)
	var hit := world.intersect_ray(ray)
	check(not hit.is_empty() and hit.position.y > 0.75 and hit.position.y < 0.90, "desk top remains solid at visible height")
	var chair: Node3D = furniture.get_node("Row1/LeftBank/Station01/Chair")
	ray = PhysicsRayQueryParameters3D.create(chair.to_global(Vector3(0,0.9,0.12)),chair.to_global(Vector3(0,0,0.12)),1)
	hit = world.intersect_ray(ray)
	check(not hit.is_empty() and hit.position.y > 0.40 and hit.position.y < 0.50, "chair seat remains solid")
	for x in [-30.0,-23.0,-16.3]:
		var a: Vector2i = teacher.cell_from_world(Vector3(x,0,6.8))
		var b: Vector2i = teacher.cell_from_world(Vector3(x,0,15.8))
		check(not teacher.grid.get_id_path(a,b).is_empty(), "long aisle reachable: " + str(x))
	for z in [9.25,11.75,13.75]:
		var a: Vector2i = teacher.cell_from_world(Vector3(-30,0,z))
		var b: Vector2i = teacher.cell_from_world(Vector3(-16.3,0,z))
		check(not teacher.grid.get_id_path(a,b).is_empty(), "cross aisle reachable: " + str(z))
	var door: Node3D = game.get_node("LevelGeometry/WoodDoors/WoodDoor_17")
	door.set_open(true)
	await tick(35)
	check(await walk(cat,Vector3(-29.825,0.05,4.15),PI,Vector3(-29.825,0,15.8)), "cat walks through doorway and to back of room")
	check(await walk(cat,Vector3(-30,0.05,11.75),-PI/2,Vector3(-16.3,0,11.75)), "cat crosses between rows")
	cat.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	var original_size := root.size
	for window_size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(2880,1920),Vector2i(3440,1440)]:
		root.size = window_size
		await tick(3)
		var physical_height := float(root.size.y)
		var logical_size := root.get_visible_rect().size
		var expected_scale := minf(1.0,1080.0/physical_height)
		check(is_equal_approx(root.scaling_3d_scale,expected_scale), "3D resolution cap follows physical window: " + str(window_size))
		check(logical_size.x >= 1279.0 and logical_size.y >= 719.0 and minf(logical_size.x/1280.0,logical_size.y/720.0) < 1.002, "UI keeps its design size across resolutions: " + str(window_size))
		var mp_panel: Control = game.get_node("HUD/MPBarRoot")
		check(mp_panel.position.x >= 0 and mp_panel.position.y >= 0 and mp_panel.position.x + mp_panel.size.x <= logical_size.x and mp_panel.position.y + mp_panel.size.y <= logical_size.y, "MP panel remains on screen: " + str(window_size))
	root.size = original_size
	print("COMPUTER_LAB_FAILURES=",failures," TRIANGLES=",faces)
	quit(failures)
