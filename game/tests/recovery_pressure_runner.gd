extends SceneTree
## Exposure is paid for a first visit only. High pressure is a reason to
## head home, never an additional chance of failure at the exit.
const Surface := preload("res://scripts/ui/run_surface/run_surface.gd")
const Model := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Protocol := preload("res://scripts/core/run/protocol_service.gd")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")
const InputProfile := preload("res://scripts/core/input/runtime_input_profile.gd")
var checks := 0
var failures := {}


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, id: String) -> void:
	checks += 1
	if not ok:
		failures[id] = int(failures.get(id, 0)) + 1


func _run() -> void:
	InputProfile.install()
	var hud := Surface.new()
	root.add_child(hud)
	hud.build()
	var room := {
		"current_room": &"Normal", "mode": &"formal", "run_active": true,
		"hp": 8, "max_hp": 100, "power": 24, "run_id": "lamp",
		"run_start_config": {"difficulty": &"normal"},
		"adjacent_mines": 0, "position": Vector2i(2, 2)
	}
	for res in [&"1280x720", &"1600x900", &"1920x1080"]:
		for scale_value in [1.0, 1.25, 1.5]:
			var profile := Profiles.profile_for_resolution(res)
			profile.ui_scale_factor = scale_value
			hud.set_ui_scale_factor(scale_value)
			hud.apply_layout_profile(profile)
			var seen := {}
			for amount: int in [0, 19, 20, 39, 40, 59, 60, 79, 80, 100]:
				room.pressure = amount
				room.protocol_level = Protocol.level_for_pressure(amount)
				hud.apply_surface_model(Model.build(room, null, profile, {}))
				await process_frame
				var body := hud.right_body_label
				var caption := "压力  %d/100" % amount
				_expect(body.text == caption and body.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "pressure not centred")
				var band := hud.protocol_glow_layer.get_global_rect()
				_expect(band.grow(1).encloses(body.get_global_rect()), "band outside number")
				_expect(not band.intersects(hud.right_title_label.get_global_rect()), "band covers protocol")
				_expect(not band.intersects(hud.player_health_hud.get_global_rect()), "band covers health")
				_expect(body.get_minimum_size().x <= body.size.x + 0.5, "pressure caption cropped")
				var rail := hud.protocol_pressure_track
				_expect(absf(rail.size.x - body.size.x) < 1.0, "rail out of line")
				_expect(is_equal_approx(hud.protocol_pressure_fill.size.x, rail.size.x * amount / 100.0), "fill wrong")
				_expect(body.tooltip_text.contains("压力") and body.tooltip_text.contains("协议"), "no explanation")
				seen[hud.protocol_pressure_fill.color] = true
				hud.apply_combat_snapshot(room)
				_expect(body.text == caption and body.tooltip_text.contains("协议"), "combat projection mismatch")
			_expect(seen.size() == 5, "pressure colour bands")
	# Lightweight combat changes omit the run config. Do not revert to normal.
	room.run_start_config.difficulty = &"hell"
	hud.apply_surface_model(Model.build(room, null, hud.current_layout_profile, {}))
	hud.apply_combat_snapshot({"pressure": 60, "protocol_level": 2, "hp": 8, "max_hp": 100})
	_expect(hud.right_body_label.tooltip_text.contains("3 生命"), "forgot difficulty during combat")
	hud.queue_free()
	await process_frame
	room.pressure = 80
	room.protocol_level = 1
	for difficulty: StringName in [&"easy", &"normal", &"hard", &"hell"]:
		room.run_start_config.difficulty = difficulty
		var cost := Protocol.exploration_cost(difficulty, 1)
		var action := str(Model.build(room, null, {}, {}).room_action)
		_expect(action.contains("新房间") and action.contains(str(cost)), "no first-visit advice " + difficulty)
		var modal := Model.extract_modal_text(room)
		_expect(modal.contains("建议撤离") and not modal.contains("极端危险"), "extraction mislabeled")
	room.current_room = &"Exit"
	_expect(str(Model.build(room, null, {}, {}).room_action).contains("信标"), "advice displaced exit")
	room.mode = &"tutorial"
	room.current_room = &"Normal"
	_expect(str(Model.build(room, null, {}, {}).room_action).is_empty(), "practice exemption missing")
	print("RECOVERY_PRESSURE=%s checks=%d errors=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, failures])
	quit(0 if failures.is_empty() else 1)

