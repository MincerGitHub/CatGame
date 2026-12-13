extends SceneTree
## End-to-end objective state checks without disabling real interaction guards.

const GAME_PATH := "res://scenes/levels/prototype.tscn"
var failures := 0
var checks := 0
var game: Node3D
var quest: Node3D
var state: Node
var cat: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func tick(count: int) -> void:
	for i in range(count):
		await physics_frame

func move_cat(position: Vector3) -> void:
	cat.global_position = position
	cat.velocity = Vector3.ZERO
	cat.set_physics_process(false)

func approach(target: Node3D) -> bool:
	# Try the actual floor first; tabletop targets can also be reached after a jump.
	for height in [0.05, target.global_position.y, target.global_position.y - 0.3]:
		for offset in [Vector3(0,0,-0.65), Vector3(0,0,0.65), Vector3(-0.65,0,0), Vector3(0.65,0,0)]:
			move_cat(Vector3(target.global_position.x,height,target.global_position.z) + offset)
			if quest.can_reach(target):
				return true
	return false

func target_hold(key: String, seconds: float, pressed: bool = true) -> void:
	game.current_target = key
	quest.advance_hold(seconds,pressed)

func run() -> void:
	state = root.get_node("GameState")
	state.begin_match()
	game = load(GAME_PATH).instantiate()
	root.add_child(game)
	current_scene = game
	await tick(4)
	game.get_node("Teacher").set_physics_process(false)
	game.get_node("LevelGeometry/走廊/PoliceCheckpoint").set_physics_process(false)
	cat = game.cat
	cat.set_physics_process(false)
	# Advance the objective controller explicitly so release/range timing is exact.
	game.set_process(false)
	quest = game.quest
	check(game.OBJECTIVE_KEYS.size() == 4 and game.objectives.size() == 4,"round exposes exactly four primary objectives")
	check(not quest.has_node("clean") and not game.objectives.has("clean") and not quest.HOLD_SECONDS.has("clean"),"toilet cleanup is absent from scene, objectives and held actions")
	game.complete_objective("clean")
	check(state.completed.is_empty(),"removed cleanup objective cannot award progress")
	var labs := {}
	for key in ["mouse","key","repair"]:
		labs[quest.lab_ids[key]] = true
	check(labs.size() == 3,"mouse, server key and computer repair occupy different laboratories")
	check(not state.carrying_mouse and not state.has_server_key and not state.server_unlocked,"new match resets carried item and server access")
	check(quest.server_door.locked and not quest.server_door.opened,"server room begins with a closed locked door")
	check(quest.get_node("ServerDoorSign/Label").text == "服务器室","locked server door sign shows only the room name")
	var lock_events := [0]
	quest.server_door.navigation_changed.connect(func(_door): lock_events[0] += 1)
	state.server_unlocked = true
	quest.refresh_state()
	state.server_unlocked = false
	quest.refresh_state()
	check(lock_events[0] >= 2 and quest.server_door.locked and not quest.server_door.opened,"relocking a closed server door refreshes assistant navigation")

	# Neither direct door opening nor task interaction may bypass the key.
	move_cat(Vector3(-12.15,0.05,4.5))
	quest.unlock_server()
	quest.server_door.set_open(true)
	check(not state.server_unlocked and quest.server_door.locked and not quest.server_door.opened,"server door cannot unlock or open without its key")
	check(approach(game.objectives["cable"]),"server cable has a reachable interaction position")
	target_hold("cable",quest.HOLD_SECONDS["cable"] + 0.1)
	check(not state.completed.has("cable"),"cable cannot be chewed by teleporting inside the locked server room")

	# A mouse pickup is inventory, not completion of the delivery objective.
	var mouse: Node3D = game.objectives["mouse"]
	move_cat(mouse.global_position + Vector3(20,0,0))
	quest.pickup_mouse()
	check(not state.carrying_mouse,"mouse pickup rejects distant interaction")
	check(approach(mouse),"mouse is reachable on its laboratory lectern")
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	game.add_child(blocker)
	blocker.global_position = Vector3((mouse.global_position.x + cat.global_position.x) * 0.5,mouse.global_position.y,(mouse.global_position.z + cat.global_position.z) * 0.5)
	var blocker_shape := CollisionShape3D.new()
	var blocker_box := BoxShape3D.new()
	blocker_box.size = Vector3(0.18,3.0,0.18)
	blocker_shape.shape = blocker_box
	blocker.add_child(blocker_shape)
	await tick(2)
	quest.pickup_mouse()
	check(not quest.can_reach(mouse) and not state.carrying_mouse,"solid obstruction prevents picking up a nearby item through walls")
	blocker.queue_free()
	await tick(2)
	cat.controls_enabled = false
	quest.pickup_mouse()
	check(not state.carrying_mouse,"capture control lock prevents item pickup")
	cat.controls_enabled = true
	quest.update_target()
	check(game.current_target == "mouse","lectern mouse is offered as the current interaction")
	game.interact()
	check(state.carrying_mouse and not state.completed.has("mouse"),"E picks up mouse without completing its delivery")
	check(is_instance_valid(quest.mouse_visual) and cat.visual.is_ancestor_of(quest.mouse_visual),"carried mouse is attached to cat visual")
	quest.deliver_mouse()
	check(state.carrying_mouse and not state.completed.has("mouse"),"mouse delivery rejects the laboratory pickup location")
	quest.pickup_mouse()
	check(state.completed.is_empty(),"repeated pickup cannot award objective progress")
	var key_node: Node3D = quest.get_node("key")
	move_cat(key_node.global_position + Vector3(20,0,0))
	quest.pickup_key()
	check(not state.has_server_key,"server key pickup rejects distant interaction")
	check(approach(key_node),"server key is reachable in its separate laboratory")
	game.current_target = "key"
	game.interact()
	check(state.has_server_key and state.completed.is_empty(),"key pickup grants inventory without counting as a task")

	# A real capture and a successful quiz must return both carried objects intact.
	var before_capture := cat.global_transform
	game.capture_cat()
	check(game.capturing and state.carrying_mouse and state.has_server_key,"capture begins without discarding mouse or server key")
	for i in range(150):
		if not game.capturing:
			break
		await physics_frame
	var quiz: Node3D = game.cage_quiz
	check(quiz.active and state.carrying_mouse and state.has_server_key,"inventory survives move into rescue cage")
	if quiz.active:
		for i in range(3):
			quiz.submit_answer(quiz.current_answer_index)
			if quiz.active and not quiz.escaping:
				quiz.next_question()
		for i in range(300):
			if not quiz.active:
				break
			await physics_frame
	check(not quiz.active and cat.controls_enabled and cat.global_transform.is_equal_approx(before_capture),"successful rescue returns cat to its pre-capture position")
	check(state.carrying_mouse and state.has_server_key and quest.mouse_visual.visible and state.completed.is_empty(),"carried mouse and key survive successful rescue without completing tasks")
	game.get_node("Teacher").set_physics_process(false)

	# Complete the real rooftop portal return with the carried mouse still present.
	var portal: Node3D = game.get_node("LevelGeometry/RooftopCatHouse/CatPortal")
	portal._transport(cat,portal.get_node("UpperArrival"))
	await process_frame
	if not portal.ascent.is_empty():
		portal._finish_ascent()
	check(state.carrying_mouse and not state.completed.has("mouse"),"return portal preserves carried mouse until delivery")
	check(approach(quest.get_node("delivery")),"cat home delivery point is reachable")
	quest.update_target()
	check(game.current_target == "delivery","cat home offers mouse delivery interaction")
	game.interact()
	check(state.completed.has("mouse") and not state.carrying_mouse,"E at cat home completes the delivery and clears inventory")
	var after_delivery: int = state.completed.size()
	quest.deliver_mouse()
	check(state.completed.size() == after_delivery,"duplicate delivery cannot award progress twice")

	# The key is a prerequisite, not an extra task; it cannot unlock a distant door.
	quest.unlock_server()
	check(not state.server_unlocked,"key cannot unlock server room remotely from cat home")
	move_cat(Vector3(-12.15,0.05,4.5))
	game.current_target = "server_door"
	game.interact()
	await tick(35)
	check(state.server_unlocked and not quest.server_door.locked and quest.server_door.opened,"key unlocks and opens real server room doorway")
	check(quest.get_node("ServerDoorSign/Label").text == "服务器室","unlocked server door sign still shows only the room name")

	# Every held task must stop on release, distance loss or a control lock.
	check(approach(game.objectives["cable"]),"unlocked server cable is reachable")
	target_hold("cable",0.5)
	check(quest.hold_elapsed > 0 and not state.completed.has("cable"),"partial chewing does not finish task")
	target_hold("cable",0.1,false)
	check(is_zero_approx(quest.hold_elapsed),"releasing E resets held task progress")
	target_hold("cable",0.5)
	move_cat(game.objectives["cable"].global_position + Vector3(8,0,0))
	target_hold("cable",0.2)
	check(is_zero_approx(quest.hold_elapsed) and not state.completed.has("cable"),"leaving interaction range cancels progress")
	check(approach(game.objectives["cable"]),"cat can return to cable after interruption")
	cat.controls_enabled = false
	target_hold("cable",quest.HOLD_SECONDS["cable"] + 0.1)
	check(not state.completed.has("cable") and is_zero_approx(quest.hold_elapsed),"control lock prevents held task completion")
	cat.controls_enabled = true
	target_hold("cable",quest.HOLD_SECONDS["cable"] + 0.1)
	check(state.completed.has("cable"),"holding E at unlocked server completes cable task")

	var repair: Node3D = game.objectives["repair"]
	move_cat(repair.global_position + Vector3(0,5,0))
	target_hold("repair",quest.HOLD_SECONDS["repair"] + 0.1)
	check(not state.completed.has("repair"),"computer repair cannot be completed from a different floor height")
	check(approach(game.objectives["repair"]),"academic system computer is reachable in third laboratory")
	target_hold("repair",quest.HOLD_SECONDS["repair"] - 0.1)
	check(not state.completed.has("repair"),"computer repair requires its full hold duration")
	target_hold("repair",0.2)
	check(state.completed.has("repair"),"sustained interaction repairs academic system")
	game._process(0.016)
	check(state.completed.size() == 3 and not game.finished,"three completed tasks cannot trigger victory")
	check(approach(game.objectives["bell"]),"end-of-class bell is reachable in duty room")
	game.current_target = "bell"
	game.interact()
	game._process(0.016)
	check(state.completed.size() == 4 and game.finished and game.result_label.text == "成功","all four objectives trigger successful round result")
	check(not state.match_active and game.result_overlay.visible,"victory ends match and shows result panel")

	state.begin_match()
	check(state.completed.is_empty() and not state.carrying_mouse and not state.has_server_key and not state.server_unlocked,"starting another match clears all task and inventory state")
	print("FOUR_OBJECTIVES_RESULT checks=",checks," failures=",failures)
	game.queue_free()
	await process_frame
	await process_frame
	call_deferred("quit",failures)
