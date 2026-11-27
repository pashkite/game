class_name CodexAndSetEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")

const COLLECTION_MILESTONES := [
	{"pct": 10, "stat": "craft_quality_inc", "value": 0.05, "gold": 500},
	{"pct": 25, "stat": "enhance_success_pp", "value": 0.01, "gold": 2500},
	{"pct": 50, "stat": "all_business_eff_rel_inc", "value": 0.08, "gold": 15000},
	{"pct": 75, "stat": "enhance_success_pp", "value": 0.02, "gold": 75000},
	{"pct": 100, "stat": "all_business_eff_rel_inc", "value": 0.15, "gold": 500000},
]

const ENHANCE_MILESTONES := [10, 15, 20]

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_economy: EconomyEngine,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_economy = p_economy
	_bus = p_bus
	_bus.subscribe(GameEnumsScript.EventName.ITEM_ACQUIRED, Callable(self, "_on_item_acquired"))
	_bus.subscribe(GameEnumsScript.EventName.ITEM_ENHANCED, Callable(self, "_on_item_enhanced"))

func _on_item_acquired(payload: Dictionary) -> void:
	var item: Dictionary = payload.get("item", {})
	if item.is_empty():
		return
	register_discovery(str(item.get("def_id", "")), int(item.get("enhance_level", 0)))

func _on_item_enhanced(payload: Dictionary) -> void:
	var def_id: String = str(payload.get("def_id", ""))
	var new_lv: int = int(payload.get("new_level", 0))
	if not def_id.is_empty():
		register_discovery(def_id, new_lv)

func register_discovery(def_id: String, enhance_level: int = 0) -> Dictionary:
	if def_id.is_empty():
		return {}
	var discovered: Dictionary = _state.codex["discovered_items"]
	var is_new: bool = not discovered.has(def_id)
	if is_new:
		discovered[def_id] = {
			"first_unix": int(Time.get_unix_time_from_system()),
			"max_enhance": enhance_level,
			"total_seen": 1,
		}
	else:
		var rec: Dictionary = discovered[def_id]
		rec["max_enhance"] = maxi(int(rec.get("max_enhance", 0)), enhance_level)
		rec["total_seen"] = int(rec.get("total_seen", 0)) + 1

	var rewards_granted: Array = []
	# First discovery permanent codex reward
	if not bool(_state.codex["claimed_first_rewards"].get(def_id, false)):
		_state.codex["claimed_first_rewards"][def_id] = true
		var item_def: Dictionary = _catalog.get_item_def(def_id)
		var rank: int = int(item_def.get("rarity_rank", 1))
		var gold_bonus: int = 100 * rank * rank
		_economy.grant({"gold": BigNumberScript.from_int(gold_bonus), "fame": BigNumberScript.from_int(rank)}, "codex_first_discovery", GameEnumsScript.Domain.BLACKSMITH, false)
		# Small permanent codex stat bonus (strictly in CODEX_PERMANENT layer!)
		var perm: Dictionary = _state.codex["permanent_bonuses"]
		perm["craft_quality_inc"] = float(perm.get("craft_quality_inc", 0.0)) + 0.002 * float(rank)
		rewards_granted.append({"type": "first_discovery", "def_id": def_id, "gold": gold_bonus})

	# Enhancement milestones (+10/+15/+20) permanent codex bonuses
	for ms in ENHANCE_MILESTONES:
		var key: String = "%s:+%d" % [def_id, ms]
		if enhance_level >= ms and not bool(_state.codex["claimed_enhance_milestones"].get(key, false)):
			_state.codex["claimed_enhance_milestones"][key] = true
			var perm: Dictionary = _state.codex["permanent_bonuses"]
			perm["resource_prod_rel_inc"] = float(perm.get("resource_prod_rel_inc", 0.0)) + 0.005
			rewards_granted.append({"type": "enhance_milestone", "def_id": def_id, "level": ms})

	# Collection percentage milestones
	var total_catalog_items: int = maxi(1, _catalog.get_catalog_list("items").size())
	var pct: float = (float(discovered.size()) / float(total_catalog_items)) * 100.0
	for cm in COLLECTION_MILESTONES:
		var pct_key: String = str(cm["pct"])
		if pct >= float(cm["pct"]) and not bool(_state.codex["claimed_collection_milestones"].get(pct_key, false)):
			_state.codex["claimed_collection_milestones"][pct_key] = true
			var perm: Dictionary = _state.codex["permanent_bonuses"]
			var stat_k: String = str(cm["stat"])
			perm[stat_k] = float(perm.get(stat_k, 0.0)) + float(cm["value"])
			_economy.grant({"gold": BigNumberScript.from_int(int(cm["gold"]))}, "codex_collection_milestone", GameEnumsScript.Domain.BLACKSMITH, false)
			rewards_granted.append({"type": "collection_milestone", "pct": int(cm["pct"])})

	if not rewards_granted.is_empty():
		_modifiers.mark_dirty()
	return {"is_new": is_new, "rewards": rewards_granted, "collection_pct": pct}

func get_active_owned_sets() -> Array[Dictionary]:
	var owned_max_enh: Dictionary = {}
	for item in _state.inventory:
		var did: String = str(item.get("def_id", ""))
		var e: int = int(item.get("enhance_level", 0))
		if not owned_max_enh.has(did) or e > int(owned_max_enh[did]):
			owned_max_enh[did] = e

	var result: Array[Dictionary] = []
	for sdef in _catalog.get_catalog_list("sets"):
		if str(sdef.get("set_type", "equipped")) != "owned":
			continue
		var pieces: Array = sdef.get("item_ids", [])
		var count: int = 0
		var min_enh: int = 999
		for pid in pieces:
			if owned_max_enh.has(pid):
				count += 1
				min_enh = mini(min_enh, int(owned_max_enh[pid]))
		if count > 0:
			var active_bonuses: Array = []
			var unlocked_recipes: Array = []
			for bonus in sdef.get("bonuses", []):
				var req_p: int = int(bonus.get("pieces", 2))
				var req_e: int = int(bonus.get("min_enhance", 0))
				if count >= req_p and (req_e <= 0 or (count >= pieces.size() and min_enh >= req_e)):
					active_bonuses.append(bonus)
					if bonus.has("unlocks_recipe") and not str(bonus["unlocks_recipe"]).is_empty():
						unlocked_recipes.append(str(bonus["unlocks_recipe"]))
			result.append({
				"set_id": str(sdef.get("id", "")),
				"owned_count": count,
				"total_pieces": pieces.size(),
				"min_enhance": 0 if min_enh == 999 else min_enh,
				"active_bonuses": active_bonuses,
				"unlocked_recipes": unlocked_recipes,
			})
	return result

func get_equipped_sets_for_adventurer(adv_id: String) -> Array[Dictionary]:
	var adv: Dictionary = _state.guild.get("adventurers", {}).get(adv_id, {})
	if adv.is_empty():
		return []
	var eq_map: Dictionary = adv.get("equipment", {})
	var eq_defs: Dictionary = {}
	for slot in eq_map.keys():
		var uuid: String = str(eq_map[slot])
		if uuid.is_empty():
			continue
		var item: Dictionary = _state.find_item(uuid)
		if not item.is_empty():
			eq_defs[str(item.get("def_id", ""))] = true

	var result: Array[Dictionary] = []
	for sdef in _catalog.get_catalog_list("sets"):
		if str(sdef.get("set_type", "equipped")) != "equipped":
			continue
		var pieces: Array = sdef.get("item_ids", [])
		var count: int = 0
		for pid in pieces:
			if eq_defs.has(pid):
				count += 1
		if count >= 2:
			var active_bonuses: Array = []
			for bonus in sdef.get("bonuses", []):
				if count >= int(bonus.get("pieces", 2)):
					active_bonuses.append(bonus)
			result.append({
				"set_id": str(sdef.get("id", "")),
				"equipped_count": count,
				"total_pieces": pieces.size(),
				"active_bonuses": active_bonuses,
			})
	return result

func record_item_provenance(uuid: String, event_type: String, value: String) -> bool:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return false
	if not item.has("provenance") or not (item["provenance"] is Dictionary):
		item["provenance"] = {"crafter": "대장장이", "previous_owners": [], "bosses_slain": [], "feats": []}
	var prov: Dictionary = item["provenance"]
	match event_type:
		"owner":
			var owners: Array = prov.get("previous_owners", [])
			if not owners.has(value):
				owners.append(value)
			prov["previous_owners"] = owners
		"boss":
			var bosses: Array = prov.get("bosses_slain", [])
			if not bosses.has(value):
				bosses.append(value)
			prov["bosses_slain"] = bosses
		"feat":
			var feats: Array = prov.get("feats", [])
			feats.append(value)
			prov["feats"] = feats
		_:
			return false
	return true

func get_collection_summary() -> Dictionary:
	var total: int = maxi(1, _catalog.get_catalog_list("items").size())
	var discovered: int = (_state.codex.get("discovered_items", {}) as Dictionary).size()
	return {
		"discovered": discovered,
		"total": total,
		"pct": (float(discovered) / float(total)) * 100.0,
		"permanent_bonuses": (_state.codex.get("permanent_bonuses", {}) as Dictionary).duplicate(true),
		"active_owned_sets": get_active_owned_sets(),
	}
