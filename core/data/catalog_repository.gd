class_name CatalogRepository
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")

const CATALOG_FILES := {
	"items": "items.json",
	"materials": "materials.json",
	"recipes": "recipes.json",
	"sets": "sets.json",
	"augments": "augments.json",
	"classes": "classes.json",
	"traits": "traits.json",
	"monsters": "monsters.json",
	"bosses": "bosses.json",
	"dungeons": "dungeons.json",
	"regions": "regions.json",
	"trade_cities": "trade_cities.json",
	"buildings": "buildings.json",
	"research": "research.json",
	"achievements": "achievements.json",
	"quests": "quests.json",
	"world_events": "world_events.json",
	"stages": "stages.json",
}

var _catalogs: Dictionary = {} # key -> Dictionary[id -> entry_dict]
var _lists: Dictionary = {} # key -> Array[Dictionary]
var _synergies: Array[Dictionary] = []

func _init() -> void:
	_reset_storage()

func _reset_storage() -> void:
	_catalogs.clear()
	_lists.clear()
	_synergies.clear()
	for k in CATALOG_FILES.keys():
		_catalogs[k] = {}
		_lists[k] = []

func load_from_dir(dir_path: String) -> Dictionary:
	_reset_storage()
	var errors: Array[String] = []
	var loaded_counts: Dictionary = {}
	for key in CATALOG_FILES.keys():
		var file_path: String = dir_path.path_join(CATALOG_FILES[key])
		if not FileAccess.file_exists(file_path):
			loaded_counts[key] = 0
			continue
		var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
		if f == null:
			errors.append("Failed to open catalog file: %s" % file_path)
			continue
		var raw: String = f.get_as_text()
		f.close()
		var parsed: Variant = JSON.parse_string(raw)
		if parsed == null:
			errors.append("Invalid JSON in catalog file: %s" % file_path)
			continue
		var err: String = _ingest_catalog(key, parsed)
		if not err.is_empty():
			errors.append(err)
		loaded_counts[key] = (_lists[key] as Array).size()
	if not errors.is_empty():
		return GameEnumsScript.result_err("CATALOG_LOAD_ERROR", "err_catalog_load", {"errors": errors, "counts": loaded_counts})
	return GameEnumsScript.result_ok("OK", "", {"counts": loaded_counts})

func load_from_dicts(map: Dictionary) -> Dictionary:
	_reset_storage()
	var errors: Array[String] = []
	for key in CATALOG_FILES.keys():
		if map.has(key):
			var err: String = _ingest_catalog(key, map[key])
			if not err.is_empty():
				errors.append(err)
	if map.has("synergies") and map["synergies"] is Array:
		for s in map["synergies"]:
			if s is Dictionary:
				_synergies.append(s)
	if not errors.is_empty():
		return GameEnumsScript.result_err("CATALOG_LOAD_ERROR", "err_catalog_load", {"errors": errors})
	return GameEnumsScript.result_ok("OK")

func _ingest_catalog(key: String, parsed: Variant) -> String:
	var entries: Array = []
	if parsed is Array:
		entries = parsed
	elif parsed is Dictionary:
		if parsed.has("entries") and parsed["entries"] is Array:
			entries = parsed["entries"]
		elif parsed.has(key) and parsed[key] is Array:
			entries = parsed[key]
		else:
			for k in parsed.keys():
				if parsed[k] is Dictionary:
					entries.append(parsed[k])
		if key == "augments" and parsed.has("synergies") and parsed["synergies"] is Array:
			for s in parsed["synergies"]:
				if s is Dictionary:
					_synergies.append(s)
	else:
		return "Unsupported catalog root type for %s" % key
	var by_id: Dictionary = {}
	var list: Array = []
	for e in entries:
		if not (e is Dictionary):
			continue
		var id_val: String = str(e.get("id", ""))
		if id_val.is_empty():
			return "Missing id in catalog %s" % key
		if by_id.has(id_val):
			return "Duplicate id '%s' in catalog %s" % [id_val, key]
		by_id[id_val] = e
		list.append(e)
	_catalogs[key] = by_id
	_lists[key] = list
	return ""

func get_catalog_map(key: String) -> Dictionary:
	return _catalogs.get(key, {})

func get_catalog_list(key: String) -> Array:
	return _lists.get(key, [])

func get_augment_synergies() -> Array[Dictionary]:
	return _synergies

func get_item_def(id: String) -> Dictionary:
	return (_catalogs["items"] as Dictionary).get(id, {})

func get_material_def(id: String) -> Dictionary:
	return (_catalogs["materials"] as Dictionary).get(id, {})

func get_recipe_def(id: String) -> Dictionary:
	return (_catalogs["recipes"] as Dictionary).get(id, {})

func get_set_def(id: String) -> Dictionary:
	return (_catalogs["sets"] as Dictionary).get(id, {})

func get_augment_def(id: String) -> Dictionary:
	return (_catalogs["augments"] as Dictionary).get(id, {})

func get_class_def(id: String) -> Dictionary:
	return (_catalogs["classes"] as Dictionary).get(id, {})

func get_trait_def(id: String) -> Dictionary:
	return (_catalogs["traits"] as Dictionary).get(id, {})

func get_monster_def(id: String) -> Dictionary:
	return (_catalogs["monsters"] as Dictionary).get(id, {})

func get_boss_def(id: String) -> Dictionary:
	return (_catalogs["bosses"] as Dictionary).get(id, {})

func get_dungeon_def(id: String) -> Dictionary:
	return (_catalogs["dungeons"] as Dictionary).get(id, {})

func get_region_def(id: String) -> Dictionary:
	return (_catalogs["regions"] as Dictionary).get(id, {})

func get_trade_city_def(id: String) -> Dictionary:
	return (_catalogs["trade_cities"] as Dictionary).get(id, {})

func get_building_def(id: String) -> Dictionary:
	return (_catalogs["buildings"] as Dictionary).get(id, {})

func get_research_def(id: String) -> Dictionary:
	return (_catalogs["research"] as Dictionary).get(id, {})

func get_achievement_def(id: String) -> Dictionary:
	return (_catalogs["achievements"] as Dictionary).get(id, {})

func get_quest_def(id: String) -> Dictionary:
	return (_catalogs["quests"] as Dictionary).get(id, {})

func get_world_event_def(id: String) -> Dictionary:
	return (_catalogs["world_events"] as Dictionary).get(id, {})

func get_stage_def(id: String) -> Dictionary:
	return (_catalogs["stages"] as Dictionary).get(id, {})

func get_stage_by_number(stage_num: int) -> Dictionary:
	for s in _lists["stages"]:
		if int(s.get("stage_number", 0)) == stage_num:
			return s
	return {}

func get_counts() -> Dictionary:
	var out: Dictionary = {}
	for k in CATALOG_FILES.keys():
		out[k] = (_lists[k] as Array).size()
	var owned_passive_count: int = 0
	for item in _lists["items"]:
		if item is Dictionary and item.has("owned_passive") and item["owned_passive"] is Dictionary and not (item["owned_passive"] as Dictionary).is_empty():
			owned_passive_count += 1
	out["owned_passive_items"] = owned_passive_count
	out["augment_synergies"] = _synergies.size()
	return out
