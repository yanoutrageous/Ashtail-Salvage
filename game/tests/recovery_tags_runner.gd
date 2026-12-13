extends SceneTree
const Room := preload("res://scripts/gameplay/runtime/g41_room_runtime_view.gd")
const Actor := preload("res://scripts/gameplay/runtime/g41_runtime_actor_view.gd")
const SkinKit := preload("res://scripts/presentation/art10_ui_skin_kit.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var layer := Node2D.new()
	root.add_child(layer)
	var view := Room.new()
	layer.add_child(view)
	for ui: float in [1.0, 1.25, 1.5]:
		SkinKit.set_runtime_ui_scale_factor(ui)
		for size: Vector2 in [Vector2(1.32, 0.82), Vector2(1.25, 0.74), Vector2(1.0, 0.63)]:
			layer.scale = size
			layer.position = Vector2(640, 360) * (Vector2.ONE - size)
			var target := Vector2(0.71, 0.49)
			var hero := Vector2(0.72, 0.34)
			_check_fixture(view, hero, [target])
			_check_fixture(view, hero, [target, Vector2(0.79, 0.50)])
			_check_fixture(view, hero, [Vector2(0.61, 0.49), Vector2(0.73, 0.50), Vector2(0.74, 0.60)])
			_check_fixture(view, Vector2(0.47, 0.46), [Vector2(0.43, 0.29), Vector2(0.50, 0.29), Vector2(0.60, 0.24)])
			_check_fixture(view, Vector2(0.50, 0.30), [Vector2(0.50, 0.43)])
			_check_fixture(view, Vector2(0.50, 0.65), [Vector2(0.50, 0.43)])
			_check_fixture(view, hero, [])
	SkinKit.set_runtime_ui_scale_factor(1.0)
	layer.free()
	for failure in failures.slice(0, 8):
		push_error(failure)
	print("RECOVERY_TAGS=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_fixture(view, hero: Vector2, positions: Array) -> void:
	var enemies := []
	for index in positions.size():
		enemies.append({
			"enemy_id": str(index), "enemy_name": ["驻地震胶", "幼体", "诡声蝙蝠"][index],
			"monster_type": [&"slime", &"slimeling", &"bat"][index], "state": &"warning",
			"pos": positions[index], "hp": 13, "max_hp": 25, "enemy_power": 15
		})
	var packet := {"active": true, "door_locked": true, "player": {"pos": hero}, "enemies": enemies}
	view.advance(0.016, hero, packet)
	var before := {}
	for id in view.enemy_views:
		before[id] = view.enemy_views[id].identity_label.get_global_rect()
	view.advance(0.016, hero, packet)
	var reserved: Array[Rect2] = []
	var feet: Vector2 = view.to_global(Actor.local_to_world(hero))
	reserved.append(Rect2(feet - Vector2(18, 43), Vector2(36, 47)))
	for node: Node2D in view.enemy_views.values():
		var foot := node.global_position
		reserved.append(Rect2(foot - Vector2(14, 24), Vector2(28, 26)))
	for id in view.enemy_views:
		var foe = view.enemy_views[id]
		var label := foe.identity_label as Label
		var bar := foe.health_background as ColorRect
		var rect := label.get_global_rect().merge(bar.get_global_rect())
		_require(label.is_visible_in_tree() and bar.is_visible_in_tree(), "missing label")
		_require(label.get_theme_font_size("font_size") * label.get_global_transform().get_scale().y >= 15.8, "tiny text")
		_require(before[id] == label.get_global_rect(), "labels oscillate")
		_require(absf(label.get_global_rect().get_center().x - bar.get_global_rect().get_center().x) < 1.0, "text extends beyond backing")
		_require(label.get_global_rect().end.y <= bar.get_global_rect().position.y + 0.1, "text crosses health bar")
		_require(is_equal_approx(foe.health_fill.size.x / (bar.size.x - 2.0), 13.0 / 25.0), "lost HP ratio")
		_require(bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "bar intercepts combat input")
		for prior in reserved:
			_require(not rect.intersects(prior), "overlap at %s and %s" % [rect, prior])
		reserved.append(rect)
	_require(view.enemy_views.size() == positions.size(), "stale nameplates")


func _require(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)

