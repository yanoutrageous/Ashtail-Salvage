extends RefCounted
## Painted hardware and unlettered paper from the outfitter's original plates.

const SHEET := preload("res://assets/ui/outfitter/record.webp")
const IRON := preload("res://assets/ui/outfitter/action_plate.webp")
const WOOD := preload("res://assets/ui/outfitter/nameplate.webp")
const GOLD := preload("res://assets/ui/outfitter/brass_tag.webp")
const INK := Color("#332820")
const OCHRE := Color("#704621")
const LIGHT := Color("#f2e3bf")

static func surface(texture: Texture2D, edge: int = 9) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	if texture == IRON:
		box.region_rect = Rect2(14, 9, 340, 56)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, edge)
		box.set_content_margin(side, 0)
	return box

static func sheet() -> StyleBoxTexture:
	var box := surface(SHEET, 5)
	# The upper part of the original sprite includes the equipment-room signs.
	box.region_rect = Rect2(29, 149, 560, 689)
	box.modulate_color = Color(.90, .97, 1.08)
	return box

static func panel(parent: Control, node_name: String, rect: Rect2, style: StyleBox) -> Panel:
	var node := Panel.new()
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", style)
	parent.add_child(node)
	return node

static func button_face(button: Button, selected: bool, primary := false) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var brass := (selected or primary or state in [&"pressed", &"hover_pressed"]) and state != &"disabled"
		var box := surface(GOLD if brass else IRON, 7)
		if state == &"hover":
			box.modulate_color = Color(1.14, 1.12, 1.08)
		elif state == &"disabled":
			box.modulate_color = Color(.78, .78, .78)
		box.content_margin_left = 5
		box.content_margin_right = 5
		button.add_theme_stylebox_override(state, box)
		var color_key := "font_color" if state == &"normal" else "font_%s_color" % state
		button.add_theme_color_override(color_key, INK if brass else LIGHT)
	button.add_theme_color_override("font_focus_color", INK if selected or primary else LIGHT)
