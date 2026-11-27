class_name SaveManager
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const SaveSerializerScript = preload("res://core/persistence/save_serializer.gd")
const SaveMigratorScript = preload("res://core/persistence/save_migrator.gd")

const CURRENT_SAVE_VERSION: int = GameStateScript.CURRENT_SAVE_VERSION
const MAX_SLOTS: int = 3

var _save_dir: String = "user://saves"
var simulate_io_failure: bool = false

func _init(p_save_dir: String = "user://saves") -> void:
	_save_dir = p_save_dir
	_ensure_dir()

func get_save_dir() -> String:
	return _save_dir

func _ensure_dir() -> bool:
	var err: Error = DirAccess.make_dir_recursive_absolute(_save_dir)
	return err == OK or DirAccess.dir_exists_absolute(_save_dir)

func _slot_path(slot: int) -> String:
	return _save_dir.path_join("slot_%d.sav" % slot)

func _bak1_path(slot: int) -> String:
	return _save_dir.path_join("slot_%d.sav.bak1" % slot)

func _bak2_path(slot: int) -> String:
	return _save_dir.path_join("slot_%d.sav.bak2" % slot)

func _tmp_path(slot: int) -> String:
	return _save_dir.path_join("slot_%d.sav.tmp" % slot)

func _meta_path() -> String:
	return _save_dir.path_join("meta_slots.json")

func save_slot(slot: int, state: RefCounted, now_unix: int = 0) -> Dictionary:
	if slot < 0 or slot >= MAX_SLOTS:
		return GameEnumsScript.result_err("INVALID_SLOT", "err_invalid_slot")
	if simulate_io_failure:
		return GameEnumsScript.result_err("SAVE_IO_ERROR", "err_save_io_failed")
	if not _ensure_dir():
		return GameEnumsScript.result_err("SAVE_IO_ERROR", "err_save_dir_failed")

	var gs: GameState = state as GameState
	if gs == null:
		return GameEnumsScript.result_err("INVALID_STATE", "err_invalid_state")

	var ts: int = now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	gs.save_version = CURRENT_SAVE_VERSION
	gs.last_saved_unix_sec = ts
	var state_dict: Dictionary = gs.to_dict()
	var packed: String = SaveSerializerScript.pack_envelope(state_dict, CURRENT_SAVE_VERSION, ts, gs.claim_nonce)

	var tmp_p: String = _tmp_path(slot)
	var main_p: String = _slot_path(slot)
	var bak1_p: String = _bak1_path(slot)
	var bak2_p: String = _bak2_path(slot)

	# 1. Write to .tmp
	var wf: FileAccess = FileAccess.open(tmp_p, FileAccess.WRITE)
	if wf == null:
		return GameEnumsScript.result_err("SAVE_IO_ERROR", "err_save_write_failed")
	wf.store_string(packed)
	wf.flush()
	wf.close()

	# 2. Re-open and verify SHA-256 integrity of .tmp before touching live slot
	var rf: FileAccess = FileAccess.open(tmp_p, FileAccess.READ)
	if rf == null:
		DirAccess.remove_absolute(tmp_p)
		return GameEnumsScript.result_err("SAVE_VERIFY_ERROR", "err_save_verify_failed")
	var read_back: String = rf.get_as_text()
	rf.close()
	var check: Dictionary = SaveSerializerScript.unpack_and_verify(read_back)
	if not bool(check.get("ok", false)):
		DirAccess.remove_absolute(tmp_p)
		return GameEnumsScript.result_err("SAVE_VERIFY_ERROR", "err_save_verify_failed", check)

	# 3. Rotate backups: bak1 -> bak2, main -> bak1
	if FileAccess.file_exists(bak1_p):
		if FileAccess.file_exists(bak2_p):
			DirAccess.remove_absolute(bak2_p)
		DirAccess.rename_absolute(bak1_p, bak2_p)
	if FileAccess.file_exists(main_p):
		DirAccess.rename_absolute(main_p, bak1_p)

	# 4. Atomic rename .tmp -> main
	var ren_err: Error = DirAccess.rename_absolute(tmp_p, main_p)
	if ren_err != OK:
		return GameEnumsScript.result_err("SAVE_RENAME_ERROR", "err_save_rename_failed")

	_update_slot_meta(slot, gs, ts)
	return GameEnumsScript.result_ok("SAVED", "msg_saved", {"slot": slot, "saved_at_unix": ts, "save_version": CURRENT_SAVE_VERSION})

func load_slot(slot: int) -> Dictionary:
	if slot < 0 or slot >= MAX_SLOTS:
		return GameEnumsScript.result_err("INVALID_SLOT", "err_invalid_slot")

	var candidates := [
		{"path": _slot_path(slot), "is_backup": false, "source": "primary"},
		{"path": _bak1_path(slot), "is_backup": true, "source": "bak1"},
		{"path": _bak2_path(slot), "is_backup": true, "source": "bak2"},
	]

	var any_file_found: bool = false
	var last_error: String = "SLOT_EMPTY"
	for c in candidates:
		var p: String = str(c["path"])
		if not FileAccess.file_exists(p):
			continue
		any_file_found = true
		var f: FileAccess = FileAccess.open(p, FileAccess.READ)
		if f == null:
			last_error = "READ_ERROR"
			continue
		var raw: String = f.get_as_text()
		f.close()
		var unpacked: Dictionary = SaveSerializerScript.unpack_and_verify(raw)
		if not bool(unpacked.get("ok", false)):
			last_error = str(unpacked.get("code", "CORRUPT"))
			continue
		var migrated: Dictionary = SaveMigratorScript.migrate(unpacked["payload"])
		var gs := GameStateScript.new()
		gs.from_dict(migrated)
		return GameEnumsScript.result_ok("LOADED", "msg_loaded", {
			"slot": slot,
			"state": gs,
			"state_dict": migrated,
			"recovered_from_backup": bool(c["is_backup"]),
			"source": str(c["source"]),
			"original_save_version": int(unpacked.get("save_version", 1)),
		})

	if not any_file_found:
		return GameEnumsScript.result_err("SLOT_EMPTY", "err_slot_empty")
	return GameEnumsScript.result_err("ALL_SAVES_CORRUPT", "err_all_saves_corrupt", {"last_error": last_error})

func export_slot(slot: int) -> String:
	var p: String = _slot_path(slot)
	if not FileAccess.file_exists(p):
		return ""
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var raw: String = f.get_as_text()
	f.close()
	var check: Dictionary = SaveSerializerScript.unpack_and_verify(raw)
	if not bool(check.get("ok", false)):
		return ""
	return Marshalls.utf8_to_base64(raw)

func import_slot(slot: int, payload: String) -> Dictionary:
	if slot < 0 or slot >= MAX_SLOTS:
		return GameEnumsScript.result_err("INVALID_SLOT", "err_invalid_slot")
	var trimmed: String = payload.strip_edges()
	if trimmed.is_empty():
		return GameEnumsScript.result_err("INVALID_IMPORT", "err_invalid_import")
	var raw_json: String = trimmed
	if not trimmed.begins_with("{"):
		var b64_re := RegEx.new()
		b64_re.compile("^[A-Za-z0-9+/]+={0,2}$")
		if trimmed.length() % 4 != 0 or b64_re.search(trimmed) == null:
			return GameEnumsScript.result_err("IMPORT_VERIFY_FAILED", "err_import_corrupt", {"code": "INVALID_BASE64"})
		raw_json = Marshalls.base64_to_utf8(trimmed)
	var unpacked: Dictionary = SaveSerializerScript.unpack_and_verify(raw_json)
	if not bool(unpacked.get("ok", false)):
		# Rollback invariant: invalid import NEVER modifies existing slot!
		return GameEnumsScript.result_err("IMPORT_VERIFY_FAILED", "err_import_corrupt", unpacked)
	var migrated: Dictionary = SaveMigratorScript.migrate(unpacked["payload"])
	var gs := GameStateScript.new()
	gs.from_dict(migrated)
	return save_slot(slot, gs, gs.last_saved_unix_sec)

func reset_slot(slot: int, confirmed: bool) -> Dictionary:
	if slot < 0 or slot >= MAX_SLOTS:
		return GameEnumsScript.result_err("INVALID_SLOT", "err_invalid_slot")
	if not confirmed:
		return GameEnumsScript.result_err("CONFIRMATION_REQUIRED", "warn_reset_confirm_required")
	for p in [_slot_path(slot), _bak1_path(slot), _bak2_path(slot), _tmp_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_remove_slot_meta(slot)
	return GameEnumsScript.result_ok("RESET", "msg_slot_reset", {"slot": slot})

func list_slots() -> Array[Dictionary]:
	var meta: Dictionary = _load_meta()
	var out: Array[Dictionary] = []
	for s in range(MAX_SLOTS):
		var key: String = str(s)
		var exists: bool = FileAccess.file_exists(_slot_path(s)) or FileAccess.file_exists(_bak1_path(s))
		var info: Dictionary = meta.get(key, {})
		out.append({
			"slot": s,
			"exists": exists,
			"stage": int(info.get("stage", 1)),
			"play_time_sec": float(info.get("play_time_sec", 0.0)),
			"saved_at_unix": int(info.get("saved_at_unix", 0)),
			"gold_display": str(info.get("gold_display", "0")),
		})
	return out

func _load_meta() -> Dictionary:
	var mp: String = _meta_path()
	if not FileAccess.file_exists(mp):
		return {}
	var f: FileAccess = FileAccess.open(mp, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

func _update_slot_meta(slot: int, gs: GameState, ts: int) -> void:
	var meta: Dictionary = _load_meta()
	meta[str(slot)] = {
		"stage": int(gs.stages.get("current_stage", 1)),
		"play_time_sec": gs.play_time_sec,
		"saved_at_unix": ts,
		"gold_display": gs.resources.get("gold").format("ko") if gs.resources.has("gold") else "0",
	}
	var f: FileAccess = FileAccess.open(_meta_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(SaveSerializerScript.canonical_json(meta))
		f.close()

func _remove_slot_meta(slot: int) -> void:
	var meta: Dictionary = _load_meta()
	meta.erase(str(slot))
	var f: FileAccess = FileAccess.open(_meta_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(SaveSerializerScript.canonical_json(meta))
		f.close()
