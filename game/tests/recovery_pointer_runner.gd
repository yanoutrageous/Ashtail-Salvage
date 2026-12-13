extends SceneTree
## Reproduce the first recovery fight under the live, non-uniform room projection.

const Art := preload("res://scripts/presentation/voxel_a1/voxel_combat_overlay.gd")
const Weapons := preload("res://scripts/gameplay/combat/field_weapons.gd")
const HERO := Vector2(0.81999, 0.414635)
const FOE := Vector2(0.711195, 0.491033)
const WALL := Rect2(0.752, 0.33, 0.009, 0.25)
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures.append(reason)


func _run() -> void:
	# Use real actor cameras and input math without opening or writing a profile.
	# RunScene resolves SettingsManager after the SceneTree autoloads are ready.
	var scene = load("res://scripts/core/run/run_scene.gd").new()
	var room := G41RoomRuntimeView.new()
	root.add_child(room)
	room.position = Vector2(-254.38, 60.96)
	room.scale = Vector2(1.2648, 0.816)
	scene.room_runtime_view = room
	scene.player_controller = scene.PlayerScene.instantiate() as PlayerController
	room.add_child(scene.player_controller)
	scene.player_controller.set_local_position(HERO)
	var art := Art.new()
	room.add_child(art)
	scene.combat_art = art
	room.combat_art = art
	scene.in_run_runtime = G41InRunRuntime.new()
	var sim := G41CombatSimulation.new()
	scene.in_run_runtime.simulation = sim
	sim.start({"player_pos": HERO, "monster_types": [&"rookie_pulse"]})
	var id := String(sim.enemies[0].enemy_id)
	sim.enemies[0].pos = FOE
	sim.previous_enemy_positions[id] = FOE
	sim.player.field_weapon = Weapons.RIFLE
	var frame := sim.build_snapshot()
	frame["field_weapons"] = {"selected": Weapons.RIFLE}
	room.apply_combat_snapshot(frame)
	art.advance(1.0 / 60.0, HERO, Vector2.DOWN, frame)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var world := room.get_global_transform_with_canvas()
	click.position = world * G41RuntimeLayout.local_to_world(FOE) + Vector2(3, -22)
	var aim: Vector2 = scene._pointer_attack_aim(click)
	_check(aim.is_equal_approx(HERO.direction_to(FOE)), "upper body points at the actual enemy position")
	var input := {"allowed": true, "right_edge": INF}
	art.pointer.observe(click, func(at: Vector2) -> bool: return input.allowed and at.x < input.right_edge)
	art.pointer.advance(frame)
	_check(art.pointer.visible and art.pointer._anchor != Vector2.INF and art.pointer._note == "", "clear hover")
	input.allowed = false
	art.pointer.advance(frame)
	_check(not art.pointer.visible and art.pointer._anchor == Vector2.INF, "hover leaked through blocked input")
	input.allowed = true
	art.pointer.advance(frame)
	_check(art.pointer.visible, "stationary hover did not return after a checkpoint")
	frame.arena_obstacles.append(WALL)
	art.pointer.advance(frame)
	_check(art.pointer._note == "有遮挡", "stationary pointer lost cover cue")
	frame.arena_obstacles.clear()
	var original_player: Dictionary = frame.player
	frame.player = {"pos": Vector2(0.06, FOE.y)}
	input.right_edge = click.position.x + 42.0
	art.pointer.advance(frame)
	var label := art.pointer._label
	_check(label.has_area() and label.end.x < click.position.x, "range note stayed behind the HUD")
	frame.player = original_player
	input.right_edge = INF
	art.pointer.observe(InputEventScreenTouch.new(), Callable())
	_check(not art.pointer.visible, "mouse cue survived touch input")
	click.device = InputEvent.DEVICE_ID_EMULATION
	_check(not scene._pointer_attack_aim(click).is_equal_approx(aim), "touch emulation started snapping")
	click.device = 0
	var foe: Dictionary = frame.enemies[0]
	foe.simulation_pos = FOE + Vector2(0.012, 0.01)
	_check(scene._pointer_attack_aim(click).is_equal_approx(HERO.direction_to(foe.simulation_pos)), "interpolated pose replaced simulation position")
	foe.simulation_pos = FOE
	_check(Art.FieldPointer._obstruction(Vector2(0.3, FOE.y), foe, Weapons.AXE, []) == "需靠近", "melee reach")
	_check(Art.FieldPointer._obstruction(Vector2(0.06, FOE.y), foe, Weapons.RIFLE, []) == "普攻射程外", "ranged reach must distinguish a longer skill")
	_check(Art.FieldPointer._obstruction(Vector2(0.47, FOE.y), foe, Weapons.AXE, []) == "", "body radius counts at melee edge")
	_check(not sim.attack_queued and sim.tick_index == 0, "picking must not issue an attack")
	var bar := room.enemy_views[id].health_background as ColorRect
	_check(bar.mouse_filter == Control.MOUSE_FILTER_IGNORE and room.enemy_views[id].health_fill.mouse_filter == Control.MOUSE_FILTER_IGNORE, "health layers consumed gameplay input")
	click.position = bar.get_global_rect().get_center()
	_check(scene._pointer_attack_aim(click).is_equal_approx(aim), "visible health strip identifies its owner")
	var floor_point := FOE + Vector2(0.088, -0.048)
	click.position = world * G41RuntimeLayout.local_to_world(floor_point)
	_check(scene._pointer_attack_aim(click).distance_to(HERO.direction_to(floor_point)) < 0.00002, "transparent sprite margin stole free aim")
	var feet := world * G41RuntimeLayout.local_to_world(FOE)
	_check(art.pointer.enemy_at(feet).get("enemy_id") == id, "uncovered feet")
	frame.player.pos = FOE + Vector2(0, 0.042)
	art.advance(1.0 / 60.0, frame.player.pos, Vector2.RIGHT, frame)
	_check(art.pointer.enemy_at(feet).is_empty(), "selection through the foreground player")
	frame.player.pos = HERO
	_check(sim.queue_player_attack(aim), "explicit click accepted")
	sim.advance_ticks(12)
	_check(sim.enemies[0].hp < sim.enemies[0].max_hp, "upper-body click missed in the real simulation")
	_check(not sim.queue_player_attack(Vector2.UP), "early repeat bypassed cooldown")
	var hp := int(sim.enemies[0].hp)
	sim.advance_ticks(36)
	sim.set_arena_obstacles([WALL])
	_check(sim.queue_player_attack(aim), "explicit blocked click accepted")
	sim.advance_ticks(12)
	_check(sim.enemies[0].hp == hp, "pointer bypassed terrain")
	foe.hp = 0
	art.advance(1.0 / 60.0, HERO, Vector2.DOWN, frame)
	_check(art.pointer.enemy_at(bar.get_global_rect().get_center()).is_empty(), "stale target after defeat")
	room.free()
	scene.free()
	for reason in failures:
		push_error(reason)
	print("RECOVERY_POINTER=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)
