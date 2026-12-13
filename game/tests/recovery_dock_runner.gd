extends SceneTree

const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const Surface := preload("res://scripts/ui/run_surface/run_surface.gd")
const Model := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")
const InputProfile := preload("res://scripts/core/input/runtime_input_profile.gd")
const Gear := preload("res://scripts/gameplay/combat/field_weapons.gd")

var failures: Dictionary = {}
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	InputProfile.install()
	var surface := Surface.new()
	root.add_child(surface)
	surface.build()
	var gear := surface.weapon_panel
	for resolution in [&"1280x720", &"1600x900"]:
		for factor in [1.0, 1.25, 1.5]:
			var profile := Profiles.profile_for_resolution(resolution)
			profile.ui_scale_factor = factor
			surface.set_ui_scale_factor(factor)
			surface.apply_layout_profile(profile)
			var layout := Model.layout_geometry(surface.current_layout_profile)
			var screen := Rect2(Vector2.ZERO, layout.viewport_size)
			for selection in Gear.weapon_ids():
				var melee: bool = selection == Gear.AXE
				var room := {
					"current_room": &"Monster", "run_active": true, "phase": &"combat",
					"position": Vector2i(3, 1), "room_floor_item_count": 1,
					"hp": 19, "max_hp": 100, "power": 20, "run_id": "surveyor",
					"protocol_level": 2, "pressure": 77, "adjacent_mines": 1, "black_coin": 158,
					"search_state_data": {"can_search": false}, "combat_runtime": {"active": true},
					"run_map_snapshot": {"KnownMap": {"width": 7, "height": 7, "public_cells": []}},
				}
				var loadout := Gear.initial_state()
				loadout.selected = selection
				if not melee:
					loadout.magazines[str(selection)] = 0
				surface.apply_surface_model(Model.build(room, null, profile, {}))
				gear.weapon_buttons[selection].button_pressed = true
				surface.apply_field_weapon_snapshot({"field_weapons": loadout, "field_skill": {"block": &"ammo"}})
				for frame in 4:
					await process_frame
				var slots: Array[Rect2] = []
				for id in surface.action_buttons:
					var button: Button = surface.action_buttons[id]
					if not button.is_visible_in_tree():
						continue
					var bounds := button.get_global_rect()
					_check(screen.encloses(bounds) and bounds.size.y >= 44, "shortcut clipped or too short")
					_check(button.get_theme_font_size("font_size") >= 15, "shortcut type smaller than 15")
					_check(not bounds.intersects(gear.get_global_rect()), "shortcuts cover equipment")
					for prev in slots:
						_check(not bounds.intersects(prev), "shortcut overlap")
					slots.append(bounds)
				_check(slots.size() == 6, "mixed combat row must preserve six controls")
				var panel := gear.get_global_rect()
				_check(screen.encloses(panel), "equipment out of view")
				_check(gear.info_button.text.contains("详情") and gear.info_button.size.x >= 42, "equipment info affordance")
				for b in gear.weapon_buttons.values():
					_check(panel.encloses(b.get_global_rect()) and b.size.y >= 34, "switch target too small or clipped")
				_check(gear.weapon_buttons[selection].button_pressed, "selection lost")
				_check(surface.action_buttons[&"combat"].icon == gear.weapon_icon.texture, "attack icon disagrees with selected equipment")
				for id in gear.weapon_buttons.keys():
					var face: StyleBoxTexture = gear.weapon_buttons[id].get_theme_stylebox(&"normal")
					_check(face.texture == (Desk.GOLD if id == selection else Desk.IRON), "click and shortcut disagree about the selection")
				if not melee:
					_check(gear.reload_button.visible and not gear.reload_button.disabled and "R 装填" == gear.reload_button.text and gear.ammunition.text.begins_with("空匣"), "reload not available")
					_check(gear.reload_button.size.y >= 30, "reload target too small")
					_check(gear.skill_hint.text.contains("缺弹"), "missing skill reason")
					_check(gear.skill_hint.get_minimum_size().y <= gear.skill_hint.size.y and not gear.skill_hint.get_global_rect().intersects(gear.reload_button.get_global_rect()), "skill overlaps reload")
					_check(gear.ammunition.text.contains("0/") and gear.ammunition.text.contains("24"), "wrong amount")
					gear.info_button.button_pressed = true
					for frame in 4:
						await process_frame
					_check(screen.encloses(gear.info_card.get_global_rect()), "details outside view")
					_check(not gear.info_card.get_global_rect().intersects(panel), "card covers equipment")
					gear.info_button.button_pressed = false
					loadout.reserve = 0
					surface.apply_field_weapon_snapshot({"field_weapons": loadout, "field_skill": {"block": &"ammo"}})
					_check(gear.reload_button.disabled and gear.reload_button.text == "无备弹", "no reserve")
	surface.queue_free()
	await process_frame
	print("RECOVERY_DOCK=", "PASS" if failures.is_empty() else "FAIL", " checks=", checks, " issues=", failures)
	quit(0 if failures.is_empty() else 1)

func _check(passed: bool, issue: String) -> void:
	checks += 1
	if not passed:
		failures[issue] = failures.get(issue, 0) + 1
