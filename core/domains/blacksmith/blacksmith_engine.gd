class_name BlacksmithEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const InventoryEngineScript = preload("res://core/inventory/inventory_engine.gd")
const CodexAndSetEngineScript = preload("res://core/inventory/codex_set_engine.gd")
const EnhancementCalculatorScript = preload("res://core/domains/blacksmith/enhancement_calculator.gd")
const AutoEnhanceRunnerScript = preload("res://core/domains/blacksmith/auto_enhance_runner.gd")

const FORGE_TIER_COSTS := {
	2: {"gold": 2500, "minerals": 60, "wood": 50},
	3: {"gold": 18000, "minerals": 220, "wood": 150},
	4: {"gold": 120000, "minerals": 700, "mana_stones": 80},
	5: {"gold": 950000, "minerals": 2200, "mana_stones": 350},
	6: {"gold": 8000000, "minerals": 7500, "mana_stones": 1500},
}

const ENCHANT_CATALOG := {
	"enchant_ember": {"stat": "atk", "bonus": 0.12, "cost": {"gold": 300, "mana_stones": 2}},
	"enchant_bastion": {"stat": "def", "bonus": 0.15, "cost": {"gold": 300, "mana_stones": 2}},
	"enchant_swift": {"stat": "spd", "bonus": 0.10, "cost": {"gold": 400, "mana_stones": 3}},
	"enchant_fortune": {"stat": "loot", "bonus": 0.08, "cost": {"gold": 600, "mana_stones": 5}},
	"enchant_starforge": {"stat": "all", "bonus": 0.18, "cost": {"gold": 1500, "mana_stones": 12}},
}

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _inventory: InventoryEngine
var _codex: CodexAndSetEngine
var _rng: DeterministicRNG
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_economy: EconomyEngine,
	p_inventory: InventoryEngine,
	p_codex: CodexAndSetEngine,
	p_rng: DeterministicRNG,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_economy = p_economy
	_inventory = p_inventory
	_codex = p_codex
	_rng = p_rng
	_bus = p_bus
	_ensure_special_orders()

func _add_xp(amount: float) -> void:
	_state.blacksmith["xp"] = float(_state.blacksmith.get("xp", 0.0)) + amount
	var lv: int = int(_state.blacksmith.get("level", 1))
	var req: float = 50.0 * pow(1.35, float(lv - 1))
	while float(_state.blacksmith["xp"]) >= req:
		_state.blacksmith["xp"] = float(_state.blacksmith["xp"]) - req
		lv += 1
		_state.blacksmith["level"] = lv
		req = 50.0 * pow(1.35, float(lv - 1))

func _ensure_special_orders() -> void:
	var orders: Array = _state.blacksmith.get("active_orders", [])
	if orders.size() >= 3:
		return
	var templates := [
		{"id": "order_royal_blade", "target_subtype": "sword", "min_enhance": 2, "reward_gold": 450, "reward_fame": 5},
		{"id": "order_guard_helm", "target_subtype": "helmet", "min_enhance": 1, "reward_gold": 380, "reward_fame": 4},
		{"id": "order_miner_pick", "target_subtype": "pickaxe", "min_enhance": 1, "reward_gold": 420, "reward_fame": 5},
	]
	for tmpl in templates:
		var exists: bool = false
		for o in orders:
			if str(o.get("id", "")) == str(tmpl["id"]):
				exists = true
				break
		if not exists:
			orders.append(tmpl.duplicate(true))
	_state.blacksmith["active_orders"] = orders

func craft(recipe_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0 or qty > 50:
		return GameEnumsScript.result_err("INVALID_QTY", "err_invalid_qty")
	var rec: Dictionary = _catalog.get_recipe_def(recipe_id)
	if rec.is_empty():
		return GameEnumsScript.result_err("RECIPE_NOT_FOUND", "err_recipe_not_found")
	if str(rec.get("recipe_type", "craft")) != "craft":
		return GameEnumsScript.result_err("WRONG_RECIPE_TYPE", "err_wrong_recipe_type")
	if bool(rec.get("requires_research", false)) and not bool(_state.blacksmith["researched_recipes"].get(recipe_id, false)):
		return GameEnumsScript.result_err("RECIPE_LOCKED", "err_recipe_locked")

	var inputs: Dictionary = rec.get("inputs", {})
	var total_cost: Dictionary = {}
	for k in inputs.keys():
		total_cost[k] = BigNumberScript.coerce(inputs[k]).mul_float(float(qty))

	var spend: Dictionary = _economy.try_spend(total_cost, "craft:" + recipe_id, GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(spend["ok"]):
		return spend

	var selected_augs: Array = _state.augments.get("selected_augments", [])
	var extra_pp: float = _modifiers.get_value(GameEnumsScript.StatId.EXTRA_CRAFT_OUTPUT_PP)
	if selected_augs.has("aug_mass_production"):
		extra_pp = clampf(extra_pp + 0.25, 0.0, 0.90)
	var quality_inc: float = _modifiers.get_value(GameEnumsScript.StatId.CRAFT_QUALITY_INC)
	var has_legacy: bool = selected_augs.has("aug_artisan_legacy")

	var total_produced: int = qty
	for _i in range(qty):
		if extra_pp > 0.0 and _rng.roll_chance(extra_pp):
			total_produced += 1

	var out_id: String = str(rec.get("output_id", ""))
	var created_items: Array[Dictionary] = []
	for _j in range(total_produced):
		var q_roll: float = clampf(0.92 + _rng.next_float() * 0.20 + quality_inc * 0.15 + (0.12 if has_legacy else 0.0), 0.85, 1.50)
		var inst: Dictionary = _inventory.create_item_instance(out_id, {"quality": q_roll})
		if has_legacy:
			inst["provenance"]["feats"].append("장인의 유산 걸작")
		var add_res: Dictionary = _inventory.add_item(inst)
		created_items.append({"item": inst, "disposition": str(add_res.get("code", "ADDED"))})

	_state.blacksmith["crafted_total"] = int(_state.blacksmith.get("crafted_total", 0)) + total_produced
	_add_xp(12.0 * float(total_produced))
	_bus.emit_event(GameEnumsScript.EventName.ITEM_CRAFTED, {
		"recipe_id": recipe_id,
		"output_id": out_id,
		"count": total_produced,
		"items": created_items,
	})
	return GameEnumsScript.result_ok("CRAFTED", "msg_item_crafted", {
		"recipe_id": recipe_id,
		"output_id": out_id,
		"produced": total_produced,
		"items": created_items,
	})

func smelt(recipe_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0 or qty > 500:
		return GameEnumsScript.result_err("INVALID_QTY", "err_invalid_qty")
	var rec: Dictionary = _catalog.get_recipe_def(recipe_id)
	if rec.is_empty():
		return GameEnumsScript.result_err("RECIPE_NOT_FOUND", "err_recipe_not_found")
	if str(rec.get("recipe_type", "")) != "smelt":
		return GameEnumsScript.result_err("WRONG_RECIPE_TYPE", "err_wrong_recipe_type")
	var inputs: Dictionary = rec.get("inputs", {})
	var total_cost: Dictionary = {}
	for k in inputs.keys():
		total_cost[k] = BigNumberScript.coerce(inputs[k]).mul_float(float(qty))
	var spend: Dictionary = _economy.try_spend(total_cost, "smelt:" + recipe_id, GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(spend["ok"]):
		return spend
	var out_id: String = str(rec.get("output_id", ""))
	var out_qty: int = maxi(1, int(rec.get("output_qty", 1))) * qty
	_economy.grant({out_id: BigNumberScript.from_int(out_qty)}, "smelt_out:" + recipe_id, GameEnumsScript.Domain.BLACKSMITH, false)
	_add_xp(5.0 * float(qty))
	return GameEnumsScript.result_ok("SMELTED", "msg_smelted", {"output_id": out_id, "qty": out_qty})

func synthesize(item_uuids: Array) -> Dictionary:
	if item_uuids.size() < 3:
		return GameEnumsScript.result_err("NEED_THREE_ITEMS", "err_synth_need_three")
	var items: Array[Dictionary] = []
	var seen: Dictionary = {}
	var max_rank: int = 1
	for u in item_uuids:
		var us: String = str(u)
		if seen.has(us):
			return GameEnumsScript.result_err("DUPLICATE_UUID", "err_duplicate_uuid")
		seen[us] = true
		var it: Dictionary = _state.find_item(us)
		if it.is_empty():
			return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
		var chk: Dictionary = _inventory.can_dispose(us)
		if not bool(chk["allowed"]):
			return GameEnumsScript.result_err(str(chk["blocked_reason"]), "err_cannot_dispose", chk)
		items.append(it)
		max_rank = maxi(max_rank, int(it.get("rarity_rank", 1)))

	var target_rank: int = mini(GameEnumsScript.Rarity.TRANSCENDENT, max_rank + 1)
	var candidates: Array[Dictionary] = []
	for idef in _catalog.get_catalog_list("items"):
		if int(idef.get("rarity_rank", 1)) == target_rank:
			candidates.append(idef)
	if candidates.is_empty():
		for idef in _catalog.get_catalog_list("items"):
			if int(idef.get("rarity_rank", 1)) == max_rank:
				candidates.append(idef)
	if candidates.is_empty():
		return GameEnumsScript.result_err("NO_SYNTH_TARGET", "err_no_synth_target")

	# Remove consumed inputs
	for us in seen.keys():
		_inventory.remove_item(us, "synthesize", true)

	var picked: Dictionary = candidates[_rng.next_int_range(0, candidates.size() - 1)]
	var new_item: Dictionary = _inventory.create_item_instance(str(picked["id"]), {"quality": 1.15})
	var add_res: Dictionary = _inventory.add_item(new_item)
	_add_xp(25.0)
	return GameEnumsScript.result_ok("SYNTHESIZED", "msg_synthesized", {"item": new_item, "disposition": add_res.get("code", "ADDED")})

func disassemble(uuid: String, force_confirm: bool = false) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var yield_mats: Dictionary = _inventory.compute_disassemble_yield(item)
	var rem: Dictionary = _inventory.remove_item(uuid, "disassemble", force_confirm)
	if not bool(rem["ok"]):
		return rem
	_economy.grant(yield_mats, "disassemble", GameEnumsScript.Domain.BLACKSMITH, false)
	return GameEnumsScript.result_ok("DISASSEMBLED", "msg_disassembled", {"uuid": uuid, "yield": yield_mats})

func sell_item(uuid: String, force_confirm: bool = false) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var base_sell: BigNumber = _inventory.compute_sell_value(item)
	# Midas Hammer augment boosts selling enhanced equipment
	if (_state.augments.get("selected_augments", []) as Array).has("aug_midas_hammer") and int(item.get("enhance_level", 0)) > 0:
		base_sell = base_sell.mul_float(1.35)
	var rem: Dictionary = _inventory.remove_item(uuid, "sell", force_confirm)
	if not bool(rem["ok"]):
		return rem
	_economy.grant({"gold": base_sell}, "sell_item", GameEnumsScript.Domain.BLACKSMITH, false)
	return GameEnumsScript.result_ok("SOLD", "msg_item_sold", {"uuid": uuid, "gold": base_sell.to_dict()})

func reforge(uuid: String) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var cost := {"gold": BigNumberScript.from_int(150 * int(item.get("rarity_rank", 1))), "coal_chunk": 2}
	var sp: Dictionary = _economy.try_spend(cost, "reforge", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	var new_q: float = clampf(0.95 + _rng.next_float() * 0.45 + _modifiers.get_value(GameEnumsScript.StatId.CRAFT_QUALITY_INC) * 0.1, 0.90, 1.50)
	item["quality"] = maxf(float(item.get("quality", 1.0)), new_q)
	return GameEnumsScript.result_ok("REFORGED", "msg_reforged", {"uuid": uuid, "quality": item["quality"]})

func enchant(uuid: String, enchant_id: String) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	if not ENCHANT_CATALOG.has(enchant_id):
		return GameEnumsScript.result_err("INVALID_ENCHANT", "err_invalid_enchant")
	var edef: Dictionary = ENCHANT_CATALOG[enchant_id]
	var sp: Dictionary = _economy.try_spend(edef["cost"], "enchant:" + enchant_id, GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	item["enchant_id"] = enchant_id
	_modifiers.mark_dirty()
	return GameEnumsScript.result_ok("ENCHANTED", "msg_enchanted", {"uuid": uuid, "enchant_id": enchant_id})

func awaken(uuid: String) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var enh: int = int(item.get("enhance_level", 0))
	var awk: int = int(item.get("awaken_level", 0))
	if enh < 10:
		return GameEnumsScript.result_err("ENHANCE_TOO_LOW", "err_awaken_requires_10")
	if awk >= 5:
		return GameEnumsScript.result_err("MAX_AWAKEN", "err_max_awaken")
	var cost := {"gold": BigNumberScript.from_int(5000 * (awk + 1)), "mana_stones": 15 * (awk + 1)}
	var sp: Dictionary = _economy.try_spend(cost, "awaken", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	item["awaken_level"] = awk + 1
	_modifiers.mark_dirty()
	return GameEnumsScript.result_ok("AWAKENED", "msg_awakened", {"uuid": uuid, "awaken_level": item["awaken_level"]})

func transcend(uuid: String) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var enh: int = int(item.get("enhance_level", 0))
	var awk: int = int(item.get("awaken_level", 0))
	var trn: int = int(item.get("transcend_level", 0))
	if enh < 15 or awk < 1:
		return GameEnumsScript.result_err("TRANSCEND_REQ_UNMET", "err_transcend_req")
	if trn >= 5:
		return GameEnumsScript.result_err("MAX_TRANSCEND", "err_max_transcend")
	var cost := {"gold": BigNumberScript.from_int(50000 * (trn + 1)), "mana_stones": 60 * (trn + 1)}
	var sp: Dictionary = _economy.try_spend(cost, "transcend", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	item["transcend_level"] = trn + 1
	_modifiers.mark_dirty()
	return GameEnumsScript.result_ok("TRANSCENDED", "msg_transcended", {"uuid": uuid, "transcend_level": item["transcend_level"]})

func inherit_enhance(src_uuid: String, dst_uuid: String) -> Dictionary:
	if src_uuid == dst_uuid:
		return GameEnumsScript.result_err("SAME_ITEM", "err_same_item")
	var src: Dictionary = _state.find_item(src_uuid)
	var dst: Dictionary = _state.find_item(dst_uuid)
	if src.is_empty() or dst.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var src_lv: int = int(src.get("enhance_level", 0))
	if src_lv <= 0:
		return GameEnumsScript.result_err("NO_LEVEL_TO_INHERIT", "err_no_level_to_inherit")
	var transferred: int = maxi(1, src_lv - 1) if src_lv > 5 else src_lv
	if transferred <= int(dst.get("enhance_level", 0)):
		return GameEnumsScript.result_err("DST_ALREADY_HIGHER", "err_dst_higher")
	var cost := {"gold": BigNumberScript.from_int(500 * src_lv)}
	var sp: Dictionary = _economy.try_spend(cost, "inherit_enhance", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	# Atomic transfer: source resets to 0 (NEVER duplicates enhancement levels!)
	src["enhance_level"] = 0
	src["fail_streak"] = 0
	dst["enhance_level"] = transferred
	dst["fail_streak"] = 0
	_modifiers.mark_dirty()
	_codex.register_discovery(str(dst["def_id"]), transferred)
	return GameEnumsScript.result_ok("INHERITED", "msg_inherited", {"src_uuid": src_uuid, "dst_uuid": dst_uuid, "transferred_level": transferred})

func preview_enhance(uuid: String, mode: int = GameEnumsScript.EnhanceMode.NORMAL, protection_ids: Array = []) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var item_def: Dictionary = _catalog.get_item_def(str(item.get("def_id", "")))
	var preview: Dictionary = EnhancementCalculatorScript.compute_preview(item, item_def, mode, protection_ids, _state, _modifiers)
	return GameEnumsScript.result_ok("PREVIEW", "", preview)

func execute_enhance(uuid: String, mode: int = GameEnumsScript.EnhanceMode.NORMAL, protection_ids: Array = []) -> Dictionary:
	var prev_res: Dictionary = preview_enhance(uuid, mode, protection_ids)
	if not bool(prev_res["ok"]):
		return prev_res
	var preview: Dictionary = prev_res["data"]
	if not bool(preview.get("can_enhance", false)):
		return GameEnumsScript.result_err("MAX_ENHANCE_LEVEL", "err_max_enhance")

	var costs: Dictionary = {"gold": preview["gold_cost"]}
	for mk in (preview["material_costs"] as Dictionary).keys():
		costs[mk] = preview["material_costs"][mk]
	var sp: Dictionary = _economy.try_spend(costs, "enhance", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp

	var item: Dictionary = _state.find_item(uuid)
	var old_lv: int = int(item.get("enhance_level", 0))
	var roll: float = _rng.next_float()
	var p_succ: float = float(preview["success"])
	var p_maint: float = float(preview["maintain"])
	var p_down: float = float(preview["downgrade"])

	var outcome: int = GameEnumsScript.EnhanceOutcome.MAINTAIN
	if roll < p_succ:
		outcome = GameEnumsScript.EnhanceOutcome.SUCCESS
	elif roll < p_succ + p_maint:
		outcome = GameEnumsScript.EnhanceOutcome.MAINTAIN
	elif roll < p_succ + p_maint + p_down:
		outcome = GameEnumsScript.EnhanceOutcome.DOWNGRADE
	else:
		outcome = GameEnumsScript.EnhanceOutcome.DESTROY

	var new_lv: int = old_lv
	var recovered: bool = false
	var cloned_uuid: String = ""

	if outcome == GameEnumsScript.EnhanceOutcome.SUCCESS:
		var jump: int = 2 if (mode == GameEnumsScript.EnhanceMode.RISKY and _rng.roll_chance(0.20) and old_lv + 2 <= EnhancementCalculatorScript.MAX_ENHANCE_LEVEL) else 1
		new_lv = mini(EnhancementCalculatorScript.MAX_ENHANCE_LEVEL, old_lv + jump)
		item["enhance_level"] = new_lv
		item["fail_streak"] = 0
		_state.blacksmith["enhanced_total"] = int(_state.blacksmith.get("enhanced_total", 0)) + 1
		_add_xp(15.0 + float(new_lv) * 4.0)
		# Golden Anvil augment: chance to clone enhanced item!
		if (_state.augments.get("selected_augments", []) as Array).has("aug_golden_anvil") and _rng.roll_chance(0.12):
			var clone_inst: Dictionary = item.duplicate(true)
			clone_inst["uuid"] = _state.generate_item_uuid()
			clone_inst["equipped_by"] = ""
			clone_inst["is_national_treasure"] = false
			var add_c: Dictionary = _inventory.add_item(clone_inst)
			if bool(add_c["ok"]):
				cloned_uuid = str(clone_inst["uuid"])
	elif outcome == GameEnumsScript.EnhanceOutcome.MAINTAIN:
		item["fail_streak"] = int(item.get("fail_streak", 0)) + 1
		_add_xp(4.0)
	elif outcome == GameEnumsScript.EnhanceOutcome.DOWNGRADE:
		var floor_lv: int = EnhancementCalculatorScript.get_downgrade_floor(old_lv)
		new_lv = maxi(floor_lv, old_lv - 1)
		item["enhance_level"] = new_lv
		item["fail_streak"] = int(item.get("fail_streak", 0)) + 1
		_add_xp(5.0)
	elif outcome == GameEnumsScript.EnhanceOutcome.DESTROY:
		var rec_pp: float = float(preview.get("fail_recover_pp", 0.0))
		if rec_pp > 0.0 and _rng.roll_chance(rec_pp):
			recovered = true
			item["fail_streak"] = int(item.get("fail_streak", 0)) + 1
		else:
			_state.blacksmith["destroyed_total"] = int(_state.blacksmith.get("destroyed_total", 0)) + 1
			_inventory.remove_item(uuid, "enhance_destroy", true)
			new_lv = -1

	_modifiers.mark_dirty()
	var payload := {
		"uuid": uuid,
		"def_id": str(item.get("def_id", "")),
		"mode": mode,
		"outcome": outcome,
		"old_level": old_lv,
		"new_level": new_lv,
		"fail_streak": int(item.get("fail_streak", 0)) if new_lv >= 0 else 0,
		"recovered": recovered,
		"cloned_uuid": cloned_uuid,
		"preview": preview,
	}
	_bus.emit_event(GameEnumsScript.EventName.ITEM_ENHANCED, payload)
	return GameEnumsScript.result_ok("ENHANCED", "msg_enhance_done", payload)

func run_auto_enhance(uuid: String, config: Dictionary) -> Dictionary:
	return AutoEnhanceRunnerScript.run(self, uuid, config)

func set_lock(uuid: String, locked: bool) -> Dictionary:
	return _inventory.set_lock(uuid, locked)

func set_favorite(uuid: String, fav: bool) -> Dictionary:
	return _inventory.set_favorite(uuid, fav)

func set_auto_disposal_rules(rules: Dictionary) -> Dictionary:
	return _inventory.set_auto_disposal_rules(rules)

func research_recipe(recipe_id: String) -> Dictionary:
	var rec: Dictionary = _catalog.get_recipe_def(recipe_id)
	if rec.is_empty():
		return GameEnumsScript.result_err("RECIPE_NOT_FOUND", "err_recipe_not_found")
	if bool(_state.blacksmith["researched_recipes"].get(recipe_id, false)):
		return GameEnumsScript.result_err("ALREADY_RESEARCHED", "err_already_researched")
	var cost: Dictionary = rec.get("research_cost", {"gold": 500, "research_points": 5})
	var sp: Dictionary = _economy.try_spend(cost, "research_recipe:" + recipe_id, GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	_state.blacksmith["researched_recipes"][recipe_id] = true
	return GameEnumsScript.result_ok("RESEARCHED", "msg_recipe_researched", {"recipe_id": recipe_id})

func fulfill_special_order(order_id: String, item_uuid: String = "") -> Dictionary:
	var orders: Array = _state.blacksmith.get("active_orders", [])
	var order_idx: int = -1
	for i in range(orders.size()):
		if str(orders[i].get("id", "")) == order_id:
			order_idx = i
			break
	if order_idx < 0:
		return GameEnumsScript.result_err("ORDER_NOT_FOUND", "err_order_not_found")
	var order: Dictionary = orders[order_idx]
	var target_st: String = str(order.get("target_subtype", ""))
	var min_enh: int = int(order.get("min_enhance", 0))

	# Auto-pick matching eligible item if item_uuid not explicitly supplied
	var chosen_uuid: String = item_uuid
	if chosen_uuid.is_empty():
		for it in _state.inventory:
			var idef: Dictionary = _catalog.get_item_def(str(it.get("def_id", "")))
			if str(idef.get("subtype", "")) == target_st and int(it.get("enhance_level", 0)) >= min_enh:
				var chk: Dictionary = _inventory.can_dispose(str(it["uuid"]))
				if bool(chk["allowed"]) and not bool(chk["requires_warning"]):
					chosen_uuid = str(it["uuid"])
					break
	if chosen_uuid.is_empty():
		return GameEnumsScript.result_err("NO_MATCHING_ITEM", "err_no_matching_order_item")

	var chosen: Dictionary = _state.find_item(chosen_uuid)
	var cdef: Dictionary = _catalog.get_item_def(str(chosen.get("def_id", "")))
	if str(cdef.get("subtype", "")) != target_st or int(chosen.get("enhance_level", 0)) < min_enh:
		return GameEnumsScript.result_err("ORDER_REQUIREMENT_UNMET", "err_order_req_unmet")

	var rem: Dictionary = _inventory.remove_item(chosen_uuid, "special_order", false)
	if not bool(rem["ok"]):
		return rem

	var reward_gold: BigNumber = BigNumberScript.from_int(int(order.get("reward_gold", 500)))
	var reward_fame: BigNumber = BigNumberScript.from_int(int(order.get("reward_fame", 5)))
	_economy.grant({"gold": reward_gold, "fame": reward_fame}, "special_order:" + order_id, GameEnumsScript.Domain.BLACKSMITH, false)
	orders.remove_at(order_idx)
	_ensure_special_orders()
	_add_xp(30.0)
	return GameEnumsScript.result_ok("ORDER_FULFILLED", "msg_order_fulfilled", {"order_id": order_id, "gold": reward_gold.to_dict(), "fame": reward_fame.to_dict()})

func upgrade_forge_tier() -> Dictionary:
	var cur: int = int(_state.blacksmith.get("forge_tier", 1))
	if cur >= 6:
		return GameEnumsScript.result_err("MAX_FORGE_TIER", "err_max_forge_tier")
	var nxt: int = cur + 1
	var cost: Dictionary = FORGE_TIER_COSTS.get(nxt, {"gold": 5000})
	var sp: Dictionary = _economy.try_spend(cost, "upgrade_forge_tier", GameEnumsScript.Domain.BLACKSMITH, false)
	if not bool(sp["ok"]):
		return sp
	_state.blacksmith["forge_tier"] = nxt
	_bus.emit_event(GameEnumsScript.EventName.BUILDING_UPGRADED, {"building_id": "bld_forge_workshop", "new_level": nxt})
	return GameEnumsScript.result_ok("FORGE_UPGRADED", "msg_forge_upgraded", {"forge_tier": nxt})
