class_name HospitalEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const MedicalAccountingGuardScript = preload("res://core/domains/hospital/medical_accounting_guard.gd")

const MEDICINE_RECIPES := {
	"herb_poultice": {"cost": {"herbs": 3, "gold": 15}, "cures": GameEnumsScript.Affliction.INJURY},
	"antidote_vial": {"cost": {"herbs": 4, "gold": 25}, "cures": GameEnumsScript.Affliction.POISON},
	"splint_elixir": {"cost": {"herbs": 5, "wood": 2, "gold": 40}, "cures": GameEnumsScript.Affliction.FRACTURE},
	"purifying_draught": {"cost": {"herbs": 6, "mana_stones": 2, "gold": 80}, "cures": GameEnumsScript.Affliction.CURSE},
	"vitality_tonic": {"cost": {"herbs": 3, "food": 2, "gold": 20}, "cures": GameEnumsScript.Affliction.EXHAUSTION},
}

const VALID_POLICIES := ["balanced_care", "universal_healthcare", "military_triage", "research_focus"]

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _rng: DeterministicRNG
var _bus: DomainEventBus
var _ext_spawn_accum: float = 0.0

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
	_bus.subscribe(GameEnumsScript.EventName.ADVENTURER_AFFLICTED, Callable(self, "_on_adventurer_afflicted"))

func _on_adventurer_afflicted(payload: Dictionary) -> void:
	admit_patient({
		"adv_id": str(payload.get("adv_id", "")),
		"name": str(payload.get("name", "모험가")),
		"affliction": int(payload.get("affliction", GameEnumsScript.Affliction.INJURY)),
		"severity": 2 if int(payload.get("affliction", 1)) >= GameEnumsScript.Affliction.FRACTURE else 1,
		"is_internal": true,
		"source_type": "adventurer",
	})

func admit_patient(patient_dict: Dictionary) -> Dictionary:
	var patients: Array = _state.hospital.get("patients", [])
	var cap: int = int(_state.hospital.get("beds_capacity", 4))
	if patients.size() >= cap:
		return GameEnumsScript.result_err("HOSPITAL_FULL", "err_hospital_beds_full")

	var seq: int = int(_state.hospital.get("next_patient_seq", 1))
	_state.hospital["next_patient_seq"] = seq + 1
	var aff: int = int(patient_dict.get("affliction", GameEnumsScript.Affliction.INJURY))
	var sev: int = maxi(1, int(patient_dict.get("severity", 1)))
	var heal_red: float = _modifiers.get_value(GameEnumsScript.StatId.HEAL_TIME_REL_RED)
	var base_sec: float = 20.0 * float(sev)
	var eff_sec: float = maxf(4.0, base_sec * (1.0 - heal_red))

	var rec := {
		"patient_id": "pat_%05d" % seq,
		"adv_id": str(patient_dict.get("adv_id", "")),
		"name": str(patient_dict.get("name", "환자")),
		"affliction": aff,
		"severity": sev,
		"is_internal": bool(patient_dict.get("is_internal", true)),
		"source_type": str(patient_dict.get("source_type", "adventurer")),
		"diagnosed": bool(patient_dict.get("diagnosed", false)),
		"remaining_sec": eff_sec,
		"total_sec": eff_sec,
	}
	patients.append(rec)
	_state.hospital["patients"] = patients
	return GameEnumsScript.result_ok("ADMITTED", "msg_patient_admitted", rec)

func diagnose_patient(patient_id: String) -> Dictionary:
	for pat in _state.hospital.get("patients", []):
		if str(pat.get("patient_id", "")) == patient_id:
			if bool(pat.get("diagnosed", false)):
				return GameEnumsScript.result_ok("ALREADY_DIAGNOSED", "", pat)
			pat["diagnosed"] = true
			# Diagnosis speeds up remaining treatment by 25%
			pat["remaining_sec"] = maxf(2.0, float(pat["remaining_sec"]) * 0.75)
			return GameEnumsScript.result_ok("DIAGNOSED", "msg_patient_diagnosed", pat)
	return GameEnumsScript.result_err("PATIENT_NOT_FOUND", "err_patient_not_found")

func emergency_treat(patient_id: String) -> Dictionary:
	var patients: Array = _state.hospital.get("patients", [])
	for i in range(patients.size()):
		if str(patients[i].get("patient_id", "")) == patient_id:
			var pat: Dictionary = patients[i]
			var med_red: float = _modifiers.get_value(GameEnumsScript.StatId.MED_COST_REL_RED)
			var gold_cost: int = maxi(15, int(round(80.0 * float(pat.get("severity", 1)) * (1.0 - med_red))))
			var sp: Dictionary = _economy.try_spend(
				{"gold": BigNumberScript.from_int(gold_cost), "herbs": BigNumberScript.from_int(2)},
				"emergency_treat:" + patient_id,
				GameEnumsScript.Domain.HOSPITAL,
				bool(pat.get("is_internal", true))
			)
			if not bool(sp["ok"]):
				return sp
			patients.remove_at(i)
			_complete_treatment(pat, true)
			return GameEnumsScript.result_ok("EMERGENCY_HEALED", "msg_emergency_healed", pat)
	return GameEnumsScript.result_err("PATIENT_NOT_FOUND", "err_patient_not_found")

func upgrade_ward(facility_type: String) -> Dictionary:
	match facility_type:
		"beds":
			var cap: int = int(_state.hospital.get("beds_capacity", 4))
			var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(350 * cap), "wood": BigNumberScript.from_int(15)}, "upgrade_beds", GameEnumsScript.Domain.HOSPITAL, false)
			if not bool(sp["ok"]):
				return sp
			_state.hospital["beds_capacity"] = cap + 2
			return GameEnumsScript.result_ok("UPGRADED", "msg_ward_upgraded", {"beds_capacity": cap + 2})
		"surgery":
			var lv: int = int(_state.hospital.get("surgery_level", 1))
			var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(1200 * lv), "minerals": BigNumberScript.from_int(20 * lv)}, "upgrade_surgery", GameEnumsScript.Domain.HOSPITAL, false)
			if not bool(sp["ok"]):
				return sp
			_state.hospital["surgery_level"] = lv + 1
			return GameEnumsScript.result_ok("UPGRADED", "msg_ward_upgraded", {"surgery_level": lv + 1})
		"rehab":
			var lv: int = int(_state.hospital.get("rehab_level", 1))
			var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(900 * lv), "herbs": BigNumberScript.from_int(25 * lv)}, "upgrade_rehab", GameEnumsScript.Domain.HOSPITAL, false)
			if not bool(sp["ok"]):
				return sp
			_state.hospital["rehab_level"] = lv + 1
			return GameEnumsScript.result_ok("UPGRADED", "msg_ward_upgraded", {"rehab_level": lv + 1})
		_:
			return GameEnumsScript.result_err("INVALID_FACILITY", "err_invalid_facility")

func hire_staff(staff_type: String) -> Dictionary:
	var staff: Dictionary = _state.hospital.get("staff", {"doctors": 1, "priests": 0, "alchemists": 0})
	if not staff.has(staff_type):
		return GameEnumsScript.result_err("INVALID_STAFF_TYPE", "err_invalid_staff")
	var cur: int = int(staff[staff_type])
	var base_cost: int = 500 if staff_type == "doctors" else (750 if staff_type == "priests" else 850)
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(base_cost * (cur + 1))}, "hire_staff:" + staff_type, GameEnumsScript.Domain.HOSPITAL, false)
	if not bool(sp["ok"]):
		return sp
	staff[staff_type] = cur + 1
	_state.hospital["staff"] = staff
	return GameEnumsScript.result_ok("STAFF_HIRED", "msg_staff_hired", {"staff_type": staff_type, "count": cur + 1})

func craft_medicine(recipe_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0 or qty > 100:
		return GameEnumsScript.result_err("INVALID_QTY", "err_invalid_qty")
	if not MEDICINE_RECIPES.has(recipe_id):
		return GameEnumsScript.result_err("MEDICINE_NOT_FOUND", "err_medicine_not_found")
	var rdef: Dictionary = MEDICINE_RECIPES[recipe_id]
	var med_red: float = _modifiers.get_value(GameEnumsScript.StatId.MED_COST_REL_RED)
	var total_cost: Dictionary = {}
	for k in (rdef["cost"] as Dictionary).keys():
		var amt: float = maxf(1.0, ceil(float(rdef["cost"][k]) * float(qty) * (1.0 - med_red)))
		total_cost[k] = BigNumberScript.from_float(amt)
	var sp: Dictionary = _economy.try_spend(total_cost, "craft_medicine:" + recipe_id, GameEnumsScript.Domain.HOSPITAL, true)
	if not bool(sp["ok"]):
		return sp
	var meds: Dictionary = _state.hospital.get("medicines", {})
	var bonus: int = 1 if (_state.augments.get("selected_augments", []) as Array).has("aug_alchemy_lab") else 0
	meds[recipe_id] = int(meds.get(recipe_id, 0)) + qty + bonus
	_state.hospital["medicines"] = meds
	return GameEnumsScript.result_ok("MEDICINE_CRAFTED", "msg_medicine_crafted", {"recipe_id": recipe_id, "qty": qty + bonus})

func research_medical(node_id: String) -> Dictionary:
	var mres: Dictionary = _state.hospital.get("medical_research", {})
	if bool(mres.get(node_id, false)):
		return GameEnumsScript.result_err("ALREADY_RESEARCHED", "err_already_researched")
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(600), "herbs": BigNumberScript.from_int(15)}, "medical_research:" + node_id, GameEnumsScript.Domain.HOSPITAL, false)
	if not bool(sp["ok"]):
		return sp
	mres[node_id] = true
	_state.hospital["medical_research"] = mres
	return GameEnumsScript.result_ok("MED_RESEARCH_DONE", "msg_med_research_done", {"node_id": node_id})

func set_health_policy(policy_id: String) -> Dictionary:
	if not VALID_POLICIES.has(policy_id):
		return GameEnumsScript.result_err("INVALID_POLICY", "err_invalid_policy")
	_state.hospital["health_policy"] = policy_id
	return GameEnumsScript.result_ok("POLICY_SET", "msg_health_policy_set", {"policy_id": policy_id})

func set_automation(cfg: Dictionary) -> Dictionary:
	var auto: Dictionary = _state.hospital.get("automation", {})
	for k in ["enabled", "priority", "budget_cap_ratio", "auto_craft_medicine"]:
		if cfg.has(k):
			auto[k] = cfg[k]
	_state.hospital["automation"] = auto
	return GameEnumsScript.result_ok("HOSPITAL_AUTO_SET", "", auto.duplicate(true))

func get_macro_bonuses() -> Dictionary:
	var staff: Dictionary = _state.hospital.get("staff", {})
	var staff_total: int = int(staff.get("doctors", 1)) + int(staff.get("priests", 0)) + int(staff.get("alchemists", 0))
	var lv_sum: int = int(_state.hospital.get("level", 1)) + int(_state.hospital.get("surgery_level", 1)) + int(_state.hospital.get("rehab_level", 1))
	var policy: String = str(_state.hospital.get("health_policy", "balanced_care"))
	return {
		"adventurer_efficiency": minf(0.50, 0.03 * float(lv_sum) + 0.02 * float(staff_total)),
		"citizen_satisfaction": minf(30.0, 2.5 * float(lv_sum) + (6.0 if policy == "universal_healthcare" else 0.0)),
		"labor_productivity": minf(0.45, 0.025 * float(lv_sum) + 0.015 * float(staff_total)),
		"military_power": minf(0.40, 0.02 * float(lv_sum) + (0.08 if policy == "military_triage" else 0.0)),
	}

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	var selected_augs: Array = _state.augments.get("selected_augments", [])
	var miracle_touch: bool = selected_augs.has("aug_miracle_touch")

	# Spawn external patients periodically once Hospital stage is active
	if _state.is_stage_unlocked(GameEnumsScript.Stage.STAGE_05_HOSPITAL):
		_ext_spawn_accum += dt_sec
		if _ext_spawn_accum >= 45.0:
			_ext_spawn_accum = 0.0
			if (_state.hospital["patients"] as Array).size() < int(_state.hospital.get("beds_capacity", 4)):
				admit_patient({
					"name": "외부 방문 환자",
					"affliction": GameEnumsScript.Affliction.INJURY,
					"severity": _rng.next_int_range(1, 2),
					"is_internal": false,
					"source_type": "visitor",
				})

	var staff: Dictionary = _state.hospital.get("staff", {})
	var speed_mult: float = 1.0 + 0.25 * float(int(staff.get("doctors", 1)) - 1) + 0.30 * float(int(staff.get("priests", 0))) + 0.20 * float(int(staff.get("alchemists", 0)))
	speed_mult += 0.15 * float(int(_state.hospital.get("surgery_level", 1)) - 1)

	var patients: Array = _state.hospital.get("patients", [])
	var remain: Array = []
	for pat in patients:
		if bool(_state.hospital.get("automation", {}).get("enabled", false)) and not bool(pat.get("diagnosed", false)):
			pat["diagnosed"] = true
			pat["remaining_sec"] = float(pat["remaining_sec"]) * 0.80
		if miracle_touch and _rng.roll_chance(0.08 * minf(1.0, dt_sec / 5.0)):
			pat["remaining_sec"] = 0.0
		else:
			pat["remaining_sec"] = float(pat.get("remaining_sec", 0.0)) - dt_sec * speed_mult
		if float(pat["remaining_sec"]) <= 0.0:
			_complete_treatment(pat, false)
		else:
			remain.append(pat)
	_state.hospital["patients"] = remain

func _complete_treatment(pat: Dictionary, was_emergency: bool) -> void:
	var selected_augs: Array = _state.augments.get("selected_augments", [])
	var free_clinic: bool = selected_augs.has("aug_free_clinic")
	var blessing_in_disguise: bool = selected_augs.has("aug_blessing_in_disguise")

	var settlement: Dictionary = MedicalAccountingGuardScript.compute_treatment_settlement(pat, free_clinic)
	var is_internal: bool = bool(settlement["is_internal"])

	if is_internal:
		_state.hospital["patients_healed_internal"] = int(_state.hospital.get("patients_healed_internal", 0)) + 1
		var int_exp: BigNumber = settlement["internal_expense"]
		if not was_emergency and _economy.can_afford({"gold": int_exp}):
			_economy.try_spend({"gold": int_exp}, "hospital_internal_upkeep", GameEnumsScript.Domain.HOSPITAL, true)
		# Cure the adventurer & apply "전화위복" permanent stat boost if owned!
		var adv_id: String = str(pat.get("adv_id", ""))
		if not adv_id.is_empty() and (_state.guild.get("adventurers", {}) as Dictionary).has(adv_id):
			var adv: Dictionary = _state.guild["adventurers"][adv_id]
			adv["affliction"] = GameEnumsScript.Affliction.NONE
			adv["fatigue"] = maxf(0.0, float(adv.get("fatigue", 0.0)) - 35.0)
			if blessing_in_disguise:
				var stats: Dictionary = adv.get("stats", {})
				stats["hp"] = float(stats.get("hp", 120.0)) + 4.0
				stats["atk"] = float(stats.get("atk", 18.0)) + 1.0
				adv["stats"] = stats
	else:
		_state.hospital["patients_healed_external"] = int(_state.hospital.get("patients_healed_external", 0)) + 1
		var ext_rev: BigNumber = settlement["external_revenue"]
		if ext_rev.gt(BigNumberScript.zero()):
			_economy.grant({"gold": ext_rev}, "hospital_external_fee", GameEnumsScript.Domain.HOSPITAL, false)

	# Boost settlement satisfaction
	var sat_gain: float = float(settlement.get("satisfaction_gain", 1.0))
	for sid in (_state.territory.get("settlements", {}) as Dictionary).keys():
		var st: Dictionary = _state.territory["settlements"][sid]
		st["satisfaction"] = minf(100.0, float(st.get("satisfaction", 75.0)) + sat_gain)

	_bus.emit_event(GameEnumsScript.EventName.PATIENT_HEALED, {
		"patient_id": pat["patient_id"],
		"adv_id": pat.get("adv_id", ""),
		"is_internal": is_internal,
		"external_revenue": (settlement["external_revenue"] as BigNumber).to_dict(),
	})
