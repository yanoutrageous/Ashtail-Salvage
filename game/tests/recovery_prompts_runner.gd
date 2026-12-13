extends SceneTree
const WorldCard := preload("res://scripts/gameplay/interaction/g41_world_context_popup.gd")
const Model := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Runtime := preload("res://scripts/core/run/z2_event_runtime.gd")
const Layout := preload("res://scripts/gameplay/runtime/g41_runtime_layout.gd")
const Profile := preload("res://scripts/core/input/runtime_input_profile.gd")
const UI := preload("res://scripts/presentation/art10_ui_skin_kit.gd")

var checks := 0
var failures := {}


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures[message] = failures.get(message, 0) + 1


func _run() -> void:
	Profile.install()
	var popup := WorldCard.new()
	root.add_child(popup)
	var screen := Vector2(1280, 720)
	var context := {
		"interaction_kind": &"chest", "world_pos": Vector2(686, 296), "player_world_pos": Vector2(570, 341),
		"room_bounds": Layout.context_ui_rect_for_viewport(screen),
		"gameplay_focus_rect": Rect2(333, 105, 715, 464),
		"reserved_rects": [Rect2(0, 0, 285, 720), Rect2(1070, 8, 210, 296)],
	}
	for factor in [1.0, 1.25, 1.50]:
		UI.set_runtime_ui_scale_factor(factor)
		context.interaction_kind = &"chest"
		context.payload = {}
		popup.apply_context(context)
		for frame in 3:
			await process_frame
		_expect(popup.primary_button.text.contains("E") and popup.primary_button.text.contains("箱"), "chest binding missing")
		_expect(not popup.hint_label.is_visible_in_tree() and popup.size.y <= 80 * factor, "chest repeats same hint")
		_expect(absf(popup.get_rect().get_center().x - popup.anchor_world.x) <= 64, "chest CTA detached")
		_place_checks(popup)
		context.interaction_kind = &"event"
		for id in Runtime.event_ids():
			context.payload = {"room_key":"3:4", "event_type":id, "display_title": Runtime.TITLES[id],
				"summary":"靠近后可查看处理方式。"}
			popup.apply_context(context)
			for frame in 3:
				await process_frame
			_expect(popup.primary_button.text.contains("E") and not "处理方式" in popup.primary_button.text, "generic action")
			_expect(not popup.hint_label.visible or not "靠近" in popup.hint_label.text, "event still advises approach")
			_place_checks(popup)
		context.interaction_kind = &"exit"
		context.payload = {"inventory_count": 1, "first_recovery_drill": true, "objective_summary": "教学目标"}
		popup.apply_context(context)
		for frame in 3:
			await process_frame
		_expect(not "教学目标" in popup.hint_label.text and "练习" in popup.hint_label.text, "drill shows placeholder")
		_expect(popup.title_label.get_theme_font_size("font_size") >= 19 * factor, "exit text ignores scale")
		_place_checks(popup)
	var after := {"completed": true, "event_type": "relief"}
	for repeatable in [false, true]:
		after.allow_after_completion = repeatable
		var actions := Model._action_buttons({"run_active": true}, {}, after, &"Event")
		_expect(actions[0].enabled == repeatable, "event action disagrees with completed status")
		var door := Model._room_action({"run_active": true}, &"Event", {}, after, false)
		_expect(not door.is_empty(), "next step missing after event")
	UI.set_runtime_ui_scale_factor(1.0)
	popup.queue_free()
	await process_frame
	print("RECOVERY_PROMPTS=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, failures])
	quit(0 if failures.is_empty() else 1)


func _place_checks(popup: Control) -> void:
	var rect: Rect2 = popup.get_meta("placement_rect")
	_expect(popup.get_meta("placement_safe_rect").grow(1.0).encloses(rect), "outside safe rect")
	for reserved in popup.get_meta("reserved_rects"):
		_expect(not rect.intersects(reserved), "HUD covered")
	for actor in ["object_clearance_rect", "player_clearance_rect"]:
		_expect(not rect.intersects(popup.get_meta(actor)), actor)

