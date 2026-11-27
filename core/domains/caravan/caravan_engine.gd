class_name CaravanEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const MarketSimulatorScript = preload("res://core/domains/caravan/market_simulator.gd")

const TRANSPORT_TIERS := {
	1: {"id": "cart", "capacity": 100, "speed": 1.0, "upgrade_cost": 0},
	2: {"id": "wagon", "capacity": 320, "speed": 1.35, "upgrade_cost": 4500},
	3: {"id": "ship", "capacity": 1100, "speed": 1.75, "upgrade_cost": 35000},
	4: {"id": "arcane_vessel", "capacity": 4000, "speed": 2.40, "upgrade_cost": 280000},
}

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _rng: DeterministicRNG
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_economy: EconomyEngine,
	p_rng: DeterministicRNG,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_economy = p_economy
	_rng = p_rng
	_bus = p_bus
	MarketSimulatorScript.ensure_city_markets(_state.caravan["market_prices"], _catalog.get_catalog_list("trade_cities"), _rng)
	_ensure_orders_and_auctions()

func _ensure_orders_and_auctions() -> void:
	if (_state.caravan.get("royal_orders", []) as Array).is_empty():
		_state.caravan["royal_orders"] = [
			{"id": "royal_steel_batch", "resource": "minerals", "qty": 25, "reward_gold": 1200, "reward_influence": 8},
			{"id": "royal_timber_batch", "resource": "wood", "qty": 30, "reward_gold": 1100, "reward_influence": 6},
		]
	if (_state.caravan.get("auctions", []) as Array).is_empty():
		_state.caravan["auctions"] = [
			{"id": "lot_rare_ore", "reward_material": "mithril_ore", "qty": 6, "min_bid": 900, "highest_bid": 0},
			{"id": "lot_mana_cache", "reward_resource": "mana_stones", "qty": 10, "min_bid": 1400, "highest_bid": 0},
		]

func tick_markets(dt_sec: float, active_events: Array = []) -> void:
	MarketSimulatorScript.ensure_city_markets(_state.caravan["market_prices"], _catalog.get_catalog_list("trade_cities"), _rng)
	MarketSimulatorScript.step_markets(_state.caravan["market_prices"], dt_sec, active_events, _catalog, _rng)

func upgrade_transport(vehicle_id: String = "") -> Dictionary:
	var cur: int = int(_state.caravan.get("transport_tier", 1))
	if cur >= 4:
		# Allow enhancing current tier further
		var enh: int = int(_state.caravan.get("transport_enhance", 0))
		var ecost := {"gold": BigNumberScript.from_int(50000 * (enh + 1))}
		var sp2: Dictionary = _economy.try_spend(ecost, "enhance_transport", GameEnumsScript.Domain.CARAVAN, false)
		if not bool(sp2["ok"]):
			return sp2
		_state.caravan["transport_enhance"] = enh + 1
		return GameEnumsScript.result_ok("TRANSPORT_ENHANCED", "msg_transport_enhanced", {"tier": cur, "enhance": enh + 1})
	var nxt: int = cur + 1
	var tinfo: Dictionary = TRANSPORT_TIERS[nxt]
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(int(tinfo["upgrade_cost"]))}, "upgrade_transport:" + vehicle_id, GameEnumsScript.Domain.CARAVAN, false)
	if not bool(sp["ok"]):
		return sp
	_state.caravan["transport_tier"] = nxt
	return GameEnumsScript.result_ok("TRANSPORT_UPGRADED", "msg_transport_upgraded", {"tier": nxt, "id": tinfo["id"]})

func hire_merchant(merchant_id: String = "") -> Dictionary:
	var merchants: Array = _state.caravan.get("merchants", [])
	var cost: int = 400 * (merchants.size() + 1)
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(cost)}, "hire_merchant", GameEnumsScript.Domain.CARAVAN, false)
	if not bool(sp["ok"]):
		return sp
	var mid: String = merchant_id if not merchant_id.is_empty() else "merchant_%d" % (merchants.size() + 1)
	var rec := {"id": mid, "name": "상단원 %d" % (merchants.size() + 1), "skill": 1.0 + 0.15 * float(merchants.size()), "busy": false}
	merchants.append(rec)
	_state.caravan["merchants"] = merchants
	return GameEnumsScript.result_ok("MERCHANT_HIRED", "msg_merchant_hired", rec)

func dispatch_caravan(route_id: String, cargo: Dictionary, merchant_id: String = "", escort_party_id: String = "") -> Dictionary:
	var city_id: String = route_id
	var markets: Dictionary = _state.caravan.get("market_prices", {})
	if not markets.has(city_id):
		if not markets.is_empty():
			city_id = str(markets.keys()[0])
		else:
			return GameEnumsScript.result_err("INVALID_ROUTE", "err_invalid_route")

	var tier: int = int(_state.caravan.get("transport_tier", 1))
	var enh: int = int(_state.caravan.get("transport_enhance", 0))
	var tinfo: Dictionary = TRANSPORT_TIERS.get(tier, TRANSPORT_TIERS[1])
	var cap_inc: float = _modifiers.get_value(GameEnumsScript.StatId.CARAVAN_CAPACITY_REL_INC)
	var stage_num: int = int(_state.stages.get("current_stage", 1))
	var max_cargo_gold: float = float(tinfo["capacity"]) * (1.0 + cap_inc) * (1.0 + 0.25 * float(enh)) * (4.0 * pow(1.85, float(stage_num - 1)))
	var max_cargo_bn: BigNumber = BigNumberScript.from_float(maxf(200.0, floor(max_cargo_gold)))

	var buy_budget: BigNumber = BigNumberScript.coerce(cargo.get("budget_gold", 200))
	if buy_budget.gt(max_cargo_bn):
		buy_budget = max_cargo_bn
	if buy_budget.lte(BigNumberScript.zero()):
		return GameEnumsScript.result_err("INVALID_CARGO", "err_invalid_cargo")
	var sp: Dictionary = _economy.try_spend({"gold": buy_budget}, "caravan_cargo:" + city_id, GameEnumsScript.Domain.CARAVAN, false)
	if not bool(sp["ok"]):
		return sp

	var time_red: float = _modifiers.get_value(GameEnumsScript.StatId.CARAVAN_TIME_REL_RED)
	var base_sec: float = 45.0 / float(tinfo["speed"])
	var travel_sec: float = maxf(10.0, base_sec * (1.0 - time_red))

	var good_id: String = str(cargo.get("good_id", "steel_blades"))
	var city_mult: float = float((markets[city_id] as Dictionary).get(good_id, 1.15))
	var has_escort: bool = not escort_party_id.is_empty()
	var risk: float = 0.04 if has_escort else 0.14
	var trip := {
		"route_id": city_id,
		"good_id": good_id,
		"budget_gold": buy_budget.to_dict(),
		"merchant_id": merchant_id,
		"escort_party_id": escort_party_id,
		"price_mult": city_mult,
		"risk": risk,
		"remaining_sec": travel_sec,
		"total_sec": travel_sec,
	}
	(_state.caravan["active_trips"] as Array).append(trip)
	return GameEnumsScript.result_ok("CARAVAN_DISPATCHED", "msg_caravan_dispatched", trip)

func place_auction_bid(lot_id: String, amount: Variant) -> Dictionary:
	var bid_bn: BigNumber = BigNumberScript.coerce(amount)
	var auctions: Array = _state.caravan.get("auctions", [])
	for i in range(auctions.size()):
		if str(auctions[i].get("id", "")) == lot_id:
			var lot: Dictionary = auctions[i]
			var min_bid: BigNumber = BigNumberScript.from_int(int(lot.get("min_bid", 500)))
			if bid_bn.lt(min_bid):
				return GameEnumsScript.result_err("BID_TOO_LOW", "err_bid_too_low")
			var sp: Dictionary = _economy.try_spend({"gold": bid_bn}, "auction_bid:" + lot_id, GameEnumsScript.Domain.CARAVAN, false)
			if not bool(sp["ok"]):
				return sp
			var grant_map: Dictionary = {}
			if lot.has("reward_material"):
				grant_map[str(lot["reward_material"])] = BigNumberScript.from_int(int(lot.get("qty", 5)))
			elif lot.has("reward_resource"):
				grant_map[str(lot["reward_resource"])] = BigNumberScript.from_int(int(lot.get("qty", 5)))
			_economy.grant(grant_map, "auction_win:" + lot_id, GameEnumsScript.Domain.CARAVAN, false)
			auctions.remove_at(i)
			_ensure_orders_and_auctions()
			return GameEnumsScript.result_ok("AUCTION_WON", "msg_auction_won", {"lot_id": lot_id, "rewards": grant_map})
	return GameEnumsScript.result_err("LOT_NOT_FOUND", "err_lot_not_found")

func fulfill_royal_supply(order_id: String) -> Dictionary:
	var orders: Array = _state.caravan.get("royal_orders", [])
	for i in range(orders.size()):
		if str(orders[i].get("id", "")) == order_id:
			var ord: Dictionary = orders[i]
			var sp: Dictionary = _economy.try_spend({str(ord["resource"]): BigNumberScript.from_int(int(ord["qty"]))}, "royal_supply:" + order_id, GameEnumsScript.Domain.CARAVAN, false)
			if not bool(sp["ok"]):
				return sp
			var rew := {
				"gold": BigNumberScript.from_int(int(ord.get("reward_gold", 1000))),
				"influence": BigNumberScript.from_int(int(ord.get("reward_influence", 5))),
			}
			_economy.grant(rew, "royal_supply_reward:" + order_id, GameEnumsScript.Domain.CARAVAN, false)
			orders.remove_at(i)
			_ensure_orders_and_auctions()
			return GameEnumsScript.result_ok("ROYAL_SUPPLY_DONE", "msg_royal_supply_done", rew)
	return GameEnumsScript.result_err("ORDER_NOT_FOUND", "err_order_not_found")

func open_overseas_branch(city_id: String) -> Dictionary:
	var branches: Dictionary = _state.caravan.get("overseas_branches", {})
	var cur_lv: int = int(branches.get(city_id, 0))
	var cost: int = 8000 * (cur_lv + 1)
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(cost)}, "overseas_branch:" + city_id, GameEnumsScript.Domain.CARAVAN, false)
	if not bool(sp["ok"]):
		return sp
	branches[city_id] = cur_lv + 1
	_state.caravan["overseas_branches"] = branches
	return GameEnumsScript.result_ok("BRANCH_OPENED", "msg_branch_opened", {"city_id": city_id, "level": cur_lv + 1})

func exchange_rare_resource(offer_id: String) -> Dictionary:
	var offers := {
		"ex_mana_from_gold": {"cost": {"gold": 1200}, "reward": {"mana_stones": 5}},
		"ex_herbs_from_gold": {"cost": {"gold": 400}, "reward": {"herbs": 20}},
		"ex_mithril_from_mana": {"cost": {"mana_stones": 8}, "reward": {"mithril_ore": 4}},
	}
	if not offers.has(offer_id):
		return GameEnumsScript.result_err("OFFER_NOT_FOUND", "err_offer_not_found")
	var off: Dictionary = offers[offer_id]
	var sp: Dictionary = _economy.try_spend(off["cost"], "rare_exchange:" + offer_id, GameEnumsScript.Domain.CARAVAN, false)
	if not bool(sp["ok"]):
		return sp
	_economy.grant(off["reward"], "rare_exchange_out:" + offer_id, GameEnumsScript.Domain.CARAVAN, false)
	return GameEnumsScript.result_ok("EXCHANGED", "msg_exchanged", off["reward"])

func set_automation(cfg: Dictionary) -> Dictionary:
	var auto: Dictionary = _state.caravan.get("automation", {})
	for k in ["enabled", "goods_filter", "max_budget_ratio", "risk_tolerance", "min_profit_margin"]:
		if cfg.has(k):
			auto[k] = cfg[k]
	_state.caravan["automation"] = auto
	return GameEnumsScript.result_ok("CARAVAN_AUTO_SET", "", auto.duplicate(true))

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	tick_markets(dt_sec, _state.world.get("active_world_events", []))

	# Overseas branches yield passive international trade income
	var branches: Dictionary = _state.caravan.get("overseas_branches", {})
	if not branches.is_empty():
		var branch_sum: int = 0
		for cid in branches.keys():
			branch_sum += int(branches[cid])
		var profit_inc: float = _modifiers.get_value(GameEnumsScript.StatId.TRADE_PROFIT_REL_INC)
		var passive_gold: float = float(branch_sum) * 8.0 * (1.0 + profit_inc) * dt_sec
		if passive_gold >= 1.0:
			_economy.grant({"gold": BigNumberScript.from_float(floor(passive_gold))}, "overseas_branch_income", GameEnumsScript.Domain.CARAVAN, false)

	# Complete active caravan trips
	var trips: Array = _state.caravan.get("active_trips", [])
	var remain: Array = []
	for trip in trips:
		trip["remaining_sec"] = float(trip.get("remaining_sec", 0.0)) - dt_sec
		if float(trip["remaining_sec"]) <= 0.0:
			_complete_trip(trip)
		else:
			remain.append(trip)
	_state.caravan["active_trips"] = remain

	# Automated trade dispatch if enabled and idle
	var auto: Dictionary = _state.caravan.get("automation", {})
	if bool(auto.get("enabled", false)) and remain.is_empty():
		var gold_bal: BigNumber = _economy.get_balance("gold")
		var max_ratio: float = clampf(float(auto.get("max_budget_ratio", 0.25)), 0.05, 0.50)
		var budget: BigNumber = gold_bal.mul_float(max_ratio)
		if budget.gte(BigNumberScript.from_int(100)):
			var best_city: String = ""
			var best_good: String = "steel_blades"
			var best_mult: float = 0.0
			for cid in (_state.caravan["market_prices"] as Dictionary).keys():
				var gmap: Dictionary = _state.caravan["market_prices"][cid]
				for g in gmap.keys():
					var m: float = float(gmap[g])
					if m > best_mult:
						best_mult = m
						best_city = str(cid)
						best_good = str(g)
			var min_margin: float = float(auto.get("min_profit_margin", 0.10))
			if not best_city.is_empty() and (best_mult - 1.0) >= min_margin:
				dispatch_caravan(best_city, {"good_id": best_good, "budget_gold": budget})

func _complete_trip(trip: Dictionary) -> void:
	var budget: BigNumber = BigNumberScript.coerce(trip.get("budget_gold", 100))
	var price_mult: float = float(trip.get("price_mult", 1.15))
	var profit_inc: float = _modifiers.get_value(GameEnumsScript.StatId.TRADE_PROFIT_REL_INC)
	var cap_inc: float = _modifiers.get_value(GameEnumsScript.StatId.CARAVAN_CAPACITY_REL_INC)
	var biz_eff: float = _modifiers.get_value(GameEnumsScript.StatId.ALL_BUSINESS_EFF_REL_INC)

	var risk: float = float(trip.get("risk", 0.10))
	var ambushed: bool = _rng.roll_chance(risk)
	var return_mult: float = 0.85 if ambushed else (maxf(1.08, price_mult) * (1.0 + profit_inc * 0.45 + cap_inc * 0.10 + biz_eff * 0.25))
	var payout: BigNumber = budget.mul_float(return_mult)
	_economy.grant({"gold": payout, "fame": BigNumberScript.from_int(2 if not ambushed else 0)}, "caravan_return:" + str(trip["route_id"]), GameEnumsScript.Domain.CARAVAN, false)
	_state.caravan["trades_completed"] = int(_state.caravan.get("trades_completed", 0)) + 1
	_bus.emit_event(GameEnumsScript.EventName.TRADE_COMPLETED, {
		"route_id": trip["route_id"],
		"good_id": trip["good_id"],
		"payout": payout.to_dict(),
		"ambushed": ambushed,
	})
