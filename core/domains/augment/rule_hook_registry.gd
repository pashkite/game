class_name RuleHookRegistry
extends RefCounted

# Canonical list of rule-changing augments wired into gameplay engines
const RULE_HOOKS := {
	"aug_artisan_tenacity": {"domain": "blacksmith", "rule": "pity_amplification"},
	"aug_golden_anvil": {"domain": "blacksmith", "rule": "enhance_clone_chance"},
	"aug_midas_hammer": {"domain": "blacksmith", "rule": "enhanced_sell_boost"},
	"aug_mass_production": {"domain": "blacksmith", "rule": "extra_craft_yield"},
	"aug_gods_anvil": {"domain": "blacksmith", "rule": "fail_to_success_conversion"},
	"aug_artisan_legacy": {"domain": "blacksmith", "rule": "masterwork_provenance"},
	"aug_we_are_family": {"domain": "adventurer", "rule": "party_bond_multiplier"},
	"aug_lone_wolf": {"domain": "adventurer", "rule": "solo_power_multiplier"},
	"aug_unyielding_expedition": {"domain": "adventurer", "rule": "prevent_fatal_affliction"},
	"aug_greedy_expedition": {"domain": "adventurer", "rule": "loot_vs_risk_tradeoff"},
	"aug_miracle_touch": {"domain": "hospital", "rule": "instant_heal_proc"},
	"aug_blessing_in_disguise": {"domain": "hospital", "rule": "permanent_stat_on_heal"},
	"aug_free_clinic": {"domain": "hospital", "rule": "zero_fee_high_satisfaction"},
	"aug_alchemy_lab": {"domain": "hospital", "rule": "bonus_medicine_craft"},
	"aug_silk_monopoly": {"domain": "caravan", "rule": "trade_margin_boost"},
	"aug_royal_charter": {"domain": "kingdom", "rule": "prestige_and_tax_harmony"},
}

static func is_rule_changing(augment_id: String) -> bool:
	return RULE_HOOKS.has(augment_id)
