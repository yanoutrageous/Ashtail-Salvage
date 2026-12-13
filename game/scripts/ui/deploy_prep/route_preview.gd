extends "res://scripts/ui/deploy_prep/deploy_map_split_view.gd"
## Retain the existing projection, focus keys and explicit adoption signal.

const Relief := preload("res://scripts/ui/deploy_prep/route_preview_relief.gd")
const RULE := Color("#77492062")
const TEAL := Color("#15544a")
const RUST := Color("#8c351a")

var reliefs: Dictionary = {}
var progress_title: Label
var progress_meter: HBoxContainer
var map_tab: Button
var launch: Button


func build(projection: Dictionary = {}) -> void:
	progress_title = null
	super.build(projection)
	_set_rect(detail_artwork, Rect2(502, 205, 208, 166))
	(get_node("MapDetailArtFrame") as Panel).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	(get_node("MapScaleCaption") as Label).text = "按规模查看难度"
	_place(get_node("MapScaleTitle"), Rect2(298, 113, 166, 36), 20)
	_place(get_node("MapScaleCaption"), Rect2(298, 150, 166, 33), 14)
	progress_title = _add_label("MapProgressTitle", Rect2(298, 505, 166, 35), "", 16, StationSkin.BRASS)
	progress_meter = HBoxContainer.new()
	progress_meter.name = "MapProgressMeter"
	progress_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_meter.add_theme_constant_override("separation", 3)
	_set_rect(progress_meter, Rect2(298, 544, 165, 7))
	add_child(progress_meter)
	_place(scale_status_label, Rect2(298, 566, 166, 79), 15)
	_refresh_scale_status()
	_place(detail_title_label, Rect2(510, 112, 210, 40), 20)
	_place(get_node("MapDetailState"), Rect2(724, 112, 166, 40), 17)
	for rect in [
		Rect2(714, 220, 1, 137), Rect2(730, 289, 157, 1),
		Rect2(516, 370, 373, 1), Rect2(639, 382, 1, 60), Rect2(766, 382, 1, 60),
		Rect2(516, 508, 373, 1),
	]:
		var line := _add_color_rect("SurveyRule", rect, RULE)
		line.visible = not selected_detail.is_empty()
		detail_content_nodes.append(line)
	metric_values[&"mine"].add_theme_color_override("font_color", RUST)
	metric_values[&"exit"].add_theme_color_override("font_color", TEAL)


func _place(label: Label, rect: Rect2, base: int) -> void:
	label.set_meta("deploy_map_text_bounds", rect.size)
	label.set_meta("deploy_map_base_font_size", base)
	label.set_meta("deploy_map_max_font_size", int(rect.size.y - 2))
	_apply_scaled_control_font(label)
	_set_rect(label, rect)


func _add_metric(id: StringName, caption: String, caption_rect: Rect2, value_rect: Rect2, value_size: int) -> void:
	match id:
		&"mine":
			caption_rect = Rect2(722, 209, 170, 32)
			value_rect = Rect2(722, 241, 170, 46)
			value_size = 26
		&"exit":
			caption_rect = Rect2(722, 294, 170, 31)
			value_rect = Rect2(722, 325, 170, 41)
			value_size = 19
		&"event", &"monster", &"chest":
			caption_rect.position.y = 374
			caption_rect.size.y = 32
			value_rect.position.y = 407
			value_rect.size.y = 42
		&"cap":
			caption_rect = Rect2(516, 462, 97, 39)
			value_rect = Rect2(614, 462, 84, 39)
		&"bonus":
			caption_rect = Rect2(707, 462, 96, 39)
			value_rect = Rect2(803, 462, 89, 39)
	super._add_metric(id, caption, caption_rect, value_rect, value_size)
	for label: Label in [metric_captions[id], metric_values[id]]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_meta("deploy_map_text_padding", Vector2(2, 1))
		label.set_meta("deploy_map_max_font_size", floori((label.size.y - 1.0) / 1.5))


func _resolve_map_texture(map_id: StringName, detail: Dictionary) -> Texture2D:
	var side := int(detail.get("width", 0))
	if side not in [3, 5, 7, 10, 13] or map_id.is_empty():
		return super._resolve_map_texture(map_id, detail)
	# The two lessons share a map ID but need different reliefs.
	var key := &"3x2" if side == 3 else map_id
	if not reliefs.has(key):
		var group := _find_scale_option(StringName(detail.get("scale_id", &"")))
		var ids: Array = group.get("map_ids", [])
		reliefs[key] = Relief.new().render(side, ids.find(String(map_id)))
	return reliefs[key]


func _add_scale_grid(button: Button, side: int) -> void:
	if side not in [3, 5, 7, 10, 13]:
		super._add_scale_grid(button, side)
		return
	if not reliefs.has(side):
		reliefs[side] = Relief.new().render_stamp(side)
	var stamp := TextureRect.new()
	stamp.name = "MapScaleGrid"
	stamp.texture = reliefs[side]
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.position = Vector2(4, 11)
	button.add_child(stamp)
	button.set_meta("deploy_map_base_font_size", 16)


func _refresh_scale_status() -> void:
	super._refresh_scale_status()
	if not is_instance_valid(progress_title):
		return
	if active_run_locked:
		scale_status_label.text = "本局地图已锁定"
		_apply_scaled_control_font(scale_status_label)
	elif scale_status_label.text.is_empty() and not selected_detail.is_empty():
		scale_status_label.text = "点选预览，选用生效"
		scale_status_label.visible = true
		_apply_scaled_control_font(scale_status_label)
	var total := 0
	var opened := 0
	for option: Dictionary in scale_options:
		if option.get("scale_id") not in [&"3x2", &"5x5"]:
			total += int(option.get("map_count", 0))
			opened += _scale_unlocked_count(option)
	progress_title.visible = total > 0
	progress_title.text = "正式地图  %d / %d" % [opened, total]
	_apply_scaled_control_font(progress_title)
	while progress_meter.get_child_count() < total:
		var block := ColorRect.new()
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress_meter.add_child(block)
	for block: ColorRect in progress_meter.get_children():
		block.visible = block.get_index() < total
		block.color = StationSkin.BRASS if block.get_index() < opened else Color("#415755")


func _scale_button_text(option: Dictionary) -> String:
	var label := _scale_label(option)
	if option.get("scale_id") == &"3x2":
		return label + " 教学"
	if option.get("scale_id") == &"5x5":
		return label + " 教程"
	var count := _scale_unlocked_count(option)
	var total := int(option.get("map_count", 0))
	if count == 0 or total <= 0:
		return super._scale_button_text(option)
	return "%s\n开放 %d/%d" % [label, count, total]


func _apply_map_choice_skin(button: Button, state: StringName, previewed: bool) -> void:
	super._apply_map_choice_skin(button, state, previewed)
	var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
	if focus != null:
		focus.border_color = Color("#88d8c5")
	if state == &"locked":
		for key in ["font_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(key, Color("#dec5a1"))
	var stamp := button.get_node_or_null("MapScaleGrid") as TextureRect
	if stamp != null:
		stamp.self_modulate = Color("#c8bbaa") if state == &"locked" else Color.WHITE


func _refresh_detail() -> void:
	super._refresh_detail()
	if selected_detail.is_empty():
		detail_artwork.texture = null
		select_action_button.disabled = true
		return
	var training := bool(selected_detail.get("tutorial_map", false))
	var chosen := get_preview_map_id() == selected_map_id
	var unlocked := _map_unlocked(selected_detail)
	var state := get_node("MapDetailState") as Label
	state.text = "仅预览" if unlocked else "预览 · 未解锁"
	if chosen and unlocked:
		state.text = "探索中" if active_run_locked else "本次出发"
	state.add_theme_color_override("font_color", TEAL if chosen and unlocked else RUST)
	if training:
		var drill: bool = selected_detail.get("scale_id") == &"3x2"
		detail_title_label.text = "%s  %s" % [selected_detail.scale_label, "新手演练" if drill else "教学演练"]
		tutorial_goal_label.text = selected_detail.role if drill else "读雷数选路，回收物资，从信标撤离。"
		if drill:
			metric_captions[&"cap"].text = "回收进度"
			_show_metric(&"cap", selected_detail.completion_label)
		metric_captions[&"bonus"].text = "库存消耗"
		_show_metric(&"bonus", "无")
	else:
		metric_captions[&"bonus"].text = "经验倍率"
		var percent := int(selected_detail.get("experience_percent", 0))
		_show_metric(&"bonus", "%d%%" % percent if percent > 0 else "")
	var bounds := Rect2(516, 519, 374, 121)
	if not unlocked:
		var reason := _map_lock_reason(selected_detail)
		var index := difficulty_options.find(selected_detail)
		if index > 0 and reason.contains("前一难度成功撤离"):
			reason = reason.replace("前一难度成功撤离", "在「%s」成功撤离" % difficulty_options[index - 1].display_name)
		detail_description_label.text = "解锁条件\n" + reason.replace(" · ", "\n")
	elif active_run_locked:
		detail_description_label.text = "继续探索会回到原房间。"
	elif select_action_button.visible:
		bounds = Rect2(516, 544, 232, 88)
		detail_description_label.text = "配发装备，无需委托。" if training else "选用后更新本局委托。"
		Desk.button_face(select_action_button, false, true)
	elif training:
		var completed := bool(selected_detail.get("tutorial_completed", false))
		var next_step := "可随时重播。" if completed else "完成演练且达到 Lv.1 可领首次补给。"
		detail_description_label.text = "撤离后，演练物资不入库。\n" + next_step
	elif chosen:
		var hidden := int(selected_detail.get("hidden_exit_count", 0)) > 0
		var exit_hint := "隐藏出口需在井下寻找。" if hidden else "按固定出口规划撤离路线。"
		detail_description_label.text = "出发后生成布局。\n" + exit_hint
	detail_description_label.visible = not detail_description_label.text.is_empty()
	detail_description_label.add_theme_color_override("font_color", Desk.INK if unlocked else RUST)
	detail_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_description_label.add_theme_constant_override("line_spacing", 0)
	_place(detail_description_label, bounds, 15)
	_apply_scaled_control_font(detail_title_label)
	_apply_scaled_control_font(state)
	_refit_dynamic_controls()
	for label: Label in metric_captions.values() + metric_values.values():
		label.size = label.get_meta("deploy_map_text_bounds")


func focus_buttons() -> Array[Button]:
	var buttons := super.focus_buttons()
	var drill := scale_buttons.get(&"3x2") as Button
	if _is_focus_candidate(drill):
		buttons.push_front(drill)
	return buttons


func restore_focus(preferred_key: StringName = &"") -> bool:
	if preferred_key == &"action:select_map" and not _is_focus_candidate(select_action_button):
		var choice := difficulty_buttons.get(selected_map_id) as Button
		preferred_key = StringName("map:%s" % selected_map_id) if _is_focus_candidate(choice) else StringName("scale:%s" % selected_scale_id)
	return super.restore_focus(preferred_key)


func link_navigation(tab: Button, primary: Button) -> void:
	map_tab = tab
	launch = primary
	_wire_focus_neighbors()


func _wire_focus_neighbors() -> void:
	super._wire_focus_neighbors()
	if not is_instance_valid(map_tab) or not is_instance_valid(launch) or not page_active:
		return
	var current := scale_buttons.get(selected_scale_id) as Button
	var first := scale_buttons.get(&"3x2", scale_buttons.get(&"5x5")) as Button
	if current == null or first == null:
		return
	if scale_buttons.has(&"3x2") and scale_buttons.has(&"7x7"):
		var second := scale_buttons[&"7x7"] as Button
		first.focus_neighbor_bottom = first.get_path_to(second)
		second.focus_neighbor_top = second.get_path_to(first)
	map_tab.focus_neighbor_bottom = map_tab.get_path_to(current)
	first.focus_neighbor_top = first.get_path_to(map_tab)
	var next := select_action_button if _is_focus_candidate(select_action_button) else launch
	var choices: Array[Button] = []
	for choice: Button in difficulty_buttons.values():
		if _is_focus_candidate(choice):
			choice.focus_neighbor_bottom = choice.get_path_to(next)
			choice.focus_neighbor_top = choice.get_path_to(map_tab)
			choices.append(choice)
	if choices.is_empty():
		for scale_button: Button in scale_buttons.values():
			scale_button.focus_neighbor_right = scale_button.get_path_to(next)
	else:
		var last := choices.back() as Button
		last.focus_neighbor_right = last.get_path_to(next)
	select_action_button.focus_neighbor_right = select_action_button.get_path_to(launch)
	launch.focus_neighbor_left = launch.get_path_to(select_action_button if next == select_action_button else current)
