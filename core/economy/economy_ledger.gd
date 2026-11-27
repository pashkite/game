class_name EconomyLedger
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameStateScript = preload("res://core/state/game_state.gd")

const MAX_RECENT := 120

var _state: GameState

func _init(p_state: GameState) -> void:
	_state = p_state

func record_spend(resource_id: String, amount: BigNumber, reason: String, domain: int, is_internal: bool) -> void:
	if resource_id == "gold":
		if is_internal:
			var cur: BigNumber = BigNumberScript.coerce(_state.ledger.get("internal_expense_gold", BigNumberScript.zero()))
			_state.ledger["internal_expense_gold"] = cur.add(amount).to_dict()
			if domain == GameEnumsScript.Domain.HOSPITAL:
				var hcur: BigNumber = BigNumberScript.coerce(_state.ledger.get("hospital_internal_expense", BigNumberScript.zero()))
				_state.ledger["hospital_internal_expense"] = hcur.add(amount).to_dict()
		else:
			var cur_ext: BigNumber = BigNumberScript.coerce(_state.ledger.get("external_expense_gold", BigNumberScript.zero()))
			_state.ledger["external_expense_gold"] = cur_ext.add(amount).to_dict()
	_append_entry("spend", resource_id, amount, reason, domain, is_internal)

func record_grant(resource_id: String, amount: BigNumber, reason: String, domain: int, is_internal: bool) -> void:
	# STRICT ACCOUNTING INVARIANT:
	# Internal transfers (is_internal == true) NEVER count as external revenue!
	if resource_id == "gold" and not is_internal:
		var cur: BigNumber = BigNumberScript.coerce(_state.ledger.get("external_revenue_gold", BigNumberScript.zero()))
		_state.ledger["external_revenue_gold"] = cur.add(amount).to_dict()
		if domain == GameEnumsScript.Domain.HOSPITAL:
			var hcur: BigNumber = BigNumberScript.coerce(_state.ledger.get("hospital_external_revenue", BigNumberScript.zero()))
			_state.ledger["hospital_external_revenue"] = hcur.add(amount).to_dict()
	_append_entry("grant", resource_id, amount, reason, domain, is_internal)

func _append_entry(kind: String, resource_id: String, amount: BigNumber, reason: String, domain: int, is_internal: bool) -> void:
	var arr: Array = _state.ledger.get("recent_entries", [])
	arr.append({
		"kind": kind,
		"resource": resource_id,
		"amount": amount.to_dict(),
		"reason": reason,
		"domain": domain,
		"is_internal": is_internal,
	})
	while arr.size() > MAX_RECENT:
		arr.pop_front()
	_state.ledger["recent_entries"] = arr

func get_hospital_external_revenue() -> BigNumber:
	return BigNumberScript.coerce(_state.ledger.get("hospital_external_revenue", BigNumberScript.zero()))

func get_hospital_internal_expense() -> BigNumber:
	return BigNumberScript.coerce(_state.ledger.get("hospital_internal_expense", BigNumberScript.zero()))

func get_external_revenue_gold() -> BigNumber:
	return BigNumberScript.coerce(_state.ledger.get("external_revenue_gold", BigNumberScript.zero()))
