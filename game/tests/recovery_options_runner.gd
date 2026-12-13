extends SceneTree

const Shell := preload("res://scripts/ui/app_shell/app_shell.gd")

class PreviewDisplay:
	extends RefCounted

	func apply_settings(_values: Dictionary, _size: Vector2i) -> bool:
		return true


var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	# Inject before the autoload enters the tree. No real display changes or player settings.
	var manager := root.get_node("SettingsManager")
	manager.display_adapter = PreviewDisplay.new()
	manager.store_path = "user://recovery_options_%d.cfg" % Time.get_ticks_usec()
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	var shell := Shell.new()
	root.add_child(shell)
	shell.build()
	await _settle()
	var manager = shell.get_bound_settings_manager()
	var panel = shell.get_settings_panel()
	var source := shell.get_main_page().get_node("PrimaryActionRoot/MainMenuEntry_settings") as Button
	var tabs := panel.find_child("SettingsSections", true, false) as HBoxContainer
	var scroll := panel.find_child("SettingsFieldScroll", true, false) as ScrollContainer
	var master: HSlider = panel.master_volume_slider
	var original: Dictionary = manager.get_applied_settings()
	source.grab_focus()
	_check(shell.show_settings(), "open settings")
	await _settle()
	_check(panel.window_mode_option.has_focus(), "initial display focus")
	await _click(panel.reset_button)
	_check("默认" in panel.status_label.text and "生效" not in panel.status_label.text, "defaults already applied")
	panel.close_button.grab_focus()
	_key(KEY_TAB)
	_check(tabs.get_child(0).has_focus(), "Tab leaves settings after Close")
	tabs.get_child(0).grab_focus()
	_key(KEY_TAB, true)
	_check(panel.close_button.has_focus(), "Shift+Tab leaves settings before first tab")
	panel.window_mode_option.grab_focus()
	_key(KEY_UP)
	_check(tabs.get_child(0).has_focus(), "Up from display mode must reach the active tab")
	tabs.get_child(0).grab_focus()
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _settle()
	_check(master.is_visible_in_tree(), "Right and Enter open audio")
	_key(KEY_DOWN)
	_check(master.has_focus(), "Down from audio tab must reach master volume")
	master.grab_focus()
	var selected_ink: Color = panel.master_volume_value_label.get_theme_color("font_color")
	_key(KEY_LEFT)
	_check(master.value == 75 and panel.master_volume_value_label.text == "75%", "slider keyboard step")
	_check("舍弃" in panel.status_label.text, "unapplied volume warning")
	_key(KEY_RIGHT)
	_check(master.value == 80 and "舍弃" not in panel.status_label.text, "restored volume is clean")
	_key(KEY_TAB)
	_check(panel.effects_volume_slider.has_focus(), "Tab reaches effects after editing master")
	_check(panel.master_volume_value_label.get_theme_color("font_color") != selected_ink and
		panel.effects_volume_value_label.get_theme_color("font_color") == selected_ink, "volume highlight did not follow focus")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(not panel.haptics_enabled_check.button_pressed and "舍弃" in panel.status_label.text, "Enter toggles haptics")
	_key(KEY_ENTER)
	_check(panel.haptics_enabled_check.button_pressed and "舍弃" not in panel.status_label.text, "toggle restored")
	for scale in [1.0, 1.25, 1.5]:
		shell.set_ui_scale_factor(scale)
		for index in [0, 1]:
			await _click(tabs.get_child(index))
			_check(not scroll.get_v_scroll_bar().visible, "cropped settings at scale %s tab %d" % [scale, index])
			var last: Control = panel.ui_scale_option if index == 0 else panel.reduce_motion_check
			_check(last.is_visible_in_tree() and scroll.get_global_rect().encloses(last.get_global_rect()), "last field clipped")
			_check(panel.status_label.get_line_count() == 1 and panel.status_label.get_theme_font_size("font_size") >=
				last.get_theme_font_size("font_size"), "status should fit one line at field size")
	await _click(master, 0.005)
	_check(master.value == 0 and panel.master_volume_value_label.text == "0%", "mouse mute")
	_check(master.get_theme_constant("center_grabber") == 0, "mute thumb extends past the scroll clip")
	await _click(panel.music_volume_slider, 0.998)
	_check(panel.music_volume_slider.value == 100, "mouse maximum")
	await _click(tabs.get_child(2))
	_check("舍弃" in panel.status_label.text, "tab switch hides pending changes")
	await _click(panel.close_button)
	_check(source.has_focus(), "Close must return to the settings entry")
	_check(manager.get_applied_settings() == original and manager.get_transaction_state() == &"idle", "Close committed edits")

	source.grab_focus()
	_check(shell.show_settings(), "reopen settings")
	await _settle()
	_check(master.value == 80 and panel.music_volume_slider.value == 65, "discarded values on reopen")
	panel.resolution_option.grab_focus()
	_key(KEY_ENTER)
	await _settle()
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _settle()
	_check(panel.resolution_option.selected == 1, "keyboard selection in the dropdown")
	await _click(tabs.get_child(1))
	await _click(panel.apply_button)
	_check(manager.is_confirmation_pending() and panel.confirm_button.has_focus(), "display preview from audio")
	_key(KEY_TAB)
	_check(panel.revert_button.has_focus(), "Tab reaches revert")
	_key(KEY_TAB)
	_check(panel.confirm_button.has_focus(), "Tab left the display confirmation")
	panel.revert_button.grab_focus()
	_key(KEY_ENTER)
	await _settle()
	_check(master.has_focus() and master.is_visible_in_tree(), "revert lost the active audio field")
	_check("恢复" in panel.status_label.text and manager.get_applied_settings() == original, "revert message or values lost")
	await _click(panel.close_button)

	manager.persistence_read_only = true
	_check(shell.show_settings(), "read-only view")
	await _settle()
	_check(panel.window_mode_option.disabled and panel.apply_button.disabled, "read-only display controls")
	await _click(tabs.get_child(1))
	await _click(master, 0.25)
	await _click(panel.haptics_enabled_check)
	_check(master.value == 80 and panel.haptics_enabled_check.button_pressed, "read-only audio edits")
	await _click(panel.close_button)
	shell.queue_free()
	await _settle()
	for failure in failures:
		push_error(failure)
	print("RECOVERY_OPTIONS=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _settle() -> void:
	for frame in 3:
		await process_frame


func _key(key: Key, shift := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)


func _click(control: Control, ratio := 0.5) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size * Vector2(ratio, 0.5))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)
	await _settle()
