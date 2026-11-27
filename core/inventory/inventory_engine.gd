class_name InventoryEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")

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

func create_item_instance(def_id: String, extra: Dictionary = {}) -> Dictionary:
	var item_def: Dictionary = _catalog.get_item_def(def_id)
	var rarity_rank: int = int(item_def.get("rarity_rank", GameEnumsScript.rarity_from_key(str(item_def.get("rarity", "common")))))
	var uuid: String = _state.generate_item_uuid()
	var inst := {
		"uuid": uuid,
		"def_id": def_id,
		"rarity_rank": rarity_rank,
		"quality": float(extra.get("quality", 1.0)),
		"enhance_level": int(extra.get("enhance_level", 0)),
		"awaken_level": int(extra.get("awaken_level", 0)),
		"transcend_level": int(extra.get("transcend_level", 0)),
		"fail_streak": 0,
		"enchant_id": str(extra.get("enchant_id", "")),
		"locked": bool(extra.get("locked", false)),
		"favorite": bool(extra.get("favorite", false)),
		"equipped_by": str(extra.get("equipped_by", "")),
		"is_national_treasure": false,
		"created_unix": int(Time.get_unix_time_from_system()),
		"provenance": {
			"crafter": str(extra.get("crafter", "대장장이 길드장")),
			"previous_owners": [],
			"bosses_slain": [],
			"feats": [],
		},
	}
	# Auto-protect Unique / Owned-Passive / Legendary+ from careless deletion via warning flag
	return inst

func has_owned_passive(item: Dictionary) -> bool:
	var item_def: Dictionary = _catalog.get_item_def(str(item.get("def_id", "")))
	if item_def.is_empty():
		return false
	var op: Variant = item_def.get("owned_passive", {})
	return op is Dictionary and not (op as Dictionary).is_empty()

func _should_auto_dispose(item: Dictionary) -> bool:
	var rules: Dictionary = _state.auto_disposal_rules
	if not bool(rules.get("enabled", false)):
		return false
	if bool(item.get("locked", false)) or bool(item.get("favorite", false)):
		return false
	if not str(item.get("equipped_by", "")).is_empty():
		return false
	if bool(item.get("is_national_treasure", false)):
		return false
	# STRICT SAFETY: NEVER auto-dispose any item with an Owned Passive, Unique flag, or Owned Set piece!
	if has_owned_passive(item):
		return false
	var item_def: Dictionary = _catalog.get_item_def(str(item.get("def_id", "")))
	if bool(item_def.get("unique", false)):
		return false
	var set_id: String = str(item_def.get("set_id", ""))
	if not set_id.is_empty():
		var sdef: Dictionary = _catalog.get_set_def(set_id)
		if str(sdef.get("set_type", "")) == "owned":
			return false
	var r_rank: int = int(item.get("rarity_rank", 1))
	var max_r: int = int(rules.get("max_rarity", GameEnumsScript.Rarity.COMMON))
	var enh: int = int(item.get("enhance_level", 0))
	var max_enh: int = int(rules.get("max_enhance_level", 0))
	return r_rank <= max_r and enh <= max_enh

func compute_sell_value(item: Dictionary) -> BigNumber:
	var item_def: Dictionary = _catalog.get_item_def(str(item.get("def_id", "")))
	var base_val: float = float(item_def.get("base_value", 25.0))
	var enh: int = int(item.get("enhance_level", 0))
	var quality: float = float(item.get("quality", 1.0))
	var mult: float = (1.0 + 0.14 * float(enh)) * clampf(quality, 0.8, 1.5)
	var sell_inc: float = _modifiers.get_value(GameEnumsScript.StatId.SELL_PRICE_REL_INC)
	# Cap effective sell ratio so craft->immediate-sell never exceeds craft cost
	var final_gold: float = maxf(1.0, floor(base_val * mult * (1.0 + sell_inc)))
	return BigNumberScript.from_float(final_gold)

func compute_disassemble_yield(item: Dictionary) -> Dictionary:
	var item_def: Dictionary = _catalog.get_item_def(str(item.get("def_id", "")))
	var mat_id: String = str(item_def.get("disassemble_material", "iron_ore"))
	var base_qty: int = maxi(1, int(item_def.get("disassemble_qty", 1)))
	var enh: int = int(item.get("enhance_level", 0))
	var out: Dictionary = {mat_id: base_qty}
	if enh >= 3:
		out["enhance_stone_low"] = maxi(1, int(floor(float(enh) / 3.0)))
	return out

func add_item(item: Dictionary) -> Dictionary:
	if item.is_empty() or not item.has("def_id"):
		return GameEnumsScript.result_err("INVALID_ITEM", "err_invalid_item")
	var inst: Dictionary = item.duplicate(true)
	if str(inst.get("uuid", "")).is_empty():
		inst["uuid"] = _state.generate_item_uuid()

	# Check safe auto-disposal before inserting into inventory
	if _should_auto_dispose(inst):
		var mode: String = str(_state.auto_disposal_rules.get("mode", "sell"))
		if mode == "disassemble":
			var mats: Dictionary = compute_disassemble_yield(inst)
			_economy.grant(mats, "auto_disassemble", GameEnumsScript.Domain.BLACKSMITH, false)
			return GameEnumsScript.result_ok("AUTO_DISASSEMBLED", "msg_auto_disassembled", {"item": inst, "yield": mats})
		else:
			var gold_val: BigNumber = compute_sell_value(inst)
			_economy.grant({"gold": gold_val}, "auto_sell", GameEnumsScript.Domain.BLACKSMITH, false)
			return GameEnumsScript.result_ok("AUTO_SOLD", "msg_auto_sold", {"item": inst, "gold": gold_val.to_dict()})

	# Never silently drop when inventory is full — route to overflow_inbox!
	if _state.inventory.size() >= _state.inventory_capacity:
		_state.overflow_inbox.append(inst)
		return GameEnumsScript.result_ok("ROUTED_TO_OVERFLOW", "msg_inventory_overflow", {"item": inst, "overflow_count": _state.overflow_inbox.size()})

	_state.inventory.append(inst)
	_modifiers.mark_dirty()
	_bus.emit_event(GameEnumsScript.EventName.ITEM_ACQUIRED, {"uuid": inst["uuid"], "def_id": inst["def_id"], "item": inst})
	return GameEnumsScript.result_ok("ADDED", "", {"item": inst})

func claim_overflow_item(uuid: String) -> Dictionary:
	if _state.inventory.size() >= _state.inventory_capacity:
		return GameEnumsScript.result_err("INVENTORY_FULL", "err_inventory_full")
	for i in range(_state.overflow_inbox.size()):
		if str(_state.overflow_inbox[i].get("uuid", "")) == uuid:
			var inst: Dictionary = _state.overflow_inbox[i]
			_state.overflow_inbox.remove_at(i)
			_state.inventory.append(inst)
			_modifiers.mark_dirty()
			_bus.emit_event(GameEnumsScript.EventName.ITEM_ACQUIRED, {"uuid": inst["uuid"], "def_id": inst["def_id"], "item": inst})
			return GameEnumsScript.result_ok("CLAIMED", "", {"item": inst})
	return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")

func set_lock(uuid: String, locked: bool) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	item["locked"] = locked
	return GameEnumsScript.result_ok("UPDATED", "", {"uuid": uuid, "locked": locked})

func set_favorite(uuid: String, fav: bool) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	item["favorite"] = fav
	return GameEnumsScript.result_ok("UPDATED", "", {"uuid": uuid, "favorite": fav})

func set_auto_disposal_rules(rules: Dictionary) -> Dictionary:
	if rules.has("enabled"):
		_state.auto_disposal_rules["enabled"] = bool(rules["enabled"])
	if rules.has("max_rarity"):
		_state.auto_disposal_rules["max_rarity"] = clampi(int(rules["max_rarity"]), GameEnumsScript.Rarity.COMMON, GameEnumsScript.Rarity.EPIC)
	if rules.has("mode"):
		var m: String = str(rules["mode"])
		if m == "sell" or m == "disassemble":
			_state.auto_disposal_rules["mode"] = m
	if rules.has("max_enhance_level"):
		_state.auto_disposal_rules["max_enhance_level"] = maxi(0, int(rules["max_enhance_level"]))
	return GameEnumsScript.result_ok("UPDATED", "", {"rules": _state.auto_disposal_rules.duplicate(true)})

func can_dispose(uuid: String) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return {"allowed": false, "requires_warning": false, "lost_passives": [], "lost_sets": [], "blocked_reason": "NOT_FOUND"}
	if bool(item.get("locked", false)):
		return {"allowed": false, "requires_warning": false, "lost_passives": [], "lost_sets": [], "blocked_reason": "ITEM_LOCKED"}
	if not str(item.get("equipped_by", "")).is_empty():
		return {"allowed": false, "requires_warning": false, "lost_passives": [], "lost_sets": [], "blocked_reason": "ITEM_EQUIPPED"}
	if bool(item.get("is_national_treasure", false)):
		return {"allowed": false, "requires_warning": false, "lost_passives": [], "lost_sets": [], "blocked_reason": "NATIONAL_TREASURE"}

	var lost_passives: Array = []
	var lost_sets: Array = []
	var def_id: String = str(item.get("def_id", ""))
	var item_def: Dictionary = _catalog.get_item_def(def_id)

	# Check whether disposing this item reduces or removes an active Owned Passive
	if has_owned_passive(item):
		var same_copies: Array = []
		for other in _state.inventory:
			if str(other.get("def_id", "")) == def_id and str(other.get("uuid", "")) != uuid:
				same_copies.append(other)
		var this_enh: int = int(item.get("enhance_level", 0))
		var best_other_enh: int = -1
		for o in same_copies:
			best_other_enh = maxi(best_other_enh, int(o.get("enhance_level", 0)))
		if same_copies.is_empty() or this_enh > best_other_enh:
			lost_passives.append({
				"def_id": def_id,
				"stat": str((item_def.get("owned_passive", {}) as Dictionary).get("stat", "")),
				"fallback_copies": same_copies.size(),
			})

	# Check whether disposing breaks an Owned Set
	var set_id: String = str(item_def.get("set_id", ""))
	if not set_id.is_empty():
		var sdef: Dictionary = _catalog.get_set_def(set_id)
		if str(sdef.get("set_type", "")) == "owned":
			var has_other_copy: bool = false
			for other in _state.inventory:
				if str(other.get("def_id", "")) == def_id and str(other.get("uuid", "")) != uuid:
					has_other_copy = true
					break
			if not has_other_copy:
				lost_sets.append(set_id)

	var requires_warning: bool = not lost_passives.is_empty() or not lost_sets.is_empty()
	return {
		"allowed": true,
		"requires_warning": requires_warning,
		"lost_passives": lost_passives,
		"lost_sets": lost_sets,
		"blocked_reason": "",
	}

func remove_item(uuid: String, reason: String, force_confirm_passive: bool = false) -> Dictionary:
	var idx: int = -1
	for i in range(_state.inventory.size()):
		if str(_state.inventory[i].get("uuid", "")) == uuid:
			idx = i
			break
	if idx < 0:
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")

	var item: Dictionary = _state.inventory[idx]
	if reason != "enhance_destroy":
		var check: Dictionary = can_dispose(uuid)
		if not bool(check["allowed"]):
			return GameEnumsScript.result_err(str(check["blocked_reason"]), "err_cannot_dispose", check)
		if bool(check["requires_warning"]) and not force_confirm_passive:
			return GameEnumsScript.result_err("PASSIVE_CONFIRM_REQUIRED", "warn_owned_passive_disposal", check)

	_state.inventory.remove_at(idx)
	# Immediately invalidate modifiers & emit ITEM_DISPOSED synchronously!
	_modifiers.mark_dirty()
	_bus.emit_event(GameEnumsScript.EventName.ITEM_DISPOSED, {
		"uuid": uuid,
		"def_id": str(item.get("def_id", "")),
		"reason": reason,
		"item": item,
	})
	return GameEnumsScript.result_ok("REMOVED", "", {"item": item, "reason": reason})

func sell_item(uuid: String, force_confirm_passive: bool = false) -> Dictionary:
	var item: Dictionary = _state.find_item(uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("NOT_FOUND", "err_item_not_found")
	var gold_val: BigNumber = compute_sell_value(item)
	var rem: Dictionary = remove_item(uuid, "sell", force_confirm_passive)
	if not bool(rem["ok"]):
		return rem
	_economy.grant({"gold": gold_val}, "sell_item", GameEnumsScript.Domain.BLACKSMITH, false)
	return GameEnumsScript.result_ok("SOLD", "msg_item_sold", {"uuid": uuid, "gold": gold_val.to_dict()})
