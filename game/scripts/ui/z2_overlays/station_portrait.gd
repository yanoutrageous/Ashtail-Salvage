extends PanelContainer

const Portrait := preload("res://scripts/ui/z2_overlays/voxel_portrait.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")

var image := TextureRect.new()
var _studio: Portrait
var _entrance: Tween


func _ready() -> void:
	name = "SpeakerPortrait"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rim := Desk.surface(Desk.GOLD, 9)
	rim.set_content_margin_all(5)
	add_theme_stylebox_override("panel", rim)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(image)


func speak(speaker: String, line: String) -> void:
	if _entrance:
		_entrance.kill()
	if not _studio:
		_studio = Portrait.new()
		add_child(_studio)
	var actor := "值班员" if speaker == "办事人" else speaker
	# The used first-aid cabinet also speaks as 屏幕, like the compactor.
	if actor == "屏幕" and "本柜" in line:
		actor = "播报"
	visible = _studio.depict(actor, _expression(actor, line))
	# The dialogue layout uses a null texture to reclaim the space for narration.
	image.texture = _studio.get_texture() if visible else null
	if not visible:
		return
	modulate = Color.WHITE
	if not Motion.reduce_motion_enabled():
		_entrance = create_tween()
		_entrance.tween_property(self, "modulate", Color.WHITE, 0.13).from(Color(0.72, 0.73, 0.67, 0.8))


func _expression(actor: String, line: String) -> String:
	if actor in ["机关", "祭坛", "屏幕"]:
		return "idle"
	if actor == "玩家" and ("疼" in line or line.begins_with("嘶")):
		return "hurt"
	if "？" in line or "?" in line:
		return "ask"
	if actor == "储蓄机":
		return "cheer" if "蟹蟹" in line else "idle"
	if "！" in line or "!" in line:
		if actor == "播报":
			return "alarm"
		if actor == "玩家" and ("赶" in line or "轻点" in line or "别" in line or "把门" in line or "等等" in line):
			return "alarm"
		return "cheer"
	return "idle"
