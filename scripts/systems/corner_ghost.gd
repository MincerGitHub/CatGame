extends Node3D
## One close encounter at the bend leads into the teaching assistant's quiz.
@export var approach_speed := 3.6
@export var encounter_distance := 0.7
@export var hover_height := 0.035
@export var reveal_sound_volume_db := -6.0
const REVEAL_SOUND = preload("res://assets/audio/ghost_appear_sting_v2.wav")
var reveal_audio: AudioStreamPlayer
var revealed := false
var arrived := false
var encounter_consumed := false
var cat: CharacterBody3D
var travel_position := Vector3.ZERO
var encounter_target := Vector3.ZERO
var hover_time := 0.0

func _ready() -> void:
	reveal_audio = AudioStreamPlayer.new()
	reveal_audio.name = "RevealSting"
	reveal_audio.stream = REVEAL_SOUND
	reveal_audio.volume_db = reveal_sound_volume_db
	add_child(reveal_audio)
	hide()
	travel_position = position
	cat = get_tree().current_scene.get_node_or_null("Cat") as CharacterBody3D

func _physics_process(delta: float) -> void:
	if not is_instance_valid(cat):
		return
	var tunnel := get_parent() as Node3D
	var p := tunnel.to_local(cat.global_position)
	if not revealed:
		# The straight corridor immediately before the left turn.
		if absf(p.x) > 0.85 or p.z < 5.65 or p.z > 6.7 or absf(p.y) > 1.5:
			return
		if not cat.controls_enabled:
			return
		# Appear ahead in the cat's own lane, not deep in the side passage.
		# Slightly narrow the silhouette so edge approaches stay inside the wall.
		scale = Vector3(0.85, 1.1, 1.1)
		travel_position = Vector3(clampf(p.x, -0.35, 0.35), 0.15, minf(maxf(6.65, p.z + 1.05), 7.5))
		var toward_cat := Vector3(p.x - travel_position.x, 0.0, p.z - travel_position.z)
		if toward_cat.length() < 0.01:
			toward_cat = Vector3(0, 0, -1)
		toward_cat = toward_cat.normalized()
		rotation.y = atan2(toward_cat.x, toward_cat.z)
		encounter_target = Vector3(p.x, travel_position.y, p.z) - toward_cat * encounter_distance
		revealed = true
		position = travel_position
		show()
		reveal_audio.play()
	hover_time += delta
	if not arrived:
		var distance_to_cat := Vector2(travel_position.x - p.x, travel_position.z - p.z).length()
		if distance_to_cat <= encounter_distance + 0.01 or travel_position.distance_to(encounter_target) < 0.015:
			arrived = true
		else:
			var step := minf(approach_speed * delta, maxf(0.0, distance_to_cat - encounter_distance))
			travel_position = travel_position.move_toward(encounter_target, step)
	position = travel_position + Vector3(0.0, sin(hover_time * 3.8) * hover_height, 0.0)
	rotation.z = sin(hover_time * 2.1) * 0.018
	if encounter_consumed:
		return
	var close_enough := Vector2(travel_position.x - p.x, travel_position.z - p.z).length() <= encounter_distance + 0.1 and absf(p.y) < 1.5
	if arrived and close_enough and cat.controls_enabled and not reveal_audio.playing:
		var level := get_tree().current_scene
		if level.capture_cat(true):
			# Resume outside the hidden door after escaping the quiz.
			level.captured_transform.origin = tunnel.to_global(Vector3(0.0, 0.05, -1.2))
			encounter_consumed = true
			tunnel.get_node("HiddenDoor").retire_keypad()
