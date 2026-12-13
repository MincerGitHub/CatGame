extends Control

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Actions/Start.grab_focus()
	$Actions/Start.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/levels/prototype.tscn")
	)
	$Actions/Quit.pressed.connect(func(): get_tree().quit())
