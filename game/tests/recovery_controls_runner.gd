extends SceneTree

# The chest's left collider leaves the avatar at x=0.385. A straight walk
# down from there formerly stalled against the left edge of the exit.
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	for hz in [30, 60, 144]:
		_check_approach(hz, 0.385, &"available", true)
		_check_approach(hz, 0.615, &"available", true)
		_check_approach(hz, 0.360, &"available", false)
		_check_approach(hz, 0.385, &"blocked_flagged", false)
		_check_approach(hz, 0.385, &"blocked_hidden", false)
	_check_jump_queue()
	_check_recovery()
	for failure in failures:
		push_error(failure)
	print("RECOVERY_CONTROLS=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)


func _check_approach(hz: int, x: float, state: StringName, should_pass: bool) -> void:
	var player := PlayerController.new()
	player.set_logical_obstacles([Rect2(0, 0.87, 0.37, 0.13), Rect2(0.63, 0.87, 0.37, 0.13)])
	player.set_door_projections([{
		"body_rect": Rect2(0.425, 0.91, 0.15, 0.06),
		"payload": {"direction": Vector2i.DOWN},
		"visual_state": state,
	}])
	player.set_local_position(Vector2(x, 0.5))
	var crossed := false
	for frame in hz:
		var result := player.move_local(Vector2.DOWN, 1.0 / hz)
		if result.get("status") == &"transition":
			crossed = result.get("direction") == Vector2i.DOWN
			break
	_expect(crossed == should_pass, "door at %.3f %s %d Hz" % [x, state, hz])
	if not should_pass:
		_expect(is_equal_approx(player.local_pos.x, x), "steered outside a clear entrance")
	player.free()


func _check_jump_queue() -> void:
	var player := PlayerController.new()
	_expect(player.start_jump(), "first jump")
	player.advance_locomotion(0.2, Vector2.ZERO)
	_expect(not player.start_jump(), "midair repeat")
	player.advance_locomotion(0.20, Vector2.ZERO)
	_expect(player.start_jump(), "input just before landing")
	_expect(player.jump_elapsed > 0.38, "buffer must not double-jump")
	player.advance_locomotion(0.08, Vector2.ZERO)
	player.advance_locomotion(0.03, Vector2.ZERO)
	_expect(player.locomotion_snapshot().airborne > 0.0, "queued jump on landing")
	player.reset_locomotion()
	player.start_jump()
	player.advance_locomotion(0.4, Vector2.ZERO)
	player.start_jump()
	player.set_input_enabled(false)
	player.set_input_enabled(true)
	player.advance_locomotion(0.13, Vector2.ZERO)
	_expect(player.locomotion_snapshot().airborne == 0.0, "cancel queued jump on modal")
	player.free()


func _check_recovery() -> void:
	var state := {
		"run_active": true, "run_start_config": {"run_origin": TutorialMapCatalog.FIRST_RECOVERY_ORIGIN},
		"position": Vector2i(2, 0), "room_floor_item_count": 2, "search_state_data": {"searched": true},
	}
	_expect(TutorialService.first_recovery_guide(state).id == &"drill_pickup", "await pickup")
	state.first_recovery_picked_up = true
	_expect(TutorialService.first_recovery_guide(state).id == &"drill_carry", "allow exit with loot remaining")
	state.position = Vector2i(1, 0)
	_expect(TutorialService.first_recovery_guide(state).id == &"drill_return", "keep progress on return")
	state.tutorial_popup = {"id": &"blocking", "blocking": true}
	_expect(TutorialService.first_recovery_guide(state).id == &"blocking", "respect blocking lesson")
	state.run_start_config = {}
	state.tutorial_popup = {}
	_expect(TutorialService.first_recovery_guide(state).is_empty(), "no drill hints outside tutorial")

