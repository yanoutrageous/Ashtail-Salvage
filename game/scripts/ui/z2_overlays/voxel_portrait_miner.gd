extends "res://scripts/ui/z2_overlays/voxel_portrait_blocks.gd"
## The imported head, scarf, coat and sleeves stay untouched. The coordinates
## below fit the soot patches, muzzle and lens of the rest pose, at 44 units/m.

func _expression(mood: String) -> void:
	for s in [-1, 1]:
		pivot(s * 9.1, 31.8, 18.7, 0, s * 16)
		block(s * 9.1, 31.8, 18.3, 9.7, 7.6, 2.3, 0x573837, 1.6)
		if mood == "cheer":
			block(s * 7.5, 31.8, 19.8, 4.8, 2.2, 1.4, 0x180f18, 0.7, -s * 27)
			block(s * 11.3, 31.9, 19.9, 4.7, 2.2, 1.3, 0x180f18, 0.7, s * 32)
			block(s * 11.1, 34.6, 19.5, 4.7, 1.4, 1, 0xff8553, 0.3)
		elif mood == "hurt" and s < 0:
			for sign_y in [-1, 1]:
				block(-9.1, 31.8 + sign_y * 1.2, 19.7, 7.9, 2, 1.35, 0x180f18, 0.55, -sign_y * 19)
		else:
			block(s * 9.2, 31.6, 19.1, 8.7, 6.8, 2.1, 0x2d2026, 1.65)
			block(s * 9.1, 31.8, 19.6, 7.6, 6.1, 1.9, 0xffeac1, 1.8)
			if mood == "alarm":
				block(s * 9.1, 31.8, 20.4, 3.8, 4.7, 1.1, INK, 1.35)
				light(s * 9.1 + 0.6, 31.2, 21, 1.4, 1.3, 0.5, WHITE)
			else:
				block(s * 9.1 + 0.8, 31.7, 20.4, 4.9, 6, 1.1, 0x954220, 1.45)
				block(s * 9.1 + 1.05, 31.2, 20.8, 4, 5.1, 1, INK, 0.95)
				light(s * 9.1 + 1.7, 30.4, 21.4, 1.79, 1.8, 0.6, WHITE)
			var angle: float = -s * 6
			var height := 29.2
			if mood == "ask":
				angle = -s * 21
				height = 29.75
				if s > 0:
					height = 28
					angle = 12
			elif mood == "hurt":
				angle = 17
				height = 29.3
			elif mood == "alarm":
				angle = s * 13
				height = 28.1
			block(s * 9.5, height, 21.3, 9.6, 1.5, 1.35, INK, 0.6, angle)
		reset()
	if mood == "ask":
		block(0, 40, 22.5, 5.1, 4.9, 1.6, INK, 1.5)
		block(0, 40.6, 23.2, 3, 1.8, 0.8, PINK, 0.7)
	elif mood == "hurt":
		block(0, 40, 22.4, 8.5, 3.8, 1.6, INK, 1.45, 8)
		block(0.1, 40, 23.1, 6.4, 1.85, 0.7, WHITE, 0.66, 8)
		sweat(-17.5, 31.9, 16.3)
	elif mood == "alarm":
		block(0, 40, 22.6, 7, 6.2, 1.6, INK, 2.3)
		block(0, 41.9, 23.4, 4.3, 1.6, 0.7, PINK, 0.63)
		block(0, 38.5, 23.5, 4.8, 1.1, 0.6, WHITE, 0.47)
	elif mood == "cheer":
		block(0, 40, 22.6, 9.6, 6.1, 1.5, INK, 2)
		block(0, 41.2, 23.2, 6.1, 2.7, 0.8, PINK, 0.9)
		block(-2.9, 38.1, 23.3, 1.9, 2.1, 0.5, WHITE, 0.5)
	else:
		for s in [-1, 1]:
			block(s * 1.9, 39.4, 22.5, 3.8, 0.8, 0.74, INK, 0.3, -s * 7)
			block(s * 3.9, 38.8, 21.7, 1.4, 0.8, 1.7, INK, 0.32, -s * 31, s * 20)
	block(0, 36.6, 23.1, 5.4, 2.8, 1.7, INK, 0.8)
	block(0, 37.5, 23.1, 3.2, 1.9, 1.5, INK, 0.7)
	block(0.5, 35.9, 24, 2.6, 0.61, 0.38, 0xcd8973)
	if mood == "cheer":
		for s in [-1, 1]:
			block(s * 17, 36, 19.6, 12.2, 0.6, 0.64, CREAM, 0.18, -s * 8, s * 7)
			block(s * 16.5, 38.5, 19.6, 10, 0.59, 0.66, CREAM, 0.17, s * 12, s * 5)
	light(0, 18.7, 24.6, 7.7, 7.6, 0.55, 0xffb73a, 1.2)
	light(0, 18.7, 24.9, 2.1, 7, 0.5, LIGHT)
	light(0, 18.7, 24.9, 7, 2.1, 0.5, LIGHT)
	light(0, 18.7, 25.1, 3.6, 3.6, 0.5, WHITE, 0.85, 45)
	glow(0, 18.7, 25.1, 15, 0xff9d21, 0.43)


func build(mood: String) -> void:
	match mood:
		"ask": frame(1.5, 0.25, 21, 4, -4)
		"cheer": frame(1, -0.3, 30, 3, 3)
		"hurt": frame(1, 0, 14, 10, -3)
		"alarm": frame(1.5, 0.3, 18, 2, -5)
		_: frame(1.25, 0, 31, 5)
	_expression(mood)


static func bust() -> Node3D:
	var model := (load("res://assets/voxel_a1/raccoon.glb") as PackedScene).instantiate() as Node3D
	model.name = "Graytail"
	model.basis = Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * 44.0)
	model.position.y = -1.445 * 44.0
	var painted := {}
	for child in model.find_children("Piece_*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.name not in [&"Piece_00", &"Piece_09", &"Piece_10", &"Piece_12", &"Piece_14"]:
			part.free()
			continue
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if not original or not original.albedo_texture:
				continue
			if not painted.has(original):
				var material := ShaderMaterial.new()
				material.shader = facet_shader()
				material.set_shader_parameter("has_paint", true)
				material.set_shader_parameter("paint_map", original.albedo_texture)
				painted[original] = material
			part.set_surface_override_material(surface, painted[original])
	return model
