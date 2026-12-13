extends Button
class_name LongTermContentCardView

const Art23LongTermAssetContractScript := preload("res://scripts/presentation/art23_long_term_asset_contract.gd")
const Art25ContentAssetContractScript := preload("res://scripts/presentation/art25_content_asset_contract.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const LongTermLayoutContractScript := preload("res://scripts/ui/long_term/long_term_layout_contract.gd")

var card_data: Dictionary = {}
var artwork: TextureRect
var title_label: Label
var state_label: Label
var summary_label: Label
var status_bar: ColorRect
var art_frame: Panel
var tree_node: Panel
var tree_edges: Array[ColorRect] = []
var ui_scale_factor := 1.0


func setup(card: Dictionary, locked: bool, selected: bool) -> void:
	card_data = card.duplicate(true)
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	# Keep the localized semantic text on the actual Button for accessibility,
	# focus diagnostics and compatibility tests. Child labels own the rendering.
	text = "%s\n%s" % [String(card_data.get("title", "档案条目")), String(card_data.get("state", "已登记"))]
	custom_minimum_size = Vector2(302, 60)
	size = custom_minimum_size
	toggle_mode = true
	button_pressed = selected
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_content()
	apply_visual_state(&"locked" if locked else (&"selected" if selected else &"normal"))
	set_ui_scale_factor(ui_scale_factor)
	resized.connect(_fit_copy)


func set_ui_scale_factor(value: float) -> void:
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	_fit_copy()
	add_theme_font_size_override("font_size", 1)


func _fit_copy() -> void:
	_apply_scaled_label(title_label)
	_apply_scaled_label(state_label)
	_apply_scaled_label(summary_label)


func get_ui_scale_factor() -> float:
	return ui_scale_factor


func apply_visual_state(state: StringName) -> void:
	var selected := state == &"selected"
	var status := str(card_data.get("state", ""))
	var ready := card_data.has("action") or status == "可领取"
	var claimed := status in ["已领取", "已解锁", "已完成", "已获得", "已达成"]
	var locked := state == &"locked" or status in ["未解锁", "未发现"]
	var accent := Color("#ffd281") if selected else Color("#96784b")
	var state_accent := Color("#ffe08d") if ready else (Color("#8ae4ca") if claimed else Color("#cad1c2"))
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#30281c") if selected else Color("#182324")
	frame.border_color = accent if selected or not claimed else Color("#588678")
	frame.set_border_width_all(2 if selected else 1)
	art_frame.add_theme_stylebox_override("panel", frame)
	artwork.modulate = Color("#b5b8b5") if locked and not selected else Color.WHITE
	title_label.add_theme_color_override("font_color", Color("#fff1cd") if selected else (Color("#d0cebe") if locked else Color("#ffdc98")))
	state_label.add_theme_color_override("font_color", state_accent)
	summary_label.add_theme_color_override("font_color", Color("#f9dfaf") if selected else Color("#b4c7c6"))
	status_bar.color = state_accent if ready else accent
	status_bar.visible = selected or ready
	if tree_node != null:
		var node_style := StyleBoxFlat.new()
		node_style.bg_color = state_accent
		node_style.border_color = Color(0.05, 0.12, 0.12, 1.0)
		node_style.set_border_width_all(1)
		node_style.set_corner_radius_all(4)
		tree_node.add_theme_stylebox_override("panel", node_style)
	for edge in tree_edges:
		edge.color = Color(state_accent.r, state_accent.g, state_accent.b, 0.72)
	add_theme_font_size_override("font_size", 1)
	add_theme_constant_override("outline_size", 0)
	for color_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(color_name, Color(1, 1, 1, 0))


func _archive_artwork() -> Texture2D:
	var path := str(card_data.get("product", {}).get("icon_path", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D
	if card_data.get("presentation_kind") == &"talent_unlock_node":
		match String(card_data.get("effect_kind", "")):
			"flag_marking":
				return preload("res://assets/ui/minimap/flag_marker.png")
			"backpack_capacity", "equipment_capacity", "salvage_capacity", "consumable_weight_reduce":
				return preload("res://assets/ui/salvage_skin/backpack.png")
			"max_hp", "low_hp_healing_percent", "lethal_protection", "lethal_protection_hp", "first_pressure_waiver", "pressure_increase_cap":
				return preload("res://assets/ui/salvage_skin/medkit.png")
			"movement_speed_percent", "search_speed_percent":
				return preload("res://assets/ui/salvage_skin/map.png")
			"extraction_gold_percent", "exclusive_drop_bonus_percent", "consumable_retention", "failure_consumable_conversion_count":
				return preload("res://assets/ui/salvage_skin/chest.png")
			"opening_effect_batch_unlock":
				return preload("res://assets/ui/salvage_skin/book.png")
		return preload("res://assets/ui/salvage_skin/medal.png")
	var id := str(card_data.get("id", ""))
	match id:
		"profile_stat_run_count":
			return preload("res://assets/ui/salvage_skin/map.png")
		"profile_stat_extract_count":
			return preload("res://assets/ui/salvage_skin/chest.png")
		"profile_stat_fail_count":
			return preload("res://assets/ui/salvage_skin/medkit.png")
		"profile_stat_abandon_count":
			return preload("res://assets/ui/salvage_skin/exit_game.png")
		"profile_stat_long_term_gold":
			return preload("res://assets/ui/hall_insignia/gold.png")
	if id.begins_with("profile_level_") or id.begins_with("徽章_"):
		return preload("res://assets/ui/salvage_skin/medal.png")
	if card_data.has("recorded_at_unix"):
		return preload("res://assets/ui/salvage_skin/contract.png")
	var key := String(card_data.get("visual_key", ""))
	if key.begins_with("art25.long_term.task."):
		match String(card_data.get("id", "")):
			"M02", "M03", "M06", "M09", "M11", "M14":
				return preload("res://assets/ui/salvage_skin/map.png")
			"M05", "M10", "S05":
				return preload("res://assets/ui/salvage_skin/axe.png")
			"M08", "M13", "M15", "S08", "S09", "S10":
				return preload("res://assets/ui/salvage_skin/chest.png")
			"S01", "S02":
				return preload("res://assets/ui/salvage_skin/medkit.png")
			"S07":
				return preload("res://assets/ui/salvage_skin/book.png")
		return preload("res://assets/ui/salvage_skin/contract.png")
	if key.begins_with("art25.long_term.achievement."):
		return preload("res://assets/ui/salvage_skin/medal.png")
	return Art25ContentAssetContractScript.texture_for_long_term_card(card_data)


func _summary() -> String:
	var goal: Dictionary = card_data.get("goal", {})
	if not goal.is_empty():
		var prefix := str({"main": "主线   ", "side": "支线   "}.get(goal.get("kind"), ""))
		var progress: Dictionary = card_data.get("goal_state", {})
		var target := int(progress.get("target", 0))
		if target > 1 and progress.get("status") == "active":
			return prefix + "进度 %d / %d" % [mini(int(progress.get("progress", 0)), target), target]
		if card_data.has("tier_actions"):
			return "分档奖励   已领 %d / %d" % [progress.get("claimed_tiers", []).size(), card_data.tier_actions.size()]
		var reward: Dictionary = goal.get("reward", {})
		var values := PackedStringArray()
		if int(reward.get("gold", 0)) > 0:
			values.append("%d 金币" % int(reward.gold))
		if int(reward.get("exp", 0)) > 0:
			values.append("%d 经验" % int(reward.exp))
		return prefix + "   ".join(values)
	if card_data.has("talent_id"):
		return "%s   %d 天赋点" % [str(card_data.title).get_slice(" · ", 0), int(card_data.cost)]
	if card_data.get("product_view", false):
		return "%d 档   重量 %d" % [int(card_data.product.tier), int(card_data.product.weight)]
	if card_data.has("recipe"):
		return "%s   %d 金币" % [card_data.product.get("display_name", "研究费用"), int(card_data.recipe.gold_cost)]
	if str(card_data.get("id", "")).begins_with("commission_record_"):
		return "%s   %s" % [str(card_data.facts[0]).trim_prefix("地图："), str(card_data.facts[1]).trim_prefix("探索结果：")]
	if card_data.has("recorded_at_unix"):
		return str(card_data.facts[0]).trim_prefix("记录时间：")
	return ""


func _build_content() -> void:
	# Sequential connectors only describe legacy chains. Z2 has parallel
	# branches and independent recipes, with named prerequisites on the sheet.
	var tree_view: bool = (
		card_data.get("tree_view", false)
		and not str(card_data.get("branch_id", "")).begins_with("z2_")
		and not card_data.get("recipe", {}).get("repeatable", false)
	)
	var tree_depth := clampi(int(card_data.get("tree_depth", 0)), 0, 3)
	var tree_index := maxi(0, int(card_data.get("tree_index", 0)))
	var tree_total := maxi(1, int(card_data.get("tree_total", 1)))
	var node_x := 9.0 + tree_depth * 10.0
	var artwork_x := 10.0
	if tree_view:
		_build_tree_guides(node_x, tree_depth, tree_index, tree_total)
		artwork_x = node_x + 9.0
	art_frame = Panel.new()
	art_frame.name = "ContentArtFrame"
	# The artwork remains a strong semantic cue, but no longer consumes a third
	# of the card. The former 54 px well left only a one-pixel visual gutter
	# before the title and made every page feel like a row of oversized icons.
	art_frame.position = Vector2(artwork_x, 7)
	art_frame.size = Vector2(44, 44)
	# Map thumbnails are wider than the square semantic icons. Keep every asset
	# inside the same reserved well so wide sources cannot cover card copy.
	art_frame.clip_contents = true
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_frame)

	artwork = TextureRect.new()
	artwork.name = "ContentArtwork"
	artwork.texture = _archive_artwork()
	artwork.position = Vector2(3, 3)
	artwork.size = Vector2(38, 38)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(artwork)
	# Reassert the texture rect after it has a parent. Wide thumbnails otherwise
	# keep their imported width during the first minimum-size pass and are merely
	# clipped instead of being fitted into the icon well.
	artwork.set_anchors_preset(Control.PRESET_FULL_RECT)
	artwork.offset_left = 3.0
	artwork.offset_top = 3.0
	artwork.offset_right = -3.0
	artwork.offset_bottom = -3.0

	var title_x := artwork_x + 54.0
	var summary := _summary()
	var title := str(card_data.get("title", "档案条目"))
	if card_data.has("talent_id"):
		title = title.get_slice(" · ", 1)
	title_label = _label("ContentTitle", Rect2(title_x, 2, 140, 56 if summary.is_empty() else 30), title, 17)
	title_label.anchor_right = 1.0
	title_label.offset_right = -100
	summary_label = _label("ContentSummary", Rect2(title_x, 31, 145, 26), summary, 14)
	summary_label.anchor_right = 1.0
	summary_label.offset_right = -100
	summary_label.visible = not summary.is_empty()
	state_label = _label("ContentState", Rect2(204, 2, 84, 56), str(card_data.get("state", "已登记")), 15)
	state_label.anchor_left = 1.0
	state_label.anchor_right = 1.0
	state_label.offset_left = -96
	state_label.offset_right = -10
	state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	status_bar = ColorRect.new()
	status_bar.name = "ContentStateBar"
	status_bar.position = Vector2(3, 7)
	status_bar.size = Vector2(4, 46)
	status_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_bar)


func _build_tree_guides(node_x: float, depth: int, index: int, total: int) -> void:
	var edge_color := Color(0.70, 0.52, 0.24, 0.70)
	if depth > 0:
		var parent_edge := Control.new()
		parent_edge.name = "ResearchTreeParentEdge"
		parent_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent_edge.position = Vector2.ZERO
		parent_edge.size = custom_minimum_size
		add_child(parent_edge)
		var parent_x := node_x - 10.0
		_add_tree_edge(parent_edge, Vector2(parent_x, -4), Vector2(2, 34), edge_color)
		_add_tree_edge(parent_edge, Vector2(parent_x, 29), Vector2(node_x - parent_x, 2), edge_color)
	if index + 1 < total:
		var child_edge := _add_tree_edge(self, Vector2(node_x, 30), Vector2(2, 34), edge_color)
		child_edge.name = "ResearchTreeChildEdge"
	tree_node = Panel.new()
	tree_node.name = "ResearchTreeNode"
	tree_node.position = Vector2(node_x - 3, 26)
	tree_node.size = Vector2(8, 8)
	tree_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tree_node)


func _add_tree_edge(parent: Control, position_value: Vector2, size_value: Vector2, color: Color) -> ColorRect:
	var edge := ColorRect.new()
	edge.position = position_value
	edge.size = size_value
	edge.color = color
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(edge)
	tree_edges.append(edge)
	return edge


func _label(node_name: String, rect: Rect2, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_meta("long_term_base_font_size", font_size)
	label.set_meta("long_term_max_font_size", 20 if node_name == "ContentTitle" else (16 if node_name == "ContentSummary" else 18))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	label.add_theme_constant_override("outline_size", 1)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(label)
	_apply_scaled_label(label)
	return label


func _apply_scaled_label(label: Label) -> void:
	if label == null or not label.has_meta("long_term_base_font_size"):
		return
	var base_font_size := int(label.get_meta("long_term_base_font_size"))
	var font := label.get_theme_font("font")
	var fit := LongTermLayoutContractScript.fit_text(
		label.text,
		font,
		label.size,
		base_font_size,
		ui_scale_factor,
		label.autowrap_mode != TextServer.AUTOWRAP_OFF,
		label.horizontal_alignment,
		Vector2(2, 2),
		int(label.get_meta("long_term_max_font_size", -1))
	)
	label.add_theme_font_size_override("font_size", int(fit.get("font_size", base_font_size)))
	label.set_meta("runtime_ui_scale_factor", ui_scale_factor)
	label.set_meta("runtime_text_fit", fit)
