extends SceneTree

const NORMAL := Vector2i(1, 1)
const EXIT := Vector2i(2, 1)
const CHEST := Vector2i(3, 1)
const MONSTER := Vector2i(1, 2)
const EVENT := Vector2i(2, 2)

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_exit("skip")
	_test_exit("avoidance")
	_test_cleared_monster()
	_test_entry_failure()
	for failure in failures:
		print("RECOVERY_REVISIT_FAIL ", failure)
	print("RECOVERY_REVISIT=%s checks=%d errors=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _runtime(effect: String) -> RunRuntimeController:
	var r := RunRuntimeController.new()
	var profile := {"ruleset_id": "z2", "z2_progression_version": 1, "content_eligibility": Z2ContentEligibility.freeze_profile({"profile_level": 50})}
	var meta := {"ruleset_id": "z2", "z2_progression_version": 1, "profile_id": "revisit", "run_count": 0, "gold": 0, "talent_flags": ["z2_talent_15"]}
	var prepared: Dictionary
	for seed in range(1, 200):
		prepared = Z2OpeningOffer.execute(meta, "prepare", {"request_id": "prepare"}, seed)
		if effect == "skip" or effect in prepared.offer.candidates:
			break
	var choice := Z2OpeningOffer.execute(prepared.meta, "skip" if effect == "skip" else "choose",
		{"request_id": "choice", "offer_id": prepared.offer.offer_id, "effect_id": effect})
	var offer: Dictionary = choice.meta.z2_opening_offer
	var c: RunContext = r.context
	c.start_run({
		"profile_fields": profile, "active_talent_effects": [Z2TalentCatalog.definition("z2_talent_15")],
		"run_start_config": {"profile_fields": profile, "map_config_id": "classic_7x7_simple", "difficulty": "simple", "z2_opening_offer": offer},
		"manual_map": {"spawn": Vector2i(0, 1), "mines": [Vector2i(1, 0)], "chests": [CHEST],
			"exits": [{"pos": EXIT, "exit_id": &"only_exit"}], "monsters": [MONSTER], "events": [EVENT]},
	})
	_check(Z2SupplyRuntime.on_departure(c, []).ok and Z2OpeningRuntime.admit_departure(c, offer).ok, "departure " + effect)
	_check(r.command_bus.room_resolver.enter_room(c).ok, "spawn " + effect)
	return r


func _walk(r: RunRuntimeController, target: Vector2i) -> void:
	var result: Dictionary = r.command_bus.dispatch(&"attempt_room_transition", {"direction": target - r.context.get_current_pos()})
	_check(result.ok and result.status == &"moved" and r.context.get_current_pos() == target, "walk to " + str(target))


func _test_exit(effect: String) -> void:
	var r := _runtime(effect)
	var c: RunContext = r.context
	_walk(r, NORMAL)
	_walk(r, EXIT)
	_check(c.exit_id == &"only_exit" and r.command_bus.dispatch(&"request_extract").ok, "first exit " + effect)
	_check(r.command_bus.dispatch(&"cancel_extract").ok, "cancel extraction")
	_walk(r, CHEST)
	_check(c.current_room_type == &"Chest" and c.current_adjacent_mines == 0, "leave exit for chest")
	var opening: Dictionary = c.z1_event_flags.z2_opening.duplicate(true)
	if effect == "avoidance":
		_check(opening.effect_state.rooms == 3, "three actual new rooms")
	var stats := [c.hp, c.pressure, c.power, c.turn]
	var request := {"pos": EXIT, "action_id": "return"}
	var returned: Dictionary = r.command_bus.dispatch(&"teleport_to_explored", request)
	_check(returned.ok and returned.status == &"teleported" and c.current_pos == EXIT, "map return " + effect)
	_check(c.current_room_type == &"Exit" and c.exit_id == &"only_exit" and c.current_adjacent_mines == 1, "restored exit and mines " + effect)
	_check(r.in_run_runtime.current_room_key == c.cell_key(EXIT), "teleport commits target runtime " + effect)
	_check(stats == [c.hp, c.pressure, c.power, c.turn], "map return has no exploration or walk cost")
	var saved := r.capture_authoritative_state()
	_check(r.command_bus.dispatch(&"teleport_to_explored", request).get("duplicate", false) and r.capture_authoritative_state() == saved, "replayed command is inert")
	var checkpoint: Variant = r.encode_checkpoint_state(saved)
	_release(r)
	r = RunRuntimeController.new()
	c = r.context
	_check(r.restore_checkpoint_state(checkpoint).ok and r.capture_authoritative_state() == saved, "restore in fresh runtime " + effect)
	_check(r.command_bus.dispatch(&"request_extract").ok, "extract after reload " + effect)
	r.command_bus.dispatch(&"cancel_extract")
	_walk(r, CHEST)
	_walk(r, EXIT)
	_check(r.command_bus.room_resolver.can_extract(c) and c.turn == stats[3] + 2, "walk back through door " + effect)
	var visits := c.run_event_log.snapshot().filter(func(e): return e.event_type == RunEventLog.EVENT_ROOM_ENTERED and e.payload.position == EXIT)
	_check(visits.map(func(e): return e.payload.first_visit) == [true, false, false], "one event per actual entry " + effect)
	_check(c.z1_event_flags.z2_opening == opening and [c.hp, c.pressure, c.power] == stats.slice(0, 3), "no repeated opening or exploration " + effect)
	_release(r)


func _test_cleared_monster() -> void:
	var r := _runtime("auto_clear")
	var c: RunContext = r.context
	_walk(r, NORMAL)
	_walk(r, MONSTER)
	_check(c.truth_map.is_cleared(MONSTER) and not r.in_run_runtime.has_active_combat(), "first monster auto-cleared")
	for i in 2:
		_check(r.command_bus.dispatch(&"teleport_to_explored", {"pos": NORMAL}).ok, "return from cleared monster")
		r.in_run_runtime.sync_room(Vector2(0.3, 0.5))
		_check(c.current_room_type == &"Normal" and c.enemy_state.is_empty() and not r.in_run_runtime.has_active_combat(), "no fight in a normal room")
		_walk(r, MONSTER)
		_check(c.current_room_type == &"Monster" and not r.in_run_runtime.has_active_combat(), "cleared room stays cleared")
	_check(c.z1_event_flags.z2_opening.effect_state.clears == 1 and c.pending_gold == 0, "no second clear or reward")
	_release(r)


func _test_entry_failure() -> void:
	var r := _runtime("avoidance")
	var c: RunContext = r.context
	_walk(r, NORMAL)
	_walk(r, EXIT)
	c.z1_event_rooms[c.cell_key(EVENT)] = {"event_type": &"invalid_binding"}
	var before := r.capture_authoritative_state()
	var failed: Dictionary = r.command_bus.dispatch(&"move_by", {"delta": Vector2i.DOWN})
	_check(not failed.ok and failed.reason == "unsupported_saved_event" and r.capture_authoritative_state() == before, "first entry rolls back exploration and opening")
	c.z1_event_rooms[c.cell_key(EVENT)] = {"event_type": &"clock_in"}
	_walk(r, EVENT)
	_walk(r, EXIT)
	_check(r.command_bus.dispatch(&"teleport_to_explored", {"pos": EVENT}).ok and c.event_state.get("event_type") == &"clock_in" and c.z1_event_rooms[c.cell_key(EVENT)].z2_dialogue_visits == 2, "event refreshed on each visit")
	_walk(r, EXIT)
	c.z1_event_rooms[c.cell_key(EVENT)].event_type = &"invalid_binding"
	before = r.capture_authoritative_state()
	for command in [&"move_by", &"attempt_room_transition", &"teleport_to_explored"]:
		var rejected: Dictionary = r.command_bus.dispatch(command, {"delta": Vector2i.DOWN, "direction": Vector2i.DOWN, "pos": EVENT})
		_check(not rejected.ok and rejected.reason == "unsupported_saved_event", "entry rejection reaches " + str(command))
		_check(r.capture_authoritative_state() == before and rejected.produced_events.is_empty(), "no partial commit " + str(command))
	# Direct calls also need a coherent origin without the outer transaction.
	_check(not r.command_bus.move_by(Vector2i.DOWN).ok and r.capture_authoritative_state() == before, "direct walk rollback")
	_check(not r.command_bus.teleport_to_explored(EVENT).ok and r.capture_authoritative_state() == before, "direct teleport rollback")
	_release(r)


func _release(r: RunRuntimeController) -> void:
	r.in_run_runtime.bind(null)
	r.command_bus.bind_runtime_controller(null)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
