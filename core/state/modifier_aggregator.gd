class_name ModifierAggregator
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const ModifierMathScript = preload("res://core/foundation/modifier_math.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")

# Stat specifications matching TECHNICAL_DESIGN.md §4.2 hard caps
# op: "pp" | "rel_red" | "rel_inc" | "flat"
const STAT_SPECS := {
	GameEnumsScript.StatId.ENHANCE_SUCCESS_PP: {"op": "pp", "cap_pp": 0.35, "cap_min": 0.0, "cap_max": 0.35},
	GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED: {"op": "rel_red", "cap_rel_red": 0.90, "cap_min": 0.0, "cap_max": 0.90},
	GameEnumsScript.StatId.ENHANCE_DOWNGRADE_REL_RED: {"op": "rel_red", "cap_rel_red": 0.90, "cap_min": 0.0, "cap_max": 0.90},
	GameEnumsScript.StatId.ENHANCE_MAT_COST_REL_RED: {"op": "rel_red", "cap_rel_red": 0.60, "cap_min": 0.0, "cap_max": 0.60},
	GameEnumsScript.StatId.ENHANCE_GOLD_COST_REL_RED: {"op": "rel_red", "cap_rel_red": 0.60, "cap_min": 0.0, "cap_max": 0.60},
	GameEnumsScript.StatId.ENHANCE_FAIL_RECOVER_PP: {"op": "pp", "cap_pp": 0.45, "cap_min": 0.0, "cap_max": 0.45},
	GameEnumsScript.StatId.CRAFT_QUALITY_INC: {"op": "rel_inc", "cap_rel_inc": 2.50, "cap_min": 0.0, "cap_max": 2.50},
	GameEnumsScript.StatId.CRAFT_TIME_REL_RED: {"op": "rel_red", "cap_rel_red": 0.80, "cap_min": 0.0, "cap_max": 0.80},
	GameEnumsScript.StatId.EXTRA_CRAFT_OUTPUT_PP: {"op": "pp", "cap_pp": 0.75, "cap_min": 0.0, "cap_max": 0.75},
	GameEnumsScript.StatId.SELL_PRICE_REL_INC: {"op": "rel_inc", "cap_rel_inc": 1.20, "cap_min": 0.0, "cap_max": 1.20},
	GameEnumsScript.StatId.ADV_XP_REL_INC: {"op": "rel_inc", "cap_rel_inc": 3.00, "cap_min": 0.0, "cap_max": 3.00},
	GameEnumsScript.StatId.LOOT_YIELD_REL_INC: {"op": "rel_inc", "cap_rel_inc": 2.50, "cap_min": 0.0, "cap_max": 2.50},
	GameEnumsScript.StatId.ADV_INJURY_REL_RED: {"op": "rel_red", "cap_rel_red": 0.75, "cap_min": 0.0, "cap_max": 0.75},
	GameEnumsScript.StatId.HEAL_TIME_REL_RED: {"op": "rel_red", "cap_rel_red": 0.80, "cap_min": 0.0, "cap_max": 0.80},
	GameEnumsScript.StatId.MED_COST_REL_RED: {"op": "rel_red", "cap_rel_red": 0.65, "cap_min": 0.0, "cap_max": 0.65},
	GameEnumsScript.StatId.CARAVAN_CAPACITY_REL_INC: {"op": "rel_inc", "cap_rel_inc": 3.00, "cap_min": 0.0, "cap_max": 3.00},
	GameEnumsScript.StatId.TRADE_PROFIT_REL_INC: {"op": "rel_inc", "cap_rel_inc": 2.00, "cap_min": 0.0, "cap_max": 2.00},
	GameEnumsScript.StatId.RESOURCE_PROD_REL_INC: {"op": "rel_inc", "cap_rel_inc": 4.00, "cap_min": 0.0, "cap_max": 4.00},
	GameEnumsScript.StatId.BUILD_SPEED_REL_INC: {"op": "rel_inc", "cap_rel_inc": 3.00, "cap_min": 0.0, "cap_max": 3.00},
	GameEnumsScript.StatId.RESEARCH_SPEED_REL_INC: {"op": "rel_inc", "cap_rel_inc": 3.00, "cap_min": 0.0, "cap_max": 3.00},
	GameEnumsScript.StatId.OFFLINE_REWARD_REL_INC: {"op": "rel_inc", "cap_rel_inc": 2.50, "cap_min": 0.0, "cap_max": 2.50},
	GameEnumsScript.StatId.OFFLINE_MAX_HOURS_FLAT: {"op": "flat", "cap_flat": 64.0, "cap_min": 0.0, "cap_max": 64.0},
	GameEnumsScript.StatId.RARE_FIND_PP: {"op": "pp", "cap_pp": 0.50, "cap_min": 0.0, "cap_max": 0.50},
	GameEnumsScript.StatId.CARAVAN_TIME_REL_RED: {"op": "rel_red", "cap_rel_red": 0.70, "cap_min": 0.0, "cap_max": 0.70},
	GameEnumsScript.StatId.FARM_PROD_REL_INC: {"op": "rel_inc", "cap_rel_inc": 3.00, "cap_min": 0.0, "cap_max": 3.00},
	GameEnumsScript.StatId.ALL_BUSINESS_EFF_REL_INC: {"op": "rel_inc", "cap_rel_inc": 2.50, "cap_min": 0.0, "cap_max": 2.50},
	GameEnumsScript.StatId.COMBAT_ATK_REL_INC: {"op": "rel_inc", "cap_rel_inc": 4.00, "cap_min": 0.0, "cap_max": 4.00},
	GameEnumsScript.StatId.COMBAT_DEF_REL_INC: {"op": "rel_inc", "cap_rel_inc": 4.00, "cap_min": 0.0, "cap_max": 4.00},
	GameEnumsScript.StatId.CITIZEN_SATISFACTION_FLAT: {"op": "flat", "cap_flat": 50.0, "cap_min": -50.0, "cap_max": 50.0},
	GameEnumsScript.StatId.MILITARY_POWER_REL_INC: {"op": "rel_inc", "cap_rel_inc": 4.00, "cap_min": 0.0, "cap_max": 4.00},
}

var _state: GameState
var _catalog: CatalogRepository
var _dirty: bool = true
var _cache: Dictionary = {} # stat_id -> breakdown dict
var _active_owned_passives_summary: Array[Dictionary] = []

func _init(p_state: GameState, p_catalog: CatalogRepository) -> void:
	_state = p_state
	_catalog = p_catalog
	_dirty = true

func mark_dirty(_domains: Array[int] = []) -> void:
	_dirty = true
	_cache.clear()

func get_active_owned_passives() -> Array[Dictionary]:
	if _dirty:
		_rebuild_all()
	return _active_owned_passives_summary.duplicate(true)

func get_effective_stat(stat_id: int, context: Dictionary = {}) -> Dictionary:
	if _dirty:
		_rebuild_all()
	var cached: Dictionary = _cache.get(stat_id, _empty_breakdown(stat_id))
	var base_override: float = float(context.get("base", 0.0))
	if base_override == 0.0:
		return cached.duplicate(true)
	var out: Dictionary = cached.duplicate(true)
	var spec: Dictionary = STAT_SPECS.get(stat_id, {"op": "rel_inc", "cap_min": 0.0, "cap_max": 10.0})
	var op: String = str(spec.get("op", "rel_inc"))
	out["base"] = base_override
	if op == "pp":
		out["capped_final"] = clampf(base_override + float(out["flat_pp"]), 0.0, float(context.get("final_max", 1.0)))
	elif op == "rel_red":
		out["capped_final"] = maxf(0.0, base_override * (1.0 - float(out["rel_red"])))
	elif op == "rel_inc":
		out["capped_final"] = maxf(0.0, base_override * (1.0 + float(out["rel_inc"])))
	else:
		out["capped_final"] = base_override + float(out["flat_pp"])
	return out

func get_value(stat_id: int) -> float:
	var res: Dictionary = get_effective_stat(stat_id)
	return float(res.get("capped_final", 0.0))

func _empty_breakdown(stat_id: int) -> Dictionary:
	var spec: Dictionary = STAT_SPECS.get(stat_id, {"op": "rel_inc", "cap_min": 0.0, "cap_max": 10.0})
	return {
		"base": 0.0,
		"flat_pp": 0.0,
		"rel_inc": 0.0,
		"rel_red": 0.0,
		"capped_final": 0.0,
		"cap_min": float(spec.get("cap_min", 0.0)),
		"cap_max": float(spec.get("cap_max", 10.0)),
		"sources_owned_passive": [],
		"sources_codex": [],
		"sources_sets": [],
		"sources_augments": [],
		"sources_research": [],
		"sources_territory": [],
	}

func _rebuild_all() -> void:
	_cache.clear()
	_active_owned_passives_summary.clear()

	# Per-stat layer collectors
	# stat_id -> {owned_passive: Array, codex: Array, sets: Array, augments: Array, research: Array, territory: Array}
	var buckets: Dictionary = {}
	for sid in STAT_SPECS.keys():
		buckets[sid] = {
			"owned_passive": [],
			"codex": [],
			"sets": [],
			"augments": [],
			"research": [],
			"territory": [],
		}

	# 1. OWNED PASSIVES — STRICT RULE: Group by item_def_id; ONLY single highest instance applies!
	var best_by_def: Dictionary = {} # item_def_id -> {item, def, strength}
	for item in _state.inventory:
		var def_id: String = str(item.get("def_id", ""))
		var item_def: Dictionary = _catalog.get_item_def(def_id)
		if item_def.is_empty():
			continue
		var op: Variant = item_def.get("owned_passive", {})
		if not (op is Dictionary) or (op as Dictionary).is_empty():
			continue
		var enh: int = int(item.get("enhance_level", 0))
		var awaken: int = int(item.get("awaken_level", 0))
		var transcend: int = int(item.get("transcend_level", 0))
		var strength: float = float(enh) + float(awaken) * 2.5 + float(transcend) * 5.0
		if not best_by_def.has(def_id) or strength > float(best_by_def[def_id]["strength"]):
			best_by_def[def_id] = {"item": item, "def": item_def, "strength": strength}

	for def_id in best_by_def.keys():
		var rec: Dictionary = best_by_def[def_id]
		var item: Dictionary = rec["item"]
		var item_def: Dictionary = rec["def"]
		var op_def: Dictionary = item_def["owned_passive"]
		var enh: int = int(item.get("enhance_level", 0))
		var awaken: int = int(item.get("awaken_level", 0))
		var transcend: int = int(item.get("transcend_level", 0))

		var stat_key: String = str(op_def.get("stat", ""))
		var sid: int = GameEnumsScript.stat_id_from_key(stat_key)
		var base_val: float = float(op_def.get("base_value", 0.0))
		var per_enh: float = float(op_def.get("per_enhance", 0.0))
		var total_val: float = base_val + per_enh * float(enh) + per_enh * 2.0 * float(awaken) + per_enh * 4.0 * float(transcend)
		var max_val: float = float(op_def.get("max_value", 0.0))
		if max_val > 0.0:
			total_val = minf(total_val, max_val)
		if sid >= 0 and buckets.has(sid) and total_val != 0.0:
			buckets[sid]["owned_passive"].append({
				"source_id": def_id,
				"item_uuid": str(item.get("uuid", "")),
				"enhance_level": enh,
				"value": total_val,
			})
		var unlocked_milestones: Array = []
		for ms in op_def.get("milestones", []):
			if ms is Dictionary and enh >= int(ms.get("enhance_level", 999)):
				var m_sid: int = GameEnumsScript.stat_id_from_key(str(ms.get("stat", "")))
				var m_val: float = float(ms.get("value", 0.0))
				if m_sid >= 0 and buckets.has(m_sid) and m_val != 0.0:
					buckets[m_sid]["owned_passive"].append({
						"source_id": "%s_m%d" % [def_id, int(ms.get("enhance_level", 0))],
						"item_uuid": str(item.get("uuid", "")),
						"enhance_level": enh,
						"value": m_val,
					})
					unlocked_milestones.append(ms)
		_active_owned_passives_summary.append({
			"def_id": def_id,
			"item_uuid": str(item.get("uuid", "")),
			"enhance_level": enh,
			"stat": stat_key,
			"value": total_val,
			"unlocked_milestones": unlocked_milestones,
		})

	# 2. OWNED SETS (only active while distinct pieces remain in state.inventory!)
	var owned_max_enh: Dictionary = {} # item_def_id -> max enhance level
	for item in _state.inventory:
		var did: String = str(item.get("def_id", ""))
		var e: int = int(item.get("enhance_level", 0))
		if not owned_max_enh.has(did) or e > int(owned_max_enh[did]):
			owned_max_enh[did] = e

	for sdef in _catalog.get_catalog_list("sets"):
		if str(sdef.get("set_type", "equipped")) != "owned":
			continue
		var pieces: Array = sdef.get("item_ids", [])
		var count: int = 0
		var min_enh_among_owned: int = 999
		for pid in pieces:
			if owned_max_enh.has(pid):
				count += 1
				min_enh_among_owned = mini(min_enh_among_owned, int(owned_max_enh[pid]))
		if count == 0:
			continue
		for bonus in sdef.get("bonuses", []):
			var req_pieces: int = int(bonus.get("pieces", 2))
			var req_enh: int = int(bonus.get("min_enhance", 0))
			if count >= req_pieces and (req_enh <= 0 or (count >= pieces.size() and min_enh_among_owned >= req_enh)):
				var b_sid: int = GameEnumsScript.stat_id_from_key(str(bonus.get("stat", "")))
				var b_val: float = float(bonus.get("value", 0.0))
				if b_sid >= 0 and buckets.has(b_sid) and b_val != 0.0:
					buckets[b_sid]["sets"].append({
						"source_id": str(sdef.get("id", "")),
						"pieces": count,
						"value": b_val,
					})

	# 3. CODEX PERMANENT BONUSES (strictly separated from current inventory!)
	var codex_bonuses: Dictionary = _state.codex.get("permanent_bonuses", {})
	for stat_key in codex_bonuses.keys():
		var c_sid: int = GameEnumsScript.stat_id_from_key(str(stat_key))
		var c_val: float = float(codex_bonuses[stat_key])
		if c_sid >= 0 and buckets.has(c_sid) and c_val != 0.0:
			buckets[c_sid]["codex"].append({"source_id": "codex_permanent", "value": c_val})

	# 4. AUGMENTS & AUGMENT SYNERGIES
	var selected_augs: Array = _state.augments.get("selected_augments", [])
	var aug_set: Dictionary = {}
	for aid in selected_augs:
		aug_set[str(aid)] = true
		var adef: Dictionary = _catalog.get_augment_def(str(aid))
		if adef.is_empty():
			continue
		for eff in adef.get("effects", []):
			var e_sid: int = GameEnumsScript.stat_id_from_key(str(eff.get("stat", "")))
			var e_val: float = float(eff.get("value", 0.0))
			if e_sid >= 0 and buckets.has(e_sid) and e_val != 0.0:
				buckets[e_sid]["augments"].append({"source_id": str(aid), "value": e_val})

	for syn in _catalog.get_augment_synergies():
		var req_augs: Array = syn.get("requires_augments", [])
		var req_items: Array = syn.get("requires_owned_items", [])
		var met: bool = true
		for ra in req_augs:
			if not aug_set.has(str(ra)):
				met = false
				break
		if met:
			for ri in req_items:
				if not owned_max_enh.has(str(ri)):
					met = false
					break
		if met:
			for eff in syn.get("effects", []):
				var s_sid: int = GameEnumsScript.stat_id_from_key(str(eff.get("stat", "")))
				var s_val: float = float(eff.get("value", 0.0))
				if s_sid >= 0 and buckets.has(s_sid) and s_val != 0.0:
					buckets[s_sid]["augments"].append({"source_id": "synergy:" + str(syn.get("id", "")), "value": s_val})

	# 5. RESEARCH NODES
	var completed_res: Dictionary = _state.world.get("completed_research", {})
	for rid in completed_res.keys():
		if not bool(completed_res[rid]):
			continue
		var rdef: Dictionary = _catalog.get_research_def(str(rid))
		if rdef.is_empty():
			continue
		for eff in rdef.get("effects", []):
			var r_sid: int = GameEnumsScript.stat_id_from_key(str(eff.get("stat", "")))
			var r_val: float = float(eff.get("value", 0.0))
			if r_sid >= 0 and buckets.has(r_sid) and r_val != 0.0:
				buckets[r_sid]["research"].append({"source_id": str(rid), "value": r_val})

	# 6. TERRITORY BUILDINGS, POLICIES & NATIONAL TREASURES
	var bld_map: Dictionary = _state.territory.get("buildings", {})
	for inst_id in bld_map.keys():
		var inst: Dictionary = bld_map[inst_id]
		if bool(inst.get("under_construction", false)):
			continue
		var bdef: Dictionary = _catalog.get_building_def(str(inst.get("building_id", "")))
		var lv: int = int(inst.get("level", 1))
		for eff in bdef.get("effects", []):
			var b_sid: int = GameEnumsScript.stat_id_from_key(str(eff.get("stat", "")))
			var b_val: float = float(eff.get("value_per_level", eff.get("value", 0.0))) * float(lv)
			if b_sid >= 0 and buckets.has(b_sid) and b_val != 0.0:
				buckets[b_sid]["territory"].append({"source_id": str(inst.get("building_id", "")), "level": lv, "value": b_val})

	# National Treasures boost All Business Efficiency & Prestige
	var nt_count: int = (_state.territory.get("national_treasures", []) as Array).size()
	if nt_count > 0:
		buckets[GameEnumsScript.StatId.ALL_BUSINESS_EFF_REL_INC]["territory"].append({
			"source_id": "national_treasures",
			"value": minf(0.50, float(nt_count) * 0.05),
		})

	# 7. Finalize each stat with strict math order & hard caps
	for sid in STAT_SPECS.keys():
		var spec: Dictionary = STAT_SPECS[sid]
		var op: String = str(spec.get("op", "rel_inc"))
		var b: Dictionary = buckets[sid]
		var all_vals: Array = []
		for layer_key in ["owned_passive", "codex", "sets", "augments", "research", "territory"]:
			for entry in b[layer_key]:
				all_vals.append(float(entry["value"]))

		var flat_pp: float = 0.0
		var rel_inc: float = 0.0
		var rel_red: float = 0.0
		var capped_final: float = 0.0
		var cap_min: float = float(spec.get("cap_min", 0.0))
		var cap_max: float = float(spec.get("cap_max", 10.0))

		if op == "pp":
			var sum_pp: float = 0.0
			for v in all_vals:
				sum_pp += float(v)
			flat_pp = clampf(sum_pp, cap_min, float(spec.get("cap_pp", cap_max)))
			capped_final = flat_pp
		elif op == "flat":
			var sum_flat: float = 0.0
			for v in all_vals:
				sum_flat += float(v)
			flat_pp = clampf(sum_flat, cap_min, float(spec.get("cap_flat", cap_max)))
			capped_final = flat_pp
		elif op == "rel_red":
			var combined_red: float = ModifierMathScript.combine_relative_reductions(all_vals)
			rel_red = minf(float(spec.get("cap_rel_red", cap_max)), combined_red)
			capped_final = clampf(rel_red, cap_min, cap_max)
		else: # rel_inc
			var sum_inc: float = 0.0
			for v in all_vals:
				sum_inc += float(v)
			rel_inc = minf(float(spec.get("cap_rel_inc", cap_max)), maxf(0.0, sum_inc))
			capped_final = clampf(rel_inc, cap_min, cap_max)

		_cache[sid] = {
			"base": 0.0,
			"flat_pp": flat_pp,
			"rel_inc": rel_inc,
			"rel_red": rel_red,
			"capped_final": capped_final,
			"cap_min": cap_min,
			"cap_max": cap_max,
			"sources_owned_passive": b["owned_passive"],
			"sources_codex": b["codex"],
			"sources_sets": b["sets"],
			"sources_augments": b["augments"],
			"sources_research": b["research"],
			"sources_territory": b["territory"],
		}

	_dirty = false
