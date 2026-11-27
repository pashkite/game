class_name KingdomEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")

const VALID_LAWS := [
	"law_artisan_guild_charter",
	"law_free_trade_act",
	"law_royal_medical_code",
	"law_conscription_order",
	"law_academy_funding",
	"law_imperial_customs",
]

const VALID_POLICIES := [
	"policy_industry_subsidy",
	"policy_open_borders",
	"policy_public_health",
	"policy_frontier_defense",
	"policy_arcane_patronage",
	"policy_festival_calendar",
]

static func enact_law(state: GameState, economy: EconomyEngine, bus: DomainEventBus, law_id: String) -> Dictionary:
	if not VALID_LAWS.has(law_id):
		return GameEnumsScript.result_err("INVALID_LAW", "err_invalid_law")
	if bool(state.territory["laws"].get(law_id, false)):
		return GameEnumsScript.result_err("LAW_ALREADY_ENACTED", "err_law_exists")
	var sp: Dictionary = economy.try_spend({"influence": BigNumberScript.from_int(10), "gold": BigNumberScript.from_int(1500)}, "enact_law:" + law_id, GameEnumsScript.Domain.KINGDOM, false)
	if not bool(sp["ok"]):
		return sp
	state.territory["laws"][law_id] = true
	state.territory["kingdom_prestige"] = float(state.territory.get("kingdom_prestige", 0.0)) + 15.0
	bus.emit_event(GameEnumsScript.EventName.CHRONICLE_RECORDED, {"title_key": "chron_law_enacted", "law_id": law_id})
	return GameEnumsScript.result_ok("LAW_ENACTED", "msg_law_enacted", {"law_id": law_id})

static func set_policy(state: GameState, policy_id: String, enabled: bool) -> Dictionary:
	if not VALID_POLICIES.has(policy_id):
		return GameEnumsScript.result_err("INVALID_POLICY", "err_invalid_policy")
	state.territory["policies"][policy_id] = enabled
	return GameEnumsScript.result_ok("POLICY_UPDATED", "msg_policy_updated", {"policy_id": policy_id, "enabled": enabled})

static func diplomacy_action(state: GameState, economy: EconomyEngine, faction_id: String, action: String) -> Dictionary:
	var dip: Dictionary = state.territory.get("diplomacy", {})
	if not dip.has(faction_id):
		return GameEnumsScript.result_err("FACTION_NOT_FOUND", "err_faction_not_found")
	var fac: Dictionary = dip[faction_id]
	match action:
		"send_gift":
			var sp: Dictionary = economy.try_spend({"gold": BigNumberScript.from_int(800)}, "diplomacy_gift:" + faction_id, GameEnumsScript.Domain.KINGDOM, false)
			if not bool(sp["ok"]):
				return sp
			fac["relation"] = mini(100, int(fac.get("relation", 50)) + 15)
		"trade_pact":
			if int(fac.get("relation", 0)) < 55:
				return GameEnumsScript.result_err("RELATION_TOO_LOW", "err_relation_too_low")
			fac["trade_pact"] = true
			state.territory["kingdom_prestige"] = float(state.territory.get("kingdom_prestige", 0.0)) + 10.0
		"form_alliance":
			if int(fac.get("relation", 0)) < 75:
				return GameEnumsScript.result_err("RELATION_TOO_LOW", "err_relation_too_low")
			fac["alliance"] = true
			state.territory["kingdom_prestige"] = float(state.territory.get("kingdom_prestige", 0.0)) + 30.0
		_:
			return GameEnumsScript.result_err("INVALID_DIPLOMACY_ACTION", "err_invalid_action")
	dip[faction_id] = fac
	state.territory["diplomacy"] = dip
	return GameEnumsScript.result_ok("DIPLOMACY_DONE", "msg_diplomacy_done", {"faction_id": faction_id, "faction": fac})

static func designate_national_treasure(state: GameState, bus: DomainEventBus, item_uuid: String) -> Dictionary:
	var item: Dictionary = state.find_item(item_uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("ITEM_NOT_FOUND", "err_item_not_found")
	if int(item.get("rarity_rank", 1)) < GameEnumsScript.Rarity.LEGENDARY:
		return GameEnumsScript.result_err("MUST_BE_LEGENDARY", "err_treasure_requires_legendary")
	if not state.is_stage_unlocked(GameEnumsScript.Stage.STAGE_09_KINGDOM):
		return GameEnumsScript.result_err("KINGDOM_REQUIRED", "err_requires_kingdom_stage")
	var list: Array = state.territory.get("national_treasures", [])
	if list.has(item_uuid):
		return GameEnumsScript.result_ok("ALREADY_TREASURE", "", {"item_uuid": item_uuid})
	item["is_national_treasure"] = true
	item["locked"] = true
	list.append(item_uuid)
	state.territory["national_treasures"] = list
	state.territory["kingdom_prestige"] = float(state.territory.get("kingdom_prestige", 0.0)) + 50.0
	bus.emit_event(GameEnumsScript.EventName.CHRONICLE_RECORDED, {"title_key": "chron_national_treasure", "item_uuid": item_uuid})
	return GameEnumsScript.result_ok("DESIGNATED_TREASURE", "msg_national_treasure_set", {"item_uuid": item_uuid, "count": list.size()})
