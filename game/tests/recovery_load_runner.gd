extends SceneTree

const Surface := preload("res://scripts/ui/run_surface/run_surface.gd")
const Model := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")

var checks := 0
var errors := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var hud := Surface.new()
	root.add_child(hud)
	hud.build()
	for res in [&"1280x720", &"1600x900", &"1920x1080"]:
		for factor in [1.0, 1.25, 1.5]:
			var profile := Profiles.profile_for_resolution(res)
			profile.ui_scale_factor = factor
			hud.set_ui_scale_factor(factor)
			hud.apply_layout_profile(profile)
			for used: int in [0, 4, 90, 100, 113]:
				var room := {
					"current_room": &"Normal", "run_active": true, "phase": &"running",
					"position": Vector2i(0, 0), "hp": 20, "max_hp": 100, "power": 20,
					"equipment_used": 6, "equipment_capacity": 120,
					"backpack_used": used, "backpack_capacity": 100,
					"adjacent_mines": 3, "black_coin": 1101, "gold_coin": 108,
					"run_map_snapshot": {"KnownMap": {"width": 13, "height": 13, "public_cells": []}},
				}
				hud.apply_surface_model(Model.build(room, null, profile, {}))
				for f in 4:
					await process_frame
				var geometry := Model.layout_geometry(hud.current_layout_profile)
				var actual := hud.left_rail_art.get_global_rect()
				_check(actual.is_equal_approx(geometry.scanner_rail_rect), "projection mismatch")
				_check(not actual.intersects(geometry.room_stage_rect), "room occlusion")
				_check(actual.grow(-17.5).encloses(hud.minimap_panel.get_global_rect()), "map frame clipping")
				_check(hud.minimap_panel.size.y >= 13 * 13, "dense map less than 13px per tile")
				_check(hud.scanner_detail_label.text.contains("6/120"), "shared gear and consumable load")
				_check(hud.backpack_capacity_label.text.contains("%d/100" % used), "independent loot capacity")
				_check(hud.backpack_capacity_label.text.contains("满") == (used == 100), "full warning")
				_check(hud.backpack_capacity_label.text.contains("超") == (used > 100), "overweight warning")
				var previous := hud.minimap_panel.get_global_rect()
				for label: Label in [hud.mine_risk_label, hud.scanner_legend_label, hud.scanner_detail_label, hud.backpack_capacity_label]:
					var bounds := label.get_global_rect()
					_check(label.is_visible_in_tree(), "missing " + str(label.name))
					_check(actual.encloses(bounds), "outside " + str(label.name))
					_check(bounds.position.y >= previous.end.y, "overlap " + str(label.name))
					_check(label.get_minimum_size().y <= bounds.size.y + 0.1, "height " + str(label.name))
					var font := label.get_theme_font("font")
					var size := label.get_theme_font_size("font_size")
					for line in label.text.split("\n"):
						_check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= label.size.x + 0.2, "clip " + str(label.name))
					previous = bounds
				hud.apply_combat_snapshot({"hp": 4, "max_hp": 100})
				_check(hud.backpack_capacity_label.text.contains("%d/100" % used), "partial snapshot clobbered load")
	hud.apply_surface_model({"first_recovery_drill": true, "map_dimensions": Vector2i(3, 2), "mine_risk": {"count": 1}})
	await process_frame
	_check(hud.minimap_panel.size.y <= hud.minimap_panel.size.x * 0.74, "six-room map wasted space")
	_check(not hud.scanner_legend_label.is_visible_in_tree() and not hud.backpack_capacity_label.is_visible_in_tree(), "drill shows non-persistent ledger")
	_check(hud.mine_risk_label.is_visible_in_tree(), "drill needs the mine count")
	hud.apply_surface_model({"currency_text": "黑币 8 · 金币 11", "map_dimensions": Vector2i(7, 7), "backpack_used": 1, "backpack_capacity": 100})
	await process_frame
	_check(hud.minimap_panel.size.y == hud.minimap_panel.size.x, "standard size not restored")
	_check(hud.scanner_legend_label.is_visible_in_tree() and hud.backpack_capacity_label.is_visible_in_tree(), "ledger not restored")
	hud.queue_free()
	await process_frame
	print("RECOVERY_LOAD=%s checks=%d failures=%s" % ["PASS" if errors.is_empty() else "FAIL", checks, errors])
	quit(0 if errors.is_empty() else 1)


func _check(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		errors[note] = int(errors.get(note, 0)) + 1

