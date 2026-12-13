extends TextureRect
## A single transparent, on-demand exposure. The book never instantiates a gameplay actor.
const Maps := preload("res://scripts/core/content/m7_content_catalog.gd")
const Blocks := preload("res://scripts/ui/z2_overlays/voxel_portrait_blocks.gd")
const Enemy := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")

var stage: SubViewport
var pivot: Node3D
var turn: Tween
var dragging := false


func depict(id: String, illustration: Texture2D, reduced: bool) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture = illustration
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id.is_empty() or DisplayServer.get_name() == "headless":
		return
	var sample := Sample.new()
	var span := sample.build(id)
	if span <= 0.0 and id not in CREATURES:
		return
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	stage = SubViewport.new()
	stage.name = "SpecimenView"
	stage.size = Vector2i(426, 243)
	stage.own_world_3d = true
	stage.gui_disable_input = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	pivot = Node3D.new()
	stage.add_child(pivot)
	var camera := Camera3D.new()
	stage.add_child(camera)
	if span > 0.0:
		var figure := MultiMeshInstance3D.new()
		figure.multimesh = sample.mesh()
		pivot.add_child(figure)
	else:
		span = _creature(CREATURES[id])
	camera.set_orthogonal(span, 0.01, span * 5.0)
	camera.position = Vector3(0, 0.68, 2) * span
	camera.look_at(Vector3.ZERO)
	texture = stage.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if reduced:
		_yaw(-0.46)
	else:
		turn = create_tween()
		turn.tween_method(_yaw, -0.92, -0.46, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _yaw(angle: float) -> void:
	pivot.rotation.y = angle
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		mouse_default_cursor_shape = Control.CURSOR_MOVE if dragging else Control.CURSOR_DRAG
		if turn:
			turn.kill()
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		_yaw(pivot.rotation.y + event.relative.x * 0.022)
		accept_event()


const CREATURES := {
	"monster:bat": "bat", "monster:z1_monster_m02": "bat", "monster:z1_monster_m14": "bat",
	"monster:slime": "slime", "monster:slimeling": "slimeling", "monster:z1_monster_m01": "slime",
	"monster:drone": "drone", "monster:z1_monster_m03": "drone",
	"monster:z1_monster_m07": "pylon", "monster:z1_monster_m08": "magnet", "monster:z1_monster_m12": "reel",
}


func _creature(kind: String) -> float:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-46, -32, 0)
	light.light_energy = 1.45
	stage.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-17, 106, 0)
	fill.light_color = Color("#b9ebff")
	stage.add_child(fill)
	var body := Node3D.new()
	pivot.add_child(body)
	match kind:
		"pylon": Enemy.pylon_parts(body)
		"magnet": Enemy.magnet_parts(body)
		"reel": Enemy.reel_parts(body)
		"drone":
			var rotor := Node3D.new()
			rotor.position.y = 0.45
			body.add_child(rotor)
			Enemy.drone_parts(body, rotor)
		"bat":
			Enemy.faceted(body, Vector3(0, 0.4, 0), Vector3(0.59, 0.53, 0.5), Color("#665778"))
			Enemy.bat_face(body)
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.position = Vector3(side * 0.27, 0.49, 0)
				body.add_child(wing)
				Enemy.wing(wing, side)
				wing.rotation.z = side * 0.28
				Enemy.faceted(body, Vector3(side * 0.115, 0.393, 0.353), Vector3(0.103, 0.048, 0.036), Color("#eebfff"), "gem", true)
		_:
			Enemy.gel(body, kind == "slimeling")
	var bounds := AABB()
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(part.global_transform * part.get_aabb())
	body.position = -bounds.get_center()
	var width := Vector2(bounds.size.x, bounds.size.z).length()
	return maxf(width * 0.65, bounds.size.y + width * 0.34) * (1.36 if kind == "slimeling" else 1.06)


# Same chamfered voxel blocks and materials as the in-world portraits.
class Sample extends Blocks:
	func build(id: String) -> float:
		if id.begins_with("map:"):
			return _survey(Maps.map_definition_exact(id.trim_prefix("map:")))
		match id:
			"rule:mines_and_movement":
				_neighbours()
				return 50.0
			"item:eq_goggles":
				_goggles()
				return 36.0
			"item:eq_insulated_sleeve":
				pivot(0, 32, 0, 58, 14)
				for row in 9:
					var y := 16 + row * 4
					var band := row in [0, 2, 6, 8]
					var radius := 10 if band else 9
					for i in 8:
						var angle := i * PI / 4
						metal(radius * sin(angle), y, radius * cos(angle), radius * 0.86, 4, 2.8, BRASS if band else IRON, 0.5, 0, i * 45)
				buckle(0, 31, 12, 9, 7)
				return 53.0
			"item:con_ration":
				pivot(0, 32, 0, -12, -12, 24)
				for y in [30, 34]:
					block(0, y, 0, 36, 4, 22, 0xd88c3a, 1)
				for i in 6:
					for j in 4:
						block(-15 + i * 6, 27, -9 + j * 6, 5.9, 3, 5.9, 0xffc262, 0.7)
						block(-15 + i * 6, 25.4, -9 + j * 6, 1.2, 0.3, 1.3, BRASS)
				block(-12, 31.5, 0, 15, 13, 23, TEAL)
				for x in [-17, -7]:
					block(x, 31.5, 0, 1.5, 13.3, 23.3, GOLD)
				return 43.0
			"item:con_calm_candy":
				pivot(0, 32, 0, -15, 8)
				block(0, 32, 0, 24, 25, 24, 0x0b4550, 8)
				block(0, 32, 3, 24, 22, 21, 0x329c9d, 7)
				light(-4, 28, 14, 6, 3, 1, 0xa9f9e6, 1, -45)
				light(0, 25, 14, 2, 2, 1, 0xa9f9e6)
				for s in [-1,1]:
					metal(s * 18, 32, 0, 11, 12, 10, BRASS, 2)
					for i in [-1,0,1]:
						metal(s * 22, 32 + 5*i, 3, 12, 7, 10, GOLD, 1, s*i*24)
					metal(s * 14, 32, 0, 4, 13, 14, LIGHT)
				return 51.0
			"item:eq_edge_opener":
				block(0, 37, 0, 43, 9, 25, LEATHER, 2, 0, 0, 0, WOOD)
				metal(0, 32, 0, 40, 4, 22, BRASS)
				metal(0, 27, 0, 35, 8, 19, 0x69727a)
				block(0, 23, 0, 34, 1, 18, 0xabafa6)
				for x in [-17, 17]:
					metal(x, 37, 0, 4, 11, 26, GOLD)
					stud(x, 37, 13, 2, IRON)
				return 39.0
			"event:dice":
				block(0, 32, 0, 25, 25, 25, CREAM, 3)
				for i in 4:
					pivot(0, 32, 0, 0, i * 90)
					for s in [-1, 1]:
						metal(6*s, 32 + 6*s, 12.5, 4, 4, 1, SHADE, 1.8)
						if i == 0 or i == 3:
							metal(6*s, 32 - 6*s, 12.5, 4, 4, 1, SHADE, 1.8)
					if i < 2:
						metal(0, 32, 12.5, 4, 4, 1, RUBY, 1.8)
				reset()
				metal(0, 19.5, 0, 7, 1, 7, RUBY)
				return 43.0
			"item:con_tape_roll":
				pivot(0, 32, 0, -18, -11, 15)
				ring(-4, 32, 0, 12, 9, 16, 0xc77a26)
				ring(-4, 32, 0, 9, 2, 16.4, CREAM)
				block(16, 26, 0, 21, 2, 16, GOLD, 0.1, 24)
				return 47.0
			"item:con_scan_pin", "item:eq_signal_pin":
				pivot(0, 32, 0, 54, 5)
				metal(0, 30, 0, 4, 50, 4, STEEL)
				metal(0, 26, 0, 13, 23, 13, IRON, 2)
				for y in [15, 20, 35, 38, 42]:
					metal(0, y, 0, 14, 2, 14, GOLD)
				light(0, 27, 6.5, 5, 10, 1, 0x81ebfe if id == "item:con_scan_pin" else 0xff7559)
				ring(0, 8, 0, 5, 2.5, 3, BRASS)
				return 56.0
			"item:col_01", "item:col_12":
				pivot(0, 32, 0, 0, 0, -30)
				for i in 6:
					var a := i * PI / 3.0
					metal(11 * sin(a), 32 - 11 * cos(a), 0, 19, 11, 16, 0x945c37 if id == "item:col_01" else STEEL, 1, i * 60)
				for i in 4:
					ring(0, 32, -6 + i * 4, 6, 2, 2, SHADE)
				return 50.0
			"item:col_08", "item:col_missing_tooth_counter", "item:mon_old_gear_set":
				ring(0, 32, 0, 12, 10, 9, BRASS)
				ring(0, 32, 0, 9, 3, 11, GOLD)
				for i in (7 if id == "item:col_missing_tooth_counter" else 8):
					pivot(0, 32, 0, i * 45)
					metal(0, 13, 0, 8, 8, 9, 0xae6a32)
				return 55.0
		return 0.0

	func _board() -> void:
		block(0, 32, -2, 38, 38, 4, LEATHER, 3, 0, 0, 0, WOOD)
		metal(0, 32, 0, 37, 37, 2, GOLD, 3)
		block(0, 32, 1, 35, 35, 2, INK, 2)

	# Show the surveyed dimensions, never a run layout or hidden room positions.
	func _survey(area: Dictionary) -> float:
		if area.is_empty():
			return 0.0
		pivot(0, 32, 0, 0, 0, -30)
		_board()
		var cell := Vector2(33.0 / area.width, 33.0 / area.height)
		var pigment: int = {"normal":0x287594, "standard":0xb57a2a, "hard":0xb45123, "hell":0xa53333}.get(str(area.difficulty), 0x247767)
		for x in area.width:
			for y in area.height:
				block(-16.5 + (x + 0.5) * cell.x, 15.5 + (y + 0.5) * cell.y, 2, cell.x - 0.35, cell.y - 0.35, 1.3, pigment, 0.2)
		ring(18, 42, 4, 7, 2.5, 5, BRASS)
		ring(18, 42, 6, 7, 1.5, 2, GOLD)
		block(18, 42, 5, 13, 13, 2, SHADE, 4)
		block(19.5, 39.5, 7, 2.7, 6, 1, RUBY, 1, 30)
		block(16.5, 44.5, 7, 2.7, 6, 1, WHITE, 1, 30)
		stud(18, 42, 8)
		return 51.0

	# The numbered room counts the flagged diagonal among its eight neighbours.
	func _neighbours() -> void:
		pivot(0, 32, 0, 0, 0, -14)
		_board()
		for x in [-11, 0, 11]:
			for y in [21, 32, 43]:
				var color := 0x26757a
				if x == 0 and y == 32:
					color = CREAM
				elif x == 11 and y == 21:
					color = RUBY
				block(x, y, 2, 10.1, 10.1, 3, color, 1)
		block(0, 32, 4, 2, 7, 1.5, INK)
		block(-1, 30, 4, 2, 1.7, 1.5, INK)
		block(0, 35, 4, 5, 1.5, 1.5, INK)
		metal(8, 20, 4.5, 1.5, 11, 2, INK)
		metal(8, 14, 4.5, 2.5, 2.5, 2.5, GOLD)
		for i in 3:
			block(10 + i * 2, 18.5, 5, 2.1, 6 - 1.5 * i, 1.6, 0xffca42)

	func _goggles() -> void:
		block(0, 32, -12, 40, 8, 3, SHADE)
		block(0, 32, -13.5, 12, 9, 1.5, LEATHER)
		block(0, 31, 10, 12, 7, 7, INK, 2)
		metal(0, 30, 14, 10, 4, 2, BRASS)
		for side in [-1, 1]:
			block(side * 21, 32, -1, 4, 9, 23, SHADE)
			block(side * 23, 32, 0, 1, 4, 19, LEATHER)
			metal(side * 22, 32, 8, 6, 11, 6, GOLD)
			var x: int = side * 12
			block(x, 32, 10, 21, 18, 10, INK, 5)
			metal(x, 32, 14, 20, 17, 5, 0xc57328, 5)
			block(x, 32, 16, 17.8, 14.8, 3, 0x123044, 4.5)
			metal(x, 32, 17.5, 15.6, 12.5, 2, 0x197284, 4)
			block(x, 34, 18.5, 15, 7, 0.7, 0x27b9ba, 2.9)
			light(x - 3, 31, 19, 2.2, 9, 0.6, 0xafffff, 0.5, 28)
			light(x + 1, 30, 19, 1.3, 6, 0.6, 0x78dfda, 0.3, 28)
			stud(side * 23, 32, 11.2, 2.5, STEEL)
