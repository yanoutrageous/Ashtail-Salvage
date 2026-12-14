extends Control
class_name MainMenuShell

const NavigationIntentScript := preload("res://scripts/ui/app_shell/navigation_intent.gd")
const MainMenuModelScript := preload("res://scripts/ui/main_menu/main_menu_model.gd")
const MainMenuLayoutContractScript := preload("res://scripts/ui/main_menu/main_menu_layout_contract.gd")
const MainMenuTransitionPresenterScript := preload("res://scripts/ui/main_menu/main_menu_transition_presenter.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art21UIPlacementContractScript := preload("res://scripts/presentation/art21_ui_placement_contract.gd")
const Art23LongTermAssetContractScript := preload("res://scripts/presentation/art23_long_term_asset_contract.gd")
const CharacterPresentationCatalogScript := preload("res://scripts/presentation/character/character_presentation_catalog.gd")
const Wayfinding := preload("res://scripts/presentation/station/wayfinding.gd")
const StationActor := preload("res://scripts/presentation/station/headhouse_view.gd")
const StationCharacterFrames := preload("res://scripts/ui/shell/station_character_frames.gd")
const Dispatch := preload("res://scripts/ui/deploy_prep/deploy_config.gd")
const WORKSHOP := preload("res://assets/ui/station/front_station.png")
const STATION_GATE_SHADER := preload("res://scripts/ui/main_menu/main_menu_station_gate.gdshader")
const STATION_APPROACH_OFFSET := Vector2(37, -118)
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")
const MainMenuSignButtonScript := preload("res://scripts/ui/main_menu/main_menu_sign_button.gd")

const Arsenal := preload("res://scripts/gameplay/combat/field_weapons.gd")
signal departure_weapon_requested(weapon: StringName)
var wallet: Button
var tokens: Button
var contract: Button
var equipped_caption: Label
var profile_badge: Button
var gear_button: Button
var inventory_window: Window

signal navigation_intent_requested(intent: Dictionary)
signal navigation_transition_requested(intent: Dictionary, profile_id: StringName, entry_id: StringName)
signal navigation_transition_finished(token: int)
signal navigation_transition_cancel_requested(token: int, reason_code: StringName)

const LOGICAL_VIEWPORT_SIZE := Vector2i(1280, 720)
const ENTRY_BOARD_NAMES := {
	&"deploy": "explore",
	&"long_term": "long_term",
	&"settings": "settings",
	&"exit_game": "exit",
}

const ENTRY_TRANSITION_PROFILES := {
	&"deploy": &"enter_cave",
	&"briefing": &"enter_cave",
	&"long_term": &"descend",
	&"settings": &"open_overlay",
	&"exit_game": &"open_confirm",
}

const AMBIENT_PROFILES := {
	&"smoke": {
		"kind": &"loop",
		"sequence": [0, 1, 2, 3],
		"frame_seconds": 0.62,
		"alpha_sequence": [0.12, 0.22, 0.18, 0.08],
	},
	&"birds": {
		"kind": &"event_travel",
		"sequence": [0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1],
		"frame_seconds": 0.28,
		"initial_delay": 2.20,
		"cooldown_seconds": 9.0,
		"active_seconds": 3.36,
		"travel": Vector2(96, -6),
		"base_alpha": 0.68,
	},
	&"leaves": {
		"kind": &"event",
		"sequence": [0, 1, 2, 3],
		"frame_seconds": 0.52,
		"initial_delay": 1.10,
		"cooldown_seconds": 6.0,
		"active_seconds": 2.08,
		"base_alpha": 0.62,
	},
}
const PERSISTENT_MOTION_PROFILES := {
	&"dungeon_flag": {"kind": &"loop", "sequence": [0, 1, 2, 3, 2, 1], "frame_seconds": 0.32, "reduce_motion_behavior": &"freeze"},
	&"company_banner": {"kind": &"loop", "sequence": [0, 1, 2, 3, 2, 1], "frame_seconds": 0.38, "reduce_motion_behavior": &"freeze"},
	&"company_side_left": {"kind": &"loop", "sequence": [0, 1, 2, 3, 2, 1], "frame_seconds": 0.44, "reduce_motion_behavior": &"freeze"},
	&"company_side_right": {"kind": &"loop", "sequence": [2, 3, 2, 1, 0, 1], "frame_seconds": 0.44, "reduce_motion_behavior": &"freeze"},
	&"lantern_flame": {"kind": &"loop", "sequence": [0, 1, 2, 3, 2, 1], "frame_seconds": 0.22, "reduce_motion_behavior": &"freeze"},
}

var current_model: Dictionary = {}
var current_snapshot: Dictionary = {}
var texture_cache: Dictionary = {}
var entry_nodes: Dictionary = {}
var entry_by_id: Dictionary = {}
var current_focus: StringName = &"deploy"

var character_texture: TextureRect
var character_shadow_texture: TextureRect
var character_idle_frames: Array[Texture2D] = []
var character_focus_frames: Array[Texture2D] = []
var character_actor_id: StringName = CharacterPresentationCatalogScript.DEFAULT_ACTOR_ID
var character_appearance_id: StringName = CharacterPresentationCatalogScript.DEFAULT_APPEARANCE_ID
var character_clip_descriptors: Dictionary = {}
var character_clip_frames: Dictionary = {}
var character_turn_frames: Array[Texture2D] = []
var cave_interior_texture: TextureRect
var dungeon_gate_texture: TextureRect
var company_door_texture: TextureRect
var company_window_nodes: Array[TextureRect] = []
var cave_activation_texture: TextureRect
var company_activation_texture: TextureRect
var generic_focus_texture: Panel
var explore_focus_texture: TextureRect
var transition_texture: ColorRect
var station_gate_material: ShaderMaterial
var lobby_actor: StationActor
var sign_sheet: Wayfinding
var return_time := -1.0
var pose_delta := 0.0
var supplies_ready := false

var animated_groups: Array[Dictionary] = []
var idle_elapsed := 0.0
var scene_elapsed := 0.0
var character_focus_pose_remaining := 0.0
var transition_active := false
var transition_token := 0
var transition_profile_id: StringName = &""
var transition_entry_id: StringName = &""
var transition_origin_focus: StringName = &"deploy"
var transition_finished_emitted := false
var transition_root_base_positions: Dictionary = {}
var transition_character_base_state: Dictionary = {}
var transition_presenter = MainMenuTransitionPresenterScript.new()
var reduced_motion := false
var page_active := true
var ui_scale_factor := 1.0
var main_menu_visuals: Node


func build(model: Dictionary = {}, initial_snapshot: Dictionary = {}) -> void:
	_clear_children()
	if not initial_snapshot.is_empty():
		current_snapshot = initial_snapshot.duplicate(true)
	Art10UISkinKitScript.apply_player_ui_theme(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	current_model = model.duplicate(true) if not model.is_empty() else MainMenuModelScript.build()
	reduced_motion = Art10UISkinKitScript.reduce_motion_enabled()
	_create_layer_roots()
	_build_background_scene()
	# Keep the station gate and the animated character clear of the dashboard.
	_build_character_scene()
	_build_brand_sign()
	_build_menu_signpost()
	_build_transition_layer()
	_index_entries()
	apply_snapshot(current_snapshot)
	_set_focus_state(&"deploy")
	_refresh_ui_scaled_copy()
	set_page_active(true)


func set_ui_scale_factor(value: float) -> void:
	var resolved := Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	if is_equal_approx(ui_scale_factor, resolved):
		set_meta("runtime_ui_scale_factor", resolved)
		return
	ui_scale_factor = resolved
	set_meta("runtime_ui_scale_factor", resolved)
	_refresh_ui_scaled_copy()


var displayed_weapon: StringName = &"axe"

func apply_snapshot(snapshot: Dictionary) -> void:
	var next_weapon := StationCharacterFrames.equipped_weapon(snapshot)
	if next_weapon != displayed_weapon:
		displayed_weapon = next_weapon
		if lobby_actor == null:
			character_idle_frames = StationCharacterFrames.lobby_frames(true,displayed_weapon)
			for clip_id in character_clip_frames.keys():
				_load_character_clip(clip_id)

	current_snapshot = snapshot.duplicate(true)
	if is_instance_valid(inventory_window) and inventory_window.visible:
		inventory_window.refresh_stock(current_snapshot)
	var button := _dictionary_from(entry_nodes.get(&"deploy", {})).get("button") as Button
	if button != null:
		var active := bool(snapshot.get("run_active", false))
		var progress: Dictionary = snapshot.get("meta_progress_summary", {})
		var first_drill := not progress.is_empty() and not bool(progress.get("tutorial_completed", false))
		if lobby_actor != null:
			lobby_actor.held = displayed_weapon
			lobby_actor.night(active)
			if transition_token == 0 and return_time < 0.0:
				lobby_actor.pose(0.0, 28.0, 0.0)
		supplies_ready = not active and not first_drill and bool(Dispatch.initial_supply_claim_state({"meta_progress_summary": progress}).enabled)
		var board: Button = entry_nodes[&"briefing"].button
		board.text = "出发整备" if first_drill or active else "选择地图"
		board.tooltip_text = "查看本次出勤的整备信息" if active else ("查看 5×5 综合演练，了解整备和地图。" if first_drill else "选择出发地区和难度。")
		_fit_hall_entry_copy(board, false)
		if active:
			button.text = "继续演练" if StringName(snapshot.get("mode", &"")) == &"tutorial" else "继续探索"
		else:
			button.text = "开始新手演练" if first_drill else ("领取首次补给" if supplies_ready else "整备出发")
		var hint := _root(&"PrimaryActionRoot").get_node("DepartureHint") as Label
		if active:
			var pos := Vector2i(snapshot.get("position", Vector2i.ZERO))
			hint.text = "返回上次停留的房间  ·  %d, %d" % [pos.x, pos.y]
		else:
			hint.text = "首次回收  ·  3×2 短程演练" if first_drill else ("基地配发  ·  免费领取一次" if supplies_ready else "核对委托和携带物，再进入矿井")
		_fit_hall_entry_copy(button, true)
		var weapon := StringName(progress.get("departure_weapon", "axe"))
		var combat: Dictionary = snapshot.get("combat_runtime", {})
		if active:
			weapon = StringName(combat.get("field_weapons", {}).get("selected", weapon))
		var gear := MainMenuModelScript.equipped_names(snapshot)
		profile_badge.text = "灰尾 · Lv.%d" % int(progress.get("profile_level", 0))
		wallet.text = "金币 %d" % int(progress.get("gold", 0))
		tokens.visible = active
		tokens.get_parent_control().size.x = 504 if active else 350
		tokens.text = "本局黑币 %d" % int(snapshot.get("black_coin", 0))
		var order := str(snapshot.get("run_start_config", {}).get("selected_objective_label", "")) if active else ""
		if not active:
			order = str(snapshot.get("departure_order", ""))
		if first_drill and not active:
			_update_contract_caption("首次出勤", "带回一件物资")
			contract.tooltip_text = "首次演练时，拾取一件物资再撤离。点击查看教学委托。"
		else:
			_update_contract_caption("当前委托" if active else "出勤委托", order if not order.is_empty() else ("本局未接委托" if active else "选择出勤委托"))
			contract.tooltip_text = contract.text
		equipped_caption.text = str(Arsenal.profile(weapon).name)
		gear_button.tooltip_text = equipped_caption.text if gear.is_empty() else equipped_caption.text + " · " + "、".join(gear)
		gear_button.disabled = false
		if active:
			button.tooltip_text = "回到当前探索。"
		elif supplies_ready:
			button.tooltip_text = "前往申领处，领取首次补给后可在仓库选择携带。"
		elif bool(progress.get("tutorial_completed", false)):
			button.tooltip_text = "进入出发整备。"
		else:
			button.tooltip_text = "用雷数选路，开箱拿物资，再从出口撤离。"


func set_page_active(value: bool) -> void:
	if not value:
		_finish_return()
		if inventory_window.visible:
			inventory_window.hide()
	page_active = value
	# The hall stays visible behind settings and the exit confirmation.
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if value else Control.FOCUS_BEHAVIOR_DISABLED
	if page_active:
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(transition_active or not reduced_motion)
		set_process_input(true)
		set_process_unhandled_input(true)
		if reduced_motion:
			_apply_reduced_motion_pose()
		# The shell can reactivate us before its visibility reaches child controls.
		call_deferred("_grab_default_focus")
		return
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	_reset_navigation_transition(false)
	_release_hall_focus()
	process_mode = Node.PROCESS_MODE_DISABLED


func _release_hall_focus() -> void:
	current_focus = &""
	if is_inside_tree():
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and (focus == self or is_ancestor_of(focus)):
			get_viewport().gui_release_focus()


func is_page_active() -> bool:
	return page_active


func set_reduced_motion_enabled(value: bool) -> void:
	reduced_motion = value
	if lobby_actor != null:
		lobby_actor.still = value
		if value and transition_token == 0:
			lobby_actor.pose(0.0, 28.0, 0.0)
	if reduced_motion:
		_finish_return()
		_apply_reduced_motion_pose()
		if transition_active and transition_token > 0:
			var terminal_pose: Dictionary = transition_presenter.snap_to_end(transition_token)
			if bool(terminal_pose.get("ok", false)):
				_apply_transition_pose(terminal_pose)
				_finish_navigation_transition()
	elif page_active:
		_update_cloud_drift()
		_update_ambient_motion(0.0)
	if page_active:
		set_process(transition_active or not reduced_motion)


func is_reduced_motion_enabled() -> bool:
	return reduced_motion


func play_navigation_transition(token: int, profile_id: StringName, entry_id: StringName, reduced_motion_enabled: bool) -> bool:
	if not page_active or token <= 0 or transition_token > 0:
		return false
	if not ENTRY_TRANSITION_PROFILES.has(entry_id):
		return false
	if StringName(ENTRY_TRANSITION_PROFILES[entry_id]) != profile_id:
		return false
	_finish_return()
	transition_origin_focus = current_focus
	transition_token = token
	transition_profile_id = profile_id
	transition_entry_id = entry_id
	transition_finished_emitted = false
	_capture_transition_root_positions()
	var initial_pose: Dictionary = transition_presenter.begin(token, profile_id, reduced_motion_enabled)
	if not bool(initial_pose.get("ok", false)):
		_reset_navigation_transition(false)
		return false
	transition_active = not bool(initial_pose.get("complete", false))
	_apply_transition_pose(initial_pose)
	if transition_active:
		if profile_id == &"enter_cave" and not reduced_motion_enabled:
			get_tree().call_group(&"station_score", &"gate", true)
		elif profile_id == &"descend":
			get_tree().call_group(&"station_score", &"turn_page")
		set_process(true)
	else:
		_finish_navigation_transition()
	return true


func cancel_navigation_transition(token: int, restore_focus: bool = true) -> bool:
	if token <= 0 or token != transition_token:
		return false
	var result: Dictionary = transition_presenter.cancel(token)
	if not bool(result.get("ok", false)):
		return false
	var focus_to_restore := transition_origin_focus
	_reset_navigation_transition(false)
	if entry_nodes.has(focus_to_restore):
		current_focus = focus_to_restore
		_set_focus_state(focus_to_restore)
		if restore_focus and page_active and is_visible_in_tree():
			var button := _dictionary_from(entry_nodes[focus_to_restore]).get("button") as Button
			if button != null and is_instance_valid(button):
				button.grab_focus()
	return true


func _clear_children() -> void:
	main_menu_visuals = null
	station_gate_material = null
	lobby_actor = null
	sign_sheet = null
	return_time = -1.0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	texture_cache.clear()
	entry_nodes.clear()
	entry_by_id.clear()
	animated_groups.clear()
	company_window_nodes.clear()
	character_idle_frames.clear()
	idle_elapsed = 0.0
	character_focus_pose_remaining = 0.0
	character_focus_frames.clear()
	character_clip_descriptors.clear()
	character_clip_frames.clear()
	character_turn_frames.clear()
	character_actor_id = CharacterPresentationCatalogScript.DEFAULT_ACTOR_ID
	character_appearance_id = CharacterPresentationCatalogScript.DEFAULT_APPEARANCE_ID
	character_texture = null
	character_shadow_texture = null
	transition_texture = null
	transition_presenter.reset()
	transition_active = false
	transition_token = 0
	transition_profile_id = &""
	transition_entry_id = &""
	transition_finished_emitted = false
	transition_root_base_positions.clear()
	transition_character_base_state.clear()


func _create_layer_roots() -> void:
	for root_name_variant in UILayerContractScript.PAGE_ROOT_ORDER:
		var root_name := StringName(root_name_variant)
		UILayerContractScript.ensure_root(self, root_name, UILayerContractScript.page_root_role(root_name))
	for index in range(UILayerContractScript.PAGE_ROOT_ORDER.size()):
		var root_name := String(UILayerContractScript.PAGE_ROOT_ORDER[index])
		var root := get_node_or_null(root_name)
		if root != null:
			move_child(root, index)


func _root(root_name: StringName) -> Control:
	return get_node(String(root_name)) as Control


func _build_background_scene() -> void:
	var fixed_fallback := _add_color_rect(self, "MainMenuFixedTransitionFallback", Rect2(0, 0, 1280, 720), Color(0.012, 0.014, 0.018, 1.0))
	fixed_fallback.z_as_relative = false
	fixed_fallback.z_index = UILayerContractScript.BACKGROUND - 2
	var fixed_underlay := _add_texture_from_texture(
		self,
		"MainMenuFixedTransitionUnderlay",
		Rect2(0, 0, 1280, 720),
		Art23LongTermAssetContractScript.texture(&"long_term.scene.background.clean_plate"),
		UILayerContractScript.BACKGROUND - 1
	)
	if fixed_underlay != null:
		fixed_underlay.z_as_relative = false
	var background_root := _root(&"BackgroundRoot")
	_add_color_rect(background_root, "MainMenuSceneBackdrop", Rect2(0, 0, 1280, 720), Color(0.035, 0.12, 0.20, 1.0))
	var texture: Texture2D = WORKSHOP
	if DisplayServer.get_name() != "headless" and ResourceLoader.exists(StationActor.SETS + "headhouse.scn"):
		lobby_actor = StationActor.new()
		lobby_actor.name = "MineHead"
		background_root.add_child(lobby_actor)
		lobby_actor.still = reduced_motion
		lobby_actor.prepare(StationActor.render_size(get_window().size) if is_inside_tree() else Vector2i(1280, 720))
		texture = lobby_actor.get_texture()
	var backdrop := _add_texture_from_texture(background_root, "MainMenuSceneCleanPlate", Rect2(0, 0, 1280, 720), texture, 1)
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if lobby_actor == null:
		station_gate_material = ShaderMaterial.new()
		station_gate_material.shader = STATION_GATE_SHADER
		_set_station_gate_lift(0.0)
		backdrop.material = station_gate_material
	else:
		StationActor.shade_edges(backdrop)


func _build_environment_motion() -> void:
	var decoration_root := _root(&"DecorationRoot")
	_register_animation(decoration_root, "MainMenuDungeonFlag", Rect2(398, 18, 112, 94), "main_menu.scene.fx.dungeon_flag", 4, 7, PERSISTENT_MOTION_PROFILES[&"dungeon_flag"])
	_register_animation(decoration_root, "MainMenuCompanyBanner", Rect2(794, 88, 92, 174), "main_menu.scene.fx.company_banner", 4, 7, PERSISTENT_MOTION_PROFILES[&"company_banner"])
	_register_animation(decoration_root, "MainMenuCompanySideBannerLeft", Rect2(674, 174, 42, 112), "main_menu.scene.fx.company_side_banner", 4, 7, PERSISTENT_MOTION_PROFILES[&"company_side_left"])
	_register_animation(decoration_root, "MainMenuCompanySideBannerRight", Rect2(930, 174, 42, 112), "main_menu.scene.fx.company_side_banner", 4, 7, PERSISTENT_MOTION_PROFILES[&"company_side_right"])
	var flame_rects := [Rect2(212, 329, 36, 36), Rect2(435, 331, 36, 36), Rect2(1214, 289, 36, 36)]
	for index in range(flame_rects.size()):
		_register_animation(decoration_root, "MainMenuLanternFlame%d" % index, flame_rects[index], "main_menu.scene.fx.lantern_flame", 4, 10, PERSISTENT_MOTION_PROFILES[&"lantern_flame"])


func _build_architecture_scene() -> void:
	var decoration_root := _root(&"DecorationRoot")
	cave_interior_texture = _add_texture(decoration_root, "MainMenuCaveInterior", Rect2(203, 246, 230, 286), &"main_menu.scene.architecture.cave.normal", 0)
	_add_texture(decoration_root, "MainMenuDungeonArchitecture", Rect2(0, 34, 610, 604), &"main_menu.scene.architecture.dungeon_base", 1)
	_add_texture(decoration_root, "MainMenuCompanyArchitecture", Rect2(590, 42, 460, 500), &"main_menu.scene.architecture.company_base", 1)
	dungeon_gate_texture = _add_texture(decoration_root, "MainMenuDungeonGate", Rect2(213, 258, 218, 232), &"main_menu.scene.architecture.dungeon_gate.normal", 2)
	company_door_texture = _add_texture(decoration_root, "MainMenuCompanyDoor", Rect2(772, 342, 96, 140), &"main_menu.scene.architecture.company_door.normal", 2)
	_add_texture(decoration_root, "MainMenuCompanyGuardianLeft", Rect2(706, 420, 52, 72), &"main_menu.scene.architecture.company_guardian", 3)
	var guardian_right := _add_texture(decoration_root, "MainMenuCompanyGuardianRight", Rect2(878, 420, 52, 72), &"main_menu.scene.architecture.company_guardian", 3)
	if guardian_right != null:
		guardian_right.flip_h = true

	_add_texture(decoration_root, "MainMenuDungeonLanternLeft", Rect2(192, 274, 76, 131), &"main_menu.scene.environment.lantern.wall", 6)
	_add_texture(decoration_root, "MainMenuDungeonLanternRight", Rect2(419, 276, 71, 124), &"main_menu.scene.environment.lantern.wall", 6)
	_add_texture(decoration_root, "MainMenuSignpostLantern", Rect2(1191, 228, 82, 158), &"main_menu.scene.environment.lantern.hanging", 6)

	_register_animation(decoration_root, "MainMenuDungeonFlag", Rect2(398, 18, 112, 94), "main_menu.scene.fx.dungeon_flag", 4, 7)
	_register_animation(decoration_root, "MainMenuCompanyBanner", Rect2(794, 88, 92, 174), "main_menu.scene.fx.company_banner", 4, 7)
	_register_animation(decoration_root, "MainMenuCompanySideBannerLeft", Rect2(674, 174, 42, 112), "main_menu.scene.fx.company_side_banner", 4, 7)
	_register_animation(decoration_root, "MainMenuCompanySideBannerRight", Rect2(930, 174, 42, 112), "main_menu.scene.fx.company_side_banner", 4, 7)

	for index in range(4):
		var rects := [Rect2(706, 250, 18, 54), Rect2(902, 250, 18, 54), Rect2(770, 183, 18, 54), Rect2(852, 183, 18, 54)]
		var window := _add_texture(decoration_root, "MainMenuCompanyWindow%d" % index, rects[index], &"main_menu.scene.fx.company_window.00", 7)
		if window != null:
			company_window_nodes.append(window)

	_register_animation(decoration_root, "MainMenuDungeonIvyBack", Rect2(42, 72, 430, 166), "main_menu.scene.fx.ivy_back", 4, 8)
	_register_animation(decoration_root, "MainMenuDungeonIvyFront", Rect2(164, 174, 126, 208), "main_menu.scene.fx.ivy_front", 4, 9)
	for index in range(3):
		var flame_rects := [Rect2(212, 329, 36, 36), Rect2(435, 331, 36, 36), Rect2(1214, 289, 36, 36)]
		_register_animation(decoration_root, "MainMenuLanternFlame%d" % index, flame_rects[index], "main_menu.scene.fx.lantern_flame", 4, 10)

	cave_activation_texture = _add_texture(_root(&"FloatingInfoRoot"), "MainMenuCaveFocusGlow", Rect2(230, 245, 218, 286), &"main_menu.scene.fx.cave_activation", 1)
	company_activation_texture = _add_texture(_root(&"FloatingInfoRoot"), "MainMenuCompanyFocusGlow", Rect2(687, 287, 224, 126), &"main_menu.scene.fx.company_activation", 1)
	if cave_activation_texture != null:
		cave_activation_texture.visible = false
	if company_activation_texture != null:
		company_activation_texture.visible = false


func _build_brand_sign() -> void:
	var root := _root(&"MainContentRoot")
	if lobby_actor != null and ResourceLoader.exists(Wayfinding.SET):
		sign_sheet = Wayfinding.new()
		sign_sheet.name = "Wayfinding"
		root.add_child(sign_sheet)
		sign_sheet.prepare()
		var plaque := _add_texture_from_texture(root, "MainMenuNameplateFrame", Rect2(12, -4, 376, 171), sign_sheet.region("title"), 0)
		plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		_add_texture_from_texture(root, "MainMenuNameplateFrame", Rect2(24, 30, 350, 157),
			preload("res://assets/ui/art21/main_menu/scene/environment/dungeon_title_sign.png"), 0)
	var title := _add_scene_label(root, "MainMenuTitle", Rect2(64, 51, 272, 74),
		String(current_model.title), 58, Color("#ffdd88"), 1, 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.pivot_offset = title.size * 0.5
	title.rotation = 0.047
	title.add_theme_color_override(&"font_shadow_color", Color("#50200e"))
	title.add_theme_constant_override(&"shadow_offset_y", 4)


func _build_character_scene() -> void:
	if lobby_actor != null:
		return # The rig is already standing in the lit scene.
	var character_root := _root(&"CharacterRoot")
	character_shadow_texture = _add_texture_from_texture(character_root, "MainMenuCharacterShadow", Rect2(544, 492, 221, 42), StationCharacterFrames.floor_shadow(), 0)
	character_shadow_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var presentation := _dictionary_from(current_model.get("character_presentation", {}))
	character_actor_id = StringName(presentation.get("actor_id", CharacterPresentationCatalogScript.DEFAULT_ACTOR_ID))
	character_appearance_id = StringName(presentation.get("appearance_id", CharacterPresentationCatalogScript.DEFAULT_APPEARANCE_ID))
	_load_character_clip(&"focus_deploy")
	_load_character_clip(&"focus_long_term")
	_load_character_clip(&"walk_dungeon")
	character_idle_frames = StationCharacterFrames.lobby_frames(true,displayed_weapon)
	for focus_clip_id in [&"focus_deploy", &"focus_long_term"]:
		for frame in character_clip_frames.get(focus_clip_id, []) as Array:
			if frame is Texture2D:
				character_focus_frames.append(frame as Texture2D)
	var initial := character_idle_frames[StationCharacterFrames.lobby_frame_index(0.0)]
	character_texture = _add_texture_from_texture(character_root, "MainMenuCharacter", Rect2(499, 185, 309, 357), initial, 1)


func _build_notice_board() -> void:
	var notice_root := _root(&"SideStatusRoot")
	var notice_panel := Panel.new()
	notice_panel.name = "MainMenuNoticePanel"
	notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_panel.add_theme_stylebox_override("panel", Art10UISkinKitScript.panel_style(&"notice"))
	_set_rect(notice_panel, Rect2(928, 482, 304, 157))
	notice_root.add_child(notice_panel)
	StationSkin.add_trim(notice_panel, &"fascia", StationSkin.JADE, Rect2(14, 129, 276, 14))
	_add_color_rect(notice_root, "MainMenuNoticeRule", Rect2(945, 530, 268, 1), StationSkin.EDGE).z_index = 1
	var notice: Dictionary = _dictionary_from(current_model.get("notice", {}))
	var title_text := String(notice.get("title", "回收站简报"))
	var body_text := String(notice.get("body", ""))
	var title := _add_scene_label(
		notice_root,
		"MainMenuNoticeTitle",
		Rect2(945, 494, 268, 34),
		title_text,
		20,
		StationSkin.BRASS,
		3,
		0
	)
	if title != null:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_font_size_override("font_size", mini(roundi(20 * ui_scale_factor), 28))
	var body := _add_scene_label(
		notice_root,
		"MainMenuNoticeText",
		Rect2(945, 535, 268, 85),
		body_text,
		15,
		StationSkin.MUTED,
		3,
		0
	)
	if body != null:
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", mini(roundi(15 * ui_scale_factor), 20))
		body.add_theme_constant_override("line_spacing", 0)


func _build_menu_signpost() -> void:
	var action_root := _root(&"PrimaryActionRoot")
	_band(action_root, "StationOptions", Rect2(1002, 19, 236, 58))
	_band(action_root, "DeparturePlaque", Rect2(932, 553, 306, 40))
	for i in current_model.entries.size():
		_build_entry(action_root, current_model.entries[i], i)
	var header := _band(action_root, "IdentityBand", Rect2(24, 166, 350, 58))
	profile_badge = _dashboard_button(header, "Profile", Rect2(8, 3, 188, 52), "", func(): _emit_entry({"target":NavigationIntentScript.TARGET_LONG_TERM,"payload":{"module_id":&"profile"}}))
	_set_hall_insignia(profile_badge, "portrait", 53)
	profile_badge.add_theme_font_size_override(&"font_size", 21)
	profile_badge.tooltip_text = "灰尾档案 · 角色资料、战绩和收藏外观"
	wallet = _dashboard_button(header, "Wallet", Rect2(199, 3, 145, 52), "", Callable())
	_set_hall_insignia(wallet, "gold", 24)
	Art10UISkinKitScript.apply_player_ui_font(wallet, &"readable")
	tokens = _dashboard_button(header, "Tokens", Rect2(344, 3, 154, 52), "", Callable())
	_set_hall_insignia(tokens, "token", 24)
	contract = _dashboard_button(action_root, "CurrentContract", Rect2(24, 240, 260, 78), "", func(): _emit_entry({"target":NavigationIntentScript.TARGET_DEPLOY,"payload":{"tab":&"objective"}}))
	_add_clips(contract)
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		contract.add_theme_color_override(state, Color.TRANSPARENT)
	for spec: Array in [["ContractHeading", 9, 15, &"readable"], ["ContractOrder", 33, 22, &"display"]]:
		var label := Label.new()
		label.name = spec[0]
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Art10UISkinKitScript.apply_player_ui_font(label, spec[3])
		label.add_theme_font_size_override(&"font_size", spec[2])
		label.add_theme_color_override(&"font_color", Color("#e5d7b6"))
		contract.add_child(label)
		_set_rect(label, Rect2(74, spec[1], 175, 26))
		if label.name == &"ContractHeading":
			label.add_theme_color_override(&"font_color", Color("#efbb71"))
	var hint := _add_scene_label(action_root, "DepartureHint", Rect2(925, 553, 320, 40), "", 17, Color("#ffdfa4"), 1, 3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dock := _band(action_root, "EquipmentDock", Rect2(24, 602, 509, 78))
	gear_button = _dashboard_button(dock, "Gear", Rect2(7, 0, 190, 74), "装备", _open_arsenal)
	gear_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	gear_button.text = ""
	var equipment_title := Label.new()
	equipment_title.text = "装备"
	equipment_title.add_theme_font_override("font", StationSkin.FONT)
	equipment_title.add_theme_font_size_override("font_size", 24)
	equipment_title.add_theme_color_override("font_color", Color("#e5d7b6"))
	gear_button.add_child(equipment_title)
	_set_rect(equipment_title, Rect2(76, 11, 103, 27))
	equipped_caption = Label.new()
	Art10UISkinKitScript.apply_player_ui_font(equipped_caption, &"readable")
	equipped_caption.add_theme_font_size_override("font_size", 14)
	equipped_caption.add_theme_color_override("font_color", Color("#bbaf92"))
	equipped_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gear_button.add_child(equipped_caption)
	_set_rect(equipped_caption, Rect2(76, 39, 103, 24))
	gear_button.accessibility_name = "装备"
	var warehouse := _dashboard_button(dock, "Warehouse", Rect2(202, 0, 148, 74), "仓库", func(): inventory_window.display("warehouse",current_snapshot))
	var codex := _dashboard_button(dock, "Codex", Rect2(354, 0, 148, 74), "图鉴", func(): _emit_entry(current_model.shortcuts[2]))
	_connect_focus_neighbors(warehouse, codex)
	for x in [199, 352]:
		_add_color_rect(dock, "Seam%d" % x, Rect2(x, 14, 1, 46), Color("#3b4140"))
	_add_clips(dock)
	inventory_window = preload("res://scripts/ui/main_menu/hall_inventory_window.gd").new()
	inventory_window.visible = false
	add_child(inventory_window)
	inventory_window.visibility_changed.connect(func():
		if inventory_window.visible:
			_release_hall_focus()
		else:
			inventory_window.gui_release_focus())
	inventory_window.manage_requested.connect(func(tab: StringName):
		if not bool(current_snapshot.get("run_active", false)):
			_activate_entry({"id": &"briefing", "target": NavigationIntentScript.TARGET_DEPLOY,
				"payload": {"tab": tab, "first_supplies": tab == &"claim"}}))
	inventory_window.equip_requested.connect(func(id: StringName):
		departure_weapon_requested.emit(id)
		inventory_window.data = current_snapshot
		inventory_window.render())



func _update_contract_caption(heading: String, order: String) -> void:
	contract.text = "%s\n%s" % [heading, order]
	var heading_label := contract.get_node("ContractHeading") as Label
	var order_label := contract.get_node("ContractOrder") as Label
	heading_label.text = heading
	order_label.text = order
	var font := order_label.get_theme_font(&"font")
	var font_size := 22
	while font_size > 13 and font.get_string_size(order, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > order_label.size.x:
		font_size -= 1
	order_label.add_theme_font_size_override(&"font_size", font_size)


func _open_arsenal() -> void:
	inventory_window.display("gear",current_snapshot)


func _band(parent: Control, id: String, bounds: Rect2) -> Panel:
	var band := Panel.new()
	band.name = id
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Desk.surface(Desk.IRON, 13)
	band.add_theme_stylebox_override("panel", box)
	parent.add_child(band)
	_set_rect(band, bounds)
	return band


func _add_clips(panel: Control) -> void:
	for bottom in [false, true]:
		var clip := TextureRect.new()
		clip.texture = preload("res://assets/ui/hall_insignia/corner.png")
		clip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(clip)
		clip.size = Vector2(19, 16)
		if bottom:
			clip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
			clip.flip_h = true
			clip.flip_v = true


func _hall_skin(button: Button, id: String) -> void:
	if id == "deploy":
		Desk.button_face(button, false, true)
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var plate := button.get_theme_stylebox(state) as StyleBoxTexture
			if sign_sheet != null and state != &"disabled":
				plate = StyleBoxTexture.new()
				var casting := sign_sheet.region(id)
				plate.texture = casting.atlas
				plate.region_rect = casting.region
				plate.modulate_color = Color(1.11, 1.16, 1.25) if state == &"hover" else (Color(0.86, 0.84, 0.82) if String(state).contains("pressed") else Color.WHITE)
				button.add_theme_stylebox_override(state, plate)
			plate.content_margin_left = 18
			plate.content_margin_right = 18
		return
	var board := id in ["long_term", "briefing"]
	for state in ["normal", "disabled", "hover", "pressed", "hover_pressed"]:
		var box: StyleBox
		if board:
			var plank := StyleBoxTexture.new()
			if id == "briefing":
				plank.texture = preload("res://assets/ui/art21/main_menu/scene/menu/explore_normal.png")
				plank.content_margin_left = 53
				plank.content_margin_right = 24
				plank.content_margin_bottom = 12
			else:
				plank.texture = preload("res://assets/ui/art21/main_menu/scene/menu/long_term_normal.png")
				plank.content_margin_left = 18
				plank.content_margin_right = 18
				plank.content_margin_top = 14
			if sign_sheet != null:
				var carving := sign_sheet.region(id)
				plank.texture = carving.atlas
				plank.region_rect = carving.region
			plank.modulate_color = Color(1.38, 1.33, 1.16) if state == "hover" else (Color(0.71, 0.68, 0.62) if state.contains("pressed") else Color.WHITE)
			box = plank
		elif id == "CurrentContract":
			box = Desk.surface(Desk.IRON, 12)
			if state == "hover":
				box.modulate_color = Color(1.26, 1.2, 1.10)
		else:
			var flat := StyleBoxFlat.new()
			flat.bg_color = Color("#ddab5736") if state == "hover" else (Color("#080c10aa") if state.contains("pressed") else Color.TRANSPARENT)
			flat.set_corner_radius_all(3)
			box = flat
		if not board:
			box.content_margin_left = 8
			box.content_margin_right = 8
		button.add_theme_stylebox_override(state, box)
	var ink := Color("#ffdd91") if board else Color("#f2e5c8")
	for key in ["font_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_color_override("font_hover_color", Color("#fff5d6"))
	button.add_theme_color_override("font_focus_color", Color("#fff3c1"))
	if board:
		button.add_theme_constant_override("outline_size", 3)
		button.add_theme_color_override("font_outline_color", Color("#27130a"))


func _dashboard_button(parent: Control, id: String, bounds: Rect2, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	StationSkin.style_button(b, &"normal")
	_hall_skin(b, id)
	var insignia := id
	if id == "CurrentContract":
		insignia = "briefing"
	if id in ["Gear", "Warehouse", "Codex", "CurrentContract"]:
		_set_hall_insignia(b, insignia, 58 if id in ["Gear", "Warehouse", "Codex"] else 44)
	b.add_theme_font_size_override("font_size", 22 if id in ["Warehouse", "Codex"] else 18)
	parent.add_child(b)
	_set_rect(b, bounds)
	if action.is_valid():
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.focus_entered.connect(_set_focus_state.bind(StringName(id.to_snake_case())))
		b.pressed.connect(action)
	else:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b



func _set_hall_insignia(button: Button, id: String, width: int) -> void:
	var folder := "salvage_skin" if id in ["exit_game", "settings"] else "hall_insignia"
	button.icon = load("res://assets/ui/%s/%s.png" % [folder, id])
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_theme_constant_override("icon_max_width", width)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("h_separation", 5)


func _build_entry(parent: Control, entry: Dictionary, index: int) -> void:
	var entry_id := StringName(entry.get("id", &""))
	var primary: bool = entry_id == &"deploy"
	var button := MainMenuSignButtonScript.new()
	button.name = "MainMenuEntry_%s" % String(entry_id)
	button.text = "开始游戏" if primary else String(entry.get("label", ""))
	button.tooltip_text = String(entry.get("description", ""))
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rect: Rect2 = [Rect2(925, 600, 320, 80), Rect2(950, 196, 296, 108), Rect2(1025, 291, 201, 85), Rect2(1117, 24, 113, 48), Rect2(1010, 24, 96, 48)][index]
	if entry_id == &"briefing": button.text = "出发整备"
	if entry_id == &"long_term": button.text = "回收员成长"
	if entry_id == &"exit_game": button.text = "退出"
	_set_rect(button, rect)
	StationSkin.style_button(button, &"primary" if primary else &"normal")
	button.add_theme_font_size_override("font_size", 31 if primary else 21)
	button.focus_entered.connect(func() -> void: _set_focus_state(entry_id))
	button.pressed.connect(func() -> void: _activate_entry(entry))
	parent.add_child(button)
	_hall_skin(button, String(entry_id))
	_set_hall_insignia(button, String(entry_id), 54 if primary else (34 if index < 3 else 25))
	button.set_meta("hall_entry_width", rect.size.x)
	_fit_hall_entry_copy(button, primary)
	entry_nodes[entry_id] = {"button": button}


func _refresh_ui_scaled_copy() -> void:
	for path in ["MainContentRoot/MainMenuTitle", "SideStatusRoot/MainMenuNoticeTitle", "SideStatusRoot/MainMenuNoticeText"]:
		var label := get_node_or_null(path) as Label
		if label == null:
			continue
		var base := 56 if label.name == &"MainMenuTitle" else (19 if label.name == &"MainMenuNoticeTitle" else 15)
		var cap := 60 if base == 56 else 23
		label.add_theme_font_size_override("font_size", mini(cap, Art10UISkinKitScript.scaled_font_size(base, ui_scale_factor)))
		label.set_meta("runtime_ui_scale_factor", ui_scale_factor)
	for entry_id in entry_nodes:
		var button := _dictionary_from(entry_nodes[entry_id]).get("button") as Button
		if button != null:
			var primary: bool = entry_id == &"deploy"
			_fit_hall_entry_copy(button, primary)
			button.set_meta("runtime_ui_scale_factor", ui_scale_factor)


func _fit_hall_entry_copy(button: Button, primary: bool) -> void:
	var base := 32 if primary else (28 if button.name == &"MainMenuEntry_briefing" else 21)
	var size := mini(40 if primary else 31, Art10UISkinKitScript.scaled_font_size(base, ui_scale_factor))
	var font := button.get_theme_font(&"font")
	var panel := button.get_theme_stylebox(&"normal")
	var available := float(button.get_meta("hall_entry_width", button.size.x))
	available -= panel.get_margin(SIDE_LEFT) + panel.get_margin(SIDE_RIGHT)
	if button.icon != null:
		available -= button.get_theme_constant(&"icon_max_width") + button.get_theme_constant(&"h_separation")
	while size > 12 and font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > available:
		size -= 1
	button.add_theme_font_size_override(&"font_size", size)


func _build_ambient_fx() -> void:
	var floating_root := _root(&"FloatingInfoRoot")
	_register_animation(floating_root, "MainMenuChimneySmoke", Rect2(958, 32, 128, 128), "main_menu.scene.fx.smoke", 4, 1, AMBIENT_PROFILES[&"smoke"])
	_register_animation(floating_root, "MainMenuBirds", Rect2(606, 66, 160, 80), "main_menu.scene.fx.birds", 4, 1, AMBIENT_PROFILES[&"birds"])
	_register_animation(floating_root, "MainMenuFallingLeaves", Rect2(1040, 286, 120, 120), "main_menu.scene.fx.leaves", 4, 1, AMBIENT_PROFILES[&"leaves"])
	# The puddle frames contain a complete stone patch. Mounting them over the
	# integrated master creates a visible pasted rectangle, so they remain
	# prototype-only until the master receives a matching clean plate.


func _build_transition_layer() -> void:
	var overlay_root := _root(&"OverlayRoot")
	transition_texture = ColorRect.new()
	transition_texture.name = "MainMenuSceneTransition"
	transition_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_texture.color = Color(0.018, 0.024, 0.032, 0.0)
	transition_texture.visible = false
	_set_rect(transition_texture, Rect2(0, 0, 1280, 720))
	overlay_root.add_child(transition_texture)


func _index_entries() -> void:
	entry_by_id.clear()
	for raw_entry in _array_from(current_model, "entries"):
		if raw_entry is Dictionary:
			var entry := (raw_entry as Dictionary).duplicate(true)
			entry_by_id[StringName(entry.get("id", &""))] = entry


func _connect_focus_neighbors(warehouse: Button, codex: Button) -> void:
	var deploy: Button = entry_nodes[&"deploy"].button
	var growth: Button = entry_nodes[&"long_term"].button
	var briefing: Button = entry_nodes[&"briefing"].button
	var settings: Button = entry_nodes[&"settings"].button
	var exit_game: Button = entry_nodes[&"exit_game"].button
	# Down and Tab follow the perimeter from departure. Left/right cross the hall by row.
	var order: Array[Button] = [
		deploy, growth, briefing, settings, exit_game, profile_badge, contract, gear_button, warehouse, codex,
	]
	var ring := StationSkin.panel(Color.TRANSPARENT, Color("#ffdfa4"))
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.shadow_color = StationSkin.SURFACE
	ring.shadow_size = 2
	for index in order.size():
		var button := order[index]
		# Keep the press out of the suspended tutorial while BaseButton waits for release.
		button.button_down.connect(button.accept_event)
		button.add_theme_stylebox_override(&"focus", ring)
		button.focus_previous = button.get_path_to(order[index - 1])
		button.focus_next = button.get_path_to(order[(index + 1) % order.size()])
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next
	for row: Array in [
		[exit_game, settings], [profile_badge, briefing], [contract, growth], [gear_button, warehouse, codex, deploy],
	]:
		for index in row.size():
			var button: Button = row[index]
			button.focus_neighbor_left = button.get_path_to(row[maxi(0, index - 1)])
			button.focus_neighbor_right = button.get_path_to(row[mini(row.size() - 1, index + 1)])


func _grab_default_focus() -> void:
	if not page_active or not is_visible_in_tree() or transition_token > 0 or inventory_window.visible:
		return
	if get_viewport().gui_get_focus_owner() == null and entry_nodes.has(&"deploy"):
		entry_nodes[&"deploy"].button.grab_focus()


func _set_focus_state(entry_id: StringName) -> void:
	if not page_active or transition_token > 0:
		return
	current_focus = entry_id
	if not entry_nodes.has(entry_id):
		return
	character_focus_pose_remaining = 0.65
	_update_character_focus_texture()


func _update_character_focus_texture() -> void:
	if character_texture == null or transition_token > 0:
		return
	_apply_lobby_frame(0.0 if reduced_motion else idle_elapsed)


func _apply_lobby_frame(elapsed: float) -> void:
	if lobby_actor != null:
		return
	if character_texture == null or character_idle_frames.is_empty():
		return
	var frame := character_idle_frames[StationCharacterFrames.lobby_frame_index(elapsed)]
	if character_texture.texture != frame:
		character_texture.texture = frame
	character_texture.flip_h = false


func _activate_entry(entry: Dictionary) -> void:
	if not page_active or transition_token > 0:
		return
	var entry_id := StringName(entry.get("id", &""))
	var intent := _intent_from_entry(entry)
	var profile_id := StringName(ENTRY_TRANSITION_PROFILES.get(entry_id, &""))
	if profile_id != &"" and not navigation_transition_requested.get_connections().is_empty():
		navigation_transition_requested.emit(intent, profile_id, entry_id)
		return
	navigation_intent_requested.emit(intent)


func _process(delta: float) -> void:
	if not page_active or not is_visible_in_tree():
		return
	scene_elapsed += delta
	if main_menu_visuals != null:
		main_menu_visuals.advance(delta, reduced_motion)
	if not reduced_motion:
		_update_cloud_drift()
	pose_delta = minf(0.05, delta)
	if return_time >= 0.0:
		_advance_return(pose_delta)
		return
	if transition_active:
		_update_transition(delta)
		return
	if transition_token > 0:
		return
	if not reduced_motion:
		character_focus_pose_remaining = maxf(0.0, character_focus_pose_remaining - delta)
		idle_elapsed += delta * (1.0 + 0.35 * smoothstep(0.0, 0.65, character_focus_pose_remaining))
		if lobby_actor != null:
			lobby_actor.pose(pose_delta, 28.0, 0.0)
		_update_character_focus_texture()
		_update_ambient_motion(delta)
	else:
		for group in animated_groups:
			var motion_node := group.get("node") as TextureRect
			if motion_node != null:
				var reduce_behavior := StringName(group.get("reduce_motion_behavior", &"hide"))
				motion_node.visible = reduce_behavior == &"freeze"
				if reduce_behavior == &"freeze":
					var frozen_frames := group.get("frames", []) as Array
					if not frozen_frames.is_empty():
						motion_node.texture = frozen_frames[0]
	var pulse := 0.30 if reduced_motion else 0.30 + sin(scene_elapsed * 1.65) * 0.025
	if cave_activation_texture != null and cave_activation_texture.visible:
		cave_activation_texture.modulate = Color(1, 1, 1, pulse)
	if company_activation_texture != null and company_activation_texture.visible:
		company_activation_texture.modulate = Color(1, 1, 1, pulse)


func _update_ambient_motion(delta: float) -> void:
	if main_menu_visuals != null:
		return
	for index in range(animated_groups.size()):
		var group := animated_groups[index]
		var node := group.get("node") as TextureRect
		var frames := group.get("frames", []) as Array
		var sequence := group.get("sequence", []) as Array
		if node == null or frames.is_empty() or sequence.is_empty():
			continue

		var cooldown := float(group.get("cooldown", 0.0))
		if cooldown > 0.0:
			cooldown = maxf(0.0, cooldown - delta)
			group["cooldown"] = cooldown
			node.visible = false
			if cooldown <= 0.0:
				node.visible = true
				node.position = group.get("base_position", node.position) as Vector2
			animated_groups[index] = group
			continue

		var kind := StringName(group.get("kind", &"loop"))
		var active_elapsed := float(group.get("active_elapsed", 0.0)) + delta
		group["active_elapsed"] = active_elapsed
		if kind == &"event" or kind == &"event_travel":
			var active_seconds := float(group.get("active_seconds", 1.0))
			if active_elapsed >= active_seconds:
				node.visible = false
				group["active_elapsed"] = 0.0
				group["frame_elapsed"] = 0.0
				group["cursor"] = 0
				group["cooldown"] = float(group.get("cooldown_seconds", 4.0))
				node.position = group.get("base_position", node.position) as Vector2
				animated_groups[index] = group
				continue
			if kind == &"event_travel":
				var progress := clampf(active_elapsed / active_seconds, 0.0, 1.0)
				var eased := smoothstep(0.0, 1.0, progress)
				var base_position := group.get("base_position", node.position) as Vector2
				var travel := group.get("travel", Vector2.ZERO) as Vector2
				node.position = (base_position + travel * eased).round()

		var frame_seconds := maxf(0.05, float(group.get("frame_seconds", 0.30)))
		var frame_elapsed := float(group.get("frame_elapsed", 0.0)) + delta
		var cursor := int(group.get("cursor", 0))
		while frame_elapsed >= frame_seconds:
			frame_elapsed -= frame_seconds
			cursor = (cursor + 1) % sequence.size()
		group["frame_elapsed"] = frame_elapsed
		group["cursor"] = cursor
		var frame_index := int(sequence[cursor])
		if frame_index >= 0 and frame_index < frames.size():
			node.texture = frames[frame_index]
		var alpha_sequence := group.get("alpha_sequence", []) as Array
		var alpha := float(group.get("base_alpha", 1.0))
		if not alpha_sequence.is_empty():
			alpha = float(alpha_sequence[cursor % alpha_sequence.size()])
		node.modulate = Color(1, 1, 1, alpha)
		animated_groups[index] = group


func _update_cloud_drift() -> void:
	for group in animated_groups:
		var kind := StringName(group.get("kind", &"frames"))
		if kind != &"drift_far" and kind != &"drift_near":
			continue
		var node := group.get("node") as TextureRect
		if node == null:
			continue
		var base := group.get("base", Vector2.ZERO) as Vector2
		var speed := 0.075 if kind == &"drift_far" else 0.11
		var amplitude := 2.0 if kind == &"drift_far" else 3.0
		node.position = base + Vector2(round(sin(scene_elapsed * speed) * amplitude), 0)


func _apply_reduced_motion_pose() -> void:
	_update_character_focus_texture()
	for group in animated_groups:
		var node := group.get("node") as TextureRect
		if node == null:
			continue
		var reduce_behavior := StringName(group.get("reduce_motion_behavior", &"hide"))
		node.visible = reduce_behavior == &"freeze"
		if reduce_behavior == &"freeze":
			var frames := group.get("frames", []) as Array
			if not frames.is_empty():
				node.texture = frames[0]
		var kind := StringName(group.get("kind", &"frames"))
		if kind in [&"drift_far", &"drift_near"]:
			node.position = group.get("base", node.position)
	if cave_activation_texture != null and cave_activation_texture.visible:
		cave_activation_texture.modulate = Color(1, 1, 1, 0.30)
	if company_activation_texture != null and company_activation_texture.visible:
		company_activation_texture.modulate = Color(1, 1, 1, 0.30)
	if main_menu_visuals != null:
		main_menu_visuals.advance(0.0, true)


func _finish_navigation_transition() -> void:
	transition_active = false
	if transition_finished_emitted or transition_token <= 0:
		return
	transition_finished_emitted = true
	var finished_token := transition_token
	navigation_transition_finished.emit(finished_token)
	if page_active:
		set_process(not reduced_motion)


func emerge_from_gate() -> void:
	if reduced_motion or lobby_actor == null or not page_active or transition_token > 0:
		return
	_capture_transition_character_state()
	get_tree().call_group(&"station_score", &"gate", false)
	return_time = 0.0
	_advance_return(0.0)


func _advance_return(delta: float) -> void:
	# The first part overlaps the vertical camera move. The actor crosses the
	# threshold only once the doorway has come into view.
	return_time += delta
	var step := smoothstep(0.20, 0.72, return_time)
	_set_station_gate_lift(1.0 - smoothstep(0.42, 0.79, return_time))
	lobby_actor.travel = 1.0 - step
	lobby_actor.pose(delta, lerpf(-8.0, 28.0, step), 4.0 * sin(PI * step))
	for layer in [&"PrimaryActionRoot", &"MainContentRoot"]:
		_root(layer).modulate.a = smoothstep(0.29, 0.58, return_time)
	if return_time >= 0.79:
		_finish_return()


func _finish_return() -> void:
	if return_time < 0.0:
		return
	return_time = -1.0
	_restore_transition_character_state()
	_root(&"PrimaryActionRoot").modulate.a = 1.0
	_root(&"MainContentRoot").modulate.a = 1.0
	_set_station_gate_lift(0.0)
	lobby_actor.travel = 0.0
	lobby_actor.pose(0.0, 28.0, 0.0)


func _apply_transition_pose(pose: Dictionary) -> void:
	if int(pose.get("token", 0)) != transition_token:
		return
	_apply_transition_scene_offset(pose.get("scene_offset", Vector2.ZERO) as Vector2)
	if transition_profile_id in [&"enter_cave", &"descend"]:
		var progress := float(pose.get("progress", 0.0))
		var fade := 1.0 - smoothstep(0.04, 0.48, progress)
		_root(&"PrimaryActionRoot").modulate.a = fade
		_root(&"MainContentRoot").modulate.a = fade
	var overlay_color := pose.get("overlay_color", Color(0.018, 0.024, 0.032, 0.0)) as Color
	overlay_color.a = clampf(float(pose.get("overlay_alpha", 0.0)), 0.0, 1.0)
	var drill_or_resume: bool = transition_entry_id == &"deploy" and (
		bool(current_snapshot.get("run_active", false))
		or not current_snapshot.get("meta_progress_summary", {}).get("tutorial_completed", false)
	)
	if not reduced_motion and not bool(pose.get("reduced_motion", false)) and not drill_or_resume and transition_profile_id in [&"enter_cave", &"descend"]:
		# The lift carries the opened arch into the next room in full view.
		overlay_color.a = 0.0
	if transition_texture != null:
		transition_texture.color = overlay_color
		transition_texture.visible = overlay_color.a > 0.001
	_set_station_gate_lift(float(pose.get("station_gate_lift", 0.0)))
	_apply_activation_alpha(cave_activation_texture, float(pose.get("cave_activation_alpha", 0.0)))
	_apply_activation_alpha(company_activation_texture, float(pose.get("company_activation_alpha", 0.0)))
	if lobby_actor != null:
		var t := float(pose.get("progress", 0.0))
		lobby_actor.travel = float(pose.get("character_travel_progress", 0.0))
		if transition_profile_id == &"enter_cave":
			var speed := 4.45 * smoothstep(0.13, 0.32, t) * (1.0 - smoothstep(0.78, 0.99, t))
			lobby_actor.pose(pose_delta, lerpf(28.0, 173.0, smoothstep(0.035, 0.39, t)), speed)
		else:
			lobby_actor.pose(pose_delta, 28.0, 0.0)
	elif not _apply_front_turn(pose):
		_apply_character_transition_pose(
			StringName(pose.get("character_pose", &"idle")),
			int(pose.get("character_clip_step", 0))
		)
	_apply_character_transition_transform(pose)
	if character_shadow_texture != null and not transition_character_base_state.is_empty():
		var shadow_modulate := transition_character_base_state["shadow_modulate"] as Color
		shadow_modulate.a *= clampf(float(pose.get("shadow_alpha", 1.0)), 0.0, 1.0)
		character_shadow_texture.modulate = shadow_modulate


func _set_station_gate_lift(lift: float) -> void:
	if lobby_actor != null:
		lobby_actor.gate = lift
	elif station_gate_material != null:
		station_gate_material.set_shader_parameter(&"gate_lift", lift)


func _apply_activation_alpha(texture_rect: TextureRect, alpha: float) -> void:
	if texture_rect == null:
		return
	var safe_alpha := clampf(alpha, 0.0, 1.0)
	texture_rect.visible = safe_alpha > 0.001
	texture_rect.modulate = Color(1, 1, 1, safe_alpha)


func _apply_front_turn(pose: Dictionary) -> bool:
	# The 3D lobby uses its own rig. This strip is only used for a full-motion
	# departure in the fallback lobby, keeping the four M3 catalog keys intact.
	if character_texture == null or character_turn_frames.is_empty() or reduced_motion or bool(pose.get("reduced_motion", false)):
		return false
	if pose.get("character_pose", &"idle") != &"walk_dungeon" or not bool(pose.get("character_transition_active", false)):
		return false
	var progress := clampf((float(pose.get("progress", 0.0)) - 0.02) / 0.86, 0.0, 1.0)
	var count := character_turn_frames.size()
	character_texture.texture = character_turn_frames[mini(count - 1, floori(progress * count))]
	character_texture.flip_h = false
	return true


func _apply_character_transition_pose(pose_id: StringName, step: int = 0) -> void:
	if character_texture == null:
		return
	if pose_id in [&"focus_deploy", &"focus_long_term", &"walk_dungeon"] and _apply_character_clip_pose(pose_id, step):
		return
	_apply_lobby_frame(0.0 if reduced_motion else idle_elapsed)


func _apply_character_transition_transform(pose: Dictionary) -> void:
	if character_texture == null or transition_character_base_state.is_empty():
		return
	var base_position := transition_character_base_state.get("position", character_texture.position) as Vector2
	var base_size := transition_character_base_state.get("size", character_texture.size) as Vector2
	var base_scale := transition_character_base_state.get("scale", character_texture.scale) as Vector2
	var base_modulate := transition_character_base_state.get("modulate", character_texture.modulate) as Color
	var base_pivot := transition_character_base_state.get("pivot_offset", character_texture.pivot_offset) as Vector2
	if not bool(pose.get("character_transition_active", false)):
		character_texture.size = base_size
		character_texture.position = base_position
		character_texture.scale = base_scale
		character_texture.modulate = base_modulate
		character_texture.pivot_offset = base_pivot
		return

	var travel_progress := clampf(float(pose.get("character_travel_progress", 0.0)), 0.0, 1.0)
	var travel_offset := (STATION_APPROACH_OFFSET * travel_progress).round()
	var scale_factor := clampf(float(pose.get("character_scale_factor", 1.0)), 0.1, 1.0)
	var alpha := clampf(float(pose.get("character_alpha", 1.0)), 0.0, 1.0)
	# Keep the feet on the same pivot. The full strip has extra transparent
	# margin on both sides so the tail and the held item fit while turning.
	var target_size := base_size
	if character_texture.texture != null and character_texture.texture.get_width() == StationCharacterFrames.TURN_WIDTH:
		target_size.x *= float(StationCharacterFrames.TURN_WIDTH) / StationCharacterFrames.CELL.x
	if not character_texture.size.is_equal_approx(target_size):
		character_texture.size = target_size
	character_texture.pivot_offset = Vector2(target_size.x * 0.5, target_size.y)
	character_texture.position = base_position + travel_offset - Vector2((target_size.x - base_size.x) * 0.5, 0.0)
	character_texture.scale = Vector2(base_scale.x * scale_factor, base_scale.y * scale_factor)
	var tint := base_modulate.lerp(Color("#635974"), smoothstep(0.65, 1.0, travel_progress))
	tint.a = base_modulate.a * alpha
	character_texture.modulate = tint
	if character_shadow_texture != null:
		var shadow_position := transition_character_base_state["shadow_position"] as Vector2
		character_shadow_texture.position = shadow_position + travel_offset


func _load_character_clip(clip_id: StringName) -> void:
	var descriptor := CharacterPresentationCatalogScript.resolve_descriptor(
		character_actor_id,
		character_appearance_id,
		clip_id
	)
	if clip_id == &"walk_dungeon":
		character_turn_frames = StationCharacterFrames.front_turn(displayed_weapon)
	character_clip_descriptors[clip_id] = descriptor
	character_clip_frames[clip_id] = CharacterPresentationCatalogScript.load_frames(descriptor, StationCharacterFrames.front_frame.bind(displayed_weapon))


func _apply_character_clip_pose(clip_id: StringName, step: int = 0) -> bool:
	if character_texture == null:
		return false
	var descriptor := _dictionary_from(character_clip_descriptors.get(clip_id, {}))
	var frames := character_clip_frames.get(clip_id, []) as Array
	var frame := CharacterPresentationCatalogScript.frame_at(frames, descriptor, step)
	if frame == null:
		return false
	character_texture.texture = frame
	character_texture.flip_h = bool(descriptor.get("flip_h", false))
	return true


func _capture_transition_root_positions() -> void:
	transition_root_base_positions.clear()
	for root_name_variant in UILayerContractScript.PAGE_ROOT_ORDER:
		var root_name := StringName(root_name_variant)
		if root_name == &"OverlayRoot" or root_name == &"ModalRoot":
			continue
		var scene_root := get_node_or_null(String(root_name)) as Control
		if scene_root != null:
			transition_root_base_positions[root_name] = scene_root.position
	_capture_transition_character_state()


func _capture_transition_character_state() -> void:
	transition_character_base_state.clear()
	if character_texture == null:
		return
	transition_character_base_state = {
		"position": character_texture.position,
		"size": character_texture.size,
		"scale": character_texture.scale,
		"modulate": character_texture.modulate,
		"pivot_offset": character_texture.pivot_offset,
		"texture": character_texture.texture,
		"flip_h": character_texture.flip_h,
		"shadow_position": character_shadow_texture.position if character_shadow_texture != null else Vector2.ZERO,
		"shadow_modulate": character_shadow_texture.modulate if character_shadow_texture != null else Color.WHITE,
	}


func _apply_transition_scene_offset(scene_offset: Vector2) -> void:
	for raw_root_name in transition_root_base_positions.keys():
		var root_name := StringName(raw_root_name)
		var scene_root := get_node_or_null(String(root_name)) as Control
		if scene_root != null:
			var base_position := transition_root_base_positions[root_name] as Vector2
			scene_root.position = (base_position + scene_offset).round()


func _restore_transition_root_positions() -> void:
	for raw_root_name in transition_root_base_positions.keys():
		var root_name := StringName(raw_root_name)
		var scene_root := get_node_or_null(String(root_name)) as Control
		if scene_root != null:
			scene_root.position = transition_root_base_positions[root_name] as Vector2
	transition_root_base_positions.clear()


func _restore_transition_character_state() -> void:
	if character_texture != null and not transition_character_base_state.is_empty():
		character_texture.size = transition_character_base_state.get("size", character_texture.size) as Vector2
		character_texture.position = transition_character_base_state.get("position", character_texture.position) as Vector2
		character_texture.scale = transition_character_base_state.get("scale", character_texture.scale) as Vector2
		character_texture.modulate = transition_character_base_state.get("modulate", character_texture.modulate) as Color
		character_texture.pivot_offset = transition_character_base_state.get("pivot_offset", character_texture.pivot_offset) as Vector2
		character_texture.texture = transition_character_base_state.get("texture", character_texture.texture) as Texture2D
		character_texture.flip_h = bool(transition_character_base_state.get("flip_h", character_texture.flip_h))
		if character_shadow_texture != null:
			character_shadow_texture.position = transition_character_base_state["shadow_position"] as Vector2
			character_shadow_texture.modulate = transition_character_base_state["shadow_modulate"] as Color
	transition_character_base_state.clear()


func _reset_navigation_transition(restore_focus_owner: bool) -> void:
	var focus_to_restore := transition_origin_focus if transition_token > 0 else current_focus
	_restore_transition_root_positions()
	_restore_transition_character_state()
	_root(&"PrimaryActionRoot").modulate = Color.WHITE
	_root(&"MainContentRoot").modulate = Color.WHITE
	if transition_texture != null:
		transition_texture.color = Color(0.018, 0.024, 0.032, 0.0)
		transition_texture.visible = false
	_set_station_gate_lift(0.0)
	if cave_activation_texture != null:
		cave_activation_texture.modulate = Color(1, 1, 1, 0.30)
	if company_activation_texture != null:
		company_activation_texture.modulate = Color(1, 1, 1, 0.30)
	transition_presenter.reset()
	transition_active = false
	transition_token = 0
	transition_profile_id = &""
	transition_entry_id = &""
	transition_finished_emitted = false
	if lobby_actor != null:
		lobby_actor.travel = 0.0
		lobby_actor.pose(0.0, 28.0, 0.0)
	if entry_nodes.has(focus_to_restore):
		current_focus = focus_to_restore
		_set_focus_state(focus_to_restore)
		if restore_focus_owner and page_active and is_visible_in_tree():
			var button := _dictionary_from(entry_nodes[focus_to_restore]).get("button") as Button
			if button != null and is_instance_valid(button):
				button.grab_focus()


func _update_transition(delta: float) -> void:
	var pose: Dictionary = transition_presenter.advance(delta)
	if not bool(pose.get("ok", false)):
		var failed_token := transition_token
		_reset_navigation_transition(true)
		if failed_token > 0:
			navigation_transition_cancel_requested.emit(failed_token, &"presentation_failed")
		return
	_apply_transition_pose(pose)
	transition_active = not bool(pose.get("complete", false))
	if not transition_active:
		_finish_navigation_transition()


func handle_cancel_event(event: InputEvent) -> bool:
	if not page_active or not is_visible_in_tree():
		return false
	if transition_active:
		if event.is_action_pressed("cancel") or event.is_action_pressed("ui_cancel"):
			var active_token := transition_token
			navigation_transition_cancel_requested.emit(active_token, &"user_cancel")
			if transition_token == active_token:
				cancel_navigation_transition(active_token, true)
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if handle_cancel_event(event):
		get_viewport().set_input_as_handled()
		return
	if not page_active or not is_visible_in_tree() or transition_active or transition_token > 0 or event.is_echo():
		return
	if event.is_action_pressed("menu_shortcut_primary"):
		if _emit_shortcut_index(0):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_shortcut_secondary"):
		inventory_window.display("warehouse",current_snapshot)
		get_viewport().set_input_as_handled()


func _emit_shortcut_index(index: int) -> bool:
	var shortcuts := _array_from(current_model, "shortcuts")
	if index < 0 or index >= shortcuts.size():
		return false
	var raw_shortcut: Variant = shortcuts[index]
	if not (raw_shortcut is Dictionary):
		return false
	_emit_entry((raw_shortcut as Dictionary).duplicate(true))
	return true


func _emit_entry(entry: Dictionary) -> void:
	navigation_intent_requested.emit(_intent_from_entry(entry))


func _intent_from_entry(entry: Dictionary) -> Dictionary:
	var target := StringName(entry.get("target", NavigationIntentScript.TARGET_MAIN_MENU))
	var payload: Dictionary = {}
	var raw_payload: Variant = entry.get("payload", {})
	if raw_payload is Dictionary:
		payload = (raw_payload as Dictionary).duplicate(true)
	if entry.get("id", &"") == &"deploy" and not bool(current_snapshot.get("run_active", false)):
		if supplies_ready:
			payload.merge({"tab":&"claim", "first_supplies":true}, true)
		elif current_snapshot.get("meta_progress_summary", {}).get("tutorial_completed", false):
			payload["tab"] = &"loadout"
	var intent := NavigationIntentScript.make_run(&"main_menu", payload) if target == NavigationIntentScript.TARGET_RUN else NavigationIntentScript.make(
		target,
		&"main_menu",
		payload,
		bool(entry.get("requires_confirm", false))
	)
	return intent


func _register_animation(parent: Control, node_name: String, rect: Rect2, key_prefix: String, frame_count: int, local_z: int, profile: Dictionary = {}) -> TextureRect:
	var frames := _texture_sequence(key_prefix, frame_count)
	if frames.is_empty():
		return null
	var node := _add_texture_from_texture(parent, node_name, rect, frames[0], local_z)
	if node != null:
		var sequence: Array = profile.get("sequence", range(frames.size())) as Array
		var initial_delay := float(profile.get("initial_delay", 0.0))
		var base_alpha := float(profile.get("base_alpha", 1.0))
		var reduce_behavior := StringName(profile.get("reduce_motion_behavior", &"hide"))
		node.visible = reduce_behavior == &"freeze" if reduced_motion else initial_delay <= 0.0
		node.modulate = Color(1, 1, 1, base_alpha)
		animated_groups.append({
			"name": node_name,
			"kind": StringName(profile.get("kind", &"loop")),
			"node": node,
			"frames": frames,
			"sequence": sequence.duplicate(),
			"frame_seconds": float(profile.get("frame_seconds", 0.30)),
			"frame_elapsed": 0.0,
			"cursor": 0,
			"active_elapsed": 0.0,
			"active_seconds": float(profile.get("active_seconds", 0.0)),
			"initial_delay": initial_delay,
			"cooldown": initial_delay,
			"cooldown_seconds": float(profile.get("cooldown_seconds", 0.0)),
			"base_position": rect.position.round(),
			"travel": profile.get("travel", Vector2.ZERO) as Vector2,
			"base_alpha": base_alpha,
			"alpha_sequence": (profile.get("alpha_sequence", []) as Array).duplicate(),
			"reduce_motion_behavior": reduce_behavior,
		})
	return node


func _texture_sequence(prefix: String, frame_count: int) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	for index in range(frame_count):
		var key := StringName("%s.%02d" % [prefix, index])
		var texture := _texture(key)
		if texture != null:
			frames.append(texture)
	return frames


func _texture(visual_key: StringName) -> Texture2D:
	if texture_cache.has(visual_key):
		return texture_cache[visual_key] as Texture2D
	var texture := Art21UIPlacementContractScript.main_menu_scene_texture(visual_key)
	if texture != null:
		texture_cache[visual_key] = texture
	return texture


func _add_texture(parent: Control, node_name: String, rect: Rect2, visual_key: StringName, local_z: int) -> TextureRect:
	return _add_texture_from_texture(parent, node_name, rect, _texture(visual_key), local_z)


func _add_texture_from_texture(parent: Control, node_name: String, rect: Rect2, texture: Texture2D, local_z: int) -> TextureRect:
	if texture == null:
		return null
	var texture_rect := TextureRect.new()
	texture_rect.name = node_name
	texture_rect.texture = texture
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_rect.z_index = local_z
	_set_rect(texture_rect, rect)
	parent.add_child(texture_rect)
	return texture_rect


func _add_scene_label(parent: Control, node_name: String, rect: Rect2, text: String, font_size: int, color: Color, local_z: int, outline_size: int = 2) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = local_z
	label.add_theme_color_override("font_shadow_color", Color(0.06, 0.035, 0.02, 0.82))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	var composition_role := &"body"
	if node_name in ["MainMenuTitle", "MainMenuNoticeHeading", "MainMenuNoticeTitle"]:
		composition_role = &"title"
	elif node_name.begins_with("MainMenuBoardLabel_"):
		composition_role = &"button"
	Art10UISkinKitScript.apply_composition_label(label, composition_role, font_size, color)
	StationSkin.apply_label(label, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if outline_size > 0:
		label.add_theme_color_override("font_outline_color", Color(0.10, 0.055, 0.025, 0.92))
		label.add_theme_constant_override("outline_size", outline_size)
	label.set_meta("runtime_ui_scale_factor", ui_scale_factor)
	_set_rect(label, rect)
	parent.add_child(label)
	return label


func _add_color_rect(parent: Control, node_name: String, rect: Rect2, color: Color) -> ColorRect:
	var color_rect := ColorRect.new()
	color_rect.name = node_name
	color_rect.color = color
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(color_rect, rect)
	parent.add_child(color_rect)
	return color_rect


func _add_focus_outline(parent: Control, node_name: String, rect: Rect2, local_z: int) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = local_z
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(1.0, 0.76, 0.32, 0.78)
	style.set_border_width_all(2)
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	style.shadow_color = Color(0.98, 0.58, 0.14, 0.22)
	style.shadow_size = 3
	panel.add_theme_stylebox_override("panel", style)
	_set_rect(panel, rect)
	parent.add_child(panel)
	return panel


func _apply_transparent_button_style(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0))
	button.add_theme_color_override("font_focus_color", Color(1, 1, 1, 0))


func _layout_rect(element_id: StringName, active_focus: StringName = &"") -> Rect2:
	return MainMenuLayoutContractScript.rect(element_id, LOGICAL_VIEWPORT_SIZE, active_focus)


func _entry_component_rect(entry_id: StringName, component_id: StringName, state: StringName = &"normal") -> Rect2:
	var active_focus := entry_id if state == &"focused" else &""
	var element_id := StringName("entry.%s.%s" % [String(entry_id), String(component_id)])
	var rect := _layout_rect(element_id, active_focus)
	if state == &"pressed":
		rect.position += Vector2(2, 2)
	return rect


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position.round()
	control.size = rect.size.round()


func _array_from(source: Dictionary, key: String) -> Array:
	var raw: Variant = source.get(key, [])
	if raw is Array:
		return (raw as Array).duplicate(true)
	return []


func _dictionary_from(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(false)
	return {}
