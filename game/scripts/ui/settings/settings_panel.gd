extends PanelContainer

signal close_requested
signal test_room_requested

const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Hints := preload("res://scripts/core/input/semantic_action_hint.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const DebugGateScript := preload("res://scripts/core/debug/debug_gate.gd")

const FIELD_NAMES := [
	"window_mode",
	"resolution_id",
	"vsync_mode",
	"frame_limit",
	"ui_scale_percent",
	"master_volume",
	"effects_volume",
	"music_volume",
	"haptics_enabled",
	"reduce_motion",
]
const WINDOW_MODE_VALUES := ["windowed", "borderless", "exclusive"]
const RESOLUTION_VALUES := ["auto", "1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440"]
const VSYNC_VALUES := ["enabled", "disabled", "adaptive"]
const FRAME_LIMIT_VALUES := [0, 60, 120, 144]
const UI_SCALE_PERCENT_VALUES := [100, 125, 150]

var settings_manager: Node
var window_mode_option: OptionButton
var resolution_option: OptionButton
var vsync_option: OptionButton
var frame_limit_option: OptionButton
var ui_scale_option: OptionButton
var master_volume_slider: HSlider
var master_volume_value_label: Label
var effects_volume_slider: HSlider
var effects_volume_value_label: Label
var music_volume_slider: HSlider
var music_volume_value_label: Label
var haptics_enabled_check: CheckButton
var reduce_motion_check: CheckButton
var test_room_button: Button
var status_label: Label
var confirmation_box: VBoxContainer
var confirmation_label: Label
var apply_button: Button
var confirm_button: Button
var revert_button: Button
var reset_button: Button
var close_button: Button

var _content: VBoxContainer
var _fields_scroll: ScrollContainer
var _fields_grid: GridContainer
var _reference := GridContainer.new()
var _section_bar := HBoxContainer.new()
const HELP_DEFAULT := "选择「应用」保存改动。显示模式与分辨率可先预览。"
const HELP_AUDIO := "Tab 切换选项，左右方向键调节音量。选择「应用」保存。"
const HELP_CONTROLS := "探索中按 Esc 暂停。查看背包或地图时，计时继续。"
var _section := "画面"
var _section_focus: Control
var _opener: Control
var _applied_values: Dictionary = {}
var _row_sections: Dictionary = {}
var _built := false
var _opened := false
var _committing_controls := false
var _external_cancel_authority := false
var _display_confirmation_active := false
var _ui_scale_factor := 1.0


func _ready() -> void:
	_build_once()
	hide()
	set_process(false)
	if get_parent_control() != null:
		get_parent_control().visibility_changed.connect(_on_overlay_visibility_changed)


func _on_overlay_visibility_changed() -> void:
	# AppShell shows its overlay before releasing the menu entry's focus.
	# The in-run panel keeps its own Close button and uses the pause stack.
	if not is_ancestor_of(close_button) and get_parent_control().is_visible_in_tree():
		_opener = get_viewport().gui_get_focus_owner()


func _restore_opener(source: Control) -> void:
	if not _opened and is_instance_valid(source) and source.is_visible_in_tree() and source.can_process():
		source.grab_focus()


func bind_settings_manager(manager: Node) -> void:
	var callback := Callable(self, "_on_transaction_changed")
	if settings_manager != null and settings_manager.has_signal("transaction_changed"):
		if settings_manager.is_connected("transaction_changed", callback):
			settings_manager.disconnect("transaction_changed", callback)
	settings_manager = manager
	if settings_manager != null and settings_manager.has_signal("transaction_changed"):
		settings_manager.connect("transaction_changed", callback)
	_refresh_from_manager()


func set_ui_scale_factor(value: float) -> void:
	_ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	set_meta("runtime_ui_scale_factor", _ui_scale_factor)
	if _built:
		_refresh_ui_scale_metrics()


func get_ui_scale_factor() -> float:
	return _ui_scale_factor


func open_panel() -> bool:
	_build_once()
	if not _opened:
		_select_section("画面")
	set_ui_scale_factor(Art10UISkinKitScript.runtime_ui_scale_factor())
	if settings_manager == null or not settings_manager.has_method("begin_transaction"):
		return false
	if _opened:
		show()
		_refresh_from_manager()
		_focus_panel.call_deferred()
		return true
	var transaction_began := bool(settings_manager.call("begin_transaction"))
	var read_only := (
		settings_manager.has_method("is_persistence_read_only")
		and bool(settings_manager.call("is_persistence_read_only"))
	)
	if not transaction_began and not read_only:
		return false
	_opened = true
	show()
	_refresh_from_manager()
	_focus_panel.call_deferred()
	return true


func _focus_panel() -> void:
	if not _opened or not is_visible_in_tree():
		return
	var target := preferred_focus_control()
	if is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_visible_in_tree():
		target.grab_focus()


func close_panel(emit_request: bool = true) -> void:
	if _opened and is_instance_valid(_opener):
		get_tree().process_frame.connect(_restore_opener.bind(_opener), CONNECT_ONE_SHOT)
	_opener = null
	if _opened and settings_manager != null and settings_manager.has_method("close_transaction"):
		settings_manager.call("close_transaction")
	_opened = false
	hide()
	if emit_request:
		_emit_player_feedback(&"ui_confirm", {"surface": &"settings", "action": &"close"})
		close_requested.emit()


func field_control_names() -> PackedStringArray:
	return PackedStringArray(FIELD_NAMES)


func preferred_focus_control() -> Control:
	_build_once()
	return confirm_button if _display_confirmation_active else _section_focus


func set_external_cancel_authority(enabled: bool) -> void:
	_external_cancel_authority = enabled


func is_panel_open() -> bool:
	return _opened


func _build_once() -> void:
	if _built:
		return
	_built = true
	name = "SettingsPanel"
	_ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	set_meta("runtime_ui_scale_factor", _ui_scale_factor)
	Art10UISkinKitScript.apply_player_ui_theme(self)
	custom_minimum_size = Vector2(560.0, 0.0)
	_content = VBoxContainer.new()
	_content.name = "SettingsFields"
	_content.add_theme_constant_override("separation", 10)
	add_child(_content)

	var title := Label.new()
	title.name = "SettingsTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = "基地设置"
	var mast := HBoxContainer.new()
	mast.add_theme_constant_override("separation",12)
	_content.add_child(mast)
	var gear := TextureRect.new()
	gear.texture = preload("res://assets/ui/salvage_skin/settings.png")
	gear.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gear.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gear.custom_minimum_size = Vector2(46,46)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mast.add_child(gear)
	mast.add_child(title)
	_section_bar.name = "SettingsSections"
	_section_bar.add_theme_constant_override("separation",7)
	_content.add_child(_section_bar)
	_fields_scroll = ScrollContainer.new()
	_fields_scroll.name = "SettingsFieldScroll"
	_fields_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fields_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_fields_scroll.clip_contents = true
	_fields_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fields_scroll.custom_minimum_size.y = 208.0
	_fields_scroll.follow_focus = true
	_content.add_child(_fields_scroll)
	_fields_grid = GridContainer.new()
	_fields_grid.name = "SettingsFieldGrid"
	_fields_grid.columns = 2
	_fields_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields_grid.add_theme_constant_override("h_separation", 14)
	_fields_grid.add_theme_constant_override("v_separation", 12)
	_fields_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fields_scroll.add_child(_fields_grid)

	_reference.name = "ActionReference"
	_reference.columns = 2
	_reference.add_theme_constant_override("h_separation", 18)
	_reference.add_theme_constant_override("v_separation", 3)
	_reference.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(_reference)
	_reference.hide()

	window_mode_option = _make_option("WindowMode", ["窗口", "无边框全屏", "独占全屏"])
	_add_field_row("显示模式", window_mode_option)
	resolution_option = _make_option("Resolution", ["自动推荐", "1280×720", "1366×768", "1600×900", "1920×1080", "2560×1440"])
	_add_field_row("分辨率", resolution_option)
	vsync_option = _make_option("VSync", ["开启", "关闭", "自适应"])
	_add_field_row("垂直同步", vsync_option)
	frame_limit_option = _make_option("FrameLimit", ["不限制", "60", "120", "144"])
	_add_field_row("帧率上限", frame_limit_option)
	ui_scale_option = _make_option("UIScale", ["100%", "125%", "150%"])
	_add_field_row("界面缩放", ui_scale_option)
	master_volume_slider = HSlider.new()
	master_volume_value_label = Label.new()
	_add_volume("主音量", "MasterVolume", master_volume_slider, master_volume_value_label)
	effects_volume_slider = HSlider.new()
	effects_volume_value_label = Label.new()
	_add_volume("效果音量", "EffectsVolume", effects_volume_slider, effects_volume_value_label)
	music_volume_slider = HSlider.new()
	music_volume_value_label = Label.new()
	_add_volume("音乐音量", "MusicVolume", music_volume_slider, music_volume_value_label)
	haptics_enabled_check = CheckButton.new()
	haptics_enabled_check.name = "HapticsEnabled"
	haptics_enabled_check.text = "手柄震动反馈"
	_add_field_row("震动", haptics_enabled_check)
	reduce_motion_check = CheckButton.new()
	reduce_motion_check.name = "ReduceMotion"
	reduce_motion_check.text = "减少动画与镜头晃动"
	_add_field_row("减少动态效果", reduce_motion_check)
	if DebugGateScript.is_debug_tools_enabled():
		test_room_button = Button.new()
		test_room_button.name = "EnterDebugTestRoom"
		test_room_button.text = "进入隔离测试场"
		test_room_button.tooltip_text = "使用 dev_sandbox 独立存档和固定 7×7 场景。"
		test_room_button.pressed.connect(_on_test_room_pressed)
		var test_room_row := _add_field_row("开发与测试", test_room_button)
		test_room_row.set_meta("dev_only", true)
		test_room_row.set_meta("debug_gate", &"debug_tools_enabled")

	status_label = Label.new()
	status_label.name = "Status"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(status_label)

	confirmation_box = VBoxContainer.new()
	confirmation_box.name = "DisplayConfirmation"
	confirmation_box.alignment = BoxContainer.ALIGNMENT_CENTER
	confirmation_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirmation_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	confirmation_box.add_theme_constant_override("separation", 16)
	_content.add_child(confirmation_box)
	confirmation_label = Label.new()
	confirmation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmation_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirmation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation_label.clip_text = false
	confirmation_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	confirmation_box.add_child(confirmation_label)
	var confirmation_actions := HBoxContainer.new()
	confirmation_actions.name = "DisplayConfirmationActions"
	confirmation_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	confirmation_box.add_child(confirmation_actions)
	confirm_button = Button.new()
	confirm_button.text = "保留显示设置"
	confirm_button.pressed.connect(_on_confirm_pressed)
	confirmation_actions.add_child(confirm_button)
	revert_button = Button.new()
	revert_button.text = "恢复原设置"
	revert_button.pressed.connect(_on_revert_pressed)
	confirmation_actions.add_child(revert_button)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	_content.add_child(actions)
	reset_button = Button.new()
	reset_button.text = "恢复默认"
	reset_button.pressed.connect(_on_reset_pressed)
	actions.add_child(reset_button)
	apply_button = Button.new()
	apply_button.text = "应用"
	apply_button.pressed.connect(_on_apply_pressed)
	actions.add_child(apply_button)
	close_button = Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close_panel)
	actions.add_child(close_button)
	confirmation_box.hide()
	_apply_material_and_safe_zones(title)
	_install_console()
	_refresh_ui_scale_metrics()


func _install_console() -> void:
	var sections := ["画面", "声音与反馈", "键鼠操作"]
	if test_room_button != null: sections.append("测试")
	for caption: String in sections:
		var tab := Button.new()
		tab.text = caption
		tab.toggle_mode = true
		_register_scaled_control(tab, 17, Vector2(138, 40))
		tab.pressed.connect(_select_section.bind(caption))
		_section_bar.add_child(tab)
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for option: OptionButton in [window_mode_option, resolution_option, vsync_option, frame_limit_option, ui_scale_option]:
		_console_button(option)
		option.item_selected.connect(_on_edited)
	for toggle: CheckButton in [haptics_enabled_check, reduce_motion_check]:
		_console_button(toggle)
		toggle.toggled.connect(_on_edited)
	for button in [apply_button, reset_button, close_button, revert_button, confirm_button, test_room_button]:
		if button:
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			Desk.button_face(button, false, button == apply_button or button == confirm_button)
	var hardware := ShaderMaterial.new()
	hardware.shader = preload("res://scripts/ui/settings/console_finish.gdshader")
	hardware.set_shader_parameter("control_hardware", true)
	for control in [window_mode_option, resolution_option, vsync_option, frame_limit_option, ui_scale_option, haptics_enabled_check, reduce_motion_check, master_volume_slider, effects_volume_slider, music_volume_slider]:
		control.material = hardware
	for slider in [master_volume_slider,effects_volume_slider, music_volume_slider]:
		slider.value_changed.connect(_on_edited)
		for part in ["slider","grabber_area","grabber_area_highlight"]:
			var rail := StyleBoxFlat.new()
			rail.bg_color = Color("#242a25") if part == "slider" else Color("#c79a57")
			if part == "grabber_area_highlight":
				rail.bg_color = Color("#ffda88")
			rail.content_margin_top = 4
			rail.content_margin_bottom = 4
			slider.add_theme_stylebox_override(part,rail)
	_select_section("画面")


func _show_reference() -> void:
	if _reference.get_child_count() != 0:
		return
	for pair in [
		["移动", "W A S D / 方向键"], ["攻击", &"attack"],
		["按住加速", &"sprint"], ["正式局技能", &"weapon_skill"],
		["跳跃", &"jump"], ["切换装备", "1    2    3"],
		["开箱与交互", &"interact"], ["装填", "R"],
		["拾取", &"open_ground_loot"], ["背包", &"open_inventory"],
		["信标撤离", &"request_extract"], ["地图", &"open_map"],
		["标记", &"flag_cell"], ["暂停与返回", &"pause"],
	]:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_reference.add_child(row)
		var caption := Label.new()
		caption.text = pair[0]
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(caption)
		var key := Label.new()
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal", Desk.surface(Desk.IRON, 6))
		key.text = str(pair[1])
		if typeof(pair[1]) == TYPE_STRING_NAME:
			key.text = Hints.descriptor(pair[1], Hints.DEVICE_KEYBOARD_MOUSE).keyboard_mouse_label
		key.custom_minimum_size.x = 169
		row.add_child(key)
		for label: Label in [caption, key]:
			label.add_theme_color_override("font_color", Color("#ffda88") if label == key else Desk.LIGHT)
			_register_scaled_control(label, 16, label.custom_minimum_size)
			_apply_registered_control_scale(label)


func _on_edited(_value: Variant) -> void:
	if not _opened or apply_button.disabled:
		return
	var dirty := _control_values() != _applied_values
	status_label.text = "有改动待应用。直接关闭将舍弃改动。" if dirty else _section_help()


func _section_help() -> String:
	match _section:
		"声音与反馈": return HELP_AUDIO
		"键鼠操作": return HELP_CONTROLS
		_: return HELP_DEFAULT


func _console_button(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
		var plate := StyleBoxFlat.new()
		plate.set_corner_radius_all(3)
		plate.content_margin_left = 11
		plate.content_margin_right = 11
		plate.content_margin_top = 4
		plate.content_margin_bottom = 4
		plate.bg_color = Color("#172727")
		if state in ["pressed","hover_pressed"]: plate.bg_color = Color("#775736")
		if state == "hover": plate.bg_color = Color("#4a5040")
		if state == "disabled": plate.bg_color = Color("#323630")
		plate.border_color = Color("#dfb975") if state == "focus" else Color("#776a50")
		plate.set_border_width_all(2 if state == "focus" else 1)
		plate.draw_center = state != "focus"
		button.add_theme_stylebox_override(state,plate)
	for role in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
		button.add_theme_color_override(role,Color("#f1e1bd"))


func _select_section(caption: String) -> void:
	_section = caption
	var reference := _section == "键鼠操作"
	if reference:
		_show_reference()
	_reference.visible = reference
	if status_label.text in [HELP_DEFAULT, HELP_AUDIO, HELP_CONTROLS]:
		status_label.text = _section_help()
	_fields_scroll.visible = not reference
	for row: Control in _row_sections:
		row.visible = _row_sections[row] == _section
	for tab: Button in _section_bar.get_children():
		tab.set_pressed_no_signal(tab.text == _section)
		Desk.button_face(tab, tab.text == _section)
	if _fields_scroll != null:
		_fields_scroll.scroll_vertical = 0
	_update_focus_paths()


func _update_focus_paths() -> void:
	# Godot's spatial search can otherwise pick menu or HUD controls under this modal.
	var rows: Array = [[confirm_button, revert_button]]
	var active_tab: Button
	if not _display_confirmation_active:
		var tabs := _section_bar.get_children()
		for tab: Button in tabs:
			if tab.button_pressed:
				active_tab = tab
		rows = [tabs]
		if not window_mode_option.disabled:
			match _section:
				"画面":
					rows.append_array([[window_mode_option, resolution_option], [vsync_option, frame_limit_option], [ui_scale_option]])
				"声音与反馈":
					rows.append_array([[master_volume_slider, effects_volume_slider], [music_volume_slider, haptics_enabled_check], [reduce_motion_check]])
				"测试":
					rows.append([test_room_button])
		_section_focus = rows[1][0] if rows.size() > 1 else active_tab
		rows.append([close_button] if window_mode_option.disabled else [reset_button, apply_button, close_button])
	for y in rows.size():
		var row: Array = rows[y]
		var above: Array = rows[y - 1]
		var below: Array = rows[(y + 1) % rows.size()]
		for x in row.size():
			var item: Control = row[x]
			item.focus_previous = item.get_path_to(row[x - 1] if x > 0 else above.back())
			item.focus_next = item.get_path_to(row[x + 1] if x + 1 < row.size() else below.front())
			item.focus_neighbor_left = item.get_path_to(row[maxi(0, x - 1)])
			item.focus_neighbor_right = item.get_path_to(row[mini(row.size() - 1, x + 1)])
			var up: Control = above[mini(x, above.size() - 1)] if y > 0 else item
			var down: Control = below[mini(x, below.size() - 1)] if y + 1 < rows.size() else item
			item.focus_neighbor_top = item.get_path_to(active_tab if y == 1 else up)
			item.focus_neighbor_bottom = item.get_path_to(below.front() if y == 0 and active_tab else down)


func _add_field_row(label_text: String, control: Control) -> VBoxContainer:
	var row := VBoxContainer.new()
	row.name = "%sField" % control.name
	var section := "画面"
	if label_text in ["主音量","效果音量","音乐音量","震动","减少动态效果"]: section = "声音与反馈"
	elif label_text == "开发与测试": section = "测试"
	_row_sections[row] = section
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	_fields_grid.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _make_option(control_name: String, labels: Array) -> OptionButton:
	var option := OptionButton.new()
	option.name = control_name
	option.alignment = HORIZONTAL_ALIGNMENT_LEFT
	option.fit_to_longest_item = false
	option.clip_text = true
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	option.custom_minimum_size.y = 30.0
	_register_scaled_control(option, Art10UISkinKitScript.font_size(&"body"), option.custom_minimum_size)
	for label in labels:
		option.add_item(String(label))
	Art10UISkinKitScript.apply_option_button_theme(option)
	return option


func _apply_material_and_safe_zones(title: Label) -> void:
	set_meta("ui_composition_role", &"body")
	set_meta("ui_panel_safe_margin", 20)
	_content.add_theme_constant_override("separation", 6)
	_apply_scaled_composition_label(
		title,
		&"title",
		24,
		Art10UISkinKitScript.color(&"gold")
	)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.max_lines_visible = 1
	_apply_settings_text_tree(_fields_grid)
	for slider in [master_volume_slider, effects_volume_slider, music_volume_slider]:
		if slider != null:
			slider.custom_minimum_size.y = 26.0
			slider.focus_mode = Control.FOCUS_ALL
			_register_scaled_control(slider, -1, slider.custom_minimum_size)
	for value_label in [master_volume_value_label, effects_volume_value_label, music_volume_value_label]:
		if value_label != null:
			_register_scaled_control(value_label, -1, value_label.custom_minimum_size)
			_apply_scaled_composition_label(
				value_label,
				&"status",
				17,
				Desk.LIGHT
			)
	for toggle in [haptics_enabled_check, reduce_motion_check]:
		if toggle != null:
			toggle.custom_minimum_size.y = 30.0
			toggle.focus_mode = Control.FOCUS_ALL
			toggle.clip_text = true
			toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_register_scaled_control(
				toggle,
				Art10UISkinKitScript.font_size(&"body"),
				toggle.custom_minimum_size
			)
	_apply_scaled_composition_label(
		status_label,
		&"body",
		16,
		Desk.LIGHT
	)
	status_label.custom_minimum_size.y = 34.0
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_stylebox_override("normal", Desk.surface(Desk.IRON, 6))
	_register_scaled_control(status_label, -1, status_label.custom_minimum_size)
	_apply_scaled_composition_label(
		confirmation_label,
		&"body",
		19,
		Art10UISkinKitScript.color(&"text")
	)
	for action in [confirm_button, revert_button, reset_button, apply_button, close_button]:
		if action != null:
			action.custom_minimum_size = Vector2(143 if action in [revert_button, confirm_button] else 112, 42)
			_register_scaled_control(
				action,
				17,
				action.custom_minimum_size
			)
			action.set_meta("ui_composition_role", &"button")
			action.set_meta("ui_panel_safe_margin", 22)
	if test_room_button != null:
		test_room_button.custom_minimum_size.y = 32.0
		test_room_button.set_meta("ui_composition_role", &"button")
		test_room_button.set_meta("ui_panel_safe_margin", 22)
		_register_scaled_control(
			test_room_button,
			Art10UISkinKitScript.font_size(&"button"),
			test_room_button.custom_minimum_size
		)
	var confirmation_actions := confirm_button.get_parent() as HBoxContainer
	if confirmation_actions != null:
		confirmation_actions.add_theme_constant_override("separation", 8)
	var actions := apply_button.get_parent() as HBoxContainer
	if actions != null:
		actions.add_theme_constant_override("separation", 8)


func _apply_settings_text_tree(node: Node) -> void:
	if node == null:
		return
	if node is Label:
		_apply_scaled_composition_label(
			node as Label,
			&"body",
			16,
			Art10UISkinKitScript.color(&"text")
		)
	for child in node.get_children():
		_apply_settings_text_tree(child)


func _apply_scaled_composition_label(
	label: Label,
	role: StringName,
	base_font_size: int,
	font_color: Color = Color(-1, -1, -1, -1)
) -> void:
	if label == null:
		return
	label.set_meta("settings_base_font_size", base_font_size)
	label.set_meta("settings_composition_role", role)
	Art10UISkinKitScript.apply_composition_label(
		label,
		role,
		Art10UISkinKitScript.scaled_font_size(base_font_size, _ui_scale_factor),
		font_color
	)
	label.set_meta("runtime_ui_scale_factor", _ui_scale_factor)


func _register_scaled_control(control: Control, base_font_size: int, base_minimum_size: Vector2) -> void:
	if control == null:
		return
	if base_font_size > 0:
		control.set_meta("settings_base_font_size", base_font_size)
	control.set_meta("settings_base_minimum_size", base_minimum_size)


func _refresh_ui_scale_metrics() -> void:
	_fields_grid.add_theme_constant_override("v_separation", 6 if _ui_scale_factor > 1.25 else 12)
	for control in _control_descendants(self):
		_apply_registered_control_scale(control)
	# AppShell reparents the production close button into the modal art layer.
	# Keep it on the same scale contract even though it is no longer our child.
	if close_button != null and not is_ancestor_of(close_button):
		_apply_registered_control_scale(close_button)


func _apply_registered_control_scale(control: Control) -> void:
	if control == null:
		return
	if control.has_meta("settings_base_minimum_size"):
		var base_minimum: Vector2 = control.get_meta("settings_base_minimum_size", Vector2.ZERO)
		control.custom_minimum_size = Art10UISkinKitScript.scaled_control_minimum(
			base_minimum,
			_ui_scale_factor
		)
	if control == status_label:
		control.custom_minimum_size.y = minf(40, control.custom_minimum_size.y)
	if control is Button:
		control.custom_minimum_size.y = minf(50, control.custom_minimum_size.y)
		if control.get_parent() == _section_bar:
			control.custom_minimum_size.x = minf(169.0, control.custom_minimum_size.x)
	if _reference.is_ancestor_of(control) and control is Label:
		control.custom_minimum_size.x = minf(181.0, control.custom_minimum_size.x)
		control.add_theme_font_size_override("font_size", mini(20, roundi(16 * _ui_scale_factor)))
		return
	if control.has_meta("settings_base_font_size"):
		var base_font_size := int(control.get_meta("settings_base_font_size", 0))
		var scaled_font_size := Art10UISkinKitScript.scaled_font_size(base_font_size, _ui_scale_factor)
		if control is Label:
			Art10UISkinKitScript.apply_composition_label(
				control as Label,
				StringName(control.get_meta("settings_composition_role", &"body")),
				scaled_font_size
			)
		else:
			control.add_theme_font_size_override("font_size", scaled_font_size)
	if control.name == "SettingsTitle" and control is Label:
		var title := control as Label
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.max_lines_visible = 1
	control.set_meta("runtime_ui_scale_factor", _ui_scale_factor)


func _control_descendants(root_node: Node) -> Array[Control]:
	var result: Array[Control] = []
	for child in root_node.get_children():
		if child is Control:
			result.append(child as Control)
		result.append_array(_control_descendants(child))
	return result


func _control_values() -> Dictionary:
	return {
		"window_mode": WINDOW_MODE_VALUES[window_mode_option.selected],
		"resolution_id": RESOLUTION_VALUES[resolution_option.selected],
		"vsync_mode": VSYNC_VALUES[vsync_option.selected],
		"frame_limit": FRAME_LIMIT_VALUES[frame_limit_option.selected],
		"ui_scale_percent": UI_SCALE_PERCENT_VALUES[ui_scale_option.selected],
		"master_volume": roundi(master_volume_slider.value),
		"effects_volume": roundi(effects_volume_slider.value),
		"music_volume": roundi(music_volume_slider.value),
		"haptics_enabled": haptics_enabled_check.button_pressed,
		"reduce_motion": reduce_motion_check.button_pressed,
	}


func _on_apply_pressed() -> void:
	if settings_manager == null:
		return
	var values := _control_values()
	_committing_controls = true
	var accepted := true
	for field in FIELD_NAMES:
		accepted = bool(settings_manager.call("set_draft_value", StringName(field), values[field])) and accepted
	if accepted:
		accepted = bool(settings_manager.call("apply_draft"))
	_committing_controls = false
	_emit_player_feedback(
		&"ui_confirm" if accepted else &"ui_reject",
		{"surface": &"settings", "action": &"apply"}
	)
	_refresh_from_manager()
	if not accepted:
		status_label.text = "设置未能应用，原设置仍然有效。"
	elif not _display_confirmation_active:
		status_label.text = "设置已应用。"


func _on_confirm_pressed() -> void:
	var accepted := false
	if settings_manager != null:
		accepted = bool(settings_manager.call("confirm_pending_changes"))
	_emit_player_feedback(
		&"ui_confirm" if accepted else &"ui_reject",
		{"surface": &"settings", "action": &"confirm_display"}
	)
	_refresh_from_manager()
	status_label.text = "显示设置已应用。" if accepted else "显示设置未能保存，已恢复原设置。"


func _on_revert_pressed() -> void:
	var accepted := false
	if settings_manager != null:
		accepted = bool(settings_manager.call("revert_pending_changes", &"user_reverted"))
	_emit_player_feedback(
		&"ui_confirm" if accepted else &"ui_reject",
		{"surface": &"settings", "action": &"revert_display"}
	)
	if _display_confirmation_active:
		_refresh_from_manager()


func _on_reset_pressed() -> void:
	var accepted := false
	if settings_manager != null:
		accepted = bool(settings_manager.call("reset_draft_to_defaults"))
	_emit_player_feedback(
		&"ui_confirm" if accepted else &"ui_reject",
		{"surface": &"settings", "action": &"reset_draft"}
	)
	_refresh_from_manager()
	if accepted:
		status_label.text = "当前已是默认设置。" if _control_values() == _applied_values else "已填入默认值。选择「应用」后生效。"


func _on_test_room_pressed() -> void:
	if not _opened or not DebugGateScript.is_debug_tools_enabled():
		return
	_emit_player_feedback(
		&"ui_confirm",
		{"surface": &"settings", "action": &"enter_debug_test_room"}
	)
	test_room_requested.emit()


func _on_transaction_changed(_snapshot: Dictionary) -> void:
	if _committing_controls:
		return
	_refresh_from_manager()


func _refresh_from_manager() -> void:
	if not _built or settings_manager == null or not settings_manager.has_method("transaction_snapshot"):
		return
	var snapshot: Dictionary = settings_manager.call("transaction_snapshot")
	var draft_settings: Dictionary = snapshot.get("draft", {})
	_applied_values = snapshot.get("applied", draft_settings)
	_select_string(window_mode_option, WINDOW_MODE_VALUES, String(draft_settings.get("window_mode", "windowed")))
	_select_string(resolution_option, RESOLUTION_VALUES, String(draft_settings.get("resolution_id", "auto")))
	_select_string(vsync_option, VSYNC_VALUES, String(draft_settings.get("vsync_mode", "enabled")))
	_select_int(frame_limit_option, FRAME_LIMIT_VALUES, int(draft_settings.get("frame_limit", 0)))
	_select_int(ui_scale_option, UI_SCALE_PERCENT_VALUES, int(draft_settings.get("ui_scale_percent", 100)))
	master_volume_slider.set_value_no_signal(float(draft_settings.get("master_volume", 80)))
	_show_percent(master_volume_slider.value, master_volume_value_label)
	effects_volume_slider.set_value_no_signal(float(draft_settings.get("effects_volume", 80)))
	_show_percent(effects_volume_slider.value, effects_volume_value_label)
	music_volume_slider.set_value_no_signal(float(draft_settings.get("music_volume", 65)))
	_show_percent(music_volume_slider.value, music_volume_value_label)
	haptics_enabled_check.set_pressed_no_signal(bool(draft_settings.get("haptics_enabled", true)))
	reduce_motion_check.set_pressed_no_signal(bool(draft_settings.get("reduce_motion", false)))
	var pending := StringName(snapshot.get("state", &"")) == &"awaiting_confirmation"
	var entered_confirmation := pending and not _display_confirmation_active
	var exited_confirmation := not pending and _display_confirmation_active
	_display_confirmation_active = pending
	var read_only := bool(snapshot.get("read_only", false))
	var access_changed := window_mode_option.disabled != read_only
	if access_changed:
		for button in [window_mode_option, resolution_option, vsync_option, frame_limit_option, ui_scale_option, haptics_enabled_check, reduce_motion_check]:
			button.disabled = read_only
		for slider in [master_volume_slider, effects_volume_slider, music_volume_slider]:
			slider.editable = not read_only
	confirmation_box.visible = pending
	close_button.visible = not pending
	_section_bar.visible = not pending
	_fields_scroll.visible = not pending and _section != "键鼠操作"
	_reference.visible = not pending and _section == "键鼠操作"
	_fields_grid.visible = not pending
	var action_row := apply_button.get_parent() as HBoxContainer
	if action_row != null:
		action_row.visible = not pending
	status_label.visible = not pending
	if pending:
		confirmation_label.text = "保留新的显示设置？\n\n%d 秒内没有确认，将自动恢复原设置。" % int(snapshot.get("confirmation_seconds", 0))
		status_label.text = "正在预览新的显示设置。"
	elif read_only:
		status_label.text = "设置文件来自更高版本，当前只能查看。"
	elif exited_confirmation:
		status_label.text = "已恢复原设置。"
	else:
		status_label.text = _section_help()
	apply_button.disabled = pending or read_only
	reset_button.disabled = pending or read_only
	set_process(pending)
	if entered_confirmation or exited_confirmation or access_changed:
		_update_focus_paths()
		_focus_panel.call_deferred()


func _select_string(option: OptionButton, values: Array, value: String) -> void:
	var index := values.find(value)
	option.select(maxi(0, index))


func _select_int(option: OptionButton, values: Array, value: int) -> void:
	var index := values.find(value)
	option.select(maxi(0, index))


func _add_volume(caption: String, id: String, slider: HSlider, readout: Label) -> void:
	var row := HBoxContainer.new()
	row.name = id + "Control"
	row.add_theme_constant_override("separation", 10)
	slider.name = id
	slider.step = 5.0
	slider.add_theme_constant_override("center_grabber", 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_show_percent.bind(readout))
	slider.focus_entered.connect(_volume_focus.bind(readout, true))
	slider.focus_exited.connect(_volume_focus.bind(readout, false))
	row.add_child(slider)
	readout.name = id + "Value"
	readout.custom_minimum_size.x = 52.0
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_volume_focus(readout, false)
	row.add_child(readout)
	_add_field_row(caption, row)


func _volume_focus(readout: Label, focused: bool) -> void:
	readout.add_theme_stylebox_override("normal", Desk.surface(Desk.GOLD if focused else Desk.IRON, 5))
	readout.add_theme_color_override("font_color", Desk.INK if focused else Desk.LIGHT)


func _show_percent(value: float, readout: Label) -> void:
	readout.text = "%d%%" % roundi(value)


func _emit_player_feedback(cue_id: StringName, metadata: Dictionary) -> void:
	if not is_inside_tree():
		return
	var service := get_tree().get_first_node_in_group("player_feedback_service")
	if service != null and service.has_method("emit_cue"):
		service.call("emit_cue", cue_id, "", metadata)


func _process(_delta: float) -> void:
	_refresh_from_manager()


func _unhandled_key_input(event: InputEvent) -> void:
	if _external_cancel_authority or not _opened or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		close_panel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _opened and not is_visible_in_tree():
		if settings_manager != null and settings_manager.has_method("close_transaction"):
			settings_manager.call("close_transaction")
		_opened = false
