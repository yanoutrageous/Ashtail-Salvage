extends SceneTree

const Schema := preload("res://scripts/core/content/content_delivery_schema.gd")
const Snapshot := preload("res://scripts/core/run/run_state_snapshot.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var context := RunContext.new()
	var idle := context.get_status_snapshot()
	_check(idle.content_definitions.is_empty() and idle.content_definition_count == 0, "idle has no registry")
	context.start_run({
		"id": "query", "seed": 451, "width": 7, "height": 7,
		"profile_fields": {"ruleset_id": "z2", "z2_progression_version": 1},
	})
	_check(context.run_active, "start a Z2 run")
	if context.run_active:
		_check_projections(context)
		_check_terminal(context)
		_check_invalidation(context)
	for failure in failures:
		print("RECOVERY_QUERY_FAIL " + failure)
	print("RECOVERY_QUERY=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_projections(context: RunContext) -> void:
	var before := Snapshot.capture_context(context)
	var query := context.query_facade
	var full := query.get_content_def_snapshot(context)
	var status := context.get_status_snapshot()
	var summaries: Dictionary = status.content_definitions
	var pool: Dictionary = status.ContentPool
	var delivery := query.build_content_delivery_summary(context, status.current_room_detail)
	var diagnostic := query.build_status_snapshot(context, true)
	_check(full == context.content_defs.snapshot() and full["rules.z2"].definition.has("source_sha256"), "full registry remains available")
	var expanded := status.duplicate()
	expanded.content_definitions = full
	expanded.ContentPool = delivery.ContentPool
	expanded.content_delivery_summary_preview = delivery
	_check(diagnostic == expanded, "only registry projections differ in a full status snapshot")
	_check(query.build_result_snapshot(context, true).ContentPool == delivery.ContentPool, "full result diagnostics")
	_check(status.content_definition_count == full.size() and summaries.keys() == full.keys(), "definition IDs and count")
	_check(pool.entry_count == full.size() and pool.entries.size() == pool.entry_count, "pool count and entries")
	_check(Schema.validate_content_pool(pool).ok and pool.no_persistence, "display-only pool")
	_check(pool == status.content_delivery_summary_preview.ContentPool, "pool aliases agree")
	_check(Schema.normalize_content_pool(pool) == delivery.ContentPool and delivery.ContentPool == context.content_defs.content_pool_preview(), "every full entry can be reconstructed")
	_check(status.PoolResultPreview == delivery.PoolResultPreview and status.pool_context_preview == delivery.ContentDeliveryContext, "seed, room and delivery preview")
	_check(status.current_room_detail == query.get_current_room_detail(context), "current room detail")
	_check(status.run_map_snapshot.RunMapState.current_room.schema_kind == &"RoomState", "room annotations stay local")
	for id in full:
		var row: Dictionary = summaries[id]
		var original: Dictionary = full[id]
		var expected := original.duplicate()
		expected.definition = row.definition
		_check(row == expected and not row.definition.is_empty(), "definition envelope and metadata " + id)
		for field in row.definition:
			_check(original.definition.has(field) and row.definition[field] == original.definition[field], "identity " + id + "." + field)
	_check(summaries["item.eq_folding_shovel"].definition.item_id == "eq_folding_shovel" and summaries["loot.search.z2"].definition.channel == "search", "item and loot identity")
	_check(var_to_bytes(summaries).size() * 2 < var_to_bytes(full).size(), "avoid copying full definitions on refresh")
	_check(var_to_bytes(pool).size() * 3 < var_to_bytes(delivery.ContentPool).size(), "avoid repeating default entry previews")
	_check(Snapshot.capture_context(context) == before, "queries have no side effects")
	var expected_pool := pool.duplicate(true)
	var expected_delivery := delivery.duplicate(true)
	pool.entries[0].tags.append("changed")
	summaries["item.eq_folding_shovel"].definition.item_id = "changed"
	delivery.ContentPool.entries[0].content_id = "changed"
	var next := context.get_status_snapshot()
	_check(next.ContentPool == expected_pool and next.content_definitions["item.eq_folding_shovel"].definition.item_id == "eq_folding_shovel", "returned previews cannot corrupt later refreshes")
	_check(query.build_content_delivery_summary(context, next.current_room_detail) == expected_delivery, "full preview isolation")
	_check(query.get_content_def_snapshot(context) == full, "registry isolation")
	var other := context.content_defs.content_delivery_preview({"seed": 593, "run_id": "other"}, false)
	_check(other.PoolResultPreview.DeliveryRollPreview.seed == 593 and other.ContentDeliveryContext.run_id == "other", "delivery context is never cached")


func _check_terminal(context: RunContext) -> void:
	context.complete_extract()
	var result := context.result_snapshot
	_check(context.extracted and result.settlement.outcome == "success", "successful extraction")
	_check(result.RunResult == result.SettlementInput and result.RunResult == result.run_result and result.RunResult == result.settlement_input, "settlement inputs stay complete")
	_check(result.ContentPool == result.content_delivery_summary_preview.ContentPool and result.ContentPool == context.get_status_snapshot().ContentPool, "same projection at terminal")
	var packed := Snapshot.pack_checkpoint(Snapshot.capture_context(context))
	var decoded := Snapshot.unpack_checkpoint(packed)
	var restored := RunContext.new()
	_check(decoded.ok and Snapshot.valid_context(decoded.state) and Snapshot.install_context(restored, decoded.state).ok, "terminal checkpoint validates and restores")
	_check(restored.result_snapshot == result and restored.settlement_result == context.settlement_result, "terminal result and awards round-trip")
	packed.sha256 = "0".repeat(64)
	_check(not Snapshot.unpack_checkpoint(packed).ok, "corrupt checkpoint is rejected")


func _check_invalidation(context: RunContext) -> void:
	var registry := context.content_defs
	var first := context.get_status_snapshot()
	registry.register_content_def("item.eq_folding_shovel", registry.KIND_ITEM, "new", ["new"], {"item_id": "updated"})
	var updated := context.get_status_snapshot()
	_check(updated.content_definition_count == first.content_definition_count and updated.content_definitions["item.eq_folding_shovel"].definition.item_id == "updated", "same-size replacement")
	_check(Schema.normalize_content_pool(updated.ContentPool) == registry.content_pool_preview(), "pool follows revised tags")
	_check(registry.content_delivery_preview().ContentPool == registry.content_pool_preview(), "full cache follows same-size replacement")
	registry.setup_defaults()
	var reset := context.get_status_snapshot()
	_check(not reset.content_definitions.has("rules.z2") and reset.content_definition_count == registry.snapshot().size(), "registry reset")
	_check(Schema.normalize_content_pool(reset.ContentPool) == registry.content_pool_preview(), "default pool after reset")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
