extends SceneTree

const Kit := preload("res://scripts/presentation/art10_ui_skin_kit.gd")

var issues := 0
var refreshes := 0
var observed_size := -1


func _initialize() -> void:
	var previous := Kit.runtime_ui_scale_factor()
	var theme := Kit.player_ui_theme()
	theme.changed.connect(_on_theme_changed)
	for scale in [1.0, 1.25, 1.5, 1.5, 1.0, 1.0]:
		var changed := not is_equal_approx(Kit.runtime_ui_scale_factor(), scale)
		refreshes = 0
		observed_size = -1
		Kit.set_runtime_ui_scale_factor(scale)
		_check(is_same(Kit.player_ui_theme(), theme), "theme bindings lost")
		_check(refreshes == int(changed), "scale %.2f issued %d notifications" % [scale, refreshes])
		if changed:
			_check(observed_size == Kit.scaled_font_size(Kit.font_size(&"body")), "stale size during notification")
		_check(theme.get_font_size(&"font_size", &"MenuButton") == Kit.scaled_font_size(Kit.font_size(&"button")), "button size")
		_check(theme.get_font_size(&"normal_font_size", &"RichTextLabel") == Kit.scaled_font_size(Kit.font_size(&"body")), "rich text size")
		_check(is_equal_approx(theme.get_meta("runtime_ui_scale_factor"), scale), "cached scale")
	theme.changed.disconnect(_on_theme_changed)
	Kit.set_runtime_ui_scale_factor(previous)
	print("RECOVERY_SCALE %s changes=6 failures=%s" % ["PASS" if not issues else "FAIL", issues])
	quit(1 if issues else 0)


func _on_theme_changed() -> void:
	refreshes += 1
	observed_size = Kit.player_ui_theme().get_font_size(&"normal_font_size", &"RichTextLabel")


func _check(condition: bool, note: String) -> void:
	if not condition:
		issues += 1
		push_error(note)

