class_name MedicalAccountingGuard
extends RefCounted

const BigNumberScript = preload("res://core/foundation/big_number.gd")

# STRICT BUSINESS ACCOUNTING RULE (§12 & TECHNICAL_DESIGN.md §4.4):
# - Internal patients (player adventurers, soldiers, staff -> is_internal == true) MUST NEVER generate external revenue!
# - Only external patients (citizens paying out-of-pocket, foreign visitors, traveling merchants -> is_internal == false)
#   generate external hospital revenue (and even then, "무료 진료소" augment converts fees into citizen satisfaction).
static func compute_treatment_settlement(patient: Dictionary, has_free_clinic_augment: bool) -> Dictionary:
	var is_internal: bool = bool(patient.get("is_internal", true))
	var severity: int = maxi(1, int(patient.get("severity", 1)))
	var upkeep_gold: BigNumber = BigNumberScript.from_int(20 * severity)
	if is_internal:
		return {
			"is_internal": true,
			"internal_expense": upkeep_gold,
			"external_revenue": BigNumberScript.zero(),
			"satisfaction_gain": 1.0,
		}
	if has_free_clinic_augment:
		return {
			"is_internal": false,
			"internal_expense": upkeep_gold,
			"external_revenue": BigNumberScript.zero(),
			"satisfaction_gain": 4.5,
		}
	var fee: BigNumber = BigNumberScript.from_int(75 * severity)
	return {
		"is_internal": false,
		"internal_expense": BigNumberScript.zero(),
		"external_revenue": fee,
		"satisfaction_gain": 1.5,
	}
