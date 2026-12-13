extends TextureRect
## The report owns input. Motion ends when the panel goes away.
const Platform := preload("res://scripts/presentation/station/platform_view.gd")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const Frames := preload("res://scripts/ui/shell/station_character_frames.gd")
var view: Platform


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_sync_animation)
	set_process(false)


func present(state: StringName, snapshot: Dictionary) -> void:
	var mode := &"summit" if state == &"success" else &"return"
	if not Platform.available():
		texture = preload("res://assets/ui/station/front_station.png") if state == &"success" else preload("res://assets/ui/station/deploy_station.png")
		return
	if view != null and view.location != mode:
		view.queue_free()
		view = null
	if view == null:
		view = Platform.new()
		view.mount(self, mode, Motion.reduce_motion_enabled())
	view.held = Frames.equipped_weapon(snapshot)
	view.clock = 0.0
	_sync_animation()


func _sync_animation() -> void:
	var visible_now := is_visible_in_tree()
	set_process(visible_now and view != null and not Motion.reduce_motion_enabled())
	if view != null:
		if visible_now:
			view.still = Motion.reduce_motion_enabled()
			view.pose(0.0)
		else:
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	view.pose(minf(0.05, delta))
