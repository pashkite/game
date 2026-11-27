class_name StageProgressionEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")

# Default fallback compound unlock thresholds for all 11 stages when catalog stages.json is absent in minimal unit tests
const DEFAULT_STAGE_REQS := {
	2: {"forge_level": 2, "gold": 400, "crafted_total": 2},
	3: {"forge_level": 4, "fame": 15, "gold": 1500, "adventurers": 1},
	4: {"forge_level": 6, "fame": 45, "gold": 5000, "expeditions": 3},
	5: {"forge_level": 8, "fame": 90, "gold": 12000, "trades": 2},
	6: {"forge_level": 10, "fame": 180, "gold": 30000, "population": 12},
	7: {"forge_level": 14, "fame": 450, "gold": 120000, "population": 40, "research": 3},
	8: {"forge_level": 18, "fame": 1100, "gold": 450000, "population": 90, "army_power": 50},
	9: {"forge_level": 22, "fame": 2800, "gold": 1800000, "population": 160, "army_power": 180, "research": 8},
	10: {"forge_level": 28, "fame": 8000, "gold": 10000000, "population": 350, "army_power": 500, "research": 16},
	11: {"forge_level": 35, "fame": 25000, "gold": 80000000, "population": 700, "army_power": 1500, "research": 28},
}

var _state: GameState
var _catalog: CatalogRepository
var _economy: EconomyEngine
var _bus: DomainEventBus

func _init(p_state: GameState, p_catalog: CatalogRepository, p_economy: EconomyEngine, p_bus: DomainEventBus) -> void:
	_state = p_state
	_catalog = p_catalog
	_economy = p_economy
	_bus = p_bus

func _get_requirements(stage_num: int) -> Dictionary:
	var sdef: Dictionary = _catalog.get_stage_by_number(stage_num)
	if not sdef.is_empty() and sdef.has("requirements") and sdef["requirements"] is Dictionary:
		return sdef["requirements"]
	return DEFAULT_STAGE_REQS.get(stage_num, {})

func _current_metrics() -> Dictionary:
	var pop: int = 0
	for sid in (_state.territory.get("settlements", {}) as Dictionary).keys():
		pop += int(_state.territory["settlements"][sid].get("population", 0))
	return {
		"forge_level": int(_state.blacksmith.get("level", 1)),
		"crafted_total": int(_state.blacksmith.get("crafted_total", 0)),
		"gold": _economy.get_balance("gold").to_float_clamped(1e30),
		"fame": _economy.get_balance("fame").to_float_clamped(1e30),
		"influence": _economy.get_balance("influence").to_float_clamped(1e30),
		"adventurers": (_state.guild.get("adventurers", {}) as Dictionary).size(),
		"expeditions": int(_state.guild.get("expeditions_completed", 0)),
		"trades": int(_state.caravan.get("trades_completed", 0)),
		"population": pop,
		"research": (_state.world.get("completed_research", {}) as Dictionary).size(),
		"army_power": float(_state.territory.get("army_power", 0.0)),
	}

func get_unlock_progress(stage_num: int) -> Dictionary:
	if stage_num <= 1:
		return {"stage": 1, "unlocked": true, "ready": true, "conditions": []}
	var unlocked: bool = _state.is_stage_unlocked(stage_num)
	var reqs: Dictionary = _get_requirements(stage_num)
	var metrics: Dictionary = _current_metrics()
	var conds: Array[Dictionary] = []
	var all_met: bool = _state.is_stage_unlocked(stage_num - 1)
	for rk in reqs.keys():
		var target_val: float = float(reqs[rk])
		var cur_val: float = float(metrics.get(str(rk), 0.0))
		var met: bool = cur_val >= target_val
		if not met:
			all_met = false
		conds.append({
			"metric": str(rk),
			"current": cur_val,
			"target": target_val,
			"ratio": clampf(cur_val / maxf(1.0, target_val), 0.0, 1.0),
			"met": met,
		})
	return {
		"stage": stage_num,
		"unlocked": unlocked,
		"ready": all_met and not unlocked,
		"conditions": conds,
	}

func try_unlock_next_stage() -> Dictionary:
	var cur: int = int(_state.stages.get("current_stage", 1))
	if cur >= GameEnumsScript.Stage.STAGE_11_TRANSCENDENT:
		return GameEnumsScript.result_err("MAX_STAGE", "err_max_stage")
	var nxt: int = cur + 1
	var prog: Dictionary = get_unlock_progress(nxt)
	if not bool(prog["ready"]):
		return GameEnumsScript.result_err("REQUIREMENTS_UNMET", "err_stage_req_unmet", prog)
	return _unlock_stage(nxt)

func evaluate_and_unlock_eligible() -> Array[int]:
	var unlocked_now: Array[int] = []
	var cur: int = int(_state.stages.get("current_stage", 1))
	while cur < GameEnumsScript.Stage.STAGE_11_TRANSCENDENT:
		var nxt: int = cur + 1
		var prog: Dictionary = get_unlock_progress(nxt)
		if bool(prog["ready"]):
			_unlock_stage(nxt)
			unlocked_now.append(nxt)
			cur = nxt
		else:
			break
	return unlocked_now

func _unlock_stage(stage_num: int) -> Dictionary:
	var arr: Array = _state.stages.get("unlocked_stages", [1])
	if not arr.has(stage_num):
		arr.append(stage_num)
	_state.stages["unlocked_stages"] = arr
	_state.stages["current_stage"] = maxi(int(_state.stages.get("current_stage", 1)), stage_num)
	# Expand settlement tier visually as stages advance
	var main_st: Dictionary = _state.territory["settlements"].get("ironhearth_village", {})
	if not main_st.is_empty():
		if stage_num >= GameEnumsScript.Stage.STAGE_10_EMPIRE:
			main_st["tier"] = "empire"
			main_st["max_population"] = maxi(int(main_st.get("max_population", 30)), 800)
		elif stage_num >= GameEnumsScript.Stage.STAGE_09_KINGDOM:
			main_st["tier"] = "kingdom"
			main_st["max_population"] = maxi(int(main_st.get("max_population", 30)), 400)
			_state.territory["capital_level"] = maxi(1, int(_state.territory.get("capital_level", 0)))
		elif stage_num >= GameEnumsScript.Stage.STAGE_08_FIEF:
			main_st["tier"] = "fief"
			main_st["max_population"] = maxi(int(main_st.get("max_population", 30)), 220)
		elif stage_num >= GameEnumsScript.Stage.STAGE_07_CITY:
			main_st["tier"] = "city"
			main_st["max_population"] = maxi(int(main_st.get("max_population", 30)), 120)

	_bus.emit_event(GameEnumsScript.EventName.STAGE_UNLOCKED, {"stage": stage_num})
	_bus.emit_event(GameEnumsScript.EventName.CHRONICLE_RECORDED, {"title_key": "chron_stage_%d" % stage_num, "stage": stage_num})
	return GameEnumsScript.result_ok("STAGE_UNLOCKED", "msg_stage_unlocked", {"stage": stage_num})
