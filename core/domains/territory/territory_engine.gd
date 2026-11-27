class_name TerritoryAndRealmEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const KingdomEngineScript = preload("res://core/domains/territory/kingdom_engine.gd")
const SpecializationScorerScript = preload("res://core/domains/territory/specialization_scorer.gd")

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _bus: DomainEventBus
var _prod_accum: float = 0.0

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

func start_construction(building_id: String, settlement_id: String = "ironhearth_village") -> Dictionary:
	var bdef: Dictionary = _catalog.get_building_def(building_id)
	if bdef.is_empty():
		return GameEnumsScript.result_err("BUILDING_NOT_FOUND", "err_building_not_found")
	var req_stage: int = int(bdef.get("unlock_stage", 1))
	if not _state.is_stage_unlocked(req_stage):
		return GameEnumsScript.result_err("STAGE_LOCKED", "err_stage_locked", {"required_stage": req_stage})

	var settlements: Dictionary = _state.territory.get("settlements", {})
	if not settlements.has(settlement_id):
		settlements[settlement_id] = {
			"id": settlement_id,
			"tier": "village",
			"population": 10,
			"max_population": 30,
			"satisfaction": 75.0,
			"security": 70.0,
			"tax_rate": 0.10,
			"specialization": "general",
		}
		_state.territory["settlements"] = settlements

	var cost: Dictionary = bdef.get("build_cost", {"gold": 250, "wood": 15, "minerals": 10})
	var sp: Dictionary = _economy.try_spend(cost, "build:" + building_id, GameEnumsScript.Domain.TERRITORY, false)
	if not bool(sp["ok"]):
		return sp

	var seq: int = int(_state.territory.get("next_building_seq", 2))
	_state.territory["next_building_seq"] = seq + 1
	var inst_id: String = "bld_inst_%d" % seq
	var build_time: float = maxf(2.0, float(bdef.get("build_time_sec", 15.0)))
	var speed_inc: float = _modifiers.get_value(GameEnumsScript.StatId.BUILD_SPEED_REL_INC)
	var eff_time: float = maxf(1.0, build_time / (1.0 + speed_inc))

	var inst := {
		"instance_id": inst_id,
		"building_id": building_id,
		"settlement_id": settlement_id,
		"level": 1,
		"remaining_sec": eff_time,
		"total_sec": eff_time,
		"under_construction": true,
	}
	_state.territory["buildings"][inst_id] = inst
	return GameEnumsScript.result_ok("CONSTRUCTION_STARTED", "msg_build_started", inst)

func upgrade_building(instance_id: String) -> Dictionary:
	var blds: Dictionary = _state.territory.get("buildings", {})
	if not blds.has(instance_id):
		return GameEnumsScript.result_err("INSTANCE_NOT_FOUND", "err_building_instance_not_found")
	var inst: Dictionary = blds[instance_id]
	if bool(inst.get("under_construction", false)):
		return GameEnumsScript.result_err("ALREADY_BUILDING", "err_under_construction")
	var bdef: Dictionary = _catalog.get_building_def(str(inst.get("building_id", "")))
	var cur_lv: int = int(inst.get("level", 1))
	var max_lv: int = int(bdef.get("max_level", 10))
	if cur_lv >= max_lv:
		return GameEnumsScript.result_err("MAX_LEVEL", "err_building_max_level")

	var base_cost: Dictionary = bdef.get("build_cost", {"gold": 250, "wood": 15, "minerals": 10})
	var mult: float = pow(1.55, float(cur_lv))
	var upg_cost: Dictionary = {}
	for k in base_cost.keys():
		upg_cost[k] = BigNumberScript.from_float(ceil(float(base_cost[k]) * mult))
	var sp: Dictionary = _economy.try_spend(upg_cost, "upgrade_building:" + instance_id, GameEnumsScript.Domain.TERRITORY, false)
	if not bool(sp["ok"]):
		return sp

	inst["level"] = cur_lv + 1
	_apply_building_completion_effects(inst)
	_modifiers.mark_dirty()
	_bus.emit_event(GameEnumsScript.EventName.BUILDING_UPGRADED, {
		"instance_id": instance_id,
		"building_id": inst["building_id"],
		"new_level": inst["level"],
	})
	return GameEnumsScript.result_ok("BUILDING_UPGRADED", "msg_building_upgraded", inst)

func _apply_building_completion_effects(inst: Dictionary) -> void:
	var bdef: Dictionary = _catalog.get_building_def(str(inst.get("building_id", "")))
	var sid: String = str(inst.get("settlement_id", "ironhearth_village"))
	var lv: int = int(inst.get("level", 1))
	var st: Dictionary = _state.territory["settlements"].get(sid, {})
	if not st.is_empty():
		var pop_cap_add: int = int(bdef.get("pop_capacity", 0))
		if pop_cap_add > 0:
			var scaled_pop: int = pop_cap_add * (1 + lv / 2)
			st["max_population"] = int(st.get("max_population", 30)) + scaled_pop
			st["population"] = mini(int(st["max_population"]), int(st.get("population", 12)) + maxi(4, int(ceil(float(scaled_pop) * 0.75))))
		var sec_add: float = float(bdef.get("security_bonus", 0.0))
		if sec_add > 0.0:
			st["security"] = minf(100.0, float(st.get("security", 70.0)) + sec_add)
	var army_add: float = float(bdef.get("army_power", 0.0))
	if army_add > 0.0:
		_state.territory["army_power"] = float(_state.territory.get("army_power", 0.0)) + army_add * (1.0 + 0.35 * float(lv - 1))
	var prest_add: float = float(bdef.get("prestige", 0.0))
	if prest_add > 0.0:
		_state.territory["kingdom_prestige"] = float(_state.territory.get("kingdom_prestige", 0.0)) + prest_add
	if str(inst.get("building_id", "")) == "bld_forge_workshop":
		_state.blacksmith["forge_tier"] = clampi(lv, 1, 6)

func set_tax_rate(rate: float, settlement_id: String = "ironhearth_village") -> Dictionary:
	var clamped: float = clampf(rate, 0.0, 0.35)
	var st: Dictionary = _state.territory["settlements"].get(settlement_id, {})
	if st.is_empty():
		return GameEnumsScript.result_err("SETTLEMENT_NOT_FOUND", "err_settlement_not_found")
	st["tax_rate"] = clamped
	return GameEnumsScript.result_ok("TAX_UPDATED", "msg_tax_updated", {"settlement_id": settlement_id, "tax_rate": clamped})

func set_policy(policy_id: String, enabled: bool) -> Dictionary:
	var res: Dictionary = KingdomEngineScript.set_policy(_state, policy_id, enabled)
	if bool(res["ok"]):
		_modifiers.mark_dirty()
	return res

func enact_law(law_id: String) -> Dictionary:
	var res: Dictionary = KingdomEngineScript.enact_law(_state, _economy, _bus, law_id)
	if bool(res["ok"]):
		_modifiers.mark_dirty()
	return res

func diplomacy_action(faction_id: String, action: String) -> Dictionary:
	return KingdomEngineScript.diplomacy_action(_state, _economy, faction_id, action)

func designate_national_treasure(item_uuid: String) -> Dictionary:
	var res: Dictionary = KingdomEngineScript.designate_national_treasure(_state, _bus, item_uuid)
	if bool(res["ok"]):
		_modifiers.mark_dirty()
	return res

func compute_national_specialization() -> Dictionary:
	return SpecializationScorerScript.compute(_state, _catalog)

func get_total_population() -> int:
	var total: int = 0
	for sid in (_state.territory.get("settlements", {}) as Dictionary).keys():
		total += int(_state.territory["settlements"][sid].get("population", 0))
	return total

func get_visual_world_snapshot() -> Dictionary:
	var buildings_vis: Array[Dictionary] = []
	for inst_id in (_state.territory.get("buildings", {}) as Dictionary).keys():
		var inst: Dictionary = _state.territory["buildings"][inst_id]
		var bdef: Dictionary = _catalog.get_building_def(str(inst.get("building_id", "")))
		var lv: int = int(inst.get("level", 1))
		var tier_sprites: Array = bdef.get("tier_sprites", [])
		var sprite: String = str(bdef.get("icon_path", ""))
		if not tier_sprites.is_empty():
			sprite = str(tier_sprites[mini(lv - 1, tier_sprites.size() - 1)])
		buildings_vis.append({
			"instance_id": inst_id,
			"building_id": inst["building_id"],
			"level": lv,
			"under_construction": bool(inst.get("under_construction", false)),
			"sprite": sprite,
			"category": str(bdef.get("category", "village")),
		})
	return {
		"stage": int(_state.stages.get("current_stage", 1)),
		"forge_tier": int(_state.blacksmith.get("forge_tier", 1)),
		"population": get_total_population(),
		"time_of_day": float(_state.territory.get("world_time_of_day", 0.35)),
		"weather": str(_state.territory.get("weather", "clear")),
		"buildings": buildings_vis,
		"primary_specialization": str(_state.territory.get("primary_specialization", "balanced")),
		"national_treasures_count": (_state.territory.get("national_treasures", []) as Array).size(),
	}

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	# Advance day/night cycle (1 full cycle = 240s real time)
	var tod: float = float(_state.territory.get("world_time_of_day", 0.35)) + dt_sec / 240.0
	_state.territory["world_time_of_day"] = fmod(tod, 1.0)

	# Advance buildings under construction
	var blds: Dictionary = _state.territory.get("buildings", {})
	for inst_id in blds.keys():
		var inst: Dictionary = blds[inst_id]
		if bool(inst.get("under_construction", false)):
			inst["remaining_sec"] = float(inst.get("remaining_sec", 0.0)) - dt_sec
			if float(inst["remaining_sec"]) <= 0.0:
				inst["under_construction"] = false
				inst["remaining_sec"] = 0.0
				_apply_building_completion_effects(inst)
				_modifiers.mark_dirty()
				_bus.emit_event(GameEnumsScript.EventName.BUILDING_UPGRADED, {
					"instance_id": inst_id,
					"building_id": inst["building_id"],
					"new_level": int(inst.get("level", 1)),
				})

	# Periodic production & tax tick (every 5s equivalent, scales cleanly for macro offline ticks)
	_prod_accum += dt_sec
	if _prod_accum >= 5.0:
		var steps: float = _prod_accum / 5.0
		_prod_accum = 0.0
		_run_production_cycle(steps)

func _run_production_cycle(steps: float) -> void:
	var res_inc: float = _modifiers.get_value(GameEnumsScript.StatId.RESOURCE_PROD_REL_INC)
	var farm_inc: float = _modifiers.get_value(GameEnumsScript.StatId.FARM_PROD_REL_INC)
	var biz_eff: float = _modifiers.get_value(GameEnumsScript.StatId.ALL_BUSINESS_EFF_REL_INC)
	var global_mult: float = (1.0 + res_inc + biz_eff * 0.5) * steps

	var grants: Dictionary = {}
	# Base forge ambient ore/coal/timber/gold trickles even at Stage 1 so player never deadlocks
	grants["gold"] = BigNumberScript.from_float(maxf(1.0, floor(6.0 * global_mult)))
	grants["minerals"] = BigNumberScript.from_float(maxf(1.0, floor(1.2 * global_mult)))
	grants["iron_ore"] = BigNumberScript.from_float(maxf(1.0, floor(1.5 * steps)))
	grants["coal_chunk"] = BigNumberScript.from_float(maxf(1.0, floor(1.0 * steps)))
	grants["oak_timber"] = BigNumberScript.from_float(maxf(1.0, floor(0.8 * steps)))
	grants["enhance_stone_low"] = BigNumberScript.from_float(maxf(0.0, floor(0.4 * steps)))

	var blds: Dictionary = _state.territory.get("buildings", {})
	for inst_id in blds.keys():
		var inst: Dictionary = blds[inst_id]
		if bool(inst.get("under_construction", false)):
			continue
		var bdef: Dictionary = _catalog.get_building_def(str(inst.get("building_id", "")))
		var lv: int = int(inst.get("level", 1))
		var prod: Dictionary = bdef.get("production_per_5s", {})
		for rk in prod.keys():
			var base_amt: float = float(prod[rk]) * float(lv)
			var mult: float = global_mult * ((1.0 + farm_inc) if rk == "food" else 1.0)
			var cur: BigNumber = BigNumberScript.coerce(grants.get(rk, BigNumberScript.zero()))
			grants[rk] = cur.add(BigNumberScript.from_float(base_amt * mult))

	# Tax revenue & natural population growth across settlements
	for sid in (_state.territory.get("settlements", {}) as Dictionary).keys():
		var st: Dictionary = _state.territory["settlements"][sid]
		var pop: int = int(st.get("population", 12))
		var max_pop: int = int(st.get("max_population", 30))
		var tax: float = float(st.get("tax_rate", 0.10))
		var sat: float = float(st.get("satisfaction", 75.0))
		# High taxes gradually lower satisfaction; fair taxes grow population
		if tax > 0.20:
			st["satisfaction"] = maxf(20.0, sat - (tax - 0.20) * 4.0 * steps)
		elif sat < 85.0:
			st["satisfaction"] = minf(100.0, sat + 0.4 * steps)
		if pop < max_pop and sat >= 60.0 and steps >= 1.0:
			st["population"] = mini(max_pop, pop + int(maxf(1.0, floor(steps * 0.25))))
		var tax_gold: float = float(pop) * tax * 18.0 * (sat / 100.0) * global_mult
		if tax_gold >= 1.0:
			var cur_g: BigNumber = BigNumberScript.coerce(grants.get("gold", BigNumberScript.zero()))
			grants["gold"] = cur_g.add(BigNumberScript.from_float(floor(tax_gold)))

	_economy.grant(grants, "territory_production", GameEnumsScript.Domain.TERRITORY, false)
