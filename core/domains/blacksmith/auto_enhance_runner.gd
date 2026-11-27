class_name AutoEnhanceRunner
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")

const MAX_ITERATIONS_SAFETY: int = 200

# Executes auto-enhance honoring ALL 5 stop rules BEFORE each attempt:
#  1. target_level reached -> STOP_TARGET_REACHED
#  2. max_gold_spend would be exceeded -> STOP_GOLD_LIMIT
#  3. max_material_spend would be exceeded -> STOP_MATERIAL_LIMIT
#  4. allow_risk == false and next attempt has destroy risk (or risky mode) -> STOP_RISK_THRESHOLD
#  5. stop_on_fail / item destroyed / insufficient funds -> STOP_ON_FAIL / STOP_DESTROYED / STOP_INSUFFICIENT_FUNDS
static func run(blacksmith_engine: RefCounted, uuid: String, config: Dictionary) -> Dictionary:
	var target_level: int = clampi(int(config.get("target_level", 10)), 1, 25)
	var max_gold: BigNumber = BigNumberScript.coerce(config.get("max_gold_spend", BigNumberScript.from_int(100000)))
	var max_materials: int = maxi(0, int(config.get("max_material_spend", 100)))
	var allow_risk: bool = bool(config.get("allow_risk", false))
	var stop_on_fail: bool = bool(config.get("stop_on_fail", false))
	var mode: int = int(config.get("mode", GameEnumsScript.EnhanceMode.NORMAL))
	var protection_ids: Array = config.get("protection_ids", [])

	var gold_spent: BigNumber = BigNumberScript.zero()
	var materials_spent: int = 0
	var attempts: int = 0
	var successes: int = 0
	var fails: int = 0
	var stop_reason: String = "STOP_MAX_ITER"
	var history: Array[Dictionary] = []

	for _i in range(MAX_ITERATIONS_SAFETY):
		var prev_res: Dictionary = blacksmith_engine.call("preview_enhance", uuid, mode, protection_ids)
		if not bool(prev_res.get("ok", false)):
			stop_reason = "STOP_ITEM_MISSING"
			break
		var preview: Dictionary = prev_res["data"]
		var cur_lv: int = int(preview.get("current_level", 0))

		# Rule 1: Target reached
		if cur_lv >= target_level or not bool(preview.get("can_enhance", false)):
			stop_reason = "STOP_TARGET_REACHED"
			break

		# Rule 4: Risk threshold check BEFORE attempting
		if not allow_risk and (float(preview.get("destroy", 0.0)) > 0.0 or mode == GameEnumsScript.EnhanceMode.RISKY):
			stop_reason = "STOP_RISK_THRESHOLD"
			break

		# Rule 2: Gold budget check BEFORE attempting (never overspend!)
		var step_gold: BigNumber = BigNumberScript.coerce(preview.get("gold_cost", BigNumberScript.zero()))
		if gold_spent.add(step_gold).gt(max_gold):
			stop_reason = "STOP_GOLD_LIMIT"
			break

		# Rule 3: Material budget check BEFORE attempting (never overspend!)
		var step_mats: int = 0
		var mat_costs: Dictionary = preview.get("material_costs", {})
		for mk in mat_costs.keys():
			step_mats += int(mat_costs[mk])
		if materials_spent + step_mats > max_materials:
			stop_reason = "STOP_MATERIAL_LIMIT"
			break

		# Execute single attempt
		var exec_res: Dictionary = blacksmith_engine.call("execute_enhance", uuid, mode, protection_ids)
		if not bool(exec_res.get("ok", false)):
			var code: String = str(exec_res.get("code", ""))
			if code == "INSUFFICIENT_FUNDS" or code == "INSUFFICIENT_MATERIALS":
				stop_reason = "STOP_INSUFFICIENT_FUNDS"
			else:
				stop_reason = "STOP_" + code
			break

		attempts += 1
		gold_spent = gold_spent.add(step_gold)
		materials_spent += step_mats
		var d: Dictionary = exec_res["data"]
		var outcome: int = int(d.get("outcome", GameEnumsScript.EnhanceOutcome.MAINTAIN))
		history.append({
			"attempt": attempts,
			"outcome": outcome,
			"new_level": int(d.get("new_level", cur_lv)),
			"recovered": bool(d.get("recovered", false)),
		})

		if outcome == GameEnumsScript.EnhanceOutcome.SUCCESS:
			successes += 1
			if int(d.get("new_level", 0)) >= target_level:
				stop_reason = "STOP_TARGET_REACHED"
				break
		else:
			fails += 1
			if outcome == GameEnumsScript.EnhanceOutcome.DESTROY and not bool(d.get("recovered", false)):
				stop_reason = "STOP_DESTROYED"
				break
			# Rule 5: Stop on fail
			if stop_on_fail:
				stop_reason = "STOP_ON_FAIL"
				break

	return GameEnumsScript.result_ok(stop_reason, "msg_auto_enhance_done", {
		"stop_reason": stop_reason,
		"attempts": attempts,
		"successes": successes,
		"fails": fails,
		"gold_spent": gold_spent.to_dict(),
		"materials_spent": materials_spent,
		"history": history,
	})
