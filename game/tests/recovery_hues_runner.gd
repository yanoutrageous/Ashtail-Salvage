extends SceneTree

const Cells := preload("res://scripts/ui/map_shared/map_cell_layer_layout.gd")
const Model := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Surface := preload("res://scripts/ui/run_surface/run_surface.gd")
const InputProfile := preload("res://scripts/core/input/runtime_input_profile.gd")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")
var errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	InputProfile.install()
	var surface := Surface.new()
	root.add_child(surface)
	surface.build()
	var profile := Profiles.profile_for_resolution(&"1280x720")
	surface.apply_layout_profile(profile)
	var tones := {}
	for i in range(9):
		var tone := Cells.count_color(i)
		tones[tone] = true
		var room := {"run_active": true, "phase": &"running", "current_room": &"Normal", "adjacent_mines": i,
			"protocol_level": 5, "hp": 100, "max_hp": 100, "search_state_data": {"can_search": false},
			"run_start_config": {"selected_objective_id": "commission_open_crates", "selected_objective_label": "开箱"},
			"stats": {"chest_rooms": i}, "run_map_snapshot": {"KnownMap": {"width": 7, "height": 7, "public_cells": []}}}
		surface.apply_surface_model(Model.build(room, null, profile, {}))
		await process_frame
		await process_frame
		if tone.get_luminance() < 0.33 or surface.mine_risk_label.get_theme_color("font_color") != tone:
			errors.append("risk " + str(i))
		if surface.room_action.text.contains("走向房门"):
			errors.append("repeated navigation")
		if (i >= 2) != surface.room_title_label.text.contains("待交付"):
			errors.append("commission " + str(i))
	if tones.size() != 9:
		errors.append("ambiguous scan palette")
	surface._update_mine_risk_presentation(-1)
	if surface.mine_risk_label.visible:
		errors.append("revealed hidden risk")
	surface.queue_free()
	await process_frame
	print("RECOVERY_HUES ", "PASS" if errors.is_empty() else "FAIL", " ", errors)
	quit(0 if errors.is_empty() else 1)

