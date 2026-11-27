class_name ModifierMath
extends RefCounted

# Combine multiplicative relative reductions: 1 - prod_i(1 - r_i)
static func combine_relative_reductions(reductions: Array) -> float:
	var remain: float = 1.0
	for r_var in reductions:
		var r: float = clampf(float(r_var), 0.0, 0.999999)
		remain *= (1.0 - r)
	return clampf(1.0 - remain, 0.0, 1.0)

# Strict order defined in TECHNICAL_DESIGN.md §4.2:
#   raw              = max(0.0, base + sum_pp)
#   combined_rel_red = 1.0 - prod_i(1.0 - r_i)
#   raw_inc          = raw * (1.0 + min(cap_rel_inc, sum_rel_inc))
#   capped_final     = clamp(raw_inc * (1.0 - min(cap_rel_red, combined_rel_red)), cap_min, cap_max)
static func compute_effective_value(
	base: float,
	sum_pp: float,
	sum_rel_inc: float,
	rel_reductions: Array,
	cap_rel_inc: float,
	cap_rel_red: float,
	cap_min: float,
	cap_max: float
) -> Dictionary:
	var raw: float = maxf(0.0, base + sum_pp)
	var combined_red: float = combine_relative_reductions(rel_reductions)
	var applied_inc: float = minf(cap_rel_inc, maxf(0.0, sum_rel_inc))
	var applied_red: float = minf(cap_rel_red, combined_red)
	var raw_inc: float = raw * (1.0 + applied_inc)
	var final_val: float = clampf(raw_inc * (1.0 - applied_red), cap_min, cap_max)
	return {
		"base": base,
		"raw": raw,
		"flat_pp": sum_pp,
		"rel_inc": applied_inc,
		"rel_red": applied_red,
		"combined_rel_red_uncapped": combined_red,
		"capped_final": final_val,
		"cap_min": cap_min,
		"cap_max": cap_max,
	}

# Strict 4-outcome probability normalization invariant:
#   abs(p_success + p_maintain + p_downgrade + p_destroy - 1.0) < 1e-6
static func normalize_enhance_probabilities(
	p_success_in: float,
	p_downgrade_in: float,
	p_destroy_in: float
) -> Dictionary:
	var p_success: float = clampf(p_success_in, 0.0, 1.0)
	var p_downgrade: float = clampf(p_downgrade_in, 0.0, 1.0)
	var p_destroy: float = clampf(p_destroy_in, 0.0, 1.0)
	var rem: float = maxf(0.0, 1.0 - p_success)
	var p_maintain: float = 0.0
	if p_downgrade + p_destroy > rem:
		var excess: float = (p_downgrade + p_destroy) - rem
		var cut_down: float = minf(p_downgrade, excess)
		p_downgrade -= cut_down
		excess -= cut_down
		if excess > 0.0:
			p_destroy = maxf(0.0, p_destroy - excess)
		p_maintain = 0.0
	else:
		p_maintain = rem - p_downgrade - p_destroy
	# Eliminate tiny floating drift
	var total: float = p_success + p_maintain + p_downgrade + p_destroy
	if total > 0.0 and absf(total - 1.0) > 1e-9:
		p_maintain = maxf(0.0, 1.0 - p_success - p_downgrade - p_destroy)
	return {
		"success": p_success,
		"maintain": p_maintain,
		"downgrade": p_downgrade,
		"destroy": p_destroy,
	}
