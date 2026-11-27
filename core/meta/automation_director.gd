class_name AutomationDirector
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")

const MANAGER_COSTS := {
	"forge_manager": 1200,
	"guild_manager": 2500,
	"caravan_manager": 4500,
	"hospital_manager": 5500,
	"construction_manager": 9000,
	"resource_manager": 12000,
	"treasury_manager": 22000,
	"chancellor": 60000,
}

var _state: GameState
var _economy: EconomyEngine
var _tick_accum: float = 0.0

func _init(p_state: GameState, p_economy: EconomyEngine) -> void:
	_state = p_state
	_economy = p_economy

func hire_manager(manager_id: String) -> Dictionary:
	if not MANAGER_COSTS.has(manager_id):
		return GameEnumsScript.result_err("INVALID_MANAGER", "err_invalid_manager")
	var mgrs: Dictionary = _state.automation.get("managers", {})
	var rec: Dictionary = mgrs.get(manager_id, {"hired": false, "enabled": false})
	if bool(rec.get("hired", false)):
		return GameEnumsScript.result_ok("ALREADY_HIRED", "", rec)
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(int(MANAGER_COSTS[manager_id]))}, "hire_manager:" + manager_id, GameEnumsScript.Domain.TERRITORY, false)
	if not bool(sp["ok"]):
		return sp
	rec["hired"] = true
	rec["enabled"] = true
	mgrs[manager_id] = rec
	_state.automation["managers"] = mgrs
	return GameEnumsScript.result_ok("MANAGER_HIRED", "msg_manager_hired", {"manager_id": manager_id, "config": rec})

func configure_manager(manager_id: String, cfg: Dictionary) -> Dictionary:
	var mgrs: Dictionary = _state.automation.get("managers", {})
	if not mgrs.has(manager_id):
		return GameEnumsScript.result_err("INVALID_MANAGER", "err_invalid_manager")
	var rec: Dictionary = mgrs[manager_id]
	for k in cfg.keys():
		if k != "hired":
			rec[k] = cfg[k]
	mgrs[manager_id] = rec
	_state.automation["managers"] = mgrs
	return GameEnumsScript.result_ok("MANAGER_CONFIGURED", "", rec.duplicate(true))

func stop_all() -> Dictionary:
	var mgrs: Dictionary = _state.automation.get("managers", {})
	for k in mgrs.keys():
		mgrs[k]["enabled"] = false
	_state.caravan["automation"]["enabled"] = false
	_state.hospital["automation"]["enabled"] = false
	return GameEnumsScript.result_ok("ALL_AUTOMATION_STOPPED", "msg_all_auto_stopped")

func tick(dt_sec: float, session: RefCounted) -> void:
	_tick_accum += dt_sec
	if _tick_accum < 10.0:
		return
	_tick_accum = 0.0

	var mgrs: Dictionary = _state.automation.get("managers", {})
	# 1. Forge Manager: auto craft & optionally auto enhance
	var fm: Dictionary = mgrs.get("forge_manager", {})
	if bool(fm.get("hired", false)) and bool(fm.get("enabled", false)):
		var rec_id: String = str(fm.get("auto_craft_recipe", "recipe_iron_sword"))
		if _state.inventory.size() < _state.inventory_capacity - 5:
			session.blacksmith.craft(rec_id, 1)

	# 2. Guild Manager: auto dispatch idle party_1
	var gm: Dictionary = mgrs.get("guild_manager", {})
	if bool(gm.get("hired", false)) and bool(gm.get("enabled", false)) and bool(gm.get("auto_dispatch", true)):
		if (_state.guild.get("active_expeditions", []) as Array).is_empty() and not (_state.guild["parties"].get("party_1", []) as Array).is_empty():
			var dungeons: Array = session.catalog.get_catalog_list("dungeons")
			var target_id: String = str(dungeons[0]["id"]) if not dungeons.is_empty() else "goblin_mine"
			session.guild.dispatch_party("party_1", "dungeon_explore", target_id, false)

	# 3. Caravan Manager: ensure caravan automation flag synced
	var cm: Dictionary = mgrs.get("caravan_manager", {})
	if bool(cm.get("hired", false)) and bool(cm.get("enabled", false)):
		_state.caravan["automation"]["enabled"] = true

	# 4. Hospital Manager: ensure hospital automation flag synced
	var hm: Dictionary = mgrs.get("hospital_manager", {})
	if bool(hm.get("hired", false)) and bool(hm.get("enabled", false)):
		_state.hospital["automation"]["enabled"] = true

	# 5. Resource / Treasury / Chancellor passive efficiency dividends
	var rm: Dictionary = mgrs.get("resource_manager", {})
	if bool(rm.get("hired", false)) and bool(rm.get("enabled", false)):
		_economy.grant({"minerals": BigNumberScript.from_int(3), "wood": BigNumberScript.from_int(3), "herbs": BigNumberScript.from_int(2)}, "resource_manager_bonus", GameEnumsScript.Domain.TERRITORY, false)

	var tm: Dictionary = mgrs.get("treasury_manager", {})
	if bool(tm.get("hired", false)) and bool(tm.get("enabled", false)):
		_economy.grant({"gold": BigNumberScript.from_int(45)}, "treasury_manager_interest", GameEnumsScript.Domain.TERRITORY, false)

	var ch: Dictionary = mgrs.get("chancellor", {})
	if bool(ch.get("hired", false)) and bool(ch.get("enabled", false)):
		_economy.grant({"influence": BigNumberScript.from_int(2), "research_points": BigNumberScript.from_int(2)}, "chancellor_governance", GameEnumsScript.Domain.KINGDOM, false)
