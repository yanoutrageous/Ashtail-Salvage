extends "res://tests/i3r_production_combat_obstacle_journey_runner.gd"

# Use the actual production input, room and checkpoint installation routes.
# Keep the async save complete but uncollected until the short press is over.
func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _frames(12)
	run_scene = main.get_node("RunScene")
	_require(bool(preload("res://tests/z2_legacy_main_fixture.gd").qualify(run_scene).get("ok", false)), "fixture qualification")
	var hall = run_scene.ui_shell.get_node("MainMenuShell")
	run_scene.ui_shell.apply_snapshot(run_scene._shell_snapshot())
	await _click_control(hall.entry_nodes[&"briefing"].button)
	if not await _wait_screen(&"deploy_shell", 12.0):
		_require(false, "Briefing did not reach deployment")
		_finish()
		return
	_require(await _wait_until(func() -> bool: return not run_scene.ui_shell.has_node("StationLift"), 3.0), "station lift did not finish")
	_set_only_fixed_seed(_deploy_page())
	await _click_control(_deploy_page().find_child("DeployPrimaryAction", true, false))
	if not await _wait_screen(&"run", 12.0):
		_require(false, "deploy click did not start the run")
		_finish()
		return
	_require(await _wait_until(func() -> bool: return run_scene.departure == null, 7.0), "minecart did not arrive")
	await _frames(8)
	await _check_field_controls()
	_require(await _transition_room(Vector2i.RIGHT, Vector2i(3, 6), &"Chest"), "real movement did not enter the chest room")
	_require(await _transition_room(Vector2i.UP, Vector2i(3, 5), &"Event"), "real movement did not enter the event room")
	_require(await _transition_room(Vector2i.UP, Vector2i(3, 4), &"Normal"), "real movement did not enter the normal room")
	_require(await _transition_room(Vector2i.LEFT, Vector2i(2, 4), &"Monster"), "real movement did not enter the production monster room")
	_require(await _wait_until(func() -> bool: return _combat_active(), 3.0), "monster-room entry did not start production combat")
	if not _combat_active():
		_finish()
		return

	# Allow the door camera to settle before using a point on the new floor.
	await _frames(35)
	var control = run_scene.runtime_controller
	if not await _wait_until(func(): return not control.has_pending_combat_save(), 4.0):
		_require(false, "entry checkpoint never finished")
		_finish()
		return
	run_scene.set_process(false)
	var rt = run_scene.in_run_runtime
	_require(not run_scene._gameplay_input_blocked() and rt.field_weapons.selected == &"axe", "combat input not ready")
	await _stage()
	_press(KEY_2)
	_require(rt.field_weapons.selected == &"axe", "executed before commit")
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"rifle", "lost tap during save")
	_press(KEY_1)
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"axe", "same tap fired twice")
	await _stage()
	_press(KEY_2)
	_press(KEY_3)
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"scattergun", "last short tap should win")
	_press(KEY_1)
	await _stage()
	_press(KEY_2)
	run_scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"axe", "tap survived loss of focus")
	await _stage()
	_press(KEY_2)
	# The input queue measures monotonic wall time, even in fixed-fps runs.
	OS.delay_msec(230)
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"axe", "old input must expire")
	await _stage()
	run_scene.pending_walk_crossing = {"direction": Vector2i.RIGHT}
	_press(KEY_2)
	run_scene.pending_walk_crossing = {}
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"axe", "crossing input leaked")
	await _stage()
	var original: String = rt.simulation.encounter_id
	rt.simulation.encounter_id = "old"
	_press(KEY_2)
	rt.simulation.encounter_id = original
	run_scene._process(0.0)
	_require(rt.field_weapons.selected == &"axe", "input crossed encounters")
	await _stage()
	_press(KEY_2)
	_press(KEY_ESCAPE)
	_press(KEY_3)
	run_scene._process(0.0)
	_require(run_scene._runtime_modal_is_top(&"pause") and rt.field_weapons.selected == &"axe", "pause did not take precedence")
	if run_scene._runtime_modal_is_top(&"pause"):
		run_scene._continue_from_pause()
	await _stage()
	_click_field(Vector2(75, 60))
	run_scene._process(0.0)
	_require(not rt.simulation.attack_queued, "HUD click became combat input")
	await _stage()
	var at: Vector2 = run_scene.room_runtime_view.get_global_transform_with_canvas() * RuntimeLayoutScript.ROOM_RECT.get_center()
	_require(root.get_visible_rect().has_point(at), "field outside viewport")
	_click_field(at)
	_require(not rt.simulation.attack_queued, "attack before commit")
	run_scene._process(0.0)
	_require(rt.simulation.attack_queued, "lost mouse tap during save")
	rt.simulation._clear_attack_buffer()
	await _stage(false)
	_press(KEY_2)
	run_scene._process(0.0)
	_require(not control.persistence_error.is_empty() and rt.field_weapons.selected == &"axe", "failed save must discard tap")
	_finish()


func _check_field_controls() -> void:
	const Profile := preload("res://scripts/core/input/runtime_input_profile.gd")
	for action in ["attack", "interact", "weapon_skill", "jump", "open_map", "open_ground_loot", "cancel", "pause", "request_extract"]:
		var key := InputEventKey.new()
		key.keycode = Profile.KEY_BINDINGS[action][0]
		key.physical_keycode = key.keycode
		key.shift_pressed = true
		key.pressed = true
		_require(Profile.event_pressed(key, action), "sprint lost " + action)
		key.echo = true
		_require(not Profile.event_pressed(key, action), "auto-repeat " + action)
		key.echo = false
		key.ctrl_pressed = true
		_require(not Profile.event_pressed(key, action), "system shortcut " + action)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.shift_pressed = true
	mouse.pressed = true
	_require(Profile.event_pressed(mouse, &"attack"), "sprint lost mouse attack")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_A
	for action in [&"interact", &"open_ground_loot", &"request_extract"]:
		_require(Profile.event_pressed(pad, action), "missing contextual A for " + action)
	var button: BaseButton = run_scene.run_surface.find_child("RunAction_map", true, false)
	_require(button != null, "no map button")
	await _click_control(button)
	_require(run_scene.map_overlay_panel.visible, "HUD click cancelled")
	await _tap_key(KEY_ESCAPE)
	_require(not run_scene.map_overlay_panel.visible, "map did not close")
	await _tap_key(KEY_SPACE)
	_require(run_scene.player_controller.locomotion_snapshot().airborne, "Space did not jump")
	_require(not run_scene.map_overlay_panel.visible and run_scene.player_controller.input_enabled, "jump re-opened map")
	await _frames(36)


func _stage(ok := true) -> void:
	var control = run_scene.runtime_controller
	_require(not control.has_pending_combat_save(), "unexpected pending write")
	var state: Dictionary = control.capture_authoritative_state()
	var commands: Array[Dictionary] = []
	control._pending_combat_save = {"before": state, "candidate": state.duplicate(true),
		"result": {"ok": true}, "scope": &"combat", "commands": commands}
	var worker := Thread.new()
	control._combat_save_thread = worker
	_require(worker.start(func(): return {"ok": ok}) == OK, "worker failed")
	while worker.is_alive():
		await process_frame


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_deliver(event)


func _click_field(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_deliver(event)


func _deliver(event: InputEvent) -> void:
	if run_scene.runtime_controller.has_pending_combat_save():
		run_scene._input(event)
	else:
		run_scene._unhandled_input(event)


func _finish() -> void:
	if is_instance_valid(main):
		main.free()
	for failure in failures:
		push_error(failure)
	print("RECOVERY_BUFFER=%s inputs=%d" % ["PASS" if failures.is_empty() else "FAIL", parsed_input_count])
	_schedule_quit(0 if failures.is_empty() else 1)

