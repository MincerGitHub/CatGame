extends CanvasLayer

@onready var volume: HSlider = %Volume
@onready var home: Button = %Home
var saved_mouse_mode := Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	hide()
	volume.value_changed.connect(set_volume)
	%Resume.pressed.connect(resume)
	home.pressed.connect(leave.bind(false))
	%MainMenu.pressed.connect(leave.bind(true))

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		resume()
	elif not get_tree().paused and not get_parent().finished:
		saved_mouse_mode = Input.mouse_mode
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		home.disabled = not GameState.match_active
		volume.value = 0.0 if AudioServer.is_bus_mute(0) else roundf(db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0)
		show()
		%Resume.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

func set_volume(value: float) -> void:
	%Percent.text = "%d%%" % value
	AudioServer.set_bus_mute(0, value == 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_db(0, linear_to_db(value / 100.0))

func resume() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = saved_mouse_mode

func leave(to_main_menu: bool) -> void:
	get_tree().paused = false
	GameState.reset_match()
	if to_main_menu:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	else:
		get_tree().reload_current_scene()
