extends SceneTree

const Meta := preload("res://scripts/core/save/meta_progress_adapter.gd")
const Save := preload("res://scripts/core/save/save_adapter.gd")
const Checkpoint := preload("res://scripts/core/save/run_checkpoint_service.gd")
const Snapshot := preload("res://scripts/core/run/run_state_snapshot.gd")
const FULL_SEED := 9223372036854775806

var checks := 0
var failures := 0


func _initialize() -> void:
	var home := OS.get_environment("Z2_FORMAL_QA_HOME").replace("\\", "/").simplify_path().trim_suffix("/")
	if not home.is_absolute_path() or not OS.get_user_data_dir().replace("\\", "/").begins_with(home + "/"):
		push_error("Requires isolated Z2_FORMAL_QA_HOME and APPDATA")
		quit(2)
		return
	_test_receipt(42, "terminal_json_v1")
	_test_receipt(FULL_SEED, "terminal_snapshot_v1")
	print("RECOVERY_SIGNATURE %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_receipt(seed_value: int, encoding: String) -> void:
	var meta := Meta.new()
	var path := "user://recovery_signature/%s/meta_progress.json" % encoding
	meta.set_active_profile_path(path, "signature")
	var checkpoint := Checkpoint.new()
	if not _check(meta.initialize_z2_profile().ok and checkpoint.configure(meta, "z2", "z2").ok, "initialize " + encoding):
		return
	var start := {"profile_id": "signature", "run_id": "test", "ruleset_id": "z2", "content_version": "z2",
		"schema_version": 1, "revision": 0, "state": {"turn": 0}}
	if not _check(checkpoint.begin_admission(start).ok, "admit " + encoding):
		return
	var info := {"seed": seed_value, "ratio": 1.2345678901234567, "position": Vector2i(2, 3)}
	var snapshot := {"run_id": "test", "outcome": "Abandoned", "turn": 7,
		"RunResult": {"kind": &"result", "records": [info]}}
	for field in Snapshot.RESULT_ALIASES:
		snapshot[field] = snapshot.RunResult.duplicate(true)
	var before := var_to_bytes(snapshot)
	var result := meta.apply_settlement(snapshot)
	if not _check(result.get("ok", false), "commit " + encoding):
		return
	meta.load_or_create_default()
	if not _check(not meta.write_blocked and meta.data.run_receipts.has("test"), "reload " + encoding):
		return
	var receipt: Dictionary = meta.data.run_receipts.test
	var compact: Dictionary = meta._json_safe(Snapshot.compact_result(snapshot))
	var full: Dictionary = meta._json_safe(snapshot)
	if seed_value == FULL_SEED:
		compact = Snapshot.encode(compact)
		full = Snapshot.encode(full)
	_check(receipt.get("fingerprint_encoding") == encoding, "version " + encoding)
	_check(receipt.fingerprint == Save.json_fingerprint(compact), "only one RunResult " + encoding)
	var disk := FileAccess.get_file_as_string(path)
	_check(meta.apply_settlement(snapshot) == result and var_to_bytes(snapshot) == before, "read-only replay")
	var reordered := snapshot.duplicate(true)
	reordered.SettlementInput.records[0] = {"position": info.position, "ratio": info.ratio, "seed": seed_value}
	var order_before := var_to_bytes(reordered)
	_check(meta.apply_settlement(reordered) == result and var_to_bytes(reordered) == order_before, "one reordered nested dictionary")
	for field in Snapshot.RESULT_ALIASES:
		var changed := snapshot.duplicate(true)
		changed.erase(field)
		_check(meta.apply_settlement(changed).status == "run_receipt_conflict", "missing " + field)
		changed[field] = snapshot.RunResult.duplicate(true)
		changed[field].records[0].seed = seed_value + 1
		_check(meta.apply_settlement(changed).status == "run_receipt_conflict", "adjacent seed in " + field)
		changed[field].records[0].seed = NAN
		_check(meta.apply_settlement(changed).status == "invalid_settlement_payload", "invalid " + field)
	var placeholders := Snapshot.compact_result(snapshot)
	_check(meta.apply_settlement(placeholders).status == "run_receipt_conflict", "literal null aliases")
	var renamed := snapshot.duplicate(true)
	renamed.run_result.kind = "result"
	_check(meta.apply_settlement(renamed).status == "run_receipt_conflict", "type-only alias difference")
	var typed: Array[Dictionary] = [info]
	renamed.run_result = {"kind": &"result", "records": typed}
	_check(meta.apply_settlement(renamed).status == "run_receipt_conflict", "typed alias array")
	for invalid in [INF, Color.RED]:
		var invalid_snapshot := snapshot.duplicate(true)
		for field in ["RunResult"] + Snapshot.RESULT_ALIASES:
			invalid_snapshot[field].records[0].ratio = invalid
		_check(meta.apply_settlement(invalid_snapshot).status == "invalid_settlement_payload", "invalid shared value")
	var changed_turn := snapshot.duplicate()
	changed_turn.turn += 1
	_check(meta.apply_settlement(changed_turn).status == "run_receipt_conflict", "non-aliased field")

	# Original receipts signed all four views, including for a fully compactable result.
	receipt.fingerprint = Save.json_fingerprint(full)
	receipt.erase("fingerprint_encoding")
	if seed_value == FULL_SEED:
		receipt["fingerprint_encoding"] = "run_state_snapshot_v1"
	_check(meta.apply_settlement(snapshot) == result, "legacy replay " + encoding)
	_check(meta.apply_settlement(changed_turn).status == "run_receipt_conflict", "legacy conflict")
	_check(int(meta.data.run_count) == 1 and FileAccess.get_file_as_string(path) == disk, "no replay writes or duplicate rewards")


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("RECOVERY_SIGNATURE_FAIL " + label)
	return ok
