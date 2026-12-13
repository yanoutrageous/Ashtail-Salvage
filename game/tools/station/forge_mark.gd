extends SceneTree
## Bake the same 3D face and station nameplate as the playable scene.
## Does not add a timed splash scene to the game.
const Signs := preload("res://scripts/presentation/station/wayfinding.gd")
const Portrait := preload("res://scripts/ui/z2_overlays/voxel_portrait.gd")
const Face := preload("res://assets/fonts/PlayerUIFont.tres")
const OUTPUT := "res://assets/voxel/station/"

# The free-standing mark has no suspension chains leading off the image.
class BadgeSigns extends "res://tools/station/signs.gd":
	func _link(_x: float, _y: float) -> void:
		pass


func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var portrait := Portrait.new()
	root.add_child(portrait)
	portrait.depict("玩家", "default")
	var signs := Signs.new()
	root.add_child(signs)
	signs.prepare()
	signs.get_child(0).free()
	signs.add_child(BadgeSigns.new().build())
	await RenderingServer.frame_post_draw
	var badge := SubViewport.new()
	badge.size = Vector2i(256,256)
	badge.transparent_bg = true
	badge.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(badge)
	var frame := Panel.new()
	frame.size = Vector2(256,256)
	var brass := StyleBoxFlat.new()
	brass.set_corner_radius_all(40)
	brass.set_border_width_all(6)
	brass.border_color = Color("#f8c165")
	brass.bg_color = Color("#112637")
	frame.add_theme_stylebox_override("panel", brass)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	badge.add_child(frame)
	var mask := TextureRect.new()
	mask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mask.texture = portrait.get_texture()
	mask.size = frame.size
	frame.add_child(mask)
	var rim := Panel.new()
	rim.size = frame.size
	brass = brass.duplicate()
	brass.draw_center = false
	rim.add_theme_stylebox_override("panel", brass)
	badge.add_child(rim)
	var mark := SubViewport.new()
	mark.size = Vector2i(564, 432)
	mark.transparent_bg = true
	mark.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(mark)
	var hero := TextureRect.new()
	hero.texture = badge.get_texture()
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.size = Vector2(212,212)
	hero.position = Vector2(176,5)
	mark.add_child(hero)
	var board := TextureRect.new()
	board.texture = signs.region("title")
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.size = Vector2(564,256)
	board.position.y = 148
	mark.add_child(board)
	var title := Label.new()
	title.text = "灰尾回收"
	title.add_theme_font_override("font",Face)
	title.add_theme_font_size_override("font_size",84)
	title.add_theme_color_override("font_color",Color("#ffdc82"))
	title.add_theme_color_override("font_outline_color",Color("#301807"))
	title.add_theme_constant_override("outline_size",6)
	title.add_theme_constant_override("shadow_offset_y",6)
	title.add_theme_color_override("font_shadow_color",Color("#50200e"))
	title.size = Vector2(410,128)
	title.position = Vector2(77,219)
	title.pivot_offset = title.size * 0.5
	title.rotation = 0.047
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.add_child(title)
	for i in 3:
		await RenderingServer.frame_post_draw
	var icon := badge.get_texture().get_image()
	var logo := mark.get_texture().get_image()
	if icon.is_empty() or logo.is_empty() or icon.get_pixel(0,0).a > 0.01 or icon.get_pixel(128,128).a < 0.9:
		quit(1)
		return
	if icon.save_png(OUTPUT + "miner.png") != OK or logo.save_png(OUTPUT + "waymark.png") != OK:
		quit(2)
		return
	print("BAKED_STATION_MARK ",icon.get_size()," ",logo.get_size())
	quit()

