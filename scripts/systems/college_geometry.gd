extends Node3D

func _ready() -> void:
	for ceiling in $Ceilings.get_children():
		if ceiling is MeshInstance3D and ceiling.get_child_count() == 0:
			ceiling.create_trimesh_collision()
