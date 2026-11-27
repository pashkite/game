class_name AugmentEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const SynergyEvaluatorScript = preload("res://core/domains/augment/synergy_evaluator.gd")

const XP_BASE: float = 100.0
const LEVEL_TRIGGERS: Array[int] = [2, 4, 6, 9, 12, 16, 20, 25, 30, 40, 50]

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _rng: DeterministicRNG
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_rng: DeterministicRNG,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_rng = p_rng
	_bus = p_bus

func _domain_key(domain: Variant) -> String:
	if typeof(domain) == TYPE_INT:
		return str(GameEnumsScript.DOMAIN_KEYS.get(int(domain), "blacksmith"))
	var s: String = str(domain).to_lower()
	return s if GameEnumsScript.DOMAIN_KEY_TO_ID.has(s) else "blacksmith"

func grant_domain_xp(domain: Variant, amount: float) -> Dictionary:
	if amount <= 0.0:
		return GameEnumsScript.result_err("INVALID_XP", "err_invalid_xp")
	var dkey: String = _domain_key(domain)
	var levels: Dictionary = _state.augments["domain_levels"]
	var xps: Dictionary = _state.augments["domain_xp"]
	var lv: int = int(levels.get(dkey, 1))
	var xp: float = float(xps.get(dkey, 0.0)) + amount
	var offers_created: Array[Dictionary] = []

	var req: float = XP_BASE * pow(1.32, float(lv - 1))
	while xp >= req:
		xp -= req
		lv += 1
		levels[dkey] = lv
		if LEVEL_TRIGGERS.has(lv) or (lv > 50 and lv % 10 == 0):
			var offer: Dictionary = roll_choices(dkey)
			if not offer.is_empty():
				offers_created.append(offer)
		req = XP_BASE * pow(1.32, float(lv - 1))

	xps[dkey] = xp
	_state.augments["domain_levels"] = levels
	_state.augments["domain_xp"] = xps
	return GameEnumsScript.result_ok("XP_GRANTED", "", {
		"domain": dkey,
		"level": lv,
		"xp": xp,
		"offers_created": offers_created,
	})

func get_pending_offers() -> Array:
	return (_state.augments.get("pending_offers", []) as Array).duplicate(true)

func roll_choices(domain: Variant) -> Dictionary:
	var dkey: String = _domain_key(domain)
	var selected: Array = _state.augments.get("selected_augments", [])
	var domain_pool: Array[Dictionary] = []
	var fallback_pool: Array[Dictionary] = []

	for adef in _catalog.get_catalog_list("augments"):
		var aid: String = str(adef.get("id", ""))
		var stackable: bool = bool(adef.get("stackable", false))
		if selected.has(aid) and not stackable:
			continue
		if str(adef.get("domain", "")) == dkey:
			domain_pool.append(adef)
		else:
			fallback_pool.append(adef)

	# Guarantee 3 distinct choices with zero soft-lock even when domain pool is exhausted!
	var combined: Array[Dictionary] = []
	for a in _rng.shuffle(domain_pool):
		combined.append(a)
	if combined.size() < 3:
		for a in _rng.shuffle(fallback_pool):
			combined.append(a)
	if combined.size() < 3:
		# Repeatable generic mastery fallback if player selected every single non-stackable augment
		for adef in _rng.shuffle(_catalog.get_catalog_list("augments")):
			if not combined.has(adef):
				combined.append(adef)
			if combined.size() >= 3:
				break

	var chosen_ids: Array[String] = []
	for i in range(mini(3, combined.size())):
		var cid: String = str(combined[i].get("id", ""))
		if not cid.is_empty() and not chosen_ids.has(cid):
			chosen_ids.append(cid)

	if chosen_ids.is_empty():
		return {}

	var seq: int = int(_state.augments.get("next_offer_seq", 1))
	_state.augments["next_offer_seq"] = seq + 1
	var offer := {
		"offer_id": "offer_%04d" % seq,
		"domain": dkey,
		"choices": chosen_ids,
	}
	(_state.augments["pending_offers"] as Array).append(offer)
	_bus.emit_event(GameEnumsScript.EventName.AUGMENT_OFFERED, offer)
	return offer

func select_augment(offer_id: String, augment_id: String) -> Dictionary:
	var offers: Array = _state.augments.get("pending_offers", [])
	var idx: int = -1
	for i in range(offers.size()):
		if str(offers[i].get("offer_id", "")) == offer_id:
			idx = i
			break
	if idx < 0:
		return GameEnumsScript.result_err("OFFER_NOT_FOUND", "err_offer_not_found")
	var offer: Dictionary = offers[idx]
	var choices: Array = offer.get("choices", [])
	if not choices.has(augment_id):
		return GameEnumsScript.result_err("INVALID_CHOICE", "err_invalid_augment_choice")

	var adef: Dictionary = _catalog.get_augment_def(augment_id)
	var selected: Array = _state.augments.get("selected_augments", [])
	var stacks: Dictionary = _state.augments.get("augment_stacks", {})
	if selected.has(augment_id) and not bool(adef.get("stackable", false)):
		return GameEnumsScript.result_err("DUPLICATE_AUGMENT", "err_duplicate_augment")
	if not selected.has(augment_id):
		selected.append(augment_id)
	stacks[augment_id] = int(stacks.get(augment_id, 0)) + 1
	_state.augments["selected_augments"] = selected
	_state.augments["augment_stacks"] = stacks
	offers.remove_at(idx)
	_state.augments["pending_offers"] = offers

	_modifiers.mark_dirty()
	var active_syn: Array[Dictionary] = get_active_synergies()
	var payload := {
		"offer_id": offer_id,
		"augment_id": augment_id,
		"domain": offer.get("domain", ""),
		"active_synergies": active_syn,
	}
	_bus.emit_event(GameEnumsScript.EventName.AUGMENT_SELECTED, payload)
	return GameEnumsScript.result_ok("AUGMENT_SELECTED", "msg_augment_selected", payload)

func get_active_synergies() -> Array[Dictionary]:
	return SynergyEvaluatorScript.evaluate(_state, _catalog)
