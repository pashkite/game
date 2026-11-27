class_name EnhancementCalculator
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const ModifierMathScript = preload("res://core/foundation/modifier_math.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")

const MAX_ENHANCE_LEVEL: int = 25
const SAFETY_FLOORS: Array[int] = [5, 10, 15, 20]

static func get_downgrade_floor(level: int) -> int:
	var floor_lv: int = 0
	for sf in SAFETY_FLOORS:
		if level >= sf:
			floor_lv = sf
	return floor_lv

static func _base_rates(level: int, mode: int) -> Dictionary:
	# Base success drops gracefully from 0.95 at +0 down to 0.08 at +24
	var base_s: float = clampf(0.95 - float(level) * 0.042, 0.08, 0.95)
	var base_d: float = 0.0
	var base_b: float = 0.0
	if level >= 5:
		base_d = clampf(0.06 + float(level - 5) * 0.022, 0.0, 0.42)
	if level >= 10:
		base_b = clampf(0.02 + float(level - 10) * 0.014, 0.0, 0.25)

	if mode == GameEnumsScript.EnhanceMode.SAFE:
		# Safe mode: zero downgrade & zero destroy, slightly lower success & higher cost
		base_s = clampf(base_s * 0.85, 0.05, 0.95)
		base_d = 0.0
		base_b = 0.0
	elif mode == GameEnumsScript.EnhanceMode.NORMAL:
		# Normal mode minimizes destruction risk (only minor chance at +15+)
		if level < 15:
			base_b = 0.0
		else:
			base_b = clampf(0.015 + float(level - 15) * 0.008, 0.0, 0.09)
	elif mode == GameEnumsScript.EnhanceMode.RISKY:
		# Explicit opt-in high-risk mode: +12%p higher base success & chance for +2 jump, with explicit break/downgrade risk
		base_s = clampf(base_s + 0.12, 0.12, 0.98)
		if level >= 6:
			base_d = clampf(base_d + 0.08, 0.0, 0.50)
			base_b = clampf(0.05 + float(level - 6) * 0.018, 0.05, 0.35)

	return {"success": base_s, "downgrade": base_d, "destroy": base_b}

static func compute_preview(
	item: Dictionary,
	item_def: Dictionary,
	mode: int,
	protection_ids: Array,
	state: GameState,
	modifiers: ModifierAggregator
) -> Dictionary:
	var lv: int = int(item.get("enhance_level", 0))
	var fail_streak: int = int(item.get("fail_streak", 0))
	var rarity_rank: int = int(item.get("rarity_rank", 1))
	var rates: Dictionary = _base_rates(lv, mode)

	var base_s: float = float(rates["success"])
	var base_d: float = float(rates["downgrade"])
	var base_b: float = float(rates["destroy"])

	var selected_augs: Array = state.augments.get("selected_augments", [])
	var has_tenacity: bool = selected_augs.has("aug_artisan_tenacity")
	var has_gods_anvil: bool = selected_augs.has("aug_gods_anvil")

	# ModifierAggregator stats
	var succ_bd: Dictionary = modifiers.get_effective_stat(GameEnumsScript.StatId.ENHANCE_SUCCESS_PP)
	var dest_bd: Dictionary = modifiers.get_effective_stat(GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED)
	var down_bd: Dictionary = modifiers.get_effective_stat(GameEnumsScript.StatId.ENHANCE_DOWNGRADE_REL_RED)
	var mat_red: float = modifiers.get_value(GameEnumsScript.StatId.ENHANCE_MAT_COST_REL_RED)
	var gold_red: float = modifiers.get_value(GameEnumsScript.StatId.ENHANCE_GOLD_COST_REL_RED)
	var recover_pp: float = modifiers.get_value(GameEnumsScript.StatId.ENHANCE_FAIL_RECOVER_PP)

	var passive_pp: float = float(succ_bd.get("capped_final", 0.0))
	var pity_per_fail: float = 0.055 if has_tenacity else 0.03
	var pity_pp: float = minf(0.50, float(fail_streak) * pity_per_fail)
	var prot_pp: float = 0.05 if protection_ids.has("lucky_quench_oil") else 0.0

	# Hard pity guaranteed success after 10 consecutive failures (prevents endless frustration)
	var raw_success: float = 1.0 if fail_streak >= 10 else clampf(base_s + passive_pp + pity_pp + prot_pp, 0.01, 1.0)

	# God's Anvil augment converts 15% of remaining failure chance directly into success
	var gods_anvil_pp: float = 0.0
	if has_gods_anvil and raw_success < 1.0:
		gods_anvil_pp = (1.0 - raw_success) * 0.15
		raw_success = clampf(raw_success + gods_anvil_pp, 0.01, 1.0)

	# Apply safety zones, downgrade floor, and protection items
	var is_safe_zone: bool = lv < 5 or mode == GameEnumsScript.EnhanceMode.SAFE
	var at_floor: bool = SAFETY_FLOORS.has(lv)
	var protect_destroy: bool = protection_ids.has("protect_destroy_charm")
	var protect_downgrade: bool = protection_ids.has("protect_downgrade_seal")

	var dest_rel_red: float = float(dest_bd.get("capped_final", 0.0))
	var down_rel_red: float = float(down_bd.get("capped_final", 0.0))

	var eff_destroy: float = 0.0
	if not is_safe_zone and not protect_destroy and base_b > 0.0:
		eff_destroy = base_b * (1.0 - dest_rel_red)

	var eff_downgrade: float = 0.0
	if not is_safe_zone and not at_floor and not protect_downgrade and base_d > 0.0:
		eff_downgrade = base_d * (1.0 - down_rel_red)

	var norm: Dictionary = ModifierMathScript.normalize_enhance_probabilities(raw_success, eff_downgrade, eff_destroy)

	# Compute Gold & Material costs (minimum 40% floor enforced by ModifierAggregator cap 60%)
	var base_val: float = float(item_def.get("base_value", 50.0))
	var mode_cost_mult: float = 1.0
	if mode == GameEnumsScript.EnhanceMode.SAFE:
		mode_cost_mult = 2.2
	elif mode == GameEnumsScript.EnhanceMode.RISKY:
		mode_cost_mult = 1.25
	var raw_gold: float = maxf(15.0, base_val * (0.45 + 0.35 * float(lv)) * pow(1.22, float(lv)) * mode_cost_mult * float(rarity_rank))
	var final_gold: BigNumber = BigNumberScript.from_float(maxf(10.0, floor(raw_gold * (1.0 - gold_red))))

	var stone_id: String = str(item_def.get("enhance_material", "enhance_stone_low"))
	if lv >= 10 and stone_id == "enhance_stone_low":
		stone_id = "enhance_stone_mid"
	if lv >= 18 and stone_id == "enhance_stone_mid":
		stone_id = "enhance_stone_high"
	var raw_stones: int = maxi(1, int(ceil((1.0 + float(lv) * 0.5) * mode_cost_mult)))
	var final_stones: int = maxi(1, int(ceil(float(raw_stones) * (1.0 - mat_red))))

	var mat_costs: Dictionary = {stone_id: final_stones}
	for pid in protection_ids:
		var ps: String = str(pid)
		if not ps.is_empty():
			mat_costs[ps] = int(mat_costs.get(ps, 0)) + 1

	return {
		"can_enhance": lv < MAX_ENHANCE_LEVEL,
		"mode": mode,
		"current_level": lv,
		"next_level": mini(MAX_ENHANCE_LEVEL, lv + 1),
		"success": float(norm["success"]),
		"maintain": float(norm["maintain"]),
		"downgrade": float(norm["downgrade"]),
		"destroy": float(norm["destroy"]),
		"base_success": base_s,
		"passive_pp": passive_pp,
		"pity_pp": pity_pp,
		"gods_anvil_pp": gods_anvil_pp,
		"protection_pp": prot_pp,
		"destroy_rel_red": dest_rel_red,
		"downgrade_rel_red": down_rel_red,
		"fail_recover_pp": recover_pp,
		"gold_cost": final_gold,
		"gold_cost_dict": final_gold.to_dict(),
		"material_costs": mat_costs,
		"is_safe_zone": is_safe_zone,
		"downgrade_floor": get_downgrade_floor(lv),
		"applied_passives": modifiers.get_active_owned_passives(),
		"protection_ids": protection_ids.duplicate(),
	}
