class_name DataIntegrityValidator
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const LocScript = preload("res://core/foundation/loc.gd")

const SCALE_MINIMUMS := {
	"items": 300,
	"materials": 100,
	"owned_passive_items": 80,
	"sets": 20,
	"augments": 150,
	"classes": 20,
	"traits": 60,
	"monsters": 80,
	"bosses": 20,
	"dungeons": 30,
	"regions": 20,
	"trade_cities": 20,
	"buildings": 50,
	"research": 100,
	"achievements": 100,
	"quests": 150,
	"world_events": 50,
	"stages": 11,
}

const BANNED_STRINGS := [
	"From Anvil to Throne",
	"모루에서 왕좌까지",
	"TODO",
	"TBD",
	"PLACEHOLDER",
]

static func _is_snake_case(s: String) -> bool:
	if s.is_empty():
		return false
	var regex := RegEx.new()
	regex.compile("^[a-z0-9]+(_[a-z0-9]+)*$")
	return regex.search(s) != null

static func _file_exists_exact_case(res_path: String) -> bool:
	if res_path.is_empty():
		return false
	if not FileAccess.file_exists(res_path):
		return false
	var rel: String = res_path.replace("res://", "")
	if rel.begins_with("_") or rel.contains("/_"):
		return false
	var parts: PackedStringArray = rel.split("/")
	var current_dir: String = "res://"
	for i in range(parts.size()):
		var part: String = parts[i]
		var dir: DirAccess = DirAccess.open(current_dir)
		if dir == null:
			return false
		var matched: bool = false
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while entry != "":
			if entry == part:
				matched = true
				break
			entry = dir.get_next()
		dir.list_dir_end()
		if not matched:
			return false
		current_dir = current_dir.path_join(part)
	return true

static func _has_cycle(adj: Dictionary) -> Array[String]:
	var state: Dictionary = {} # 0=unvisited, 1=visiting, 2=done
	var cycles: Array[String] = []
	for node in adj.keys():
		if int(state.get(node, 0)) == 0:
			_dfs_cycle(str(node), adj, state, [], cycles)
	return cycles

static func _dfs_cycle(node: String, adj: Dictionary, state: Dictionary, path: Array, cycles: Array[String]) -> void:
	state[node] = 1
	path.append(node)
	var neighbors: Array = adj.get(node, [])
	for nxt_var in neighbors:
		var nxt: String = str(nxt_var)
		var st: int = int(state.get(nxt, 0))
		if st == 1:
			cycles.append("%s -> %s" % [node, nxt])
		elif st == 0 and adj.has(nxt):
			_dfs_cycle(nxt, adj, state, path, cycles)
	path.pop_back()
	state[node] = 2

static func validate(catalog: CatalogRepository, loc: Loc = null, options: Dictionary = {}) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var strict_scale: bool = bool(options.get("strict_scale", false))
	var check_assets: bool = bool(options.get("check_assets", false))
	var check_loc: bool = bool(options.get("check_loc", loc != null))

	var counts: Dictionary = catalog.get_counts()

	# 1. ID uniqueness & snake_case validation across all 18 catalogs
	for cat_key in CatalogRepositoryScript.CATALOG_FILES.keys():
		for entry in catalog.get_catalog_list(cat_key):
			var id_val: String = str(entry.get("id", ""))
			if not _is_snake_case(id_val):
				errors.append("Invalid non-snake_case id '%s' in %s" % [id_val, cat_key])
			# Asset paths check
			if check_assets:
				for path_field in ["icon_path", "sprite_sheet", "portrait_path", "background_path"]:
					if entry.has(path_field) and not str(entry[path_field]).is_empty():
						var p: String = str(entry[path_field])
						if not _file_exists_exact_case(p):
							errors.append("Missing or wrong-case asset '%s' on %s:%s" % [p, cat_key, id_val])
				if entry.has("tier_sprites") and entry["tier_sprites"] is Array:
					for tp in entry["tier_sprites"]:
						var tps: String = str(tp)
						if not tps.is_empty() and not _file_exists_exact_case(tps):
							errors.append("Missing tier_sprite '%s' on %s:%s" % [tps, cat_key, id_val])

	# 2. Item subtypes & groups check
	var valid_subtypes: Array[String] = GameEnumsScript.all_valid_subtypes()
	var items_map: Dictionary = catalog.get_catalog_map("items")
	var materials_map: Dictionary = catalog.get_catalog_map("materials")
	var sets_map: Dictionary = catalog.get_catalog_map("sets")

	for item in catalog.get_catalog_list("items"):
		var iid: String = str(item.get("id", ""))
		var st: String = str(item.get("subtype", ""))
		if not st.is_empty() and not valid_subtypes.has(st):
			errors.append("Unknown item subtype '%s' on item '%s'" % [st, iid])
		var set_id: String = str(item.get("set_id", ""))
		if not set_id.is_empty() and not sets_map.has(set_id):
			errors.append("Item '%s' references missing set_id '%s'" % [iid, set_id])

	# 3. Recipe references + DFS cycle check
	var recipe_adj: Dictionary = {}
	var mat_sinks: Dictionary = {}
	var mat_sources: Dictionary = {}
	for mat in catalog.get_catalog_list("materials"):
		var mid: String = str(mat.get("id", ""))
		mat_sinks[mid] = 0
		mat_sources[mid] = 0
		var srcs: Array = mat.get("sources", [])
		if not srcs.is_empty():
			mat_sources[mid] = srcs.size()

	for rec in catalog.get_catalog_list("recipes"):
		var rid: String = str(rec.get("id", ""))
		var out_id: String = str(rec.get("output_id", ""))
		var out_type: String = str(rec.get("output_type", "item"))
		if out_type == "item" and not items_map.has(out_id):
			errors.append("Recipe '%s' outputs missing item '%s'" % [rid, out_id])
		elif out_type == "material":
			if not materials_map.has(out_id):
				errors.append("Recipe '%s' outputs missing material '%s'" % [rid, out_id])
			else:
				mat_sources[out_id] = int(mat_sources.get(out_id, 0)) + 1
		var deps: Array = []
		var inputs: Dictionary = rec.get("inputs", {})
		for in_id in inputs.keys():
			if materials_map.has(in_id):
				mat_sinks[in_id] = int(mat_sinks.get(in_id, 0)) + 1
			elif items_map.has(in_id):
				deps.append(in_id)
			elif not GameEnumsScript.CORE_RESOURCES.has(in_id):
				errors.append("Recipe '%s' references unknown input '%s'" % [rid, in_id])
		if out_type == "item":
			recipe_adj[out_id] = deps

	for cyc in _has_cycle(recipe_adj):
		errors.append("Circular recipe dependency detected: %s" % cyc)

	# 4. Research DAG cycle & prereq reference check
	var research_map: Dictionary = catalog.get_catalog_map("research")
	var research_adj: Dictionary = {}
	for r in catalog.get_catalog_list("research"):
		var rid: String = str(r.get("id", ""))
		var prereqs: Array = r.get("prerequisites", [])
		var valid_prereqs: Array = []
		for pr in prereqs:
			var prs: String = str(pr)
			if not research_map.has(prs):
				errors.append("Research '%s' references missing prerequisite '%s'" % [rid, prs])
			else:
				valid_prereqs.append(prs)
		research_adj[rid] = valid_prereqs
	for cyc in _has_cycle(research_adj):
		errors.append("Circular research dependency detected: %s" % cyc)

	# 5. Stage DAG cycle & ordering check
	var stage_map: Dictionary = catalog.get_catalog_map("stages")
	var stage_adj: Dictionary = {}
	for st in catalog.get_catalog_list("stages"):
		var sid: String = str(st.get("id", ""))
		var prev_id: String = str(st.get("requires_stage_id", ""))
		if not prev_id.is_empty():
			if not stage_map.has(prev_id):
				errors.append("Stage '%s' references missing requires_stage_id '%s'" % [sid, prev_id])
			else:
				stage_adj[sid] = [prev_id]
		else:
			stage_adj[sid] = []
	for cyc in _has_cycle(stage_adj):
		errors.append("Circular stage dependency detected: %s" % cyc)

	# 6. Monster/Boss/Dungeon drop sources & Building/Research/Enhance sinks for materials
	for mon in catalog.get_catalog_list("monsters"):
		for drop_id in mon.get("drops", []):
			if materials_map.has(drop_id):
				mat_sources[drop_id] = int(mat_sources.get(drop_id, 0)) + 1
	for boss in catalog.get_catalog_list("bosses"):
		for drop_id in boss.get("drops", []):
			if materials_map.has(drop_id):
				mat_sources[drop_id] = int(mat_sources.get(drop_id, 0)) + 1
	for bld in catalog.get_catalog_list("buildings"):
		var bcost: Dictionary = bld.get("build_cost", {})
		for ck in bcost.keys():
			if materials_map.has(ck):
				mat_sinks[ck] = int(mat_sinks.get(ck, 0)) + 1
		for prod_id in bld.get("produces_materials", []):
			if materials_map.has(prod_id):
				mat_sources[prod_id] = int(mat_sources.get(prod_id, 0)) + 1
	for tc in catalog.get_catalog_list("trade_cities"):
		for exp_id in tc.get("exports", []):
			if materials_map.has(exp_id):
				mat_sources[exp_id] = int(mat_sources.get(exp_id, 0)) + 1
		for imp_id in tc.get("imports", []):
			if materials_map.has(imp_id):
				mat_sinks[imp_id] = int(mat_sinks.get(imp_id, 0)) + 1
	for item in catalog.get_catalog_list("items"):
		var enh_mat: String = str(item.get("enhance_material", ""))
		if not enh_mat.is_empty() and materials_map.has(enh_mat):
			mat_sinks[enh_mat] = int(mat_sinks.get(enh_mat, 0)) + 1

	if strict_scale:
		for mid in materials_map.keys():
			if int(mat_sources.get(mid, 0)) <= 0:
				errors.append("Material '%s' has no acquisition source" % mid)
			if int(mat_sinks.get(mid, 0)) <= 0:
				errors.append("Material '%s' has no sink/usage" % mid)

	# 7. Localization parity & banned strings check
	if check_loc and loc != null:
		var ko_keys: Array[String] = loc.get_all_keys("ko")
		var en_keys: Array[String] = loc.get_all_keys("en")
		if ko_keys.size() != en_keys.size():
			errors.append("Localization key count mismatch: ko=%d vs en=%d" % [ko_keys.size(), en_keys.size()])
		for k in ko_keys:
			if not loc.has_key(k, "en"):
				errors.append("Missing English translation for key '%s'" % k)
				continue
			loc.set_locale("ko")
			var ko_val: String = loc.t(k)
			loc.set_locale("en")
			var en_val: String = loc.t(k)
			if ko_val.strip_edges().is_empty() or en_val.strip_edges().is_empty():
				errors.append("Empty localization value for key '%s'" % k)
			var ko_ph: Array[String] = loc.extract_placeholders(ko_val)
			var en_ph: Array[String] = loc.extract_placeholders(en_val)
			if ko_ph != en_ph:
				errors.append("Placeholder mismatch on key '%s': ko=%s vs en=%s" % [k, str(ko_ph), str(en_ph)])
			for banned in BANNED_STRINGS:
				if ko_val.contains(banned) or en_val.contains(banned):
					errors.append("Banned/legacy string '%s' found in loc key '%s'" % [banned, k])
		loc.set_locale("ko")

		# Check catalog name_key / desc_key existence
		for cat_key in CatalogRepositoryScript.CATALOG_FILES.keys():
			for entry in catalog.get_catalog_list(cat_key):
				var nk: String = str(entry.get("name_key", ""))
				if not nk.is_empty() and not loc.has_key(nk, "ko"):
					errors.append("Missing localization name_key '%s' for %s:%s" % [nk, cat_key, str(entry.get("id", ""))])

	# 8. Strict §23 scale minimums check
	if strict_scale:
		for k in SCALE_MINIMUMS.keys():
			var actual: int = int(counts.get(k, 0))
			var req: int = int(SCALE_MINIMUMS[k])
			if actual < req:
				errors.append("Scale target unmet for '%s': actual=%d < required=%d" % [k, actual, req])

	var ok: bool = errors.is_empty()
	if ok:
		return GameEnumsScript.result_ok("VALID", "", {"counts": counts, "warnings": warnings, "errors": errors})
	return GameEnumsScript.result_err("VALIDATION_FAILED", "err_data_validation", {"counts": counts, "warnings": warnings, "errors": errors})
