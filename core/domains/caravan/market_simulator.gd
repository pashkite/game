class_name MarketSimulator
extends RefCounted

const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")

# Strict price clamp invariants from TECHNICAL_DESIGN.md §4.4:
# Normal fluctuation: [0.60x, 1.85x]; Extreme world events hard clamp: [0.50x, 2.50x]
const NORMAL_MIN_MULT: float = 0.60
const NORMAL_MAX_MULT: float = 1.85
const HARD_MIN_MULT: float = 0.50
const HARD_MAX_MULT: float = 2.50

const DEFAULT_GOODS := ["iron_ingot", "steel_blades", "medicinal_herbs", "fine_timber", "mana_crystal", "royal_spices"]

static func ensure_city_markets(market_prices: Dictionary, cities: Array, rng: DeterministicRNG) -> void:
	var city_ids: Array[String] = []
	for c in cities:
		city_ids.append(str(c.get("id", "")))
	if city_ids.is_empty():
		city_ids = ["ironhearth_market", "silvercrown_port", "emberpeak_bazaar", "azure_harbor"]
	for cid in city_ids:
		if not market_prices.has(cid):
			var goods_map: Dictionary = {}
			for g in DEFAULT_GOODS:
				goods_map[g] = clampf(0.85 + rng.next_float() * 0.45, NORMAL_MIN_MULT, NORMAL_MAX_MULT)
			market_prices[cid] = goods_map

static func step_markets(market_prices: Dictionary, dt_sec: float, active_events: Array, catalog: RefCounted, rng: DeterministicRNG) -> void:
	if dt_sec <= 0.0:
		return
	var step_scale: float = minf(1.0, dt_sec / 60.0)
	var event_mults: Dictionary = {}
	for ev in active_events:
		var ev_def: Dictionary = catalog.call("get_world_event_def", str(ev.get("id", "")))
		var trade_mod: float = float(ev_def.get("trade_price_mult", 1.0))
		if trade_mod != 1.0:
			event_mults["global"] = float(event_mults.get("global", 1.0)) * trade_mod

	var global_ev: float = float(event_mults.get("global", 1.0))
	var min_bound: float = HARD_MIN_MULT if global_ev != 1.0 else NORMAL_MIN_MULT
	var max_bound: float = HARD_MAX_MULT if global_ev != 1.0 else NORMAL_MAX_MULT

	for cid in market_prices.keys():
		var gmap: Dictionary = market_prices[cid]
		for g in gmap.keys():
			var cur: float = float(gmap[g])
			# Mean reversion toward 1.05 prevents runaway arbitrage loops
			var target: float = 1.05 * global_ev
			var reverted: float = cur + (target - cur) * 0.18 * step_scale
			var shock: float = rng.next_float_range(-0.08, 0.08) * step_scale
			gmap[g] = clampf(reverted + shock, min_bound, max_bound)
