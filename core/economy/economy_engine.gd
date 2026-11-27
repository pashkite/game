class_name EconomyEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const EconomyLedgerScript = preload("res://core/economy/economy_ledger.gd")

var _state: GameState
var ledger: EconomyLedger

func _init(p_state: GameState) -> void:
	_state = p_state
	ledger = EconomyLedgerScript.new(_state)

func get_balance(resource_id: String) -> BigNumber:
	if GameEnumsScript.CORE_RESOURCES.has(resource_id):
		return BigNumberScript.coerce(_state.resources.get(resource_id, BigNumberScript.zero())).clamp_min_zero()
	var mat_count: int = int(_state.materials.get(resource_id, 0))
	return BigNumberScript.from_int(maxi(0, mat_count))

func get_material_count(material_id: String) -> int:
	return maxi(0, int(_state.materials.get(material_id, 0)))

func can_afford(costs: Dictionary) -> bool:
	for k in costs.keys():
		var key: String = str(k)
		var req: BigNumber = BigNumberScript.coerce(costs[k])
		if not req.is_valid() or req.is_negative():
			return false
		if req.is_zero():
			continue
		if GameEnumsScript.CORE_RESOURCES.has(key):
			var bal: BigNumber = get_balance(key)
			if bal.lt(req):
				return false
		else:
			var need_int: int = int(ceil(req.to_float_clamped(1e15)))
			if get_material_count(key) < need_int:
				return false
	return true

func try_spend(costs: Dictionary, reason: String, domain: int = GameEnumsScript.Domain.BLACKSMITH, is_internal: bool = false) -> Dictionary:
	# Pre-validate ALL entries before touching any balance (atomic transaction)
	var normalized: Dictionary = {}
	for k in costs.keys():
		var key: String = str(k)
		var req: BigNumber = BigNumberScript.coerce(costs[k])
		if not req.is_valid() or req.is_negative():
			return GameEnumsScript.result_err("INVALID_COST", "err_invalid_cost", {"resource": key})
		if req.is_zero():
			continue
		normalized[key] = req
		if GameEnumsScript.CORE_RESOURCES.has(key):
			if get_balance(key).lt(req):
				return GameEnumsScript.result_err("INSUFFICIENT_FUNDS", "err_insufficient_funds", {"resource": key})
		else:
			var need_int: int = int(ceil(req.to_float_clamped(1e15)))
			if get_material_count(key) < need_int:
				return GameEnumsScript.result_err("INSUFFICIENT_MATERIALS", "err_insufficient_materials", {"material": key})

	# Commit all deductions atomically
	for key in normalized.keys():
		var req: BigNumber = normalized[key]
		if GameEnumsScript.CORE_RESOURCES.has(key):
			var bal: BigNumber = get_balance(key)
			_state.resources[key] = bal.sub(req).clamp_min_zero()
		else:
			var need_int: int = int(ceil(req.to_float_clamped(1e15)))
			_state.materials[key] = maxi(0, get_material_count(key) - need_int)
		ledger.record_spend(key, req, reason, domain, is_internal)

	return GameEnumsScript.result_ok("SPENT", "", {"spent": normalized})

func grant(rewards: Dictionary, reason: String, domain: int = GameEnumsScript.Domain.BLACKSMITH, is_internal: bool = false) -> Dictionary:
	var normalized: Dictionary = {}
	for k in rewards.keys():
		var key: String = str(k)
		var amt: BigNumber = BigNumberScript.coerce(rewards[k])
		if not amt.is_valid() or amt.is_negative():
			return GameEnumsScript.result_err("INVALID_REWARD", "err_invalid_reward", {"resource": key})
		if amt.is_zero():
			continue
		normalized[key] = amt

	for key in normalized.keys():
		var amt: BigNumber = normalized[key]
		if GameEnumsScript.CORE_RESOURCES.has(key):
			var bal: BigNumber = get_balance(key)
			_state.resources[key] = bal.add(amt).clamp_min_zero()
		else:
			var add_int: int = int(round(amt.to_float_clamped(1e15)))
			_state.materials[key] = get_material_count(key) + maxi(0, add_int)
		ledger.record_grant(key, amt, reason, domain, is_internal)

	return GameEnumsScript.result_ok("GRANTED", "", {"granted": normalized})
