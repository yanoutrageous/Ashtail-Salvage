extends SceneTree

const ORDER := [
	"MainMenuEntry_deploy", "MainMenuEntry_long_term", "MainMenuEntry_briefing",
	"MainMenuEntry_settings", "MainMenuEntry_exit_game", "Profile", "CurrentContract",
	"Gear", "Warehouse", "Codex",
]

var checks := 0
var failures: Array[String] = []
var scene
var hall: MainMenuShell


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var home := OS.get_environment("Z2_FORMAL_QA_HOME").replace("\\", "/").simplify_path().trim_suffix("/")
	if not home.is_absolute_path() or not OS.get_user_data_dir().replace("\\", "/").begins_with(home + "/"):
		push_error("Run with fresh, isolated Z2_FORMAL_QA_HOME and APPDATA")
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	scene = main.get_node("RunScene")
	hall = scene.ui_shell.get_main_page()
	await process_frame
	await process_frame
	_check(scene.screen_state == &"main_menu" and not scene.run_context.run_active, "Requires a fresh profile")
	_focus(ORDER[0])
	await _browse()
	if failures.is_empty():
		await _overlays()
	if failures.is_empty():
		await _routes()
	main.queue_free()
	for frame in 4:
		await process_frame
	for failure in failures:
		push_error(failure)
	print("RECOVERY_HALL_FOCUS=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _browse() -> void:
	for index in ORDER.size():
		await _key(KEY_DOWN)
		_focus(ORDER[(index + 1) % ORDER.size()])
		if not failures.is_empty():
			return
	for index in ORDER.size():
		await _pad(JOY_BUTTON_DPAD_UP)
		_focus(ORDER[-1 - index])
	for index in ORDER.size():
		await _key(KEY_TAB)
		_focus(ORDER[(index + 1) % ORDER.size()])
	await _key(KEY_TAB, true)
	_focus("Codex")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_focus("Warehouse")
	await _key(KEY_LEFT)
	_focus("Gear")
	print("BROWSE keyboard, D-pad, Tab and Shift+Tab, failures=", failures.size())


func _overlays() -> void:
	var window := hall.inventory_window
	for source in ["Gear", "Warehouse"]:
		await _pad(JOY_BUTTON_A)
		_check(window.visible and window.gui_get_focus_owner() != null, source + " missing modal focus")
		_check(root.gui_get_focus_owner() == null, source + " retained focus behind inventory")
		await _pad(JOY_BUTTON_B)
		_check(not window.visible and window.gui_get_focus_owner() == null, source + " retained hidden focus")
		_focus(source)
		await _key(KEY_RIGHT)
	_focus("Codex")
	await _key(KEY_RIGHT)
	_focus(ORDER[0])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_focus("MainMenuEntry_long_term")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_focus("CurrentContract")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_focus("MainMenuEntry_long_term")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_focus("MainMenuEntry_settings")
	await _key(KEY_ENTER)
	await _settle()
	_check(scene.screen_state == &"settings_shell" and _focus_inside(scene.ui_shell.settings_page), "settings focus")
	await _key(KEY_ESCAPE)
	_focus("MainMenuEntry_settings")
	await _key(KEY_LEFT)
	_focus("MainMenuEntry_exit_game")
	await _key(KEY_ENTER)
	await _settle()
	_check(scene.ui_shell.exit_confirm_panel.visible and _owner() == "ExitConfirmCancel", "exit did not default to cancel")
	await _key(KEY_TAB)
	_check(_owner() == "ExitConfirmAccept", "Tab escaped exit dialog")
	await _key(KEY_ESCAPE)
	_focus("MainMenuEntry_exit_game")
	print("OVERLAYS gear, warehouse, settings and exit, failures=", failures.size())


func _routes() -> void:
	await _key(KEY_RIGHT)
	for step in 2:
		await _key(KEY_UP)
	_focus("MainMenuEntry_long_term")
	var deploy: Button = hall.entry_nodes[&"deploy"].button
	var motion := InputEventMouseMotion.new()
	motion.position = deploy.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	_check(deploy.is_hovered(), "pointer did not reach departure")
	_focus("MainMenuEntry_long_term")
	await _key(KEY_ENTER)
	await _settle()
	var result: Dictionary = scene.ui_shell.get_navigation_transition_snapshot().last_result
	_check(scene.screen_state == &"long_term_shell" and result.get("commit_count") == 1, "growth route")
	_check(not hall.page_active and not _focus_inside(hall), "growth retained hall focus")
	await _key(KEY_ESCAPE)
	_focus(ORDER[0])
	await _key(KEY_ENTER)
	_check(hall.transition_active, "missing departure transition")
	await _key(KEY_ESCAPE)
	_check(not scene.run_context.run_active and hall.transition_token == 0, "cancel committed departure")
	_focus(ORDER[0])
	await _key(KEY_ENTER)
	await _settle()
	var first_id: String = scene.run_context.run_id
	var popup_id: StringName = scene.run_context.tutorial_popup.get("id", &"")
	_check(scene.screen_state == &"run" and not first_id.is_empty() and not hall.page_active, "default Enter did not depart")
	_check(not _focus_inside(hall), "departure retained hall focus")
	# Return with the tutorial awaiting confirmation. Enter must only resume the run.
	scene._show_main_menu()
	await process_frame
	await process_frame
	_focus(ORDER[0])
	_check(deploy.text.begins_with("继续"), "missing continue action")
	print("CONTINUE action=", deploy.text, " owner=", _owner(), " tutorial=", popup_id)
	await _key(KEY_ENTER)
	await _settle()
	_check(scene.screen_state == &"run" and scene.run_context.run_id == first_id, "Enter did not resume the same run")
	_check(not hall.page_active and not _focus_inside(hall), "resume retained hall focus")
	_check(not popup_id.is_empty() and scene.run_context.tutorial_popup.get("id") == popup_id, "Enter also confirmed the hidden tutorial")
	_check(_owner() == "ConfirmButton", "resume did not restore the tutorial button")
	await _key(KEY_ENTER)
	_check(scene.run_context.tutorial_popup.get("id") != popup_id, "tutorial remained blocked on second Enter")
	print("ROUTES growth, departure and resume, failures=", failures.size())


func _settle() -> void:
	var start := Time.get_ticks_msec()
	var profile := hall.transition_profile_id
	while hall.transition_token > 0 and Time.get_ticks_msec() - start < 3000:
		await process_frame
	await process_frame
	await process_frame
	var status: Dictionary = scene.ui_shell.get_navigation_transition_snapshot()
	_check(not status.busy, "transition timed out: " + String(profile))
	print("TRANSITION ", profile, " screen=", scene.screen_state, " owner=", _owner(), " elapsed_ms=", Time.get_ticks_msec() - start, " token=", status.last_result.token)


func _owner() -> String:
	var owner := root.gui_get_focus_owner()
	return String(owner.name) if owner != null else "<none>"


func _focus_inside(parent: Control) -> bool:
	var owner := root.gui_get_focus_owner()
	return owner != null and parent.is_ancestor_of(owner)


func _focus(expected: String) -> void:
	_check(hall.page_active and _owner() == expected, "Expected %s, got %s" % [expected, _owner()])
	_check(hall.current_focus == expected.trim_prefix("MainMenuEntry_").to_snake_case(), "Stale focus state at " + expected)


func _check(valid: bool, reason: String) -> void:
	checks += 1
	if not valid:
		failures.append(reason)


func _key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	await _tap(event)


func _pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	await _tap(event)


func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	var release := event.duplicate() as InputEvent
	release.set("pressed", false)
	Input.parse_input_event(release)
	await process_frame
	await process_frame
