extends SceneTree
## Bound growth by the number of facts, including terminal and cached response replay.
const Snapshot := preload("res://scripts/core/run/run_state_snapshot.gd")
const Runtime := preload("res://scripts/core/run/run_runtime_controller.gd")
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures.append(label)

func _run() -> void:
	var log := RunEventLog.new()
	var items: Array[Dictionary] = [{"instance_id": "floor-1", "item_id": "col_07", "weight": 4}]
	var large := {"rules": "preview".repeat(1024)}
	var reward := {"ok": true, "gold": 12, "items": items, "ground_items": items, "rule_request_id": "test",
		"effects": [large], "produced_effects": [large], "effect_results": [large], "RulePreviewSummary": large,
		"ContentDeliveryPreview": large, "EffectResultPreview": large, "ModifierStackPreview": large}
	var original := var_to_bytes(reward)
	for i in 25:
		var kind := RunEventLog.EVENT_ROOM_SEARCHED if i < 21 else RunEventLog.EVENT_COMBAT_RESOLVED
		var payload := {"reward": reward, "position": Vector2i(i % 7, i / 7), "is_chest": i == 4, "monster_types": ["gel"]}
		var event := log.record_event(kind, str(i), &"player", "room", payload)
		_check(event.sequence == i + 1 and event.payload.position == payload.position and event.payload.monster_types == ["gel"], "room fact")
		var info: Dictionary = event.payload.reward
		_check(info.gold == 12 and info.items == items and info.ground_items == items and info.rule_request_id == "test", "item facts")
		info.items[0].weight = 999
	_check(var_to_bytes(reward) == original and log.events.front().payload.reward.items[0].weight == 4, "mutable event leaked")
	var before := var_to_bytes(log.events).size()
	_check(before < 64000, "journal contains duplicated previews " + str(before))
	var settlement := {"finalized": true, "outcome": &"success", "terminal_facts": {"run_events": log.snapshot()},
		"long_term_gold_gained": 9, "warehouse_items": items, "z2_growth": {"experience": 23}}
	var terminal := log.record_event(RunEventLog.EVENT_SETTLEMENT_COMPLETED, "last", &"player", "finish", {"outcome": &"success", "settlement": settlement})
	_check(not terminal.payload.settlement.has("terminal_facts") and terminal.payload.settlement.long_term_gold_gained == 9, "nested history in settlement event")
	_check(var_to_bytes(terminal).size() < 4000 and settlement.terminal_facts.run_events.size() == 25, "settlement kept recursive journal or lost original facts")
	var roundtrip := Snapshot.unpack_checkpoint(Snapshot.pack_checkpoint({"events": log.snapshot(), "settlement": settlement}))
	_check(roundtrip.ok and var_to_bytes(roundtrip.state.events) == var_to_bytes(log.events), "journal codec roundtrip")
	_cache_replay()
	_test_projection()
	for message in failures:
		push_error(message)
	print("RECOVERY_JOURNAL=", "PASS" if failures.is_empty() else "FAIL", " checks=", count, " bytes=", before)
	quit(0 if failures.is_empty() else 1)

func _test_projection() -> void:
	var rt := Runtime.new()
	var state := rt.capture_authoritative_state()
	var item := {"score": 9007199254740993, "typed": &"test", "tag": "abc".repeat(20000)}
	var result := {"run_id": "sample", "RunResult": item, "run_result": item.duplicate(true),
		"settlement_input": item.duplicate(true), "SettlementInput": item.duplicate(true)}
	state.context.data.result_snapshot = result
	state.receipts["last"] = {"result": {"action_result": {"result_snapshot": result.duplicate(true)}}}
	var expected := var_to_bytes(state)
	var packed: Dictionary = rt.encode_checkpoint_state(state)
	_check(packed.get("byte_count", 0) < expected.size() / 3, "checkpoint includes redundant result copies")
	var restored := Snapshot.unpack_checkpoint(packed)
	_check(restored.ok and var_to_bytes(restored.state) == expected and expected == var_to_bytes(state), "typed aliases, order and input preserved")
	if restored.ok:
		var loaded: Dictionary = restored.state.context.data.result_snapshot
		loaded.run_result.score = 0
		_check(loaded.RunResult.score == item.score and restored.state.receipts.last.result.action_result.result_snapshot.run_result.score == item.score, "expanded aliases must be independent")
	var view: Dictionary = state.duplicate(true)
	view.context.data.result_snapshot = Snapshot.compact_result(result)
	view.receipts.last.result.action_result.result_snapshot = null
	var wrapper := {"state": view, "receipt_id": "last"}
	_check(not Snapshot._unpack_terminal(wrapper.duplicate(true), Snapshot.MAX_CHECKPOINT_BYTES).ok, "expanded length not checked")
	for wrong in ["", "wrong"]:
		var invalid := wrapper.duplicate(true)
		invalid.receipt_id = wrong
		if wrong.is_empty():
			invalid.state.context.data.result_snapshot.erase("SettlementInput")
		var bad := Snapshot.pack_checkpoint(invalid)
		bad.codec = Snapshot.TERMINAL_CODEC
		_check(not Snapshot.unpack_checkpoint(bad).ok, "broken projection accepted")
	var receipt: Dictionary = view.receipts.last.result.action_result
	receipt.result_snapshot = {"extra": 1}
	_check(not Snapshot._unpack_terminal(wrapper, 40000).ok, "alias placeholder overwritten")
	var candidate := state.duplicate(true)
	candidate.context.data.run_started = true
	candidate.context.data["broken"] = INF
	var failure: Dictionary = rt._commit_live_candidate(candidate, {"ok": true}, "receipt", "fingerprint")
	_check(failure.get("status") == &"save_failed" and failure.get("reason") == "checkpoint_encoding_failed", "encoding failure hidden")
	_check(not rt.action_receipts.has("receipt") and rt.transaction_revision == state.revision, "invalid commit advanced")
	result.run_result.typed = "test"
	result.SettlementInput.score -= 1
	var diverged := Snapshot.unpack_checkpoint(rt.encode_checkpoint_state(state))
	_check(diverged.ok and var_to_bytes(diverged.state) == var_to_bytes(state), "nonidentical alias overwritten")
	packed.sha256 = "bad"
	_check(not Snapshot.unpack_checkpoint(packed).ok, "corrupt terminal accepted")
	rt.command_bus.runtime_controller = null
	rt.command_bus.room_resolver.bind_runtime_controller(null)
	rt.in_run_runtime.bind(null)


func _cache_replay() -> void:
	var rt := Runtime.new()
	var payload := {"source_page": "long_term", "action": &"mark_viewed", "view_kind": "history"}
	var request := payload.duplicate()
	request.request_id = "recent"
	var summary := {"xp": 1234, "seed": 9007199254740993, "previous": "history".repeat(50000)}
	var receipt := {"request_id": "recent", "ok": true, "duplicate": false, "result": {"summary": summary, "gold": 53}, "meta_progress_summary": summary}
	rt._store_meta_action_result("recent", payload, receipt)
	var state := rt.capture_authoritative_state()
	_check(var_to_bytes(state.meta_action_cache).size() < 16384, "cache duplicates entire career")
	var encoded := Snapshot.pack_checkpoint(state)
	var copy := Snapshot.unpack_checkpoint(encoded)
	_check(copy.ok and rt.install_authoritative_state(copy.state).ok, "receipt install")
	receipt.duplicate = true
	var replay: Dictionary = rt.execute_meta_action(request)
	_check(replay == receipt, "response after reload")
	if replay == receipt:
		replay.result.summary.xp = -7
		_check(rt.execute_meta_action(request) == receipt, "mutable response leaked")
	request.view_kind = "codex"
	_check(rt.execute_meta_action(request).status == &"request_id_conflict", "conflicting request accepted")
	rt.command_bus.runtime_controller = null
	rt.command_bus.room_resolver.bind_runtime_controller(null)
	rt.in_run_runtime.bind(null)

