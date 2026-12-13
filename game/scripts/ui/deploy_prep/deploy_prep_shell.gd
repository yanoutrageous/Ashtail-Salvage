extends Control
class_name DeployPrepShell

const NavigationIntentScript := preload("res://scripts/ui/app_shell/navigation_intent.gd")
const DeployConfigScript := preload("res://scripts/ui/deploy_prep/deploy_config.gd")
const DeployPrepModelScript := preload("res://scripts/ui/deploy_prep/deploy_prep_model.gd")
const DeployTabModelScript := preload("res://scripts/ui/deploy_prep/deploy_tab_model.gd")
const DeployPrepCardViewScript := preload("res://scripts/ui/deploy_prep/deploy_prep_card_view.gd")
const DeployPrepLayoutContractScript := preload("res://scripts/ui/deploy_prep/deploy_prep_layout_contract.gd")
const DeployMapSplitViewScript := preload("res://scripts/ui/deploy_prep/route_preview.gd")
const RouteRelief := preload("res://scripts/ui/deploy_prep/route_preview_relief.gd")
const RunStartRouteAdapterScript := preload("res://scripts/core/run/run_start_route_adapter.gd")
const MetaActionRequestIdScript := preload("res://scripts/core/progression/meta_action_request_id.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const ModalFocusStackScript := preload("res://scripts/ui/shell/modal_focus_stack.gd")
const Art09ManifestAssetMappingScript := preload("res://scripts/presentation/art09_manifest_asset_mapping.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art21MainMenuAssetContractScript := preload("res://scripts/presentation/art21_main_menu_asset_contract.gd")
const Art21UIPlacementContractScript := preload("res://scripts/presentation/art21_ui_placement_contract.gd")
const Art22DeployPrepAssetContractScript := preload("res://scripts/presentation/art22_deploy_prep_asset_contract.gd")
const PlatformView := preload("res://scripts/presentation/station/platform_view.gd")
const StationCharacterFrames := preload("res://scripts/ui/shell/station_character_frames.gd")

const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")
signal deploy_start_intent_requested(intent: Dictionary)
signal navigation_intent_requested(intent: Dictionary)
signal meta_action_requested(action: Dictionary)

const META_DETAIL_ACTION_IDS := [&"purchase", &"sell", &"confirm_batch_sell", &"claim_initial_supplies", &"opening_prepare", &"opening_refresh", &"opening_choose", &"opening_skip"]

var current_model: Dictionary = {}
var current_snapshot: Dictionary = {}
var view_state_by_tab: Dictionary = {}
var texture_cache: Dictionary = {}

var tab_buttons: Dictionary = {}
var filter_buttons: Dictionary = {}
var card_views: Array = []
var primary_tab_button_group := ButtonGroup.new()
var filter_button_group := ButtonGroup.new()

var contract_entry := false
var contract_banner: Label
var page_heading: Label
var contract_notice: Control
var parchment_group: Control
var filter_scroll: ScrollContainer
var filter_row: HBoxContainer
var filter_previous_button: Button
var filter_next_button: Button
var card_scroll: ScrollContainer
var card_list: VBoxContainer
var warehouse_batch_entry_button: Button
var warehouse_batch_select_all_button: Button
var warehouse_batch_clear_button: Button
var map_split_view: Control
var detail_panel: Panel
var detail_gold_panel: Panel
var detail_gold_icon: TextureRect
var detail_gold_label: Label
var detail_artwork: TextureRect
var detail_heading: Label
var detail_key := ""
var detail_title_label: Label
var detail_badge_label: Label
var detail_body_scroll: ScrollContainer
var detail_body_content: VBoxContainer
var detail_description_label: Label
var detail_fact_labels: Array[Label] = []
var detail_fact_names: Array[Label] = []
var detail_feedback_panel: Panel
var detail_feedback_label: Label
var detail_primary_action_button: Button
var detail_secondary_action_button: Button
var detail_actions: Array[Dictionary] = []
var pending_meta_action: Dictionary = {}
var opening_submitted_request: Dictionary = {}
var opening_input_locked := false
var opening_retry_request: Dictionary = {}
var last_meta_action_result: Dictionary = {}
var meta_request_sequence := 0
var result_hint_panel: Panel
var result_hint_label: Label
var primary_action_button: Button
var destination_label: Label
var cancel_action_button: Button
var summary_message_label: Label
var summary_row_labels: Array[Label] = []
var summary_scroll: ScrollContainer
var summary_scroll_content: VBoxContainer
var modal_layer: Control
var modal_body: Label
var modal_cancel_button: Button
var modal_confirm_button: Button
var warehouse_batch_modal_layer: Control
var warehouse_batch_modal_body: Label
var warehouse_batch_modal_cancel_button: Button
var warehouse_batch_modal_confirm_button: Button
var character_texture: TextureRect
var loading_platform: PlatformView
var character_frames: Array[Texture2D] = []
var ambient_animations: Array[Dictionary] = []
var ambient_particles: Array[CPUParticles2D] = []
var summary_chain_bases: Dictionary = {}
var modal_focus_stack = ModalFocusStackScript.new()

var parchment_collapsed := false
var reduced_motion := false
var ui_scale_factor := 1.0
var scene_elapsed := 0.0
var launch_frame := -1
var collapse_tween: Tween
var page_active := true
var warehouse_batch_active := false
var warehouse_batch_selected_ids: Array[String] = []
var warehouse_batch_feedback := ""


func build(model: Dictionary = {}, initial_snapshot: Dictionary = {}) -> void:
	modal_focus_stack.clear(false)
	_clear_children()
	if not initial_snapshot.is_empty():
		current_snapshot = initial_snapshot.duplicate(true)
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	Art10UISkinKitScript.apply_player_ui_theme(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	current_model = model.duplicate(true) if not model.is_empty() else DeployPrepModelScript.build(current_snapshot)
	reduced_motion = Art10UISkinKitScript.reduce_motion_enabled()
	displayed_weapon = StationCharacterFrames.equipped_weapon(current_snapshot)
	_create_layer_roots()
	_build_background()
	_build_ambient_motion()
	_build_character()
	_build_navigation()
	_build_parchment_content()
	_build_summary_board()
	_build_primary_actions()
	_build_cancel_modal()
	_build_warehouse_batch_confirm_modal()
	_refresh_all(true)
	_refresh_ui_scale_metrics()
	set_page_active(true)
	call_deferred("_grab_initial_focus")


var displayed_weapon: StringName = &"axe"

func apply_snapshot(snapshot: Dictionary) -> void:
	var next_weapon := StationCharacterFrames.equipped_weapon(snapshot)
	if next_weapon != displayed_weapon:
		displayed_weapon = next_weapon
		if loading_platform != null:
			loading_platform.held = displayed_weapon
			loading_platform.pose(0.0)
		else:
			character_frames = StationCharacterFrames.lobby_frames(false,displayed_weapon)

	var was_active := _has_active_run()
	_save_active_view_state()
	current_snapshot = snapshot.duplicate(true)
	# The refreshed model already retains the tab, filter and exact visible card.
	current_model = DeployPrepModelScript.refresh_from_snapshot(current_model, current_snapshot)
	if was_active != _has_active_run():
		current_model["action_message"] = ""
	_refresh_all(true)


func apply_meta_action_result(envelope: Dictionary) -> bool:
	if pending_meta_action.is_empty():
		return false
	if str(envelope.get("request_id", "")) != str(pending_meta_action.get("request_id", "")):
		return false
	if StringName(envelope.get("source_page", &"")) != &"deploy_prep":
		return false
	if StringName(envelope.get("action", &"")) != StringName(pending_meta_action.get("action", &"")):
		return false
	if str(envelope.get("target_id", "")) != str(pending_meta_action.get("target_id", "")):
		return false
	var completed_action := StringName(envelope.get("action", &""))
	if String(completed_action).begins_with("opening_"):
		opening_retry_request = opening_submitted_request.duplicate(true) if String(envelope.get("status", "")) == "save_failed" else {}
	pending_meta_action.clear()
	last_meta_action_result = envelope.duplicate(true)
	var player_message := _meta_result_player_message(envelope)
	if completed_action == &"sell_collectibles_batch":
		if bool(envelope.get("ok", false)) and StringName(envelope.get("status", &"")) == &"batch_sold":
			warehouse_batch_active = false
			warehouse_batch_selected_ids.clear()
			warehouse_batch_feedback = ""
		else:
			warehouse_batch_feedback = player_message
		_hide_warehouse_batch_confirmation()
	current_model = DeployPrepModelScript.model_with_action_message(current_model, player_message)
	_refresh_all(false)
	return true


func show_action_message(message: String) -> void:
	current_model = DeployPrepModelScript.model_with_action_message(current_model, message)
	_refresh_all(false)


func get_meta_transaction_snapshot() -> Dictionary:
	return {
		"pending": not pending_meta_action.is_empty(),
		"pending_request": pending_meta_action.duplicate(true),
		"last_result": last_meta_action_result.duplicate(true),
		"request_sequence": meta_request_sequence,
		"warehouse_batch": get_warehouse_batch_snapshot(),
	}


func set_page_active(value: bool) -> void:
	page_active = value
	if page_active:
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(not reduced_motion)
		set_process_input(true)
		set_process_unhandled_input(true)
		for particles in ambient_particles:
			if particles != null:
				particles.emitting = not reduced_motion
		if map_split_view != null:
			map_split_view.call("set_active", _active_tab() == DeployTabModelScript.TAB_MAP)
		if reduced_motion:
			_freeze_motion()
		if is_visible_in_tree():
			call_deferred("_grab_initial_focus")
		return
	if warehouse_batch_active:
		_cancel_warehouse_batch_sell(false)
	modal_focus_stack.clear(false)
	if modal_layer != null:
		modal_layer.hide()
	if warehouse_batch_modal_layer != null:
		warehouse_batch_modal_layer.hide()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	if map_split_view != null:
		map_split_view.call("set_active", false)
	if collapse_tween != null and collapse_tween.is_valid():
		collapse_tween.kill()
	if parchment_group != null:
		parchment_group.position = DeployPrepLayoutContractScript.COLLAPSED_OFFSET if parchment_collapsed else Vector2.ZERO
	for particles in ambient_particles:
		if particles != null:
			particles.emitting = false
	if is_inside_tree():
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and (focus == self or is_ancestor_of(focus)):
			get_viewport().gui_release_focus()
	process_mode = Node.PROCESS_MODE_DISABLED


func is_page_active() -> bool:
	return page_active


func set_reduced_motion_enabled(value: bool) -> void:
	if reduced_motion == value:
		if reduced_motion:
			_freeze_motion()
		if page_active:
			set_process(not reduced_motion)
		for particles in ambient_particles:
			if particles != null:
				particles.emitting = page_active and not reduced_motion
		return
	reduced_motion = value
	if loading_platform != null:
		loading_platform.still = value
		loading_platform.pose(0.0)
	if map_split_view != null:
		map_split_view.call("set_reduced_motion_enabled", value)
	if collapse_tween != null and collapse_tween.is_valid():
		collapse_tween.kill()
	if parchment_group != null:
		parchment_group.position = DeployPrepLayoutContractScript.COLLAPSED_OFFSET if parchment_collapsed else Vector2.ZERO
	if reduced_motion:
		_freeze_motion()
		if card_scroll != null:
			card_scroll.modulate = Color.WHITE
		if modal_layer != null:
			modal_layer.modulate = Color.WHITE
		if warehouse_batch_modal_layer != null:
			warehouse_batch_modal_layer.modulate = Color.WHITE
	if page_active:
		set_process(not reduced_motion)
	for particles in ambient_particles:
		if particles != null:
			particles.emitting = page_active and not reduced_motion


func is_reduced_motion_enabled() -> bool:
	return reduced_motion


func set_ui_scale_factor(value: float) -> void:
	var previous := ui_scale_factor
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	_refresh_ui_scale_metrics()
	if map_split_view != null and map_split_view.has_method("set_ui_scale_factor"):
		map_split_view.call("set_ui_scale_factor", ui_scale_factor)
	for view in card_views:
		if view != null and is_instance_valid(view) and view.has_method("set_ui_scale_factor"):
			view.call("set_ui_scale_factor", ui_scale_factor)
	if not is_equal_approx(previous, ui_scale_factor) and not filter_buttons.is_empty():
		_rebuild_filters()
		call_deferred("_focus_active_filter")
	if not current_model.is_empty():
		_refresh_wallet()
		_refresh_detail_projection()
		_refresh_workspace_visibility(_active_tab() == DeployTabModelScript.TAB_MAP)
		_refresh_summary()
		_refresh_actions()
		_wire_focus_neighbors()


func get_ui_scale_factor() -> float:
	return ui_scale_factor


func show_tab(tab_id: StringName, first_supplies := false) -> void:
	var next_lens := _normalize_tab_id(tab_id) == DeployTabModelScript.TAB_OBJECTIVE
	if contract_entry != next_lens:
		contract_entry = next_lens
		if _normalize_tab_id(tab_id) == _active_tab() and not first_supplies:
			_refresh_all(true)
	_set_workspace_tab(tab_id, first_supplies)


func _set_workspace_tab(tab_id: StringName, first_supplies := false) -> void:
	if _modal_open():
		return
	var normalized := _normalize_tab_id(tab_id)
	if current_model.is_empty():
		current_model = DeployPrepModelScript.build(current_snapshot)
	if normalized == _active_tab() and not first_supplies:
		return
	if warehouse_batch_active:
		_cancel_warehouse_batch_sell(false)
	_save_active_view_state()
	var state := _state_for_tab(normalized)
	var filter_id := DeployTabModelScript.FILTER_CLAIM_RECEIVE if first_supplies else StringName(state.get("filter", &""))
	var card_id := &"claim_initial_supplies" if first_supplies else StringName(state.get("card", &""))
	current_model = DeployPrepModelScript.model_with_tab(current_model, normalized, filter_id, card_id)
	_refresh_all(true)
	if page_active and is_visible_in_tree():
		get_tree().call_group(&"station_score", &"turn_page")
	if page_active and not reduced_motion and card_scroll != null:
		Art10UISkinKitScript.play_panel_open(card_scroll)


func apply_route_payload(payload: Dictionary) -> void:
	show_tab(StringName(payload.get("tab", DeployTabModelScript.DEFAULT_TAB)))


func set_parchment_collapsed(value: bool, animate: bool = true) -> void:
	if parchment_group == null:
		return
	parchment_collapsed = value
	if collapse_tween != null and collapse_tween.is_valid():
		collapse_tween.kill()
	var target := DeployPrepLayoutContractScript.COLLAPSED_OFFSET if value else Vector2.ZERO
	var duration := 0.0 if not page_active or reduced_motion or not animate else 0.28
	if duration <= 0.0:
		parchment_group.position = target
	else:
		collapse_tween = create_tween()
		collapse_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		collapse_tween.tween_property(parchment_group, "position", target, duration)


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	texture_cache.clear()
	tab_buttons.clear()
	filter_buttons.clear()
	card_views.clear()
	character_frames.clear()
	ambient_animations.clear()
	ambient_particles.clear()
	summary_chain_bases.clear()
	parchment_group = null
	filter_scroll = null
	filter_row = null
	filter_previous_button = null
	filter_next_button = null
	card_scroll = null
	card_list = null
	warehouse_batch_entry_button = null
	warehouse_batch_select_all_button = null
	warehouse_batch_clear_button = null
	map_split_view = null
	detail_panel = null
	detail_gold_panel = null
	detail_gold_icon = null
	detail_gold_label = null
	detail_artwork = null
	detail_heading = null
	detail_key = ""
	detail_title_label = null
	detail_badge_label = null
	detail_description_label = null
	detail_fact_labels.clear()
	detail_fact_names.clear()
	detail_feedback_panel = null
	detail_feedback_label = null
	detail_primary_action_button = null
	detail_secondary_action_button = null
	detail_actions.clear()
	pending_meta_action.clear()
	last_meta_action_result.clear()
	result_hint_panel = null
	result_hint_label = null
	primary_action_button = null
	destination_label = null
	cancel_action_button = null
	summary_message_label = null
	summary_row_labels.clear()
	modal_layer = null
	modal_cancel_button = null
	modal_confirm_button = null
	warehouse_batch_modal_layer = null
	warehouse_batch_modal_body = null
	warehouse_batch_modal_cancel_button = null
	warehouse_batch_modal_confirm_button = null
	warehouse_batch_active = false
	warehouse_batch_selected_ids.clear()
	warehouse_batch_feedback = ""
	character_texture = null
	loading_platform = null
	scene_elapsed = 0.0


func _create_layer_roots() -> void:
	for root_name_variant in UILayerContractScript.PAGE_ROOT_ORDER:
		var root_name := StringName(root_name_variant)
		UILayerContractScript.ensure_root(self, root_name, UILayerContractScript.page_root_role(root_name))
	for index in range(UILayerContractScript.PAGE_ROOT_ORDER.size()):
		var root := get_node_or_null(String(UILayerContractScript.PAGE_ROOT_ORDER[index]))
		if root != null:
			move_child(root, index)


func _root(root_name: StringName) -> Control:
	return get_node(String(root_name)) as Control


func _build_background() -> void:
	var root := _root(&"BackgroundRoot")
	_add_color_rect(root, "DeployPrepBackdrop", Rect2(Vector2.ZERO, DeployPrepLayoutContractScript.LOGICAL_SIZE), Color(0.025, 0.035, 0.04, 1.0))
	var station := _add_texture_from_texture(
		root, "DeployPrepSceneCleanPlate", Rect2(Vector2.ZERO, DeployPrepLayoutContractScript.LOGICAL_SIZE),
		load("res://assets/ui/station/deploy_station.png") as Texture2D, 0, false
	)
	if PlatformView.available():
		loading_platform = PlatformView.new()
		loading_platform.held = displayed_weapon
		loading_platform.mount(station, &"dispatch", reduced_motion)
	_add_color_rect(root, "DeployPrepReadableVignette", Rect2(0, 0, 1280, 720), Color(0.01, 0.015, 0.02, 0.055))


func _build_decorations() -> void:
	var root := _root(&"DecorationRoot")
	_add_texture(root, "DeployNavChainTop", DeployPrepLayoutContractScript.NAV_CHAIN_TOP, &"deploy_prep.decoration.chain.vertical", 0)
	_add_texture(root, "DeployNavChainMiddle", DeployPrepLayoutContractScript.NAV_CHAIN_MIDDLE, &"deploy_prep.decoration.chain.vertical", 0)
	var summary_left := _add_texture(root, "DeploySummaryChainLeft", DeployPrepLayoutContractScript.SUMMARY_CHAIN_LEFT, &"deploy_prep.decoration.chain.vertical", 0)
	var summary_right := _add_texture(root, "DeploySummaryChainRight", DeployPrepLayoutContractScript.SUMMARY_CHAIN_RIGHT, &"deploy_prep.decoration.chain.vertical", 0)
	if summary_left != null:
		summary_chain_bases[summary_left.name] = summary_left.position
	if summary_right != null:
		summary_chain_bases[summary_right.name] = summary_right.position


func _build_ambient_motion() -> void:
	var root := _root(&"DecorationRoot")
	_add_ambient_particles(root, "DeployBlueDust", Vector2(104, 442), Vector2(82, 125), 12, Color(0.28, 0.78, 0.95, 0.25), Vector2(0, -7), 5.4)
	_add_ambient_particles(root, "DeployWarmEmbers", Vector2(226, 274), Vector2(34, 38), 8, Color(1.0, 0.52, 0.20, 0.32), Vector2(5, -18), 3.6)


func _build_character() -> void:
	if loading_platform != null:
		return
	var root := _root(&"CharacterRoot")
	var shadow := _add_texture_from_texture(root, "DeployCharacterShadow", DeployPrepLayoutContractScript.CHARACTER_SHADOW, StationCharacterFrames.floor_shadow(), 0, false)
	shadow.modulate.a = 0.68
	character_frames = StationCharacterFrames.lobby_frames(false,displayed_weapon)
	var initial := character_frames[StationCharacterFrames.lobby_frame_index(0.0)]
	character_texture = _add_texture_from_texture(root, "DeployCharacter", DeployPrepLayoutContractScript.CHARACTER, initial, 1, true)


func _build_navigation() -> void:
	var root := _root(&"PrimaryActionRoot")
	var sign := Desk.panel(root, "DeployDeskSign", Rect2(28, 107, 214, 54), Desk.surface(Desk.WOOD))
	_add_texture_from_texture(sign, "ContractInsignia", Rect2(13, 9, 35, 35), preload("res://assets/ui/salvage_skin/contract.png"), 0, false)
	page_heading = _add_label(sign, "DeskPageTitle", Rect2(54, 4, 148, 46), "出发整备", 24, Desk.LIGHT, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, 1)
	_add_image_button(root, "DeployNavMain", DeployPrepLayoutContractScript.NAV_MAIN, "返回大厅", &"nav", _request_back_to_main, 17)


func _build_parchment_content() -> void:
	var root := _root(&"MainContentRoot")
	parchment_group = Control.new()
	parchment_group.name = "DeployParchmentGroup"
	parchment_group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parchment_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(parchment_group)
	var surface := _add_image_panel(parchment_group, "DeployWorkspaceSurface", DeployPrepLayoutContractScript.PARCHMENT, &"surface", &"normal", 0)
	surface.add_theme_stylebox_override("panel", Desk.surface(Desk.IRON, 12))
	_add_color_rect(parchment_group, "DeployWorkspaceTabRule", Rect2(282, 97, 632, 1), StationSkin.EDGE).z_index = 1
	contract_banner = _add_label(parchment_group, "ContractDeskHeading", Rect2(286, 46, 614, 48), "委托面板", 22, Desk.LIGHT, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, 1)
	_build_primary_tabs()
	_build_filter_row()
	_build_card_list()
	_build_warehouse_batch_controls()
	_build_map_split_view()
	_build_detail_panel()


func _build_primary_tabs() -> void:
	primary_tab_button_group.allow_unpress = false
	var tabs := _array_from(current_model, "tabs")
	var base := DeployPrepLayoutContractScript.PRIMARY_TABS
	for index in range(tabs.size()):
		var tab := _dictionary_from(tabs[index])
		var tab_id := StringName(tab.get("id", DeployTabModelScript.DEFAULT_TAB))
		var rect := Rect2(
			base.position + Vector2(index * (DeployPrepLayoutContractScript.TAB_WIDTH + DeployPrepLayoutContractScript.TAB_GAP), 0),
			Vector2(DeployPrepLayoutContractScript.TAB_WIDTH, base.size.y)
		)
		var captured := tab_id
		var button := _add_image_button(parchment_group, "DeployTab_%s" % String(tab_id), rect, String(tab.get("label", tab_id)), &"tab", func() -> void: _set_workspace_tab(captured), 16)
		button.toggle_mode = true
		button.button_group = primary_tab_button_group
		StationSkin.add_trim(button, &"tab", StationSkin.BRASS)
		tab_buttons[tab_id] = button


func _build_filter_row() -> void:
	filter_scroll = ScrollContainer.new()
	filter_scroll.name = "DeployFilterScroll"
	filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filter_scroll.clip_contents = true
	_set_rect(filter_scroll, DeployPrepLayoutContractScript.FILTER_SCROLL)
	parchment_group.add_child(filter_scroll)
	_style_filter_scrollbar()
	filter_row = HBoxContainer.new()
	filter_row.name = "DeployFilterRow"
	filter_row.add_theme_constant_override("separation", DeployPrepLayoutContractScript.FILTER_GAP)
	filter_scroll.add_child(filter_row)
	filter_previous_button = _add_image_button(parchment_group, "DeployFilterPrevious", DeployPrepLayoutContractScript.FILTER_PREVIOUS, "‹", &"filter", func() -> void: _scroll_filters(-1), 18)
	filter_next_button = _add_image_button(parchment_group, "DeployFilterNext", DeployPrepLayoutContractScript.FILTER_NEXT, "›", &"filter", func() -> void: _scroll_filters(1), 18)
	var bar := filter_scroll.get_h_scroll_bar()
	if bar != null:
		bar.value_changed.connect(func(_value: float) -> void: _update_filter_navigation())
		bar.changed.connect(_update_filter_navigation, CONNECT_DEFERRED)


func _build_card_list() -> void:
	_add_image_panel(parchment_group, "DeploySelectionPane", DeployPrepLayoutContractScript.SELECTION_PANE, &"slot", &"normal", 0)
	var well := Panel.new()
	well.name = "DeployCardWell"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var well_style := StyleBoxFlat.new()
	well_style.bg_color = Color(0.12, 0.075, 0.035, 0.055)
	well_style.border_color = Color(0.30, 0.20, 0.10, 0.18)
	well_style.set_border_width_all(1)
	well_style.set_corner_radius_all(3)
	well.add_theme_stylebox_override("panel", well_style)
	_set_rect(well, DeployPrepLayoutContractScript.CARD_SCROLL)
	parchment_group.add_child(well)
	contract_notice = Control.new()
	contract_notice.name = "EmptyContractIllustration"
	contract_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(contract_notice, Rect2(298, 228, 278, 300))
	parchment_group.add_child(contract_notice)
	_add_texture_from_texture(contract_notice, "Docket", Rect2(35, 0, 208, 166), preload("res://assets/ui/salvage_skin/contract.png"), 0, true)
	for x in [27, 158]:
		_add_color_rect(contract_notice, "EtchedLine", Rect2(x, 183, 93, 1), Color("#ab8851"))
	_add_color_rect(contract_notice, "BrassPin", Rect2(136, 181, 6, 5), StationSkin.BRASS)
	_add_label(contract_notice, "DispatchNotice", Rect2(5, 195, 268, 45), "", 22, Desk.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 1)
	var hint := _add_label(contract_notice, "EmptyHint", Rect2(5, 245, 268, 38), "", 15, StationSkin.MUTED, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 1)
	hint.add_theme_color_override("font_color", Color("#bfd2c8"))
	card_scroll = ScrollContainer.new()
	card_scroll.name = "DeployCardScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card_scroll.clip_contents = true
	card_scroll.follow_focus = true
	_style_scroll(card_scroll, false, false)
	_set_rect(card_scroll, DeployPrepLayoutContractScript.CARD_SCROLL)
	parchment_group.add_child(card_scroll)
	card_list = VBoxContainer.new()
	card_list.name = "DeployCardList"
	card_list.custom_minimum_size.x = 232
	card_list.add_theme_constant_override("separation", DeployPrepLayoutContractScript.CARD_GAP)
	card_scroll.add_child(card_list)
	result_hint_panel = Panel.new()
	result_hint_panel.name = "DeployResultHintPanel"
	result_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_hint_panel.z_index = 2
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = Color(0.035, 0.075, 0.068, 0.90)
	hint_style.border_color = Color(0.47, 0.38, 0.22, 0.72)
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(2)
	result_hint_panel.add_theme_stylebox_override("panel", hint_style)
	_set_rect(result_hint_panel, DeployPrepLayoutContractScript.RESULT_HINT)
	parchment_group.add_child(result_hint_panel)
	result_hint_label = _add_label(parchment_group, "DeployResultHint", DeployPrepLayoutContractScript.RESULT_HINT, "", 13, Color(0.78, 0.72, 0.58), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 3)


func _build_warehouse_batch_controls() -> void:
	warehouse_batch_entry_button = _add_image_button(
		parchment_group,
		"DeployWarehouseBatchEntry",
		DeployPrepLayoutContractScript.WAREHOUSE_BATCH_ENTRY,
		"批量出售藏品",
		&"nav",
		_enter_warehouse_batch_sell,
		14
	)
	warehouse_batch_select_all_button = _add_image_button(
		parchment_group,
		"DeployWarehouseBatchSelectAll",
		DeployPrepLayoutContractScript.WAREHOUSE_BATCH_SELECT_ALL,
		"全选可售",
		&"action",
		_select_all_warehouse_batch_sellable,
		13
	)
	warehouse_batch_clear_button = _add_image_button(
		parchment_group,
		"DeployWarehouseBatchClear",
		DeployPrepLayoutContractScript.WAREHOUSE_BATCH_CLEAR,
		"清除",
		&"nav",
		_clear_warehouse_batch_selection,
		13
	)


func _build_map_split_view() -> void:
	map_split_view = DeployMapSplitViewScript.new() as Control
	map_split_view.name = "DeployMapSplitView"
	map_split_view.call("build", _dictionary_from(current_model.get("map_projection", {})))
	map_split_view.connect("scale_requested", _on_map_scale_requested)
	map_split_view.connect("map_requested", _on_map_requested)
	map_split_view.call("set_ui_scale_factor", ui_scale_factor)
	map_split_view.call("set_reduced_motion_enabled", reduced_motion)
	parchment_group.add_child(map_split_view)


func _build_detail_panel() -> void:
	detail_panel = _add_image_panel(parchment_group, "DeployDetailPane", DeployPrepLayoutContractScript.DETAIL_PANE, &"slot", &"normal", 1)
	detail_heading = _add_label(detail_panel, "DetailSection", Rect2(19, 5, 149, 37), "", 17, Desk.OCHRE, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, 1)
	detail_heading.add_theme_color_override("font_color", Desk.OCHRE)
	for y in [45, 164]:
		_add_color_rect(detail_panel, "DetailRule", Rect2(17, y, 276, 1), Color("#754b2766"))
		_add_color_rect(detail_panel, "DetailPin", Rect2(15, y - 2, 5, 5), Color("#744723"))
	_add_image_panel(parchment_group, "DeployDetailArtFrame", DeployPrepLayoutContractScript.DETAIL_ART_FRAME, &"slot", &"normal", 2)
	detail_artwork = TextureRect.new()
	detail_artwork.name = "DeployDetailArtwork"
	detail_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_artwork.z_index = 3
	_set_rect(detail_artwork, DeployPrepLayoutContractScript.DETAIL_ART)
	parchment_group.add_child(detail_artwork)
	detail_title_label = _add_label(parchment_group, "DeployDetailTitle", DeployPrepLayoutContractScript.DETAIL_TITLE, "", 20, Color(0.96, 0.83, 0.56), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, 3)
	detail_title_label.set_meta("deploy_text_padding", Vector2(2, 2))
	detail_badge_label = _add_label(parchment_group, "DeployDetailBadges", DeployPrepLayoutContractScript.DETAIL_BADGE, "", 13, Color(0.70, 0.83, 0.78), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, 3)
	detail_badge_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_image_panel(parchment_group, "DeployDetailBodyPanel", DeployPrepLayoutContractScript.DETAIL_BODY_PANEL, &"slot", &"normal", 2)
	detail_body_scroll = ScrollContainer.new()
	detail_body_scroll.name = "DeployDetailBodyScroll"
	detail_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_style_scroll(detail_body_scroll, true)
	detail_body_scroll.z_index = 3
	_set_rect(detail_body_scroll, Rect2(620, 282, 278, 236))
	parchment_group.add_child(detail_body_scroll)
	detail_body_content = VBoxContainer.new()
	detail_body_content.name = "DeployDetailBodyContent"
	detail_body_content.custom_minimum_size = Vector2(270, 0)
	detail_body_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_body_content.add_theme_constant_override("separation", 7)
	detail_body_scroll.add_child(detail_body_content)
	detail_description_label = _add_label(detail_body_content, "DeployDetailDescription", Rect2(0, 0, 270, 64), "", 14, Color(0.91, 0.86, 0.75), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, 0)
	detail_description_label.custom_minimum_size = Vector2(270, 52)
	detail_description_label.add_theme_constant_override("line_spacing", 1)
	detail_description_label.set_meta("deploy_scroll_content", true)
	_apply_label_flow_policy(detail_description_label)
	for index in range(DeployPrepLayoutContractScript.DETAIL_FACT_RECTS.size()):
		var row := HBoxContainer.new()
		row.name = "DetailStatRow%d" % index
		row.add_theme_constant_override("separation", 9)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_body_content.add_child(row)
		var key := _add_label(row, "DeployDetailFactName%d" % index, Rect2(0, 0, 86, 34), "", 13, Desk.OCHRE, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, 0)
		var value := _add_label(row, "DeployDetailFact%d" % index, Rect2(0, 0, 175, 34), "", 16, Desk.INK, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, 0)
		key.custom_minimum_size.x = 99
		key.set_meta("deploy_text_bounds", Vector2(99, 38))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.set_meta("deploy_text_bounds", Vector2(162, 38))
		row.custom_minimum_size.y = 34
		row.draw.connect(func() -> void:
			row.draw_line(Vector2(0, row.size.y + 3), Vector2(row.size.x, row.size.y + 3), Color("#74462448"))
		)
		for part in [key, value]:
			part.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			part.add_theme_constant_override("line_spacing", 0)
			part.set_meta("deploy_scroll_content", true)
			part.set_meta("deploy_compact_line", true)
			_apply_label_flow_policy(part)
		key.add_theme_color_override("font_color", Desk.OCHRE)
		detail_fact_names.append(key)
		detail_fact_labels.append(value)
	detail_feedback_panel = _add_image_panel(parchment_group, "DeployDetailFeedbackPanel", DeployPrepLayoutContractScript.DETAIL_FEEDBACK, &"slot", &"normal", 2)
	detail_feedback_label = _add_label(parchment_group, "DeployDetailFeedback", DeployPrepLayoutContractScript.DETAIL_FEEDBACK.grow(-2), "", 13, Color(0.58, 0.86, 0.80), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 3)
	detail_primary_action_button = _add_image_button(parchment_group, "DeployDetailPrimaryAction", DeployPrepLayoutContractScript.DETAIL_PRIMARY_ACTION, "", &"action", func() -> void: _on_detail_action_pressed(0), 16)
	detail_secondary_action_button = _add_image_button(parchment_group, "DeployDetailSecondaryAction", DeployPrepLayoutContractScript.DETAIL_SECONDARY_ACTION, "", &"nav", func() -> void: _on_detail_action_pressed(1), 14)
	detail_primary_action_button.gui_input.connect(_guard_transaction_double_click.bind(0))
	detail_secondary_action_button.gui_input.connect(_guard_transaction_double_click.bind(1))

	detail_gold_panel = _add_image_panel(parchment_group, "DeployGoldPanel", DeployPrepLayoutContractScript.DETAIL_GOLD_PANEL, &"slot", &"normal", 5)
	var gold_ref := Art09ManifestAssetMappingScript.asset_ref(&"ui.common.gold_icon", &"icon.minimap.explored", &"currency", &"gold")
	detail_gold_icon = _add_texture_from_texture(parchment_group, "DeployGoldIcon", DeployPrepLayoutContractScript.DETAIL_GOLD_ICON, Art09ManifestAssetMappingScript.resolve_texture(gold_ref), 6, true)
	detail_gold_label = _add_label(parchment_group, "DeployGoldValue", DeployPrepLayoutContractScript.DETAIL_GOLD_VALUE, "—", 17, Color(0.96, 0.76, 0.36), HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, 6)


func _build_summary_board() -> void:
	var root := _root(&"SideStatusRoot")
	var surface := _add_image_panel(root, "DeploySummarySurface", DeployPrepLayoutContractScript.SUMMARY_BOARD, &"surface", &"normal", 0)
	surface.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var board := _add_texture_from_texture(root, "HangingBoard", Rect2(968, 115, 284, 454),
		preload("res://assets/ui/art22/deploy_prep/panels/summary_board.png"), 0, false)
	# Continue the board's own iron links up to the ceiling, above the rings.
	var links := AtlasTexture.new()
	links.atlas = board.texture
	links.region = Rect2(22, 6, 24, 46)
	for x in [994, 1201]:
		var chain := _add_texture_from_texture(root, "DispatchChain", Rect2(x, -20, 24, 138), links, 0, true)
		chain.stretch_mode = TextureRect.STRETCH_TILE
		root.move_child(chain, board.get_index())
	_add_texture_from_texture(root, "DispatchSeal", Rect2(1002, 232, 37, 37), preload("res://assets/ui/hall_insignia/deploy.png"), 1, false)
	_add_label(root, "DeploySummaryTitle", Rect2(1051, 230, 160, 43), "出发单", 24, Desk.LIGHT, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, 1)
	_add_color_rect(root, "DispatchRule", Rect2(1000, 279, 220, 1), StationSkin.EDGE)
	summary_scroll = ScrollContainer.new()
	summary_scroll.name = "DeploySummaryScroll"
	summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_style_scroll(summary_scroll)
	summary_scroll.z_index = 1
	_set_rect(summary_scroll, DeployPrepLayoutContractScript.SUMMARY_BODY)
	root.add_child(summary_scroll)
	summary_scroll_content = VBoxContainer.new()
	summary_scroll_content.name = "DeploySummaryScrollContent"
	summary_scroll_content.custom_minimum_size = Vector2(208, 0)
	summary_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_scroll_content.add_theme_constant_override("separation", 1)
	summary_scroll.add_child(summary_scroll_content)
	_add_image_panel(root, "DeploySummaryMessagePanel", DeployPrepLayoutContractScript.SUMMARY_MESSAGE_PANEL, &"slot", &"normal", 1)
	summary_message_label = _add_label(root, "DeploySummaryMessage", DeployPrepLayoutContractScript.SUMMARY_MESSAGE, "", 14, Color(0.56, 0.87, 0.83), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 2)
	summary_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_message_label.clip_text = true
	summary_message_label.mouse_filter = Control.MOUSE_FILTER_PASS
	summary_message_label.add_theme_constant_override("line_spacing", 0)


func _build_primary_actions() -> void:
	var root := _root(&"PrimaryActionRoot")
	primary_action_button = _add_image_button(root, "DeployPrimaryAction", DeployPrepLayoutContractScript.PRIMARY_ACTION, "确认出发", &"action", _on_primary_action_pressed, 22)
	StationSkin.add_trim(primary_action_button, &"launch", Color("#50391f"))
	destination_label = _add_label(primary_action_button, "DepartureTarget", Rect2(46, 41, 192, 25), "", 15, Desk.INK, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 1)
	destination_label.add_theme_color_override("font_color", Desk.INK)
	destination_label.set_meta("deploy_text_padding", Vector2(1, 0))
	primary_action_button.set_meta("deploy_text_bounds", Vector2(192, 38))
	primary_action_button.set_meta("deploy_text_padding", Vector2(1, 0))
	primary_action_button.set_meta("deploy_max_font_size", 25)
	cancel_action_button = _add_image_button(root, "DeployCancelAction", DeployPrepLayoutContractScript.CANCEL_ACTION, "放弃本次探索", &"danger", _show_cancel_modal, 16)
	cancel_action_button.visible = false


func _build_cancel_modal() -> void:
	var root := _root(&"ModalRoot")
	modal_layer = Control.new()
	modal_layer.name = "DeployCancelModal"
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.visible = false
	root.add_child(modal_layer)
	var scrim := _add_color_rect(modal_layer, "DeployCancelModalScrim", Rect2(0, 0, 1280, 720), Color(0.01, 0.015, 0.02, 0.76))
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_image_panel(modal_layer, "DeployCancelModalBoard", DeployPrepLayoutContractScript.MODAL_BOARD, &"surface", &"normal", 1)
	_add_label(modal_layer, "DeployCancelModalTitle", DeployPrepLayoutContractScript.MODAL_TITLE, "放弃本次探索？", 26, Color(0.97, 0.72, 0.38), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 2)
	var body_rect := DeployPrepLayoutContractScript.MODAL_BODY.grow_individual(36, 0, 36, 0)
	modal_body = _add_label(modal_layer, "DeployCancelModalBody", body_rect, "", 16, Color(0.94, 0.88, 0.76), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 2)
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_confirm_button = _add_image_button(modal_layer, "DeployCancelModalConfirm", DeployPrepLayoutContractScript.MODAL_CONFIRM, "确认放弃", &"danger", _confirm_cancel_active_run, 16)
	modal_confirm_button.disabled = false
	_apply_image_button_surface(modal_confirm_button, &"danger", &"normal")
	modal_cancel_button = _add_image_button(modal_layer, "DeployCancelModalBack", DeployPrepLayoutContractScript.MODAL_CANCEL, "返回整备", &"nav", _hide_cancel_modal, 16)


func _build_warehouse_batch_confirm_modal() -> void:
	var root := _root(&"ModalRoot")
	warehouse_batch_modal_layer = Control.new()
	warehouse_batch_modal_layer.name = "DeployWarehouseBatchSellModal"
	warehouse_batch_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warehouse_batch_modal_layer.visible = false
	root.add_child(warehouse_batch_modal_layer)
	var scrim := _add_color_rect(
		warehouse_batch_modal_layer,
		"DeployWarehouseBatchSellScrim",
		Rect2(0, 0, 1280, 720),
		Color(0.01, 0.015, 0.02, 0.76)
	)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_image_panel(warehouse_batch_modal_layer, "DeployWarehouseBatchSellBoard", DeployPrepLayoutContractScript.MODAL_BOARD, &"surface", &"normal", 1)
	_add_label(warehouse_batch_modal_layer, "DeployWarehouseBatchSellTitle", DeployPrepLayoutContractScript.MODAL_TITLE, "确认批量售卖", 26, Color(0.97, 0.72, 0.38), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 2)
	warehouse_batch_modal_body = _add_label(
		warehouse_batch_modal_layer,
		"DeployWarehouseBatchSellBody",
		DeployPrepLayoutContractScript.MODAL_BODY,
		"",
		16,
		Color(0.94, 0.88, 0.76),
		HORIZONTAL_ALIGNMENT_CENTER,
		VERTICAL_ALIGNMENT_CENTER,
		2
	)
	warehouse_batch_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warehouse_batch_modal_confirm_button = _add_image_button(
		warehouse_batch_modal_layer,
		"DeployWarehouseBatchSellConfirm",
		DeployPrepLayoutContractScript.MODAL_CONFIRM,
		"确认出售",
		&"danger",
		_confirm_warehouse_batch_sell,
		16
	)
	warehouse_batch_modal_cancel_button = _add_image_button(
		warehouse_batch_modal_layer,
		"DeployWarehouseBatchSellBack",
		DeployPrepLayoutContractScript.MODAL_CANCEL,
		"返回检查",
		&"nav",
		_hide_warehouse_batch_confirmation,
		16
	)


func _refresh_all(rebuild_lists: bool) -> void:
	if current_model.is_empty() or parchment_group == null:
		return
	var previous := get_viewport().gui_get_focus_owner() as Button if is_inside_tree() else null
	page_heading.text = "出勤委托" if contract_entry else "出发整备"
	contract_banner.visible = contract_entry
	var side_title := get_node("SideStatusRoot/DeploySummaryTitle") as Label
	side_title.text = "本次加成" if _active_tab() == DeployTabModelScript.TAB_LOADOUT else "出发单"
	_apply_scaled_control_font(side_title)
	contract_notice.visible = _active_tab() in [DeployTabModelScript.TAB_OBJECTIVE, DeployTabModelScript.TAB_WAREHOUSE, DeployTabModelScript.TAB_CLAIM] and current_model.get("selection_rows", []).is_empty()
	_sanitize_warehouse_batch_selection()
	if rebuild_lists:
		_refresh_tab_buttons()
	var map_active := _active_tab() == DeployTabModelScript.TAB_MAP
	if map_active:
		_clear_generic_selection()
	elif rebuild_lists:
		_rebuild_filters()
		_rebuild_cards()
	else:
		_refresh_card_selection()
	_refresh_map_workspace()
	_refresh_wallet()
	_refresh_warehouse_batch_controls()
	_refresh_detail_projection()
	_refresh_workspace_visibility(map_active)
	_refresh_summary()
	_refresh_actions()
	_refresh_modal_state()
	_wire_focus_neighbors()
	if previous != null and previous in [
		warehouse_batch_entry_button, warehouse_batch_select_all_button, warehouse_batch_clear_button,
		detail_primary_action_button, detail_secondary_action_button,
	]:
		if not previous.visible or previous.disabled:
			call_deferred("_restore_action_focus", previous)


func _restore_action_focus(previous: Button) -> void:
	if not page_active or not is_visible_in_tree() or _modal_open() or not is_instance_valid(previous):
		return
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now != null and owner_now != previous:
		return
	# A synchronous receipt can re-enable the original button in this frame.
	var batch := warehouse_batch_select_all_button if warehouse_batch_active else warehouse_batch_entry_button
	for target: Button in [previous, batch]:
		if target.is_visible_in_tree() and not target.disabled:
			target.grab_focus()
			return
	if card_scroll.is_visible_in_tree() and not card_views.is_empty():
		_restore_card_focus(NodePath())
	else:
		_grab_initial_focus()


func _clear_generic_selection() -> void:
	_clear_container(filter_row)
	filter_buttons.clear()
	_clear_container(card_list)
	card_views.clear()
	if result_hint_panel != null:
		result_hint_panel.visible = false
	if result_hint_label != null:
		result_hint_label.visible = false


func _refresh_workspace_visibility(map_active: bool) -> void:
	for node in [
		filter_scroll,
		card_scroll,
		get_node_or_null("MainContentRoot/DeployParchmentGroup/DeploySelectionPane"),
		get_node_or_null("MainContentRoot/DeployParchmentGroup/DeployCardWell"),
	]:
		if node is CanvasItem:
			(node as CanvasItem).visible = not map_active
	filter_scroll.visible = not map_active and filter_buttons.size() > 1
	if not map_active and not filter_scroll.visible:
		_set_rect(card_scroll, Rect2(286, 106, 302, 544))
	# Show five whole warehouse rows or six manifest rows on the first screen.
	var gap := DeployPrepLayoutContractScript.CARD_GAP
	if not filter_scroll.visible:
		gap = 15
	elif _active_tab() == &"warehouse" and (warehouse_batch_active or warehouse_batch_entry_button.visible):
		gap = 14
	card_list.add_theme_constant_override("separation", gap)
	if map_active:
		for node in [filter_previous_button, filter_next_button, result_hint_panel, result_hint_label]:
			if node is CanvasItem:
				(node as CanvasItem).visible = false
	else:
		_update_filter_navigation()
	if map_split_view != null:
		map_split_view.call("set_active", map_active and page_active)
	if map_active:
		for node in _generic_detail_nodes():
			if node != null:
				node.visible = false
	else:
		for node in [
			detail_panel,
			get_node_or_null("MainContentRoot/DeployParchmentGroup/DeployDetailBodyPanel"),
			get_node_or_null("MainContentRoot/DeployParchmentGroup/DeployDetailArtFrame"),
			detail_body_scroll,
			detail_artwork,
			detail_title_label,
			detail_badge_label,
			detail_description_label,
		]:
			if node is CanvasItem:
				(node as CanvasItem).visible = true
		detail_description_label.visible = not detail_description_label.text.is_empty()
		for label in detail_fact_labels:
			label.get_parent().visible = not label.text.is_empty()
	var transaction_context := _transaction_context_active()
	if detail_gold_panel != null:
		detail_gold_panel.visible = transaction_context
	if detail_gold_icon != null:
		detail_gold_icon.visible = transaction_context
	if detail_gold_label != null:
		detail_gold_label.visible = transaction_context


func _transaction_context_active() -> bool:
	if _active_tab() == DeployTabModelScript.TAB_CLAIM:
		return true
	if _active_tab() != DeployTabModelScript.TAB_WAREHOUSE:
		return false
	if warehouse_batch_active:
		return true
	var row := _dictionary_from(current_model.get("selected_card_detail", {}))
	return bool(row.get("batch_sell_eligible", false))


func _generic_detail_nodes() -> Array[CanvasItem]:
	var result: Array[CanvasItem] = []
	for node in [
		detail_panel,
		get_node_or_null("MainContentRoot/DeployParchmentGroup/DeployDetailBodyPanel"),
		get_node_or_null("MainContentRoot/DeployParchmentGroup/DeployDetailArtFrame"),
		detail_body_scroll,
		detail_artwork,
		detail_title_label,
		detail_badge_label,
		detail_description_label,
		detail_feedback_panel,
		detail_feedback_label,
		detail_primary_action_button,
		detail_secondary_action_button,
	]:
		if node is CanvasItem:
			result.append(node as CanvasItem)
	return result


func _refresh_map_workspace() -> void:
	if map_split_view == null:
		return
	map_split_view.call("apply_projection", _dictionary_from(current_model.get("map_projection", {})))


func _refresh_wallet() -> void:
	if detail_gold_label == null:
		return
	var wallet := _dictionary_from(current_model.get("wallet_projection", {}))
	var available := bool(wallet.get("available", false))
	var display := str(wallet.get("display", "—")) if available else "—"
	detail_gold_label.text = "%s 金币" % display
	detail_gold_label.tooltip_text = str(wallet.get("display_text", "金币 —"))
	_apply_scaled_control_font(detail_gold_label)


func _refresh_warehouse_batch_controls() -> void:
	var warehouse_tab := _active_tab() == DeployTabModelScript.TAB_WAREHOUSE
	var transaction_pending := not pending_meta_action.is_empty()
	var projection := _warehouse_batch_projection() if warehouse_tab else {}
	var show_batch := warehouse_tab and (warehouse_batch_active or int(projection.get("eligible_count", 0)) > 0)
	if card_scroll != null:
		_set_rect(
			card_scroll,
			DeployPrepLayoutContractScript.WAREHOUSE_CARD_SCROLL
			if show_batch
			else DeployPrepLayoutContractScript.CARD_SCROLL
		)
	if warehouse_batch_entry_button != null:
		warehouse_batch_entry_button.visible = show_batch and not warehouse_batch_active
		warehouse_batch_entry_button.disabled = _has_active_run() or transaction_pending
		warehouse_batch_entry_button.tooltip_text = (
			"探索进行中，仓库交易暂不可用"
			if _has_active_run()
			else ("正在等待上一项基地操作" if transaction_pending else "进入逐项勾选与批量售卖")
		)
		_apply_image_button_surface(warehouse_batch_entry_button, &"nav", &"disabled" if warehouse_batch_entry_button.disabled else &"normal")
	if warehouse_batch_select_all_button != null:
		warehouse_batch_select_all_button.visible = warehouse_tab and warehouse_batch_active
		warehouse_batch_select_all_button.disabled = transaction_pending or int(projection.get("eligible_count", 0)) == 0
		warehouse_batch_select_all_button.tooltip_text = "选择仓库内全部可售且未出勤的物品"
		_apply_image_button_surface(warehouse_batch_select_all_button, &"action", &"disabled" if warehouse_batch_select_all_button.disabled else &"normal")
	if warehouse_batch_clear_button != null:
		warehouse_batch_clear_button.visible = warehouse_tab and warehouse_batch_active
		warehouse_batch_clear_button.disabled = transaction_pending or warehouse_batch_selected_ids.is_empty()
		warehouse_batch_clear_button.tooltip_text = "清除当前全部勾选"
		_apply_image_button_surface(warehouse_batch_clear_button, &"nav", &"disabled" if warehouse_batch_clear_button.disabled else &"normal")
	_apply_warehouse_batch_card_states()


func _refresh_detail_projection() -> void:
	if detail_title_label == null:
		return
	if _active_tab() == DeployTabModelScript.TAB_WAREHOUSE and warehouse_batch_active:
		_refresh_warehouse_batch_detail_projection()
		return
	var detail := _dictionary_from(current_model.get("detail_projection", {}))
	var empty := bool(detail.get("empty", detail.is_empty()))
	var next_key := "%s/%s" % [_active_tab(), current_model.get("selected_card", "")]
	if detail_key != next_key:
		detail_body_scroll.scroll_vertical = 0
		detail_key = next_key
	match _active_tab():
		&"warehouse": detail_heading.text = "仓库物资"
		&"claim": detail_heading.text = "物资申领"
		&"objective": detail_heading.text = "本局委托"
		&"loadout": detail_heading.text = "携带清单"
	_refresh_detail_artwork(empty)
	detail_title_label.text = str(detail.get("title", "暂无可查看内容"))
	var badges := PackedStringArray()
	var descriptors: Array = []
	match StringName(detail.get("kind", &"")):
		&"claim", &"claim_purchase", &"claim_receive", &"initial_supply", &"warehouse_item", &"loadout_item":
			descriptors = [detail.get("rarity_label", ""), detail.get("subtitle", "")]
		&"objective":
			descriptors = ["本局已选" if detail.get("state") == "selected" else "委托预览"]
		&"loadout_map", &"loadout_objective", &"loadout_capacity":
			descriptors = [detail.get("subtitle", "")]
		&"opening_offer":
			descriptors = [detail.get("subtitle", "")]
		_:
			descriptors = [detail.get("subtitle", ""), _player_detail_state(StringName(detail.get("state", &"")))]
	if _active_tab() == DeployTabModelScript.TAB_CLAIM:
		descriptors = [detail.get("rarity_label", ""), detail.get("subtitle", "")]
	for value in descriptors:
		var text_value := Art10UISkinKitScript.sanitize_player_copy(str(value)).strip_edges()
		if not text_value.is_empty() and not badges.has(text_value):
			badges.append(text_value)
	detail_badge_label.text = " · ".join(badges)
	detail_description_label.text = Art10UISkinKitScript.sanitize_player_copy(str(detail.get("description", "")))
	if _active_tab() == &"warehouse" and _config().get("map_config_id") == "tutorial_5x5" and not empty:
		detail_heading.text = "正式探索物资"
		detail_description_label.text += "\n演练使用配发装备，此处的携带设置仅用于正式探索。"
	var facts := _array_from(detail, "facts")
	_show_detail_facts(facts)
	var projected_actions: Array[Dictionary] = []
	for raw_action in _array_from(detail, "actions"):
		var action := _dictionary_from(raw_action)
		if not action.is_empty():
			projected_actions.append(action)
	detail_actions = _detail_actions_for_display(projected_actions)
	_refresh_detail_action_button(detail_primary_action_button, 0, &"action")
	_refresh_detail_action_button(detail_secondary_action_button, 1, &"nav")
	_show_detail_feedback(str(current_model.get("action_message", "")))
	if empty:
		_show_empty_detail()
	_refit_detail_controls()


func _show_empty_detail() -> void:
	var config := _config()
	var filter := StringName(current_model.get("selected_filter", &"all"))
	match _active_tab():
		&"objective":
			if config.get("map_config_id") == TutorialMapCatalog.MAP_ID:
				detail_artwork.texture = preload("res://assets/ui/hall_insignia/deploy.png")
		&"claim":
			detail_artwork.texture = preload("res://assets/ui/hall_insignia/DepartureKit.png")
			if filter == &"claim_locked":
				detail_title_label.text = "没有锁定的物资"
				detail_description_label.text = "已开放的物资可在「购买」中查看。"
			else:
				detail_title_label.text = "暂无可购物资"
				detail_badge_label.text = "补给登记"
				detail_description_label.text = "在「锁定」中查看开放条件。"
				_show_detail_facts([
					{"label": "领取", "value": "查看首次补给"},
					{"label": "购买", "value": "花费金币购入"},
					{"label": "入库后", "value": "在仓库选择携带"},
				])
		&"warehouse":
			detail_artwork.texture = preload("res://assets/ui/hall_insignia/Warehouse.png")
			if filter != &"all":
				detail_title_label.text = "此分类暂无物品"
				detail_description_label.text = "在「全部」查看其他物资。"
				return
			detail_title_label.text = "仓库空空如也"
			detail_badge_label.text = "物资入库"
			var supplies := DeployConfigScript.initial_supply_claim_state(config)
			if supplies.claimed:
				detail_description_label.text = "在正式探索中成功撤离，带回的物品会存入仓库。"
			elif supplies.enabled:
				detail_description_label.text = "首次补给已开放，前往「申领」领取。"
			else:
				detail_description_label.text = "完成演练并达到 Lv.1 后，可在「申领」领取首次补给。"
			_show_detail_facts([
				{"label": "装备", "value": "出发前选择穿戴"},
				{"label": "补给", "value": "用加减键选数量"},
				{"label": "藏品", "value": "可出售换金币", "tone": &"positive"},
			])


func _show_detail_feedback(message: String) -> void:
	var copy := Art10UISkinKitScript.sanitize_player_copy(message)
	var sale := copy.begins_with("再次点击确认出售")
	if sale:
		copy = "出售 1 件，获得 %d 金币。" % int(current_model.selected_card_detail.get("value", 0))
	elif copy.begins_with("共享负重超限"):
		copy = copy.get_slice("（", 0).replace("共享负重超限", "负重将超限")
	var shown := not copy.is_empty() and _active_tab() != DeployTabModelScript.TAB_MAP
	detail_feedback_panel.visible = shown
	detail_feedback_label.visible = shown
	detail_feedback_label.text = copy
	detail_feedback_label.tooltip_text = copy
	var warning := sale
	for token in ["不可", "不能", "不足", "超限", "失败", "未发生", "未出售", "请先", "未完成"]:
		if copy.contains(token):
			warning = true
			break
	detail_feedback_panel.add_theme_stylebox_override("panel", StationSkin.panel(Color("#512920") if warning else Color("#183738"), Color("#976635") if warning else Color("#51847a")))
	detail_feedback_label.add_theme_color_override("font_color", Color("#ffcf95") if warning else Color("#c2f3df"))


func _show_detail_facts(facts: Array) -> void:
	for index in range(detail_fact_labels.size()):
		var value := detail_fact_labels[index]
		var key := detail_fact_names[index]
		var fact := _dictionary_from(facts[index]) if index < facts.size() else {}
		key.text = Art10UISkinKitScript.sanitize_player_copy(str(fact.get("label", ""))).strip_edges()
		value.text = Art10UISkinKitScript.sanitize_player_copy(str(fact.get("value", ""))).strip_edges()
		key.visible = not key.text.is_empty()
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if value.text.contains("\n") else Control.SIZE_SHRINK_CENTER
		value.get_parent().visible = not value.text.is_empty()
		var ink := Desk.INK
		if fact.get("tone") == &"warning":
			ink = Color("#8c351a")
		elif fact.get("tone") == &"positive":
			ink = Color("#16564d")
		value.add_theme_color_override("font_color", ink)


func _refresh_warehouse_batch_detail_projection() -> void:
	var projection := _warehouse_batch_projection()
	detail_artwork.texture = preload("res://assets/ui/hall_insignia/gold.png")
	detail_heading.text = "批量售卖"
	if detail_key != "batch":
		detail_body_scroll.scroll_vertical = 0
		detail_key = "batch"
	var selected_count := int(projection.get("selected_count", 0))
	detail_title_label.text = "出售清单" if selected_count > 0 else "勾选藏品"
	detail_badge_label.text = "已选 %d / 可售 %d" % [selected_count, int(projection.get("eligible_count", 0))]
	detail_description_label.text = "全选覆盖仓库内所有可售藏品。\n用加减键调整每种藏品的数量。"
	var facts := [
		{"label": "出售所得", "value": "%d 金币" % int(projection.get("total_value", 0)), "tone": &"positive"},
	]
	if selected_count > 0:
		detail_description_label.text = "出售后不可撤销。"
		facts.append({"label": "待售藏品", "value": "\n".join(projection.selected_stacks)})
	_show_detail_facts(facts)
	var transaction_pending := not pending_meta_action.is_empty()
	detail_actions = [
		{
			"id": &"confirm_batch_sell",
			"label": "确认售卖",
			"enabled": selected_count > 0 and not transaction_pending,
			"destructive": true,
			"requires_confirm": true,
			"reason_code": &"empty_batch" if selected_count == 0 else (&"transaction_pending" if transaction_pending else &"ok"),
			"payload": {},
		},
		{
			"id": &"cancel_batch_sell",
			"label": "取消多选",
			"enabled": not transaction_pending,
			"destructive": false,
			"requires_confirm": false,
			"reason_code": &"transaction_pending" if transaction_pending else &"ok",
			"payload": {},
		},
	]
	_refresh_detail_action_button(detail_primary_action_button, 0, &"danger")
	_refresh_detail_action_button(detail_secondary_action_button, 1, &"nav")
	_show_detail_feedback(warehouse_batch_feedback)
	_refit_detail_controls()


func get_warehouse_batch_snapshot() -> Dictionary:
	var projection := _warehouse_batch_projection()
	projection["active"] = warehouse_batch_active
	projection["selected_instance_ids"] = warehouse_batch_selected_ids.duplicate()
	projection["confirmation_visible"] = warehouse_batch_modal_layer != null and warehouse_batch_modal_layer.visible
	projection["pending"] = not pending_meta_action.is_empty() and StringName(pending_meta_action.get("action", &"")) == &"sell_collectibles_batch"
	projection["feedback"] = warehouse_batch_feedback
	return projection


func _warehouse_batch_projection() -> Dictionary:
	var selected_lookup := {}
	for instance_id in warehouse_batch_selected_ids:
		selected_lookup[instance_id] = true
	var eligible_ids: Array[String] = []
	var selected_items: Array[Dictionary] = []
	var selected_stacks := PackedStringArray()
	var reason_counts := {}
	var total_value := 0
	for row: Dictionary in _all_warehouse_rows():
		var eligible := bool(row.get("batch_sell_eligible", false))
		var row_instance_ids := _normalized_string_ids(
			row.get("instance_ids", [row.get("instance_id", "")])
		)
		var count := 0
		for instance_id in row_instance_ids:
			if eligible:
				eligible_ids.append(instance_id)
			else:
				var reason_code := StringName(row.get("batch_sell_reason_code", &"item_not_sellable"))
				reason_counts[reason_code] = int(reason_counts.get(reason_code, 0)) + 1
			if selected_lookup.has(instance_id):
				var selected_item := row.duplicate(true)
				selected_item["instance_id"] = instance_id
				selected_items.append(selected_item)
				count += 1
				total_value += maxi(0, int(row.get("value", 0)))
		if count > 0:
			selected_stacks.append("%s ×%d" % [str(row.get("title", "藏品")), count])
	eligible_ids.sort()
	return {
		"atomicity": &"all_or_nothing",
		"eligible_instance_ids": eligible_ids,
		"eligible_count": eligible_ids.size(),
		"selected_count": selected_items.size(),
		"selected_items": selected_items,
		"selected_stacks": selected_stacks,
		"total_value": total_value,
		"reason_counts": reason_counts,
	}


func _all_warehouse_rows() -> Array:
	if current_model.is_empty() or _active_tab() != DeployTabModelScript.TAB_WAREHOUSE:
		return []
	if current_model.selected_filter == DeployTabModelScript.FILTER_ALL:
		return current_model.selection_rows
	return DeployPrepModelScript.warehouse_rows(_config(), DeployTabModelScript.FILTER_ALL)


func _warehouse_row_for_instance(instance_id: String) -> Dictionary:
	for row: Dictionary in _all_warehouse_rows():
		if _normalized_string_ids(
			row.get("instance_ids", [row.get("instance_id", "")])
		).has(instance_id):
			return row
	return {}


func _row_for_card_id(card_id: StringName) -> Dictionary:
	for row: Dictionary in current_model.get("selection_rows", []):
		if StringName(row.get("id", &"")) == card_id:
			return row
	return {}


func _sanitize_warehouse_batch_selection() -> void:
	if not warehouse_batch_active:
		return
	var eligible_lookup := {}
	for row: Dictionary in _all_warehouse_rows():
		if bool(row.get("batch_sell_eligible", false)):
			for instance_id in _normalized_string_ids(
				row.get("instance_ids", [row.get("instance_id", "")])
			):
				eligible_lookup[instance_id] = true
	var retained: Array[String] = []
	for instance_id in warehouse_batch_selected_ids:
		if eligible_lookup.has(instance_id) and not retained.has(instance_id):
			retained.append(instance_id)
	retained.sort()
	warehouse_batch_selected_ids = retained


func _apply_warehouse_batch_card_states() -> void:
	var batch_visible := warehouse_batch_active and _active_tab() == DeployTabModelScript.TAB_WAREHOUSE
	var rows_by_id := {}
	for row: Dictionary in current_model.get("selection_rows", []):
		rows_by_id[StringName(row.get("id", &""))] = row
	for view in card_views:
		if view == null or not is_instance_valid(view):
			continue
		# Use the model so temporary transaction locks cannot feed back into the next refresh.
		var row: Dictionary = rows_by_id.get(view.get("card_id"), {})
		if row.is_empty():
			continue
		var instance_ids := _normalized_string_ids(
			row.get("instance_ids", [row.get("instance_id", "")])
		)
		var checked_count := 0
		for instance_id in instance_ids:
			if warehouse_batch_selected_ids.has(instance_id):
				checked_count += 1
		view.call(
			"apply_batch_selection",
			batch_visible,
			checked_count > 0,
			bool(row.get("batch_sell_eligible", false)),
			str(row.get("batch_sell_reason", "该物品不可出售"))
		)
		if bool(row.get("quantity_capable", false)):
			var quantity_enabled := (
				bool(row.get("batch_sell_eligible", false))
				if batch_visible
				else bool(row.get("quantity_enabled", true))
			)
			view.call(
				"apply_quantity_state",
				&"sale" if batch_visible else StringName(row.get("quantity_mode", &"none")),
				checked_count if batch_visible else int(row.get("quantity_current", 0)),
				(
					instance_ids.size()
					if batch_visible and bool(row.get("batch_sell_eligible", false))
					else int(row.get("quantity_limit", instance_ids.size()))
				),
				quantity_enabled and pending_meta_action.is_empty(),
				str(row.get("quantity_category", row.get("category", "物品"))),
				row.get("quantity_blockers", {})
			)


func _refresh_detail_artwork(empty: bool) -> void:
	if detail_artwork == null:
		return
	if empty:
		detail_artwork.texture = preload("res://assets/ui/hall_insignia/briefing.png") if _active_tab() == DeployTabModelScript.TAB_OBJECTIVE else null
		return
	var row := _dictionary_from(current_model.get("selected_card_detail", {}))
	if row.get("id") == &"loadout_map":
		detail_artwork.texture = _loadout_map_texture()
	else:
		detail_artwork.texture = DeployPrepCardViewScript.card_artwork(row, _active_tab())


func _loadout_map_texture() -> Texture2D:
	var route: Dictionary = current_model.map_projection.selected_detail
	return map_split_view.call("_resolve_map_texture", StringName(route.get("map_config_id", &"")), route)


func _player_detail_state(state: StringName) -> String:
	var value := String(state).to_lower()
	if value in ["selected", "configured"]: return "已选择"
	if value == "owned": return "已拥有"
	if value in ["ready", "minimal_real", "valid"]: return "可用"
	if value.find("lock") >= 0: return "未解锁"
	if value.find("unaffordable") >= 0: return "金币不足"
	if value.find("over") >= 0: return "已超限"
	return ""


func _detail_actions_for_display(projected_actions: Array[Dictionary]) -> Array[Dictionary]:
	if not projected_actions.is_empty() and projected_actions[0].get("id") == &"opening_refresh":
		return projected_actions
	var result: Array[Dictionary] = []
	for action in projected_actions:
		if bool(action.get("enabled", false)) and not bool(action.get("destructive", false)):
			result.append(action)
			break
	for action in projected_actions:
		if bool(action.get("destructive", false)):
			result.append(action)
			break
	for action in projected_actions:
		if result.size() >= 2:
			break
		if not result.has(action):
			result.append(action)
	return result


func _refresh_detail_action_button(button: Button, index: int, control_id: StringName) -> void:
	if button == null:
		return
	if index >= detail_actions.size():
		button.visible = false
		button.disabled = true
		return
	var action := detail_actions[index]
	var action_id := StringName(action.get("id", action.get("action", &"")))
	var meta_blocked := not pending_meta_action.is_empty() and action_id in META_DETAIL_ACTION_IDS
	var enabled := bool(action.get("enabled", false)) and not meta_blocked
	button.visible = true
	button.disabled = not enabled
	button.text = "处理中…" if meta_blocked and _pending_matches_detail_action(action_id) else str(action.get("label", "查看"))
	button.tooltip_text = "正在等待基地确认" if meta_blocked else _detail_action_reason(action)
	if action_id == &"opening_skip" and not meta_blocked:
		button.text = "跳过"
		if enabled:
			button.tooltip_text = str(action.get("label", "跳过本次开局效果"))
	_apply_image_button_surface(button, &"danger" if bool(action.get("destructive", false)) else control_id, &"normal" if enabled else &"disabled")


func _detail_action_reason(action: Dictionary) -> String:
	if bool(action.get("enabled", false)):
		return "需要确认" if bool(action.get("requires_confirm", false)) else ""
	match StringName(action.get("reason_code", &"")):
		&"active_run_locked", &"missing_equipment_slot", &"occupied_equipment_slot":
			return DeployPrepModelScript.validity_reason_text(action.reason_code)
		&"already_selected": return "当前已采用"
		&"map_locked", &"claim_locked": return "尚未解锁"
		&"tutorial_required": return "完成教学并达到 Lv.1 后可领取"
		&"already_claimed": return "首次补给已领取，每份档案仅限一次"
		&"initial_supplies_unavailable": return "补给清单暂不可用，请稍后重试"
		&"insufficient_gold": return "金币不足"
		&"balance_unavailable": return "金币余额暂不可用"
		&"remove_from_attendance_first": return "请先移出出勤"
		&"configured_item_blocked": return "当前出勤项不可出售，请先移出出勤"
		&"unique_item": return "唯一物品不可出售"
		&"item_not_sellable": return "该物品不可出售"
		&"empty_batch": return "请先勾选至少一件可售物品"
		&"transaction_pending": return "上一项基地操作仍在确认"
		&"only_available_in_run": return "只能在探索中使用"
		&"equipment_overweight": return "共享负重不足"
		&"opening_refresh_unavailable": return "刷新次数已用完" if str(action.get("label", "")).contains("用完") else "刷新所需金币不足"
	return "当前不可操作"


func _pending_matches_detail_action(action_id: StringName) -> bool:
	var pending_action := StringName(pending_meta_action.get("action", &""))
	return (
		(action_id == &"purchase" and pending_action == &"purchase")
		or (action_id == &"sell" and pending_action == &"sell_collectible")
		or (action_id == &"confirm_batch_sell" and pending_action == &"sell_collectibles_batch")
		or (action_id == &"claim_initial_supplies" and pending_action == &"claim_initial_supplies")
	)


func _refresh_tab_buttons() -> void:
	var active := _active_tab()
	for raw_id in tab_buttons.keys():
		var tab_id := StringName(raw_id)
		var button := tab_buttons[tab_id] as Button
		if button == null:
			continue
		var selected := tab_id == active
		button.visible = not contract_entry
		button.set_pressed_no_signal(selected)
		_apply_image_button_surface(button, &"tab", &"selected" if selected else &"normal")


func _rebuild_filters() -> void:
	var previous_scroll := int(_state_for_tab(_active_tab()).get("filter_scroll", 0))
	if filter_scroll != null:
		_set_rect(filter_scroll, DeployPrepLayoutContractScript.FILTER_SCROLL)
	_clear_container(filter_row)
	filter_buttons.clear()
	filter_button_group = ButtonGroup.new()
	filter_button_group.allow_unpress = false
	var tab := _dictionary_from(current_model.get("active_tab_data", {}))
	var filters := _array_from(tab, "secondary_filters")
	var fitted_width := 0.0
	if not filters.is_empty() and filters.size() <= 5:
		fitted_width = floor((DeployPrepLayoutContractScript.FILTER_SCROLL.size.x - float((filters.size() - 1) * DeployPrepLayoutContractScript.FILTER_GAP)) / float(filters.size()))
	# These two-character filters fit at every supported scale. Keep the
	# full row visible and reserve the arrows for actual content overflow.
	for raw_filter in filters:
		var filter := _dictionary_from(raw_filter)
		var filter_id := StringName(filter.get("id", DeployTabModelScript.FILTER_ALL))
		var filter_label := String(filter.get("label", filter_id))
		var captured := filter_id
		var resolved_width := fitted_width if fitted_width > 0.0 else _long_filter_width(filter_label)
		var button := _add_container_image_button(filter_row, "DeployFilter_%s" % String(filter_id), Vector2(resolved_width, 34), filter_label, &"filter", func() -> void: _on_filter_pressed(captured), 14)
		if fitted_width > 0:
			button.set_meta("deploy_max_minimum_size", Vector2(fitted_width, DeployPrepLayoutContractScript.FILTER_SCROLL.size.y))
			_apply_scaled_control_minimum(button)
		button.draw.connect(func() -> void:
			if button.button_pressed:
				button.draw_rect(Rect2(6, button.size.y - 3, button.size.x - 12, 2), StationSkin.BRASS)
		)
		button.toggle_mode = true
		button.button_group = filter_button_group
		button.focus_entered.connect(func() -> void: _ensure_filter_visible(button))
		filter_buttons[filter_id] = button
	_refresh_filter_buttons()
	call_deferred("_restore_filter_scroll", previous_scroll)
	call_deferred("_update_filter_navigation")


func _refresh_filter_buttons() -> void:
	var selected_filter := StringName(current_model.get("selected_filter", DeployTabModelScript.FILTER_ALL))
	for raw_id in filter_buttons.keys():
		var filter_id := StringName(raw_id)
		var button := filter_buttons[filter_id] as Button
		if button == null:
			continue
		var selected := filter_id == selected_filter
		button.set_pressed_no_signal(selected)
		_apply_image_button_surface(button, &"filter", &"selected" if selected else &"normal")


func _rebuild_cards() -> void:
	var active := _active_tab()
	var selected_card := StringName(current_model.get("selected_card", &""))
	var target_scroll := _stored_scroll_for(active)
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var restore := NodePath()
	if focus != null and card_list.is_ancestor_of(focus):
		restore = card_list.get_path_to(focus)
	_clear_container(card_list)
	card_views.clear()
	for raw_card: Dictionary in current_model.get("selection_rows", []):
		var card := raw_card
		var card_id := StringName(card.get("id", &""))
		if card_id == &"loadout_map":
			card = card.duplicate()
			card["route_texture"] = _loadout_map_texture()
		var view := DeployPrepCardViewScript.new() as Control
		view.name = "DeployCard_%s" % String(card_id)
		card_list.add_child(view)
		view.call("setup", card, active, card_id == selected_card)
		view.call("set_ui_scale_factor", ui_scale_factor)
		view.connect("card_pressed", _on_card_pressed)
		view.connect("quantity_delta_requested", _on_card_quantity_delta_requested)
		card_views.append(view)
	if result_hint_panel != null and result_hint_label != null:
		contract_notice.visible = card_views.is_empty() and active in [&"warehouse", &"objective", &"claim"]
		if contract_notice.visible:
			var key := StringName("station_%s" % active)
			if not texture_cache.has(key):
				texture_cache[key] = RouteRelief.new().render_station(active)
			(contract_notice.get_node("Docket") as TextureRect).texture = texture_cache[key]
			var notice := contract_notice.get_node("DispatchNotice") as Label
			var hint := contract_notice.get_node("EmptyHint") as Label
			match active:
				&"warehouse":
					notice.text = "回收仓库"
					hint.text = "等待物资入库" if current_model.selected_filter == &"all" else "此分类暂无物品"
				&"objective":
					notice.text = "委托登记处"
					hint.text = "演练无需接取委托" if _config().get("map_config_id") == TutorialMapCatalog.MAP_ID else "暂无可接委托"
				&"claim":
					notice.text = "矿站补给处"
					hint.text = "此分类暂无物资"
			_apply_scaled_control_font(notice)
			_apply_scaled_control_font(hint)
		var show_hint := card_views.is_empty() and not contract_notice.visible
		result_hint_panel.visible = show_hint
		result_hint_label.visible = show_hint
		result_hint_label.text = str(_dictionary_from(current_model.get("active_tab_data", {})).get("empty_state", "暂无内容"))
	call_deferred("_restore_card_scroll", target_scroll)
	if not restore.is_empty():
		call_deferred("_restore_card_focus", restore)


func _restore_card_focus(path: NodePath) -> void:
	if not page_active or not card_scroll.is_visible_in_tree() or _modal_open():
		return
	var target := card_list.get_node_or_null(path) as Button if not path.is_empty() else null
	if target != null and target.is_visible_in_tree() and not target.disabled:
		target.grab_focus()
		return
	for view in card_views:
		if view.card_id == current_model.get("selected_card"):
			view.grab_card_focus()
			break


func _refresh_card_selection() -> void:
	var selected_card := StringName(current_model.get("selected_card", &""))
	for view in card_views:
		if view == null or not is_instance_valid(view):
			continue
		var selected := StringName(view.get("card_id")) == selected_card
		if view.selected != selected:
			view.call("apply_selected", selected)


func _refresh_summary() -> void:
	var summary := _dictionary_from(current_model.get("summary_projection", {}))
	var display_effects := _active_tab() == DeployTabModelScript.TAB_LOADOUT
	var blocks: Array = _summary_page_blocks(&"effect") if display_effects else _array_from(summary.get("ticket", []))
	if summary_scroll.get_meta("effects", false) != display_effects:
		summary_scroll.scroll_vertical = 0
		summary_scroll.set_meta("effects", display_effects)
	var blocker := _departure_blocker()
	var message := Art10UISkinKitScript.sanitize_player_copy(String(current_model.get("action_message", "")))
	if detail_feedback_label.visible or message.begins_with("已选择 "):
		message = ""
	if not blocker.is_empty():
		message = blocker
	var compact := not display_effects and message.is_empty() and blocks.size() >= 5
	var inset := 4.0 if compact or display_effects else 6.0
	_ensure_summary_row_count(blocks.size())
	for index in range(summary_row_labels.size()):
		var row_label := summary_row_labels[index]
		var full_text := String(blocks[index]) if index < blocks.size() else ""
		var show_row := not full_text.is_empty()
		row_label.text = full_text
		row_label.tooltip_text = full_text
		if index == 3:
			row_label.add_theme_color_override("font_color", Color("#ffcd92") if full_text.begins_with("共享负重") else StationSkin.INK)
		row_label.visible = show_row
		var row_panel := row_label.get_meta("deploy_summary_row_panel") as CanvasItem
		if row_panel != null:
			row_panel.visible = show_row
		# Reserve two native lines for the commission condition after four short rows.
		row_label.set_meta("deploy_ticket_goal", compact and index == blocks.size() - 1)
		_apply_scaled_control_font(row_label)
		var label_height := maxf(22.0, row_label.get_line_height() * row_label.get_line_count())
		var row_height := maxf(42.0, label_height + inset * 2.0)
		if not display_effects and blocks.size() == 4 and message.is_empty():
			row_height = maxf(row_height, 50)
		row_label.custom_minimum_size.y = label_height
		_set_rect(row_label, Rect2(8, floorf((row_height - label_height) * 0.5), 192, label_height))
		if row_panel is Control:
			(row_panel as Control).custom_minimum_size = Vector2(208, row_height)
	if summary_message_label.text != message:
		summary_scroll.scroll_vertical = 0
	summary_message_label.text = message
	summary_message_label.tooltip_text = message
	summary_message_label.visible = not message.is_empty()
	summary_message_label.add_theme_color_override("font_color", Color("#b6efde") if blocker.is_empty() else Color("#ffcd92"))
	var panel := get_node("SideStatusRoot/DeploySummaryMessagePanel") as Panel
	panel.visible = not message.is_empty()
	if panel.visible:
		_apply_scaled_control_font(summary_message_label)
		var bounds := DeployPrepLayoutContractScript.SUMMARY_MESSAGE
		var extra := maxf(0, summary_message_label.get_line_count() * summary_message_label.get_line_height() - bounds.size.y)
		_set_rect(summary_message_label, bounds.grow_side(SIDE_TOP, extra))
		_set_rect(panel, DeployPrepLayoutContractScript.SUMMARY_MESSAGE_PANEL.grow_side(SIDE_TOP, extra))
		summary_scroll.size.y = maxf(48, panel.position.y - summary_scroll.position.y - 5)
	else:
		summary_scroll.size.y = DeployPrepLayoutContractScript.SUMMARY_BODY.size.y
	_align_summary_first_page(blocks.size())


func _align_summary_first_page(count: int) -> void:
	# Fit the first viewport to whole pixel-font lines. Share any fractional
	# line among the completed rows without cropping the scrollable content.
	var remaining := int(summary_scroll.size.y)
	var gap := summary_scroll_content.get_theme_constant("separation")
	for index in count:
		var label := summary_row_labels[index]
		var visible_height := remaining - int(label.position.y)
		if visible_height <= 0:
			break
		if visible_height < label.size.y:
			var spare := visible_height % label.get_line_height()
			for i in index:
				var prior := summary_row_labels[i]
				var extra := ceili(float(spare) / (index - i))
				prior.get_parent().custom_minimum_size.y += extra
				prior.position.y += floorf(extra * 0.5)
				spare -= extra
			break
		remaining -= int(label.get_parent().custom_minimum_size.y) + gap


func _departure_blocker() -> String:
	if contract_entry or _has_active_run():
		return ""
	if not pending_meta_action.is_empty():
		return "正在保存整备，请稍候"
	if warehouse_batch_active:
		return "请先完成或取消售卖"
	var validity := _dictionary_from(_config().get("config_validity_preview", {}))
	if not bool(validity.get("can_start", false)):
		return DeployPrepModelScript.validity_reason_text(StringName(validity.get("reason_code", &"")))
	return ""


func _needs_opening_choice() -> bool:
	if contract_entry or _has_active_run() or warehouse_batch_active or not pending_meta_action.is_empty():
		return false
	var validity := _dictionary_from(_config().get("config_validity_preview", {}))
	return validity.get("reason_code") == &"opening_selection_required"


func _refresh_actions() -> void:
	var active_run := _has_active_run()
	if primary_action_button != null:
		var config := _config()
		var tutorial := str(config.get("map_config_id", "")) == TutorialMapCatalog.MAP_ID
		var destination := "%s 演练" % current_model.map_projection.selected_detail.scale_label if tutorial else str(config.get("map_display_name", ""))
		var blocker := _departure_blocker()
		var action := "暂不可出发" if not blocker.is_empty() else "确认出发"
		if _needs_opening_choice():
			action = "查看开局准备" if _active_tab() == DeployTabModelScript.TAB_LOADOUT else "前往携带清单"
		primary_action_button.text = "前往整备" if contract_entry else ("继续探索" if active_run else action)
		destination_label.text = destination if not destination.is_empty() else "尚未选择地图"
		primary_action_button.tooltip_text = blocker if not blocker.is_empty() else "%s · %s" % [primary_action_button.text, destination_label.text]
		_apply_scaled_control_font(primary_action_button)
		_apply_scaled_control_font(destination_label)
		primary_action_button.disabled = warehouse_batch_active or not pending_meta_action.is_empty()
		_apply_image_button_surface(primary_action_button, &"action", &"normal")
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var box := primary_action_button.get_theme_stylebox(state)
			box.content_margin_left = 42
			box.content_margin_right = 10
			box.content_margin_bottom = 30
			if not blocker.is_empty() and box is StyleBoxTexture:
				(box as StyleBoxTexture).modulate_color = Color("#ffe6cf")
		destination_label.add_theme_color_override("font_color", Desk.LIGHT if primary_action_button.disabled else Desk.INK)
	if cancel_action_button != null:
		cancel_action_button.visible = active_run and not contract_entry
		cancel_action_button.disabled = false
		_apply_image_button_surface(cancel_action_button, &"danger", &"normal")


func _refresh_modal_state() -> void:
	if modal_layer == null:
		return
	var should_show := bool(current_model.get("abandon_confirm_visible", false)) and _has_active_run()
	if should_show and not modal_layer.visible:
		modal_body.text = str(_action("abandon").get("confirm_copy", DeployPrepModelScript.ABANDON_COPY))
		_apply_scaled_control_font(modal_body)
		_show_cancel_modal_visual()
	elif not should_show and modal_layer.visible:
		_hide_cancel_modal_visual()


func _on_filter_pressed(filter_id: StringName) -> void:
	if _modal_open():
		return
	_save_active_view_state()
	current_model = DeployPrepModelScript.model_with_filter(current_model, filter_id)
	var state := _state_for_tab(_active_tab())
	state["filter"] = filter_id
	state["card"] = StringName(current_model.get("selected_card", &""))
	state["scroll"] = 0
	view_state_by_tab[String(_active_tab())] = state
	# Keep the filter row alive while its pressed/focus event is being dispatched.
	# Rebuilding the clicked button here can leave the replacement in a blank or
	# visually unpressed state after the old button receives button-up.
	_refresh_filter_buttons()
	_rebuild_cards()
	_refresh_all(false)
	if not reduced_motion and card_scroll != null:
		Art10UISkinKitScript.play_panel_open(card_scroll)
	call_deferred("_focus_active_filter")


func _on_card_pressed(card_id: StringName) -> void:
	if _modal_open() or _active_tab() == DeployTabModelScript.TAB_MAP or not _visible_cards_contain(card_id):
		return
	var scroll_value := card_scroll.scroll_vertical if card_scroll != null else 0
	if warehouse_batch_active and _active_tab() == DeployTabModelScript.TAB_WAREHOUSE:
		# The badge represents the whole stack. A checked row always removes
		# one of its checked instances, even when the first one is unchecked.
		var row := _row_for_card_id(card_id)
		var target := str(row.get("instance_id", ""))
		for id in _array_from(row.get("instance_ids", [])):
			if warehouse_batch_selected_ids.has(str(id)):
				target = str(id)
				break
		_toggle_warehouse_batch_item(target)
		if card_scroll != null:
			card_scroll.scroll_vertical = scroll_value
		return
	current_model = DeployPrepModelScript.model_with_card(current_model, card_id)
	var state := _state_for_tab(_active_tab())
	state["card"] = card_id
	state["scroll"] = scroll_value
	view_state_by_tab[String(_active_tab())] = state
	_refresh_card_selection()
	_refresh_detail_projection()
	_refresh_workspace_visibility(false)
	_wire_focus_neighbors()
	if summary_message_label.visible:
		_refresh_summary()
	for view in card_views:
		if view != null and is_instance_valid(view) and StringName(view.get("card_id")) == card_id:
			if not reduced_motion:
				Art10UISkinKitScript.play_feedback_pulse(view, &"success", 0.22)
			break
	if card_scroll != null:
		card_scroll.scroll_vertical = scroll_value


func _on_card_quantity_delta_requested(card_id: StringName, delta: int) -> void:
	if delta == 0 or not pending_meta_action.is_empty() or _modal_open() or _has_active_run():
		return
	var row := _row_for_card_id(card_id)
	if row.is_empty():
		return
	if warehouse_batch_active and _active_tab() == DeployTabModelScript.TAB_WAREHOUSE:
		_adjust_warehouse_batch_stack(row, delta)
		return
	if not bool(row.get("quantity_enabled", false)) or not bool(row.get("quantity_capable", false)):
		return
	var result := {}
	match _active_tab():
		DeployTabModelScript.TAB_WAREHOUSE:
			if StringName(row.get("quantity_mode", &"")) != &"carry":
				return
			result = DeployConfigScript.adjust_warehouse_stack_quantity(
				_config(),
				_array_from(row.get("instance_ids", [row.get("instance_id", "")])),
				delta
			)
		DeployTabModelScript.TAB_CLAIM:
			if StringName(row.get("quantity_mode", &"")) == &"purchase":
				result = DeployConfigScript.adjust_purchase_quantity(
					_config(),
					str(row.get("item_id", "")),
					delta
				)
	if result.is_empty():
		return
	_save_active_view_state()
	var focus := get_viewport().gui_get_focus_owner() as Button if is_inside_tree() else null
	if result.get("changed", false):
		# A stepper changes one draft stack, never the owned inventory or order.
		# Keep the controls alive so repeated key presses stay on that instance.
		current_model = DeployPrepModelScript.model_with_config(current_model, result.config, card_id, str(result.get("message", "")))
		for view in card_views:
			if view.card_id == card_id:
				view.update_quantity_row(current_model.selected_card_detail)
				break
	else:
		current_model = DeployPrepModelScript.model_with_card(current_model, card_id)
		current_model["action_message"] = str(result.get("message", ""))
	_refresh_all(false)
	if focus != null and focus.disabled and card_list.is_ancestor_of(focus):
		call_deferred("_restore_card_focus", NodePath())


func _adjust_warehouse_batch_stack(row: Dictionary, delta: int) -> void:
	var instance_ids := _normalized_string_ids(
		row.get("instance_ids", [row.get("instance_id", "")])
	)
	var target_id := ""
	if delta > 0:
		for instance_id in instance_ids:
			if (
				bool(row.get("batch_sell_eligible", false))
				and not warehouse_batch_selected_ids.has(instance_id)
			):
				target_id = instance_id
				break
	else:
		for index in range(instance_ids.size() - 1, -1, -1):
			if warehouse_batch_selected_ids.has(instance_ids[index]):
				target_id = instance_ids[index]
				break
	if target_id.is_empty():
		warehouse_batch_feedback = "数量已达到当前可售边界。"
		_refresh_all(false)
		return
	_toggle_warehouse_batch_item(target_id)


func _enter_warehouse_batch_sell() -> void:
	if _modal_open() or _active_tab() != DeployTabModelScript.TAB_WAREHOUSE:
		return
	if _has_active_run():
		warehouse_batch_feedback = "探索进行中，仓库交易暂不可用。"
		current_model = DeployPrepModelScript.model_with_action_message(current_model, warehouse_batch_feedback)
		_refresh_all(false)
		return
	if not pending_meta_action.is_empty():
		warehouse_batch_feedback = "上一项基地操作仍在确认，请稍候。"
		current_model = DeployPrepModelScript.model_with_action_message(current_model, warehouse_batch_feedback)
		_refresh_all(false)
		return
	warehouse_batch_active = true
	warehouse_batch_selected_ids.clear()
	warehouse_batch_feedback = ""
	current_model = DeployPrepModelScript.model_with_card(current_model, current_model.selected_card)
	if current_model.selected_filter not in [DeployTabModelScript.FILTER_ALL, DeployTabModelScript.FILTER_WAREHOUSE_COLLECTIBLE]:
		_on_filter_pressed(DeployTabModelScript.FILTER_WAREHOUSE_COLLECTIBLE)
	else:
		_refresh_all(false)
		for view in card_views:
			if view.batch_eligible:
				card_scroll.scroll_vertical = int(view.position.y)
				break


func _select_all_warehouse_batch_sellable() -> void:
	if _modal_open() or not warehouse_batch_active or not pending_meta_action.is_empty():
		return
	warehouse_batch_selected_ids.clear()
	for raw_instance_id in _array_from(_warehouse_batch_projection(), "eligible_instance_ids"):
		warehouse_batch_selected_ids.append(str(raw_instance_id))
	warehouse_batch_feedback = (
		"已选择全部 %d 件可售物品。" % warehouse_batch_selected_ids.size()
		if not warehouse_batch_selected_ids.is_empty()
		else "当前没有可售且未出勤的物品。"
	)
	_refresh_all(false)


func _clear_warehouse_batch_selection() -> void:
	if _modal_open() or not warehouse_batch_active or not pending_meta_action.is_empty():
		return
	warehouse_batch_selected_ids.clear()
	warehouse_batch_feedback = "已清除全部勾选。"
	_refresh_all(false)


func _toggle_warehouse_batch_item(instance_id: String) -> void:
	if not warehouse_batch_active or not pending_meta_action.is_empty():
		return
	var row := _warehouse_row_for_instance(instance_id)
	if row.is_empty():
		warehouse_batch_feedback = "该物品已不在仓库中。"
	elif not bool(row.get("batch_sell_eligible", false)):
		warehouse_batch_feedback = str(row.get("batch_sell_reason", "该物品不可出售。"))
	elif warehouse_batch_selected_ids.has(instance_id):
		warehouse_batch_selected_ids.erase(instance_id)
		warehouse_batch_feedback = "已取消勾选 %s。" % str(row.get("title", "物品"))
	else:
		warehouse_batch_selected_ids.append(instance_id)
		warehouse_batch_selected_ids.sort()
		warehouse_batch_feedback = "已勾选 %s。" % str(row.get("title", "物品"))
	_refresh_all(false)


func _request_warehouse_batch_confirmation() -> void:
	_sanitize_warehouse_batch_selection()
	var projection := _warehouse_batch_projection()
	if int(projection.get("selected_count", 0)) <= 0:
		warehouse_batch_feedback = "请先勾选至少一件可售物品。"
		_refresh_all(false)
		return
	if not pending_meta_action.is_empty():
		warehouse_batch_feedback = "上一项基地操作仍在确认，请稍候。"
		_refresh_all(false)
		return
	if warehouse_batch_modal_body != null:
		warehouse_batch_modal_body.text = "共出售 %d 件，获得 %d 金币。\n确认后无法撤销。" % [
			int(projection.get("selected_count", 0)),
			int(projection.get("total_value", 0)),
		]
		_apply_scaled_control_font(warehouse_batch_modal_body)
	_show_warehouse_batch_confirmation()


func _cancel_warehouse_batch_sell(refresh: bool = true) -> void:
	_hide_warehouse_batch_confirmation()
	warehouse_batch_active = false
	warehouse_batch_selected_ids.clear()
	warehouse_batch_feedback = ""
	if refresh and not current_model.is_empty():
		current_model = DeployPrepModelScript.model_with_action_message(current_model, "已取消批量售卖，仓库未发生变化。")
		_refresh_all(false)


func _on_map_scale_requested(_scale_id: StringName) -> void:
	# Scale selection is a view-only preview inside the single Deploy page.
	pass


func _on_map_requested(map_id: StringName) -> void:
	if _modal_open() or _active_tab() != DeployTabModelScript.TAB_MAP:
		return
	var result := DeployConfigScript.select_map(_config(), String(map_id))
	current_model = DeployPrepModelScript.model_with_config(
		current_model,
		_dictionary_from(result.get("config", _config())),
		StringName("m7_map_%s" % String(map_id)),
		str(result.get("message", ""))
	)
	_refresh_all(false)
	if not bool(result.get("changed", false)) and not reduced_motion:
		Art10UISkinKitScript.play_feedback_pulse(primary_action_button, &"warning", 0.45)


func _guard_transaction_double_click(event: InputEvent, index: int) -> void:
	# A synchronous receipt can replace "view" with a paid refresh at the same point.
	if event is InputEventMouseButton and event.pressed and event.double_click:
		if index < detail_actions.size() and detail_actions[index].id in META_DETAIL_ACTION_IDS:
			accept_event()


func _on_detail_action_pressed(index: int) -> void:
	if _modal_open() or index < 0 or index >= detail_actions.size():
		return
	var action := detail_actions[index]
	if not bool(action.get("enabled", false)):
		return
	var action_id := StringName(action.get("id", action.get("action", &"")))
	if not pending_meta_action.is_empty() and action_id in META_DETAIL_ACTION_IDS:
		current_model = DeployPrepModelScript.model_with_action_message(current_model, "上一项基地操作仍在确认，请稍候。")
		_refresh_all(false)
		return
	var payload := _dictionary_from(action.get("payload", {}))
	match action_id:
		&"opening_prepare", &"opening_refresh", &"opening_choose", &"opening_skip":
			payload["action"] = action_id
			_submit_meta_action(payload)
		&"select_map":
			_on_map_requested(StringName(payload.get("map_config_id", &"")))
		&"open_map":
			show_tab(DeployTabModelScript.TAB_MAP)
		&"open_objective":
			_set_workspace_tab(DeployTabModelScript.TAB_OBJECTIVE)
		&"remove_from_loadout":
			var instance_id := String(payload.get("instance_id", ""))
			_submit_explicit_card_action(DeployTabModelScript.TAB_WAREHOUSE, StringName("m3r_%s" % instance_id), StringName(current_model.get("selected_card", &"")))
		&"confirm_batch_sell":
			_request_warehouse_batch_confirmation()
		&"cancel_batch_sell":
			_cancel_warehouse_batch_sell()
		&"toggle_attendance", &"toggle_carry":
			# A stack can still contain B after A was removed on the manifest.
			# Match the stepper's exact add/remove semantics, never toggle A blindly.
			var row := _dictionary_from(current_model.get("selected_card_detail", {}))
			_on_card_quantity_delta_requested(StringName(row.get("id", &"")), -1 if int(row.get("deployed_count", 0)) > 0 else 1)
		&"sell", &"toggle_claim", &"claim_initial_supplies", &"purchase", &"select_objective":
			_submit_explicit_card_action(_active_tab(), StringName(current_model.get("selected_card", &"")), StringName(current_model.get("selected_card", &"")))


func _submit_explicit_card_action(domain_tab: StringName, domain_card_id: StringName, selected_card_id: StringName) -> void:
	_save_active_view_state()
	var result := DeployConfigScript.apply_card_action(_config(), domain_tab, domain_card_id)
	var meta_action := _dictionary_from(result.get("meta_action", {}))
	if not meta_action.is_empty():
		_submit_meta_action(meta_action)
		return
	current_model = DeployPrepModelScript.model_with_config(
		current_model,
		_dictionary_from(result.get("config", _config())),
		selected_card_id,
		str(result.get("message", ""))
	)
	_refresh_all(bool(result.get("changed", false)))


func _submit_meta_action(action: Dictionary) -> void:
	if str(action.get("action", "")).begins_with("opening_") and opening_input_locked:
		return
	if not pending_meta_action.is_empty():
		current_model = DeployPrepModelScript.model_with_action_message(current_model, "上一项基地操作仍在确认，请稍候。")
		_refresh_all(false)
		return
	var meta_action := action.duplicate(true)
	meta_action["selected_equipment_ids"] = _array_from(_config().get("selected_equipment_ids", []))
	meta_action["selected_consumable_ids"] = _array_from(_config().get("selected_consumable_ids", []))
	meta_request_sequence += 1
	meta_action["request_id"] = MetaActionRequestIdScript.generate(&"deploy")
	meta_action["source_page"] = &"deploy_prep"
	if str(meta_action.get("action", "")).begins_with("opening_"):
		# Main may deliver the receipt synchronously and replace this same button's action.
		opening_input_locked = true
		call_deferred("_release_opening_input_lock")
		if not opening_retry_request.is_empty() and _opening_request_key(meta_action) == _opening_request_key(opening_retry_request):
			meta_action["request_id"] = opening_retry_request.request_id
		else:
			opening_retry_request.clear()
		opening_submitted_request = meta_action.duplicate(true)
	pending_meta_action = {
		"request_id": str(meta_action.get("request_id", "")),
		"source_page": &"deploy_prep",
		"action": StringName(meta_action.get("action", &"")),
		"target_id": _meta_action_target_id(meta_action),
	}
	current_model = DeployPrepModelScript.model_with_action_message(current_model, _meta_pending_player_message(meta_action))
	_refresh_all(false)
	meta_action_requested.emit(meta_action)


func _release_opening_input_lock() -> void:
	opening_input_locked = false


func _opening_request_key(action: Dictionary) -> Array:
	return [str(action.get("action", "")), str(action.get("offer_id", "")), str(action.get("effect_id", ""))]


func _meta_action_target_id(action: Dictionary) -> String:
	match StringName(action.get("action", &"")):
		&"opening_prepare", &"opening_refresh", &"opening_choose", &"opening_skip": return "opening_offer"
		&"claim_initial_supplies": return "initial_supplies"
		&"purchase": return str(action.get("item_id", ""))
		&"sell_collectible": return str(action.get("instance_id", ""))
		&"sell_collectibles_batch":
			return "batch:%s" % ",".join(_normalized_string_ids(action.get("instance_ids", [])))
	return ""


func _meta_pending_player_message(action: Dictionary) -> String:
	if str(action.get("action", "")).begins_with("opening_"):
		return "正在保存开局准备…"
	match StringName(action.get("action", &"")):
		&"claim_initial_supplies": return "正在确认首次补给…"
		&"purchase": return "正在确认购买…"
		&"sell_collectibles_batch": return "正在提交整批售卖…"
	return "正在确认出售…"


func _meta_result_player_message(envelope: Dictionary) -> String:
	var result := _dictionary_from(envelope.get("result", {}))
	var status := StringName(envelope.get("status", result.get("status", &"unknown")))
	if str(envelope.get("action", "")).begins_with("opening_"):
		if bool(envelope.get("ok", false)):
			if status == &"duplicate_ignored":
				return "已处理，未重复扣费。"
			match StringName(envelope.get("action", &"")):
				&"opening_prepare": return "可选择一项，或跳过。"
				&"opening_refresh":
					var cost := int(_dictionary_from(result.get("expense", {})).get("amount", 0))
					return "已刷新，花费 %d 金币。" % cost if cost > 0 else "候选已刷新。"
				&"opening_skip": return "本次已跳过开局效果。"
			return "本次开局效果已选定。"
		if status == &"save_failed":
			return "保存失败，本次开局准备未改变，请重试。"
		return "开局操作未完成，请重新查看当前候选与金币。"
	if StringName(envelope.get("action", &"")) == &"claim_initial_supplies":
		if status in [&"already_claimed", &"duplicate_ignored"]:
			return "这份补给已领过。"
		if bool(envelope.get("ok", result.get("ok", false))):
			return "补给已入库。"
		if status == &"save_failed":
			return "保存失败，首次补给尚未领取，请重试。"
		if status == &"tutorial_required":
			return "完成教学并达到 Lv.1 后可领取首次补给。"
		if status == &"active_run_locked":
			return "探索进行中，暂不可领取首次补给。"
	if bool(envelope.get("ok", result.get("ok", false))):
		match status:
			&"purchased", &"batch_purchased":
				if result.has("total_price") and result.has("created_count"):
					return "购买成功，%d 件共 %d 金币。" % [int(result.created_count), int(result.total_price)]
				return "购买成功，物品已进入仓库。"
			&"sold": return "出售成功，获得 %d 金币。" % int(result.get("gold_gained", 0))
			&"batch_sold": return "已售出 %d 件，获得 %d 金币。" % [int(result.get("sold_count", 0)), int(result.get("gold_gained", 0))]
			&"duplicate_ignored": return "该操作已完成，无需重复提交。"
		return "基地操作已完成。"
	match status:
		&"insufficient_gold": return "金币不足，购买未发生。"
		&"locked": return "该物品尚未解锁，购买未发生。"
		&"write_blocked": return "当前存档不可写，余额与库存未改变。"
		&"save_failed": return "保存失败，余额与库存已恢复。"
		&"configured_item_blocked": return "该物品正在出勤配置中，请先移出后再出售。"
		&"instance_not_found": return "该物品已不存在，未发生出售。"
		&"item_not_sellable": return "该物品不可出售。"
		&"empty_batch": return "没有选择可售物品，仓库未发生变化。"
		&"batch_validation_failed": return _batch_validation_player_message(result)
		&"request_id_conflict": return "操作校验冲突，未发生交易。"
		&"unknown_shop_item", &"item_definition_missing": return "该商品暂不可购买。"
		&"meta_progress_adapter_missing": return "基地档案暂不可用，未发生交易。"
	return "基地操作未完成，请稍后重试。"


func _batch_validation_player_message(result: Dictionary) -> String:
	var failures := _array_from(result.get("item_failures", []))
	if failures.is_empty():
		return "批量售卖校验未通过，整批物品均未出售。"
	var first := _dictionary_from(failures[0])
	match StringName(first.get("reason_code", &"")):
		&"configured_item_blocked":
			return "所选物品中包含当前出勤项；请先移出出勤。整批均未出售。"
		&"instance_not_found":
			return "所选物品已发生变化；请重新勾选。整批均未出售。"
		&"item_not_sellable", &"duplicate_instance_record":
			return "所选物品中包含不可售项目；请重新勾选。整批均未出售。"
	return "批量售卖校验未通过，整批物品均未出售。"


func _on_primary_action_pressed() -> void:
	if _modal_open() or not page_active:
		return
	if contract_entry:
		show_tab(DeployTabModelScript.TAB_MAP)
		call_deferred("_grab_initial_focus")
		return
	if _needs_opening_choice():
		_set_workspace_tab(DeployTabModelScript.TAB_LOADOUT)
		_on_card_pressed(&"opening_offer")
		_restore_card_focus(NodePath())
		return
	request_primary_action()


func request_primary_action() -> void:
	if _modal_open() or contract_entry or warehouse_batch_active or not pending_meta_action.is_empty():
		return
	if launch_frame == Engine.get_process_frames():
		return
	if _has_active_run():
		launch_frame = Engine.get_process_frames()
		var continue_payload := {"target_route": &"run", "route_mode": &"continue_run", "entry_id": &"m6_continue_active_run", "uses_existing_route": true, "continue_active_run": true}
		deploy_start_intent_requested.emit(NavigationIntentScript.make_run(&"deploy_prep", continue_payload))
		return
	var config := _config()
	var blocker := _departure_blocker()
	if not blocker.is_empty():
		current_model = DeployPrepModelScript.model_with_action_message(current_model, blocker)
		_refresh_summary()
		if not reduced_motion:
			Art10UISkinKitScript.play_feedback_pulse(primary_action_button, &"warning", 0.7)
		return
	launch_frame = Engine.get_process_frames()
	current_model["run_start_config"] = DeployConfigScript.build_run_start_config(config)
	current_model["preview_lines"] = DeployConfigScript.build_preview_lines(config)
	current_model["action_message"] = "正在出发…"
	_refresh_summary()
	var start_action := _action("start")
	var run_payload := _dictionary_from(start_action.get("run_intent", {}))
	run_payload["source_page"] = &"deploy_prep"
	run_payload["preview_only"] = false
	run_payload = RunStartRouteAdapterScript.payload_from_deploy_preview(current_model.get("run_start_config", {}), run_payload)
	deploy_start_intent_requested.emit(NavigationIntentScript.make_run(&"deploy_prep", run_payload))


func _show_cancel_modal() -> void:
	if not _has_active_run():
		return
	current_model = DeployPrepModelScript.model_with_action_message(current_model, "放弃探索需要再次确认。", true)
	_refresh_modal_state()
	_refresh_summary()


func _hide_cancel_modal() -> void:
	current_model = DeployPrepModelScript.model_with_action_message(current_model, "本局已保留，可继续探索。", false)
	_refresh_modal_state()
	_refresh_summary()


func _confirm_cancel_active_run() -> void:
	if modal_focus_stack.top_modal_id() != &"deploy_abandon":
		return
	if not _has_active_run():
		_hide_cancel_modal()
		return
	current_model = DeployPrepModelScript.model_with_action_message(current_model, "正在放弃当前探索并进入结算。", false)
	_hide_cancel_modal_visual()
	var payload := {"target_route": &"run", "route_mode": &"abandon_run", "entry_id": &"m6_abandon_active_run", "uses_existing_route": true, "abandon_active_run": true, "reason": "player_deploy_abandon", "confirmed": true}
	deploy_start_intent_requested.emit(NavigationIntentScript.make_run(&"deploy_prep", payload))


func _show_cancel_modal_visual() -> void:
	if modal_layer == null:
		return
	if modal_focus_stack.contains(&"deploy_abandon"):
		return
	if not modal_focus_stack.push(&"deploy_abandon", modal_layer, modal_cancel_button, _on_cancel_modal_requested):
		return
	if reduced_motion:
		modal_layer.modulate = Color.WHITE
	else:
		Art10UISkinKitScript.play_panel_open(modal_layer)


func _hide_cancel_modal_visual() -> void:
	if modal_layer == null:
		return
	if not modal_focus_stack.pop(&"deploy_abandon"):
		modal_layer.visible = false


func _on_cancel_modal_requested(_reason: StringName) -> void:
	_hide_cancel_modal()


func _show_warehouse_batch_confirmation() -> void:
	if warehouse_batch_modal_layer == null or warehouse_batch_modal_cancel_button == null:
		return
	if modal_focus_stack.contains(&"warehouse_batch_sell"):
		return
	if not modal_focus_stack.push(
		&"warehouse_batch_sell",
		warehouse_batch_modal_layer,
		warehouse_batch_modal_cancel_button,
		_on_warehouse_batch_modal_requested
	):
		return
	warehouse_batch_modal_layer.visible = true
	if reduced_motion:
		warehouse_batch_modal_layer.modulate = Color.WHITE
	else:
		Art10UISkinKitScript.play_panel_open(warehouse_batch_modal_layer)


func _hide_warehouse_batch_confirmation() -> void:
	if warehouse_batch_modal_layer == null:
		return
	if modal_focus_stack.contains(&"warehouse_batch_sell"):
		modal_focus_stack.pop(&"warehouse_batch_sell")
	else:
		warehouse_batch_modal_layer.visible = false


func _on_warehouse_batch_modal_requested(_reason: StringName) -> void:
	_hide_warehouse_batch_confirmation()


func _confirm_warehouse_batch_sell() -> void:
	if modal_focus_stack.top_modal_id() != &"warehouse_batch_sell":
		return
	if not warehouse_batch_active or warehouse_batch_selected_ids.is_empty() or not pending_meta_action.is_empty():
		_hide_warehouse_batch_confirmation()
		return
	var instance_ids := warehouse_batch_selected_ids.duplicate()
	_hide_warehouse_batch_confirmation()
	_submit_meta_action({
		"action": &"sell_collectibles_batch",
		"instance_ids": instance_ids,
	})


func _request_back_to_main() -> void:
	if _modal_open():
		return
	navigation_intent_requested.emit(NavigationIntentScript.make(
		NavigationIntentScript.TARGET_MAIN_MENU,
		&"deploy_prep",
		{"source_page": &"deploy_prep"}
	))


func _process(delta: float) -> void:
	if not page_active or not is_visible_in_tree():
		return
	if reduced_motion:
		_freeze_motion()
		return
	scene_elapsed += delta
	if loading_platform != null:
		loading_platform.pose(minf(0.05, delta))
	else:
		_apply_lobby_frame(scene_elapsed)
	_update_ambient_animations(delta)


func _apply_lobby_frame(elapsed: float) -> void:
	if character_texture == null or character_frames.is_empty():
		return
	var frame := character_frames[StationCharacterFrames.lobby_frame_index(elapsed)]
	if character_texture.texture != frame:
		character_texture.texture = frame


func _register_art21_loop(parent: Control, node_name: String, rect: Rect2, prefix: String, sequence: Array, frame_seconds: float, tint: Color, base_alpha: float) -> void:
	var frames: Array[Texture2D] = []
	for index in range(4):
		var texture := Art21MainMenuAssetContractScript.texture(StringName("%s.%02d" % [prefix, index]))
		if texture != null:
			frames.append(texture)
	if frames.size() != 4:
		return
	var node := _add_texture_from_texture(parent, node_name, rect, frames[0], 1, true)
	if node == null:
		return
	node.modulate = Color(tint.r, tint.g, tint.b, base_alpha)
	node.pivot_offset = rect.size * 0.5
	ambient_animations.append({
		"node": node,
		"frames": frames,
		"sequence": sequence.duplicate(),
		"frame_seconds": frame_seconds,
		"elapsed": 0.0,
		"cursor": 0,
		"tint": tint,
		"base_alpha": base_alpha,
		"phase": float(ambient_animations.size()) * 0.83,
	})


func _update_ambient_animations(delta: float) -> void:
	for index in range(ambient_animations.size()):
		var group := ambient_animations[index]
		var node := group.get("node") as TextureRect
		var frames := group.get("frames", []) as Array
		var sequence := group.get("sequence", []) as Array
		if node == null or frames.is_empty() or sequence.is_empty():
			continue
		var elapsed := float(group.get("elapsed", 0.0)) + delta
		var frame_seconds := maxf(0.08, float(group.get("frame_seconds", 0.3)))
		if elapsed >= frame_seconds:
			elapsed = fmod(elapsed, frame_seconds)
			var cursor := (int(group.get("cursor", 0)) + 1) % sequence.size()
			group["cursor"] = cursor
			node.texture = frames[int(sequence[cursor]) % frames.size()]
		group["elapsed"] = elapsed
		var tint := group.get("tint", Color.WHITE) as Color
		var base_alpha := float(group.get("base_alpha", 0.4))
		var phase := float(group.get("phase", 0.0))
		var pulse := 0.92 + sin(scene_elapsed * 2.4 + phase) * 0.08
		node.modulate = Color(tint.r, tint.g, tint.b, base_alpha * pulse)
		ambient_animations[index] = group


func _add_ambient_particles(parent: Control, node_name: String, center: Vector2, extents: Vector2, amount: int, color: Color, velocity: Vector2, lifetime: float) -> void:
	var particles := CPUParticles2D.new()
	particles.name = node_name
	particles.position = center
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.randomness = 0.72
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = extents
	particles.direction = velocity.normalized()
	particles.spread = 38.0
	particles.gravity = Vector2(0, -1.5)
	particles.initial_velocity_min = velocity.length() * 0.45
	particles.initial_velocity_max = velocity.length()
	particles.scale_amount_min = 0.55
	particles.scale_amount_max = 1.25
	particles.color = color
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	particles.texture = ImageTexture.create_from_image(image)
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.emitting = not reduced_motion
	particles.z_index = 1
	parent.add_child(particles)
	ambient_particles.append(particles)


func _update_summary_sway() -> void:
	var offset := Vector2(round(sin(scene_elapsed * 0.72) * 1.2), round(sin(scene_elapsed * 0.51 + 0.8) * 0.7))
	var summary_root := _root(&"SideStatusRoot")
	if summary_root != null:
		summary_root.position = offset
	var decoration_root := _root(&"DecorationRoot")
	for node_name in summary_chain_bases.keys():
		var chain := decoration_root.get_node_or_null(String(node_name)) as TextureRect
		if chain != null:
			chain.position = (summary_chain_bases[node_name] as Vector2) + offset


func _freeze_motion() -> void:
	_apply_lobby_frame(0.0)
	for group in ambient_animations:
		var node := group.get("node") as TextureRect
		var frames := group.get("frames", []) as Array
		if node != null and not frames.is_empty():
			node.texture = frames[0]
	for particles in ambient_particles:
		if particles != null:
			particles.emitting = false
	var summary_root := _root(&"SideStatusRoot")
	if summary_root != null:
		summary_root.position = Vector2.ZERO
	var decoration_root := _root(&"DecorationRoot")
	if decoration_root != null:
		for node_name in summary_chain_bases.keys():
			var chain := decoration_root.get_node_or_null(String(node_name)) as TextureRect
			if chain != null:
				chain.position = summary_chain_bases[node_name] as Vector2


func handle_cancel_event(event: InputEvent) -> bool:
	if event == null or event.is_echo() or not page_active or not is_visible_in_tree():
		return false
	if modal_focus_stack.handle_cancel_event(event):
		return true
	if not (event.is_action_pressed("cancel") or event.is_action_pressed("ui_cancel")):
		return false
	if warehouse_batch_active:
		if pending_meta_action.is_empty():
			_cancel_warehouse_batch_sell()
		return true
	_request_back_to_main()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if handle_cancel_event(event):
		get_viewport().set_input_as_handled()


func _summary_page_blocks(page_id: StringName) -> Array[String]:
	var summary := _dictionary_from(current_model.get("summary_projection", {}))
	var pages := _dictionary_from(summary.get("pages", {}))
	var lines := _array_from(pages, String(page_id))
	var result: Array[String] = []
	for index in range(lines.size()):
		var line := Art10UISkinKitScript.sanitize_player_copy(str(lines[index])).strip_edges()
		result.append(line)
	return result


func _ensure_summary_row_count(required_count: int) -> void:
	for index in range(summary_row_labels.size(), maxi(0, required_count)):
		_append_summary_row(index)


func _append_summary_row(index: int) -> void:
	if summary_scroll_content == null:
		return
	var row_panel := Panel.new()
	row_panel.name = "DeploySummaryRowPanel%d" % index
	row_panel.custom_minimum_size = Vector2(208, 46)
	row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := StyleBoxFlat.new()
	line.bg_color = Color("#d290341a") if index == 0 else Color.TRANSPARENT
	line.border_color = Color("#9c84704a")
	line.border_width_bottom = 1
	row_panel.add_theme_stylebox_override("panel", line)
	summary_scroll_content.add_child(row_panel)
	var row_label := _add_label(
		row_panel,
		"DeploySummaryRow%d" % index,
		Rect2(8, 6, 192, 34),
		"",
		17 if index == 0 else 15,
		Color("#ffda83") if index == 0 else Color("#fff1d1"),
		HORIZONTAL_ALIGNMENT_LEFT,
		VERTICAL_ALIGNMENT_CENTER,
		0
	)
	row_label.custom_minimum_size = Vector2(192, 22)
	row_label.add_theme_constant_override("line_spacing", 0)
	row_label.add_theme_color_override("font_color", Color("#ffda86") if index == 0 else StationSkin.INK)
	row_label.set_meta("deploy_scroll_content", true)
	row_label.set_meta("deploy_summary_row_panel", row_panel)
	row_label.set_meta("deploy_compact_line", true)
	_apply_label_flow_policy(row_label)
	summary_row_labels.append(row_label)


func _wire_focus_neighbors() -> void:
	var tabs := _buttons_from_dictionary(tab_buttons)
	_wire_linear(tabs, false)
	var active_tab_button := tab_buttons.get(_active_tab()) as Button
	for button: Button in tabs:
		button.focus_neighbor_bottom = NodePath()
	_set_neighbor(summary_scroll, "bottom", primary_action_button)
	_set_neighbor(summary_scroll, "right", primary_action_button)
	_set_neighbor(primary_action_button, "top", summary_scroll)
	if _active_tab() == DeployTabModelScript.TAB_MAP and map_split_view != null:
		map_split_view.call("link_navigation", active_tab_button, primary_action_button)
		_set_neighbor(summary_scroll, "left", active_tab_button)
	else:
		var filters := _buttons_from_dictionary(filter_buttons) if filter_scroll.visible else []
		var cards := _card_focus_buttons()
		_wire_linear(filters, false)
		_wire_linear(cards, true)
		var selected: Control = cards.front() if not cards.is_empty() else detail_body_scroll
		for view in card_views:
			if warehouse_batch_active and view.batch_eligible:
				selected = view.focus_button()
				break
			if view.card_id == current_model.get("selected_card"):
				selected = view.focus_button()
		var batch := warehouse_batch_select_all_button if warehouse_batch_active else warehouse_batch_entry_button
		var show_batch := batch.visible and not batch.disabled
		var entry: Control = batch if show_batch else selected
		var active_filter := filter_buttons.get(current_model.get("selected_filter")) as Button if not filters.is_empty() else null
		_set_neighbor(active_tab_button, "bottom", active_filter if active_filter != null else entry)
		for filter_button: Button in filters:
			_set_neighbor(filter_button, "top", active_tab_button)
			_set_neighbor(filter_button, "bottom", entry)
		if show_batch:
			_set_neighbor(batch, "bottom", selected)
			_set_neighbor(batch, "top", active_filter if active_filter != null else active_tab_button)
			if warehouse_batch_clear_button.visible and not warehouse_batch_clear_button.disabled:
				_link_horizontal(batch, warehouse_batch_clear_button)
				_set_neighbor(warehouse_batch_clear_button, "bottom", selected)
				_set_neighbor(warehouse_batch_clear_button, "top", active_filter)
		if not cards.is_empty() and not contract_entry:
			var top := active_filter if active_filter != null else active_tab_button
			_set_neighbor(cards.front(), "top", batch if show_batch else top)
		var action := _first_detail_action_button()
		var destination: Control = action if action != null else detail_body_scroll
		for view in card_views:
			var last: Button = view.focus_button()
			for step in [view.quantity_minus_button, view.quantity_plus_button]:
				if step is Button and step.visible and not step.disabled:
					_link_horizontal(last, step)
					step.focus_neighbor_top = last.focus_neighbor_top
					step.focus_neighbor_bottom = last.focus_neighbor_bottom
					last = step
			_set_neighbor(last, "right", destination)
		var back: Control = active_filter if active_filter != null else active_tab_button
		if contract_entry:
			back = primary_action_button
		_set_neighbor(detail_body_scroll, "left", selected if not cards.is_empty() else back)
		_set_neighbor(detail_body_scroll, "right", summary_scroll)
		_set_neighbor(detail_body_scroll, "bottom", action if action != null else primary_action_button)
		_set_neighbor(detail_body_scroll, "top", primary_action_button if contract_entry else active_tab_button)
		_set_neighbor(summary_scroll, "left", destination)
		_set_neighbor(primary_action_button, "left", destination)
		for button: Button in [detail_primary_action_button, detail_secondary_action_button]:
			_set_neighbor(button, "left", selected)
			_set_neighbor(button, "right", primary_action_button)
			_set_neighbor(button, "top", detail_body_scroll)
		if detail_primary_action_button.visible and not detail_primary_action_button.disabled and detail_secondary_action_button.visible and not detail_secondary_action_button.disabled:
			_link_horizontal(detail_primary_action_button, detail_secondary_action_button)
	if modal_confirm_button != null and modal_cancel_button != null:
		_trap_modal_focus(modal_confirm_button, modal_cancel_button)
	if warehouse_batch_modal_confirm_button != null and warehouse_batch_modal_cancel_button != null:
		_trap_modal_focus(warehouse_batch_modal_confirm_button, warehouse_batch_modal_cancel_button)
	if primary_action_button != null and cancel_action_button != null:
		_set_neighbor(primary_action_button, "bottom", cancel_action_button)
		_set_neighbor(cancel_action_button, "top", primary_action_button)


func _first_detail_action_button() -> Button:
	for button in [detail_primary_action_button, detail_secondary_action_button]:
		if button != null and button.visible and not button.disabled:
			return button
	return null


func _wire_linear(buttons: Array, vertical: bool) -> void:
	if buttons.size() < 2:
		return
	for index in range(buttons.size()):
		var button := buttons[index] as Button
		var previous := buttons[(index - 1 + buttons.size()) % buttons.size()] as Button
		var next := buttons[(index + 1) % buttons.size()] as Button
		if vertical:
			_set_neighbor(button, "top", previous)
			_set_neighbor(button, "bottom", next)
		else:
			_set_neighbor(button, "left", previous)
			_set_neighbor(button, "right", next)


func _set_neighbor(button: Control, direction: String, target: Control) -> void:
	if button == null or target == null:
		return
	var path := button.get_path_to(target)
	match direction:
		"top": button.focus_neighbor_top = path
		"bottom": button.focus_neighbor_bottom = path
		"left": button.focus_neighbor_left = path
		"right": button.focus_neighbor_right = path


func _link_horizontal(left: Button, right: Button) -> void:
	_set_neighbor(left, "right", right)
	_set_neighbor(right, "left", left)


func _link_vertical(top: Button, bottom: Button) -> void:
	_set_neighbor(top, "bottom", bottom)
	_set_neighbor(bottom, "top", top)


func _trap_modal_focus(first: Button, second: Button) -> void:
	if first == null or second == null:
		return
	for direction in ["top", "bottom", "left", "right"]:
		_set_neighbor(first, direction, second)
		_set_neighbor(second, direction, first)
	first.focus_next = first.get_path_to(second)
	first.focus_previous = first.get_path_to(second)
	second.focus_next = second.get_path_to(first)
	second.focus_previous = second.get_path_to(first)


func _modal_open() -> bool:
	return not modal_focus_stack.top_modal_id().is_empty()


func _grab_initial_focus() -> void:
	if not page_active or not is_visible_in_tree() or _modal_open():
		return
	var active_button := primary_action_button if contract_entry else tab_buttons.get(_active_tab()) as Button
	if active_button != null and active_button.is_visible_in_tree():
		active_button.grab_focus()


func _save_active_view_state() -> void:
	if current_model.is_empty():
		return
	var tab_id := _active_tab()
	view_state_by_tab[String(tab_id)] = {
		"filter": StringName(current_model.get("selected_filter", DeployTabModelScript.FILTER_ALL)),
		"card": StringName(current_model.get("selected_card", &"")),
		"scroll": card_scroll.scroll_vertical if card_scroll != null else 0,
		"filter_scroll": filter_scroll.scroll_horizontal if filter_scroll != null else 0,
	}


func _state_for_tab(tab_id: StringName) -> Dictionary:
	var raw: Variant = view_state_by_tab.get(String(tab_id), {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


func _stored_scroll_for(tab_id: StringName) -> int:
	return int(_state_for_tab(tab_id).get("scroll", 0))


func _restore_filter_scroll(value: int) -> void:
	if filter_scroll != null:
		filter_scroll.scroll_horizontal = value


func _restore_card_scroll(value: int) -> void:
	if card_scroll != null:
		card_scroll.scroll_vertical = value


func _visible_cards_contain(card_id: StringName) -> bool:
	return not _row_for_card_id(card_id).is_empty()


func _normalize_tab_id(tab_id: StringName) -> StringName:
	for raw_tab in DeployTabModelScript.build_tabs():
		if StringName(_dictionary_from(raw_tab).get("id", &"")) == tab_id:
			return tab_id
	return DeployTabModelScript.DEFAULT_TAB


func _active_tab() -> StringName:
	return _normalize_tab_id(StringName(current_model.get("active_tab", DeployTabModelScript.DEFAULT_TAB)))


func _has_active_run() -> bool:
	var active := _dictionary_from(_config().get("active_run_preview", {}))
	return bool(active.get("has_active_run", false))


func _config() -> Dictionary:
	if not current_model.has("config"):
		return DeployConfigScript.default_config()
	# View code only reads this snapshot. DeployConfig returns a new draft for mutations.
	return current_model.config


func get_selected_instance_ids() -> Dictionary:
	return {
		"selected_equipment_ids": _array_from(_config().get("selected_equipment_ids", [])),
		"selected_consumable_ids": _array_from(_config().get("selected_consumable_ids", [])),
	}


func _action(action_id: String) -> Dictionary:
	return _dictionary_from(_dictionary_from(current_model.get("actions", {})).get(action_id, {}))


func _add_image_button(parent: Control, node_name: String, rect: Rect2, text: String, control_id: StringName, callback: Callable, font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = true
	button.z_index = 3
	Art10UISkinKitScript.apply_button(button, &"secondary", font_size, &"button")
	button.set_meta("deploy_base_font_size", font_size)
	button.set_meta("deploy_max_font_size", maxi(font_size, int(floor(rect.size.y - 10.0))))
	button.set_meta("deploy_text_bounds", rect.size)
	button.set_meta("deploy_text_padding", Vector2(2, 1) if rect.size.x < 30 else Vector2(7, 2))
	_apply_scaled_control_font(button)
	_set_rect(button, rect)
	_apply_image_button_surface(button, control_id, &"normal")
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _add_container_image_button(parent: Container, node_name: String, minimum_size: Vector2, text: String, control_id: StringName, callback: Callable, font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = minimum_size
	button.set_meta("deploy_base_minimum_size", minimum_size)
	button.set_meta(
		"deploy_max_minimum_size",
		Vector2(INF, DeployPrepLayoutContractScript.FILTER_SCROLL.size.y)
	)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = true
	button.z_index = 3
	Art10UISkinKitScript.apply_button(button, &"secondary", font_size, &"button")
	button.set_meta("deploy_base_font_size", font_size)
	button.set_meta("deploy_text_bounds", minimum_size)
	button.set_meta("deploy_text_padding", Vector2(5, 2))
	_apply_scaled_control_font(button)
	_apply_scaled_control_minimum(button)
	_apply_image_button_surface(button, control_id, &"normal")
	if callback.is_valid():
		button.pressed.connect(callback)
	# Filter rows can move underneath a stationary pointer. Do not convert hover
	# into focus here: doing so can recursively focus later buttons while the row
	# auto-scrolls to the selected item. Mouse press and keyboard navigation still
	# assign focus normally.
	parent.add_child(button)
	return button


func _apply_image_button_surface(button: Button, control_id: StringName, normal_state: StringName) -> void:
	if button == null:
		return
	var emphasis := &"primary" if control_id == &"action" else (&"danger" if control_id == &"danger" else &"normal")
	StationSkin.style_button(button, emphasis, normal_state, 6, 6)
	if control_id in [&"tab", &"action", &"nav"]:
		Desk.button_face(button, normal_state == &"selected", control_id == &"action")
	elif control_id == &"filter":
		var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
		focus.border_color = Color("#88d8c5")
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND


func _add_texture(parent: Control, node_name: String, rect: Rect2, visual_key: StringName, local_z: int, nearest: bool = true) -> TextureRect:
	var texture := _texture(visual_key)
	return _add_texture_from_texture(parent, node_name, rect, texture, local_z, nearest)


func _add_art21_texture(parent: Control, node_name: String, rect: Rect2, visual_key: StringName, local_z: int) -> TextureRect:
	return _add_texture_from_texture(parent, node_name, rect, Art21MainMenuAssetContractScript.texture(visual_key), local_z, true)


func _add_texture_from_texture(parent: Control, node_name: String, rect: Rect2, texture: Texture2D, local_z: int, nearest: bool) -> TextureRect:
	if texture == null:
		return null
	var node := TextureRect.new()
	node.name = node_name
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.z_index = local_z
	_set_rect(node, rect)
	parent.add_child(node)
	return node


func _texture(visual_key: StringName) -> Texture2D:
	if texture_cache.has(visual_key):
		return texture_cache[visual_key] as Texture2D
	var texture := Art22DeployPrepAssetContractScript.texture(visual_key)
	if texture == null:
		match visual_key:
			&"deploy_prep.panel.parchment":
				texture = Art21UIPlacementContractScript.texture_for_slot(&"deploy_prep", &"center_route_wall")
			&"deploy_prep.panel.summary_board":
				texture = Art21UIPlacementContractScript.texture_for_slot(&"deploy_prep", &"right_summary_panel")
	if texture != null:
		texture_cache[visual_key] = texture
	return texture


func _add_label(parent: Control, node_name: String, rect: Rect2, text: String, font_size: int, color: Color, horizontal: HorizontalAlignment, vertical: VerticalAlignment, local_z: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = horizontal
	label.vertical_alignment = vertical
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = local_z
	var composition_role := &"body"
	if node_name.ends_with("Title"):
		composition_role = &"title"
	elif node_name.ends_with("Badge") or node_name.ends_with("Badges") or node_name.ends_with("Hint") or node_name.ends_with("Feedback"):
		composition_role = &"status"
	Art10UISkinKitScript.apply_composition_label(label, composition_role, font_size, color)
	StationSkin.apply_label(label, StationSkin.BRASS if composition_role == &"title" else StationSkin.INK)
	if node_name in ["DeployDetailTitle", "DeployDetailBadges", "DeployDetailDescription"] or node_name.begins_with("DeployDetailFact"):
		StationSkin.apply_label(label, Desk.INK)
	if node_name in ["DeployCancelModalBody", "DeployWarehouseBatchSellBody", "DeployCancelModalTitle", "DeployWarehouseBatchSellTitle"]:
		StationSkin.apply_label(label, Color("#8b361e") if node_name.ends_with("Title") else Desk.INK)
	if node_name in ["DeployDetailBadges", "DeploySummaryMessage", "DeployDetailFeedback", "DeployCancelModalBody", "DeployWarehouseBatchSellBody"]:
		label.add_theme_constant_override("line_spacing", 0)
	label.set_meta("deploy_base_font_size", font_size)
	label.set_meta("deploy_composition_role", composition_role)
	label.set_meta("deploy_max_font_size", maxi(font_size, int(floor(rect.size.y - 4.0))))
	var max_lines := _label_max_lines(node_name)
	label.set_meta("deploy_max_lines", max_lines)
	label.set_meta("deploy_multiline", max_lines > 1)
	label.set_meta("deploy_text_padding", Vector2(4, 2))
	label.set_meta("deploy_text_bounds", rect.size)
	_apply_label_flow_policy(label)
	_apply_scaled_control_font(label)
	_set_rect(label, rect)
	parent.add_child(label)
	return label


func _refresh_ui_scale_metrics() -> void:
	for control in _control_descendants(self):
		if control.has_meta("deploy_base_font_size"):
			_apply_scaled_control_font(control)
		if control.has_meta("deploy_base_minimum_size"):
			_apply_scaled_control_minimum(control)


func _apply_scaled_control_font(control: Control) -> void:
	if control == null or not control.has_meta("deploy_base_font_size"):
		return
	var base_font_size := int(control.get_meta("deploy_base_font_size", 0))
	var scaled_font_size := Art10UISkinKitScript.scaled_font_size(base_font_size, ui_scale_factor)
	var max_font_size := int(control.get_meta("deploy_max_font_size", scaled_font_size))
	var text := ""
	var multiline := false
	var alignment := HORIZONTAL_ALIGNMENT_LEFT
	var padding := Vector2(12, 8)
	if control is Label:
		var label := control as Label
		text = label.text
		multiline = bool(label.get_meta("deploy_multiline", false))
		alignment = label.horizontal_alignment
		padding = label.get_meta("deploy_text_padding", Vector2(4, 2))
	elif control is Button:
		var button := control as Button
		text = button.text
		multiline = text.contains("\n")
		alignment = button.alignment
		padding = button.get_meta("deploy_text_padding", padding)
	var bounds: Vector2 = control.get_meta("deploy_text_bounds", control.size)
	if bool(control.get_meta("deploy_scroll_content", false)):
		# Keep short names, prices and ratios together. Paragraphs still use
		# the requested scale, full wrapping, and the native scroll range.
		multiline = true
		bounds.y = 51.0 if control.get_meta("deploy_ticket_goal", false) else 4096.0
		padding = Vector2.ZERO
		if bool(control.get_meta("deploy_compact_line", false)) and not text.contains("\n"):
			var face := control.get_theme_font("font")
			multiline = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, base_font_size).x > bounds.x
	var fit := DeployPrepLayoutContractScript.fit_text(
		text,
		control.get_theme_font("font"),
		bounds,
		base_font_size,
		ui_scale_factor,
		multiline,
		alignment,
		padding,
		max_font_size
	)
	scaled_font_size = int(fit.get("font_size", scaled_font_size))
	control.add_theme_font_size_override("font_size", scaled_font_size)
	control.set_meta("deploy_text_fit", fit)
	control.set_meta("runtime_ui_scale_factor", ui_scale_factor)
	if control is Label:
		_apply_label_flow_policy(control as Label)


func _refit_detail_controls() -> void:
	detail_description_label.visible = not detail_description_label.text.is_empty() and _active_tab() != DeployTabModelScript.TAB_MAP
	_fit_opening_action_row()
	for control in [
		detail_heading,
		detail_title_label,
		detail_badge_label,
		detail_description_label,
		detail_feedback_label,
		detail_primary_action_button,
		detail_secondary_action_button,
	]:
		if control != null:
			_apply_scaled_control_font(control)
	for fact_label in detail_fact_labels + detail_fact_names:
		_apply_scaled_control_font(fact_label)


func _fit_opening_action_row() -> void:
	if detail_primary_action_button == null or detail_secondary_action_button == null:
		return
	var primary := DeployPrepLayoutContractScript.DETAIL_PRIMARY_ACTION
	var secondary := DeployPrepLayoutContractScript.DETAIL_SECONDARY_ACTION
	var opening_pair := detail_actions.size() == 2 and StringName(detail_actions[0].get("id", &"")) == &"opening_refresh" and StringName(detail_actions[1].get("id", &"")) == &"opening_skip"
	if detail_actions.size() == 1:
		primary.position.x = floorf(DeployPrepLayoutContractScript.DETAIL_PANE.get_center().x - primary.size.x / 2)
	if opening_pair:
		secondary.position.x = secondary.end.x - 60.0
		secondary.size.x = 60.0
		primary.size.x = secondary.position.x - primary.position.x - 8.0
	# These overrides are private to this button. Restore them even when the
	# next detail has no actions and therefore does not rebuild its styles.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		detail_primary_action_button.get_theme_stylebox(state).set_content_margin(SIDE_RIGHT, 40.0 if opening_pair else 6.0)
		detail_secondary_action_button.get_theme_stylebox(state).set_content_margin(SIDE_RIGHT, 6.0)
	_set_rect(detail_primary_action_button, primary)
	_set_rect(detail_secondary_action_button, secondary)
	detail_primary_action_button.set_meta("deploy_text_bounds", primary.size)
	detail_secondary_action_button.set_meta("deploy_text_bounds", secondary.size)
	detail_primary_action_button.set_meta("deploy_text_padding", Vector2(23 if opening_pair else 16, 1))
	detail_secondary_action_button.set_meta("deploy_text_padding", Vector2(6, 1))


func _label_max_lines(node_name: String) -> int:
	match node_name:
		"DeployDetailBadges":
			return 2
		"DeployDetailDescription":
			return 3
		"DeployCancelModalBody", "DeployWarehouseBatchSellBody":
			return 3
		"DeploySummaryMessage":
			return 5
		"DeployDetailFeedback":
			return 2
		_:
			return 1


func _apply_label_flow_policy(label: Label) -> void:
	if label == null:
		return
	if label == detail_badge_label and str(current_model.get("selected_card", "")).begins_with("opening_"):
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.max_lines_visible = -1
		label.size.y = maxf(DeployPrepLayoutContractScript.DETAIL_BADGE.size.y, float(label.get_line_height() * label.get_line_count() + 4))
		return
	if label == detail_badge_label:
		label.size.y = DeployPrepLayoutContractScript.DETAIL_BADGE.size.y
	if bool(label.get_meta("deploy_scroll_content", false)):
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.max_lines_visible = -1
		return
	var max_lines := int(label.get_meta("deploy_max_lines", 1))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if max_lines > 1 else TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.max_lines_visible = max_lines


func _apply_scaled_control_minimum(control: Control) -> void:
	if control == null or not control.has_meta("deploy_base_minimum_size"):
		return
	var base_minimum: Vector2 = control.get_meta("deploy_base_minimum_size", Vector2.ZERO)
	var scaled_minimum := Art10UISkinKitScript.scaled_control_minimum(base_minimum, ui_scale_factor)
	var max_minimum: Vector2 = control.get_meta(
		"deploy_max_minimum_size",
		Vector2(INF, INF)
	)
	control.custom_minimum_size = Vector2(
		minf(scaled_minimum.x, max_minimum.x),
		minf(scaled_minimum.y, max_minimum.y)
	)
	control.set_meta("runtime_ui_scale_factor", ui_scale_factor)


func _control_descendants(root_node: Node) -> Array[Control]:
	var result: Array[Control] = []
	for child in root_node.get_children():
		if child is Control:
			result.append(child as Control)
		result.append_array(_control_descendants(child))
	return result


func _add_color_rect(parent: Control, node_name: String, rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.name = node_name
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(node, rect)
	parent.add_child(node)
	return node


func _add_image_panel(parent: Control, node_name: String, rect: Rect2, control_id: StringName, state: StringName, local_z: int) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = local_z
	var tone := &"deep" if control_id == &"surface" else &"slot"
	if node_name in ["DeployDetailPane", "DeployCancelModalBoard", "DeployWarehouseBatchSellBoard"]:
		panel.add_theme_stylebox_override("panel", Desk.sheet())
	elif node_name == "DeployDetailArtFrame":
		panel.add_theme_stylebox_override("panel", StationSkin.panel(Color("#6a401a20"), Color("#74462488")))
	elif node_name == "DeployDetailBodyPanel":
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	elif node_name in ["DeploySummaryMessagePanel", "DeployGoldPanel"]:
		panel.add_theme_stylebox_override("panel", StationSkin.panel(Color("#192b2d"), Color("#a88552")))
	else:
		panel.add_theme_stylebox_override("panel", Art10UISkinKitScript.panel_style(tone))
	_set_rect(panel, rect)
	parent.add_child(panel)
	return panel


func _style_scroll(scroll: ScrollContainer, paper := false, keyboard := true) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#77492438") if paper else Color("#091318b0")
	track.content_margin_left = 4
	track.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var handle := StyleBoxFlat.new()
		handle.bg_color = Color("#88522e") if paper else Color("#c39a5f")
		if state != "grabber":
			handle.bg_color = handle.bg_color.lightened(0.2)
		handle.content_margin_top = 9
		handle.content_margin_bottom = 9
		bar.add_theme_stylebox_override(state, handle)
	scroll.mouse_force_pass_scroll_events = false
	if keyboard:
		scroll.focus_mode = Control.FOCUS_ALL
		var outline := StyleBoxFlat.new()
		outline.draw_center = false
		outline.border_color = Color("#236158") if paper else Color("#8bdacb")
		outline.set_border_width_all(1)
		scroll.add_theme_stylebox_override("focus", outline)
		scroll.gui_input.connect(_on_scroll_key.bind(scroll))


func _on_scroll_key(event: InputEvent, scroll: ScrollContainer) -> void:
	if not scroll.has_focus() or not event is InputEventKey or not event.pressed or _modal_open():
		return
	var before := scroll.scroll_vertical
	match event.keycode:
		KEY_UP: scroll.scroll_vertical -= 32
		KEY_DOWN: scroll.scroll_vertical += 32
		KEY_PAGEUP: scroll.scroll_vertical -= int(scroll.size.y) - 24
		KEY_PAGEDOWN: scroll.scroll_vertical += int(scroll.size.y) - 24
		KEY_HOME: scroll.scroll_vertical = 0
		KEY_END: scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	if scroll.scroll_vertical != before:
		scroll.accept_event()


func _style_filter_scrollbar() -> void:
	if filter_scroll == null:
		return
	var bar := filter_scroll.get_h_scroll_bar()
	if bar == null:
		return
	bar.custom_minimum_size.y = 6
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.10, 0.055, 0.72)
	track.set_corner_radius_all(2)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.62, 0.43, 0.20, 0.92)
	grabber.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grabber)
	bar.add_theme_stylebox_override("grabber_highlight", grabber)
	bar.add_theme_stylebox_override("grabber_pressed", grabber)


func _long_filter_width(label: String) -> float:
	var length := label.strip_edges().length()
	if length >= 9:
		return 148.0
	if length >= 5:
		return 104.0
	return 82.0


func _ensure_filter_visible(button: Control) -> void:
	if filter_scroll == null or button == null or not button.is_inside_tree():
		return
	await get_tree().process_frame
	if button == null or not is_instance_valid(button) or not button.is_inside_tree():
		return
	var bar := filter_scroll.get_h_scroll_bar()
	var max_scroll := 0
	if bar != null:
		max_scroll = maxi(0, int(bar.max_value - bar.page))
	var current_scroll := float(filter_scroll.scroll_horizontal)
	var viewport_width := filter_scroll.size.x
	if button.has_meta("deploy_max_minimum_size") and max_scroll > 0:
		# Paged filter rows expose exactly three complete controls. Minimal
		# "ensure visible" scrolling can leave both neighbours half-clipped
		# (for example at the fourth of five filters), so snap to the page
		# boundary that owns the focused control.
		var visible_count := 3
		var page_index := button.get_index() / visible_count
		filter_scroll.scroll_horizontal = clampi(
			int(round(float(page_index) * viewport_width)),
			0,
			max_scroll
		)
		_update_filter_navigation()
		return
	var margin := 10.0
	var target_scroll := current_scroll
	if button.position.x < current_scroll + margin:
		target_scroll = button.position.x - margin
	elif button.position.x + button.size.x > current_scroll + viewport_width - margin:
		target_scroll = button.position.x + button.size.x - viewport_width + margin
	filter_scroll.scroll_horizontal = clampi(int(round(target_scroll)), 0, max_scroll)
	_update_filter_navigation()


func _focus_active_filter() -> void:
	var selected := StringName(current_model.get("selected_filter", DeployTabModelScript.FILTER_ALL))
	var button := filter_buttons.get(selected) as Button
	if button != null:
		_ensure_filter_visible(button)


func _scroll_filters(direction: int) -> void:
	if filter_scroll == null:
		return
	var bar := filter_scroll.get_h_scroll_bar()
	var max_scroll := maxi(0, int(bar.max_value - bar.page)) if bar != null else 0
	filter_scroll.scroll_horizontal = clampi(filter_scroll.scroll_horizontal + direction * 260, 0, max_scroll)
	_update_filter_navigation()


func _update_filter_navigation() -> void:
	if filter_previous_button == null or filter_next_button == null or filter_scroll == null:
		return
	# The content minimum is independent of the current scroll value. Basing the
	# decision on it avoids both sticky arrows after a page switch and clamping
	# the last part of an overflowing row whenever value_changed fires.
	var content_width := filter_row.get_combined_minimum_size().x if filter_row != null else 0.0
	var show_navigation := filter_scroll.visible and content_width > DeployPrepLayoutContractScript.FILTER_SCROLL.size.x
	var target_rect := DeployPrepLayoutContractScript.FILTER_SCROLL_WITH_NAV if show_navigation else DeployPrepLayoutContractScript.FILTER_SCROLL
	if filter_scroll.position != target_rect.position or filter_scroll.size != target_rect.size:
		_set_rect(filter_scroll, target_rect)
	var bar := filter_scroll.get_h_scroll_bar()
	var max_scroll := maxi(0, int(bar.max_value - bar.page)) if bar != null else 0
	filter_previous_button.visible = show_navigation
	filter_next_button.visible = show_navigation
	if not show_navigation:
		return
	filter_previous_button.disabled = filter_scroll.scroll_horizontal <= 0
	filter_next_button.disabled = filter_scroll.scroll_horizontal >= max_scroll
	_apply_image_button_surface(filter_previous_button, &"filter", &"normal")
	_apply_image_button_surface(filter_next_button, &"filter", &"normal")


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position.round()
	control.size = rect.size.round()


func _clear_container(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _focus_is_inside(parent: Node) -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus != null and parent.is_ancestor_of(focus)


func _buttons_from_dictionary(source: Dictionary) -> Array:
	var result := []
	for value in source.values():
		if value is Button:
			result.append(value)
	return result


func _card_focus_buttons() -> Array:
	var result := []
	for view in card_views:
		if view != null and is_instance_valid(view):
			var button: Variant = view.call("focus_button")
			if button is Button:
				result.append(button)
	return result


func _array_from(source: Variant, key: String = "") -> Array:
	var raw: Variant = source.get(key, []) if source is Dictionary and key != "" else source
	return (raw as Array).duplicate(true) if raw is Array else []


func _normalized_string_ids(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is not Array:
		return result
	for raw_id in value:
		var normalized := str(raw_id).strip_edges()
		if normalized.is_empty() or normalized in result:
			continue
		result.append(normalized)
	result.sort()
	return result


func _dictionary_from(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}
