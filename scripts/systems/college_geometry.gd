extends Node3D

func _ready() -> void:
	for ceiling in $Ceilings.get_children():
		if ceiling is MeshInstance3D and ceiling.get_child_count() == 0:
			ceiling.create_trimesh_collision()
	_sync_wall_boxes()
	for panel in $EntranceGlass.get_children():
		var glass: MeshInstance3D = panel.get_node("Glass")
		var bounds := glass.get_aabb()
		# Include both side frames and give the thin pane a solid edge.
		bounds.position -= Vector3(0.045, 0.05, 0.02)
		bounds.size += Vector3(0.09, 0.1, 0.04)
		_add_box(glass, bounds)
	for room in [$"走廊", $"实验室", $"茶水间"]:
		for prop in room.get_children():
			if prop is Node3D and prop.scene_file_path.to_lower().ends_with(".glb"):
				_fill_prop_collision(prop)

func _sync_wall_boxes() -> void:
	for wall in $Walls.get_children():
		if not wall is MeshInstance3D or not wall.mesh is BoxMesh:
			continue
		for body in wall.get_children():
			if not body is StaticBody3D or body.get_child_count() != 1:
				continue
			var col := body.get_child(0) as CollisionShape3D
			if not col or col.disabled or not col.shape is BoxShape3D:
				continue
			if not (body.transform * col.transform).is_equal_approx(Transform3D.IDENTITY):
				continue
			if not col.shape.size.is_equal_approx(wall.mesh.size):
				var box := BoxShape3D.new()
				box.size = wall.mesh.size
				col.shape = box

func _fill_prop_collision(prop: Node3D) -> void:
	for col in prop.find_children("*", "CollisionShape3D", true, false):
		var body := col.get_parent() as PhysicsBody3D
		if body and body.collision_layer & 1 and col.shape and not col.disabled:
			return
	var path := prop.scene_file_path
	var bounds := AABB()
	var has_bounds := false
	for mesh in prop.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh or not mesh.is_visible_in_tree():
			continue
		if "/二楼楼梯间/" in path or "/computer_lab/" in path or "植物/" in path:
			mesh.create_trimesh_collision()
			continue
		var local: Transform3D = prop.global_transform.affine_inverse() * mesh.global_transform
		var part: AABB = local * mesh.get_aabb()
		bounds = bounds.merge(part) if has_bounds else part
		has_bounds = true
	if has_bounds:
		_add_box(prop, bounds)

func _add_box(parent: Node3D, bounds: AABB) -> void:
	var body := StaticBody3D.new()
	body.name = "SolidBody"
	parent.add_child(body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size
	col.shape = box
	col.position = bounds.get_center()
	body.add_child(col)
