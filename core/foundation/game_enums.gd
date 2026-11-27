class_name GameEnums
extends RefCounted

enum Stage {
	STAGE_01_FORGE = 1,
	STAGE_02_ADVENTURER_PARTY = 2,
	STAGE_03_ADVENTURER_GUILD = 3,
	STAGE_04_CARAVAN = 4,
	STAGE_05_HOSPITAL = 5,
	STAGE_06_VILLAGE = 6,
	STAGE_07_CITY = 7,
	STAGE_08_FIEF = 8,
	STAGE_09_KINGDOM = 9,
	STAGE_10_EMPIRE = 10,
	STAGE_11_TRANSCENDENT = 11,
}

enum Rarity {
	COMMON = 1,
	UNCOMMON = 2,
	RARE = 3,
	EPIC = 4,
	LEGENDARY = 5,
	MYTHIC = 6,
	TRANSCENDENT = 7,
}

enum ItemCategoryGroup {
	WEAPON = 0,
	ARMOR = 1,
	ACCESSORY = 2,
	CRAFT_GATHER_TOOL = 3,
	FARM_BUILD_TOOL = 4,
	MEDICAL_ALCHEMY_TOOL = 5,
	TRANSPORT_PART = 6,
	ROYAL_REGALIA = 7,
	RELIC_SPECIAL = 8,
}

const ITEM_GROUP_KEYS := {
	ItemCategoryGroup.WEAPON: "weapon",
	ItemCategoryGroup.ARMOR: "armor",
	ItemCategoryGroup.ACCESSORY: "accessory",
	ItemCategoryGroup.CRAFT_GATHER_TOOL: "craft_gather_tool",
	ItemCategoryGroup.FARM_BUILD_TOOL: "farm_build_tool",
	ItemCategoryGroup.MEDICAL_ALCHEMY_TOOL: "medical_alchemy_tool",
	ItemCategoryGroup.TRANSPORT_PART: "transport_part",
	ItemCategoryGroup.ROYAL_REGALIA: "royal_regalia",
	ItemCategoryGroup.RELIC_SPECIAL: "relic_special",
}

const ITEM_SUBTYPES_BY_GROUP := {
	"weapon": ["sword", "spear", "axe", "bow", "dagger", "staff"],
	"armor": ["helmet", "chest_armor", "shield", "gloves", "boots"],
	"accessory": ["ring", "necklace", "amulet"],
	"craft_gather_tool": ["hammer", "anvil", "pickaxe", "fishing_rod"],
	"farm_build_tool": ["farming_sickle", "farming_plow", "build_chisel", "build_masonry_tool"],
	"medical_alchemy_tool": ["medical_scalpel", "medical_mortar", "alchemy_alembic", "alchemy_crucible"],
	"transport_part": ["cart_part", "wagon_part", "ship_part", "arcane_transport_core"],
	"royal_regalia": ["crown", "scepter", "royal_seal", "sovereign_banner"],
	"relic_special": ["ancient_relic", "special_artifact"],
}

enum EnhanceMode {
	NORMAL = 0,
	SAFE = 1,
	RISKY = 2,
}

enum EnhanceOutcome {
	SUCCESS = 0,
	MAINTAIN = 1,
	DOWNGRADE = 2,
	DESTROY = 3,
}

# All 21 Owned Passive Effect Types + Derived/Specialization Stats
enum StatId {
	ENHANCE_SUCCESS_PP = 0,
	ENHANCE_DESTROY_REL_RED = 1,
	ENHANCE_DOWNGRADE_REL_RED = 2,
	ENHANCE_MAT_COST_REL_RED = 3,
	ENHANCE_FAIL_RECOVER_PP = 4,
	CRAFT_QUALITY_INC = 5,
	CRAFT_TIME_REL_RED = 6,
	EXTRA_CRAFT_OUTPUT_PP = 7,
	SELL_PRICE_REL_INC = 8,
	ADV_XP_REL_INC = 9,
	LOOT_YIELD_REL_INC = 10,
	ADV_INJURY_REL_RED = 11,
	HEAL_TIME_REL_RED = 12,
	MED_COST_REL_RED = 13,
	CARAVAN_CAPACITY_REL_INC = 14,
	TRADE_PROFIT_REL_INC = 15,
	RESOURCE_PROD_REL_INC = 16,
	BUILD_SPEED_REL_INC = 17,
	RESEARCH_SPEED_REL_INC = 18,
	OFFLINE_REWARD_REL_INC = 19,
	OFFLINE_MAX_HOURS_FLAT = 20,
	# Additional specialized / domain stats
	RARE_FIND_PP = 21,
	CARAVAN_TIME_REL_RED = 22,
	FARM_PROD_REL_INC = 23,
	ALL_BUSINESS_EFF_REL_INC = 24,
	ENHANCE_GOLD_COST_REL_RED = 25,
	COMBAT_ATK_REL_INC = 26,
	COMBAT_DEF_REL_INC = 27,
	CITIZEN_SATISFACTION_FLAT = 28,
	MILITARY_POWER_REL_INC = 29,
}

const STAT_KEY_TO_ID := {
	"enhance_success_pp": StatId.ENHANCE_SUCCESS_PP,
	"enhance_destroy_rel_red": StatId.ENHANCE_DESTROY_REL_RED,
	"enhance_downgrade_rel_red": StatId.ENHANCE_DOWNGRADE_REL_RED,
	"enhance_mat_cost_rel_red": StatId.ENHANCE_MAT_COST_REL_RED,
	"enhance_fail_recover_pp": StatId.ENHANCE_FAIL_RECOVER_PP,
	"craft_quality_inc": StatId.CRAFT_QUALITY_INC,
	"craft_time_rel_red": StatId.CRAFT_TIME_REL_RED,
	"extra_craft_output_pp": StatId.EXTRA_CRAFT_OUTPUT_PP,
	"sell_price_rel_inc": StatId.SELL_PRICE_REL_INC,
	"adv_xp_rel_inc": StatId.ADV_XP_REL_INC,
	"loot_yield_rel_inc": StatId.LOOT_YIELD_REL_INC,
	"adv_injury_rel_red": StatId.ADV_INJURY_REL_RED,
	"heal_time_rel_red": StatId.HEAL_TIME_REL_RED,
	"med_cost_rel_red": StatId.MED_COST_REL_RED,
	"caravan_capacity_rel_inc": StatId.CARAVAN_CAPACITY_REL_INC,
	"trade_profit_rel_inc": StatId.TRADE_PROFIT_REL_INC,
	"resource_prod_rel_inc": StatId.RESOURCE_PROD_REL_INC,
	"build_speed_rel_inc": StatId.BUILD_SPEED_REL_INC,
	"research_speed_rel_inc": StatId.RESEARCH_SPEED_REL_INC,
	"offline_reward_rel_inc": StatId.OFFLINE_REWARD_REL_INC,
	"offline_max_hours_flat": StatId.OFFLINE_MAX_HOURS_FLAT,
	"rare_find_pp": StatId.RARE_FIND_PP,
	"caravan_time_rel_red": StatId.CARAVAN_TIME_REL_RED,
	"farm_prod_rel_inc": StatId.FARM_PROD_REL_INC,
	"all_business_eff_rel_inc": StatId.ALL_BUSINESS_EFF_REL_INC,
	"enhance_gold_cost_rel_red": StatId.ENHANCE_GOLD_COST_REL_RED,
	"combat_atk_rel_inc": StatId.COMBAT_ATK_REL_INC,
	"combat_def_rel_inc": StatId.COMBAT_DEF_REL_INC,
	"citizen_satisfaction_flat": StatId.CITIZEN_SATISFACTION_FLAT,
	"military_power_rel_inc": StatId.MILITARY_POWER_REL_INC,
}

enum ModLayer {
	OWNED_PASSIVE = 0,
	CODEX_PERMANENT = 1,
	EQUIPPED_SET = 2,
	OWNED_SET = 3,
	AUGMENT = 4,
	RESEARCH = 5,
	TERRITORY = 6,
	EQUIPPED_GEAR = 7,
}

enum Domain {
	BLACKSMITH = 0,
	ADVENTURER = 1,
	CARAVAN = 2,
	HOSPITAL = 3,
	TERRITORY = 4,
	KINGDOM = 5,
}

const DOMAIN_KEYS := {
	Domain.BLACKSMITH: "blacksmith",
	Domain.ADVENTURER: "adventurer",
	Domain.CARAVAN: "caravan",
	Domain.HOSPITAL: "hospital",
	Domain.TERRITORY: "territory",
	Domain.KINGDOM: "kingdom",
}

const DOMAIN_KEY_TO_ID := {
	"blacksmith": Domain.BLACKSMITH,
	"adventurer": Domain.ADVENTURER,
	"caravan": Domain.CARAVAN,
	"hospital": Domain.HOSPITAL,
	"territory": Domain.TERRITORY,
	"kingdom": Domain.KINGDOM,
}

const CORE_RESOURCES := [
	"gold",
	"minerals",
	"wood",
	"food",
	"herbs",
	"mana_stones",
	"research_points",
	"fame",
	"influence",
]

enum Affliction {
	NONE = 0,
	INJURY = 1,
	POISON = 2,
	FRACTURE = 3,
	CURSE = 4,
	EXHAUSTION = 5,
}

const AFFLICTION_KEYS := {
	Affliction.NONE: "none",
	Affliction.INJURY: "injury",
	Affliction.POISON: "poison",
	Affliction.FRACTURE: "fracture",
	Affliction.CURSE: "curse",
	Affliction.EXHAUSTION: "exhaustion",
}

enum AugmentTier {
	SILVER = 1,
	GOLD = 2,
	PRISMATIC = 3,
	MYTHIC = 4,
}

const AUGMENT_TIER_KEY_TO_ID := {
	"silver": AugmentTier.SILVER,
	"gold": AugmentTier.GOLD,
	"prismatic": AugmentTier.PRISMATIC,
	"mythic": AugmentTier.MYTHIC,
}

const RARITY_KEY_TO_ID := {
	"common": Rarity.COMMON,
	"uncommon": Rarity.UNCOMMON,
	"rare": Rarity.RARE,
	"epic": Rarity.EPIC,
	"legendary": Rarity.LEGENDARY,
	"mythic": Rarity.MYTHIC,
	"transcendent": Rarity.TRANSCENDENT,
}

const RARITY_ID_TO_KEY := {
	Rarity.COMMON: "common",
	Rarity.UNCOMMON: "uncommon",
	Rarity.RARE: "rare",
	Rarity.EPIC: "epic",
	Rarity.LEGENDARY: "legendary",
	Rarity.MYTHIC: "mythic",
	Rarity.TRANSCENDENT: "transcendent",
}

# 17 Standard Domain Event Constants
class EventName:
	const ITEM_CRAFTED := "ITEM_CRAFTED"
	const ITEM_ENHANCED := "ITEM_ENHANCED"
	const ITEM_DISPOSED := "ITEM_DISPOSED"
	const ITEM_ACQUIRED := "ITEM_ACQUIRED"
	const ADVENTURER_AFFLICTED := "ADVENTURER_AFFLICTED"
	const EXPEDITION_COMPLETED := "EXPEDITION_COMPLETED"
	const PATIENT_HEALED := "PATIENT_HEALED"
	const TRADE_COMPLETED := "TRADE_COMPLETED"
	const AUGMENT_OFFERED := "AUGMENT_OFFERED"
	const AUGMENT_SELECTED := "AUGMENT_SELECTED"
	const BUILDING_UPGRADED := "BUILDING_UPGRADED"
	const STAGE_UNLOCKED := "STAGE_UNLOCKED"
	const WORLD_EVENT_STARTED := "WORLD_EVENT_STARTED"
	const WORLD_EVENT_ENDED := "WORLD_EVENT_ENDED"
	const QUEST_COMPLETED := "QUEST_COMPLETED"
	const ACHIEVEMENT_UNLOCKED := "ACHIEVEMENT_UNLOCKED"
	const CHRONICLE_RECORDED := "CHRONICLE_RECORDED"

static func result_ok(code: String = "OK", message_key: String = "", data: Variant = {}) -> Dictionary:
	return {
		"ok": true,
		"code": code,
		"message_key": message_key,
		"data": data,
	}

static func result_err(code: String, message_key: String = "", data: Variant = {}) -> Dictionary:
	return {
		"ok": false,
		"code": code,
		"message_key": message_key,
		"data": data,
	}

static func stat_id_from_key(key: String) -> int:
	return STAT_KEY_TO_ID.get(key, -1)

static func rarity_from_key(key: String) -> int:
	return RARITY_KEY_TO_ID.get(key.to_lower(), Rarity.COMMON)

static func rarity_key(rank: int) -> String:
	return RARITY_ID_TO_KEY.get(rank, "transcendent")

static func all_valid_subtypes() -> Array[String]:
	var out: Array[String] = []
	for group_key in ITEM_SUBTYPES_BY_GROUP.keys():
		for st in ITEM_SUBTYPES_BY_GROUP[group_key]:
			out.append(st)
	return out
