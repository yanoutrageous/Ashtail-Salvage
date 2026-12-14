extends BaseButton
## A single transport key. The Music bus belongs to SettingsManager, which
## also drives the settings panel. No transport restarts when muting a track.

const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const DEFAULT_LEVEL := 65
var _settings: Node
var _level := DEFAULT_LEVEL
var _return_level := DEFAULT_LEVEL
var _touch_id := -1
var _touch_inside := false
var _suppress_mouse_until := 0
var _flash: Tween


func _ready() -> void:
	name = "MusicSwitch"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings = get_node("/root/SettingsManager")
	# Store only the level to restore. The muted state itself comes exclusively
	# from the normal settings transaction, including rollback and reset.
	var remembered := _cache_path()
	if FileAccess.file_exists(remembered):
		var previous := FileAccess.open(remembered, FileAccess.READ)
		if previous != null and previous.get_length() == 1:
			var value := previous.get_8()
			if value >= 1 and value <= 100:
				_return_level = value
	_settings.settings_applied.connect(_sync)
	_settings.settings_reverted.connect(_on_reverted)
	_sync(_settings.get_applied_settings())
	pressed.connect(_toggle)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func place(touch: bool, safe: Rect2, blocked: bool) -> void:
	var span := 68.0 if touch else 48.0
	var origin := Vector2(safe.end.x - span - 10.0, safe.position.y + 10.0).round()
	var show_key := not blocked and safe.size.x >= span + 10 and safe.size.y >= span + 10
	if visible != show_key:
		visible = show_key
		if not visible:
			_cancel_touch()
	if position != origin:
		position = origin
	if size.x != span:
		size = Vector2.ONE * span


func _cache_path() -> String:
	return String(_settings.store_path) + ".music-level"


func _sync(values: Dictionary) -> void:
	_level = clampi(int(values.get("music_volume", DEFAULT_LEVEL)), 0, 100)
	if _level > 0:
		_return_level = _level
	tooltip_text = ("背景音乐 %d%% · 点击关闭" % _level) if _level > 0 else "开启背景音乐"
	accessibility_name = "关闭背景音乐" if _level > 0 else "开启背景音乐"
	queue_redraw()


func _on_reverted(values: Dictionary, _reason: StringName) -> void:
	_sync(values)


func _toggle() -> void:
	if not is_visible_in_tree() or disabled:
		return
	# Never commit, discard or preview somebody else's settings draft.
	if _settings.is_confirmation_pending() or _settings.is_draft_dirty():
		return
	var next_level := _return_level if _level == 0 else 0
	if _settings.is_persistence_read_only():
		# A future-version or locked settings file must remain untouched.
		# Allow a temporary mute for this session only.
		var index := AudioServer.get_bus_index(&"Music")
		if index >= 0:
			AudioServer.set_bus_mute(index, next_level == 0)
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, next_level / 100.0)))
			_sync({"music_volume": next_level})
			tooltip_text += "（仅本次）"
		return
	var opened: bool = _settings.get_transaction_state() == &"idle"
	var ok: bool = _settings.set_draft_value(&"music_volume", next_level) and _settings.apply_draft()
	if opened:
		_settings.close_transaction()
	if not ok:
		_sync(_settings.get_applied_settings())
		tooltip_text = "音乐设置保存失败，请稍后重试"
		return
	if next_level == 0:
		var remembered := FileAccess.open(_cache_path(), FileAccess.WRITE)
		if remembered != null:
			remembered.store_8(_return_level)
	if not Motion.reduce_motion_enabled():
		if _flash != null:
			_flash.kill()
		self_modulate = Color(1.4, 1.32, 1.12)
		_flash = create_tween()
		_flash.tween_property(self, "self_modulate", Color.WHITE, 0.16)


func _cancel_touch() -> void:
	_touch_id = -1
	_touch_inside = false
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _touch_id >= 0:
		_cancel_touch()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or disabled:
		return
	if event is InputEventScreenTouch:
		var inside := get_global_rect().has_point(event.position)
		if event.pressed and inside and _touch_id < 0:
			_touch_id = event.index
			_touch_inside = true
			queue_redraw()
		elif not event.pressed and event.index == _touch_id:
			_cancel_touch()
			if inside and not event.canceled:
				pressed.emit()
		elif not inside:
			return
		_suppress_mouse_until = Time.get_ticks_msec() + 150
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch_id:
		_touch_inside = get_global_rect().has_point(event.position)
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if _touch_id >= 0 or (Time.get_ticks_msec() <= _suppress_mouse_until and get_global_rect().has_point(event.position)):
			get_viewport().set_input_as_handled()


func _plate(x: float, y: float, edge: float, ink: Color) -> void:
	var r := 48.0 - x
	var b := y + 48.0 - 2.0 * x
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + edge,y), Vector2(r - edge,y), Vector2(r,y + edge), Vector2(r,b - edge),
		Vector2(r - edge,b), Vector2(x + edge,b), Vector2(x,b - edge), Vector2(x,y + edge)
	]), ink)


func _draw() -> void:
	var down := _touch_inside or is_pressed()
	var bright := is_hovered() or down
	var muted := _level == 0
	var scale_factor := size.x / 48.0
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	_plate(1, 2, 6, Color("#081416d9"))
	draw_set_transform(Vector2(0, scale_factor if down else 0.0), 0, Vector2.ONE * scale_factor)
	_plate(2, 1, 6, Color("#edbd74") if bright else Color("#577172"))
	_plate(3, 2, 5, Color("#1e393e") if bright else Color("#10252af8"))
	_plate(5, 4, 4, Color("#294449") if bright else Color("#183137"))
	draw_line(Vector2(9,4), Vector2(39,4), Color("#7b9995"), 1)
	for pin in [Vector2(7,7),Vector2(41,39)]:
		draw_rect(Rect2(pin-Vector2.ONE,Vector2(3,3)),Color("#07191b"))
		draw_rect(Rect2(pin-Vector2.ONE,Vector2(2,2)),Color("#be9861"))
	var note := Color("#8ba2a1") if muted else Color("#ffda90")
	for dy in [2.0, 0.0]:
		var ink := Color("#09171a") if dy else note
		draw_set_transform(Vector2(0,(dy + (1 if down else 0)) * scale_factor), 0, Vector2.ONE * scale_factor)
		draw_colored_polygon(PackedVector2Array([Vector2(17,13),Vector2(35,10),Vector2(35,15),Vector2(17,18)]),ink)
		for start in [Vector2(17,15),Vector2(31,12)]:
			draw_rect(Rect2(start,Vector2(4,16)),ink)
			draw_rect(Rect2(start+Vector2(-6,13),Vector2(10,6)),ink)
			draw_rect(Rect2(start+Vector2(-4,12),Vector2(6,8)),ink)
	if muted:
		draw_line(Vector2(10,10), Vector2(38,38),Color("#12252b"),7,true)
		draw_line(Vector2(10,10), Vector2(38,38),Color("#ff996f"),3,true)
