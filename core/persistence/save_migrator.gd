class_name SaveMigrator
extends RefCounted

const GameStateScript = preload("res://core/state/game_state.gd")

static func migrate(raw_dict: Dictionary) -> Dictionary:
	var data: Dictionary = raw_dict.duplicate(true)
	var ver: int = int(data.get("save_version", 1))
	while ver < GameStateScript.CURRENT_SAVE_VERSION:
		match ver:
			1:
				data = _migrate_v1_to_v2(data)
				ver = 2
			_:
				ver = GameStateScript.CURRENT_SAVE_VERSION
	data["save_version"] = GameStateScript.CURRENT_SAVE_VERSION
	return data

static func _migrate_v1_to_v2(d: Dictionary) -> Dictionary:
	# Preserve all v1 inventory, BigNumbers, codex, provenance, augments; add safe v2 defaults
	if not d.has("overflow_inbox"):
		d["overflow_inbox"] = []
	if not d.has("claim_nonce") or str(d["claim_nonce"]).is_empty():
		d["claim_nonce"] = "nonce_migrated_%d" % int(d.get("last_saved_unix_sec", 1))
	if not d.has("last_daily_reset_day_index"):
		var ts: int = int(d.get("last_saved_unix_sec", 0))
		d["last_daily_reset_day_index"] = int(floor(float(ts) / 86400.0))
	if not d.has("last_weekly_reset_week_index"):
		var ts2: int = int(d.get("last_saved_unix_sec", 0))
		d["last_weekly_reset_week_index"] = int(floor(float(ts2) / 604800.0))
	if d.has("territory") and d["territory"] is Dictionary:
		var terr: Dictionary = d["territory"]
		if not terr.has("national_treasures"):
			terr["national_treasures"] = []
		if not terr.has("vassal_territories"):
			terr["vassal_territories"] = []
		if not terr.has("ancient_ruins_excavated"):
			terr["ancient_ruins_excavated"] = 0
		if not terr.has("weather"):
			terr["weather"] = "clear"
	# Migrate any legacy scalar gold/resources to BigNumber dict format if needed
	if d.has("resources") and d["resources"] is Dictionary:
		var res: Dictionary = d["resources"]
		for k in res.keys():
			if typeof(res[k]) == TYPE_INT or typeof(res[k]) == TYPE_FLOAT:
				var f: float = float(res[k])
				if f == 0.0:
					res[k] = {"m": 0.0, "e": 0}
				else:
					var e: int = int(floor(log(absf(f)) / log(10.0)))
					res[k] = {"m": f / pow(10.0, float(e)), "e": e}
	d["save_version"] = 2
	return d
