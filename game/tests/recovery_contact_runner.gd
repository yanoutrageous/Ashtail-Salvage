extends "res://tests/i3r_combat_attack_contract_runner.gd"

const Impacts := preload("res://scripts/presentation/voxel_a1/combat_impacts.gd")
const START := Vector2(0.20, 0.50)
const BLOCK := Rect2(0.283, 0.445, 0.03, 0.11)

var checks := 0


func _run() -> void:
	for weapon in [&"axe", &"rifle", &"scattergun"]:
		_attempt(weapon, Vector2(0.35, 0.50), Rect2(), &"hit")
		_attempt(weapon, Vector2(0.35, 0.50), BLOCK, &"blocked")
		_attempt(weapon, Vector2(0.94, 0.50), Rect2(), &"range")
		_attempt(weapon, Vector2(0.20, 0.67), Rect2(), &"aim")
		_attempt(weapon, Vector2(0.20, 0.67), BLOCK, &"aim")
	# The body, not the centre, defines the edge. A partial hit must not
	# produce a miss prompt even if other pellets clipped a crate.
	_attempt(&"axe", Vector2(0.422, 0.50), Rect2(), &"hit")
	_attempt(&"scattergun", Vector2(0.51, 0.50), Rect2(0.38, 0.52, 0.02, 0.03), &"hit")
	_check_interrupted()
	for failure in failures:
		push_error(failure)
	print("RECOVERY_CONTACT=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _attempt(weapon: StringName, target: Vector2, obstacle: Rect2, expected: StringName) -> void:
	var sim = _stationary_melee_simulation(START, [target], Vector2.RIGHT)
	if obstacle.has_area():
		sim.arena_obstacles.append(obstacle)
	sim.player["field_weapon"] = weapon
	_require(sim.queue_player_attack(), "attack rejected")
	sim.advance_ticks(18)
	var event := _first_event(sim.drain_events(), &"player_attack_resolved")
	_require(not event.is_empty(), "no resolution for %s" % weapon)
	captured_feedback_cues.clear()
	captured_command_feedback.clear()
	RunSceneCommandFeedbackScript.route_combat_attack_resolution(event, "test", &"hit", _capture_feedback_cue, _capture_command_feedback)
	var label := "%s at %s with %s expected %s" % [weapon, target, obstacle, expected]
	if expected == &"hit":
		_require(int(event.get("hit_count", 0)) == 1 and not event.has("miss_reason"), "hit classified as miss " + label)
		_require(captured_feedback_cues.size() == 1 and captured_command_feedback.is_empty(), "unexpected miss prompt " + label)
	else:
		_require(event.get("miss_reason", &"") == expected, "wrong reason " + label)
		_require(captured_feedback_cues.is_empty() and captured_command_feedback.size() == 1, "miss duplicated or silent " + label)
		var result: Dictionary = captured_command_feedback.front() if not captured_command_feedback.is_empty() else {}
		var status := &"attack_occluded" if expected == &"blocked" else &"attack_missed"
		var clue := str({&"range": "靠近", &"aim": "对准", &"blocked": "绕开"}[expected])
		_require(result.get("status") == status and str(result.get("message")).contains(clue), "no helpful prompt " + label)


func _check_interrupted() -> void:
	var sim = _stationary_melee_simulation(START, [Vector2(0.80, 0.50)], Vector2.RIGHT)
	sim.queue_player_attack()
	sim.advance_ticks(1)
	sim._damage_player(3, "impact", &"melee")
	sim.advance_ticks(18)
	var hits := Impacts.new()
	var batch: Array[Dictionary] = []
	batch.assign(sim.drain_events())
	hits.advance(0, batch, {"active": true}, Vector2(600, 350), Vector2.RIGHT)
	_require(hits.marks.size() == 2, "interrupt must show with actual damage")
	if hits.marks.size() == 2:
		_require(hits.marks[0].label.contains("打断") and hits.marks[1].label == "-3", "missing interruption or damage")
		_require(hits.marks[0].lane != hits.marks[1].lane, "damage overlaps interruption")
	hits.advance(0.80, [], {}, Vector2.ZERO, Vector2.DOWN)
	_require(hits.marks.is_empty(), "interruption did not expire")
	hits.free()


func _require(condition: bool, message: String) -> void:
	checks += 1
	super._require(condition, message)

