class_name GameState
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")

const CURRENT_SAVE_VERSION: int = 2

var save_version: int = CURRENT_SAVE_VERSION
var last_saved_unix_sec: int = 0
var created_unix_sec: int = 0
var play_time_sec: float = 0.0
var claim_nonce: String = ""
var last_daily_reset_day_index: int = -1
var last_weekly_reset_week_index: int = -1

# Core 9 resources: resource_id -> BigNumber
var resources: Dictionary = {}
# Materials & protection items: material_id -> int
var materials: Dictionary = {}

# Inventory & Equipment
var inventory_capacity: int = 120
var inventory: Array[Dictionary] = [] # Array of item instance dicts
var overflow_inbox: Array[Dictionary] = [] # Never silently drops items when full
var next_item_seq: int = 1
var auto_disposal_rules: Dictionary = {
	"enabled": false,
	"max_rarity": GameEnumsScript.Rarity.COMMON,
	"mode": "sell", # "sell" | "disassemble"
	"max_enhance_level": 0,
}

# Blacksmith state
var blacksmith: Dictionary = {
	"forge_tier": 1, # 1..6 visual evolution
	"level": 1,
	"xp": 0.0,
	"crafted_total": 0,
	"enhanced_total": 0,
	"destroyed_total": 0,
	"researched_recipes": {}, # recipe_id -> true
	"active_orders": [], # Special craft orders
	"craft_queue": [],
	"auto_enhance_defaults": {
		"target_level": 10,
		"max_gold_spend": {"m": 1.0, "e": 5},
		"max_material_spend": 50,
		"allow_risk": false,
		"stop_on_fail": false,
	},
}

# Codex (Permanent!) & Sets
var codex: Dictionary = {
	"discovered_items": {}, # item_def_id -> {first_unix, max_enhance, total_crafted}
	"claimed_first_rewards": {}, # item_def_id -> true
	"claimed_collection_milestones": {}, # milestone_pct_str -> true
	"claimed_enhance_milestones": {}, # "item_id:+15" -> true
	"permanent_bonuses": {}, # stat_id_str -> float
}

# Adventurers & Guild
var guild: Dictionary = {
	"level": 1,
	"xp": 0.0,
	"roster_capacity": 6,
	"adventurers": {}, # adv_id -> dict (15 attributes)
	"candidates": [], # Recruitable pool
	"parties": {
		"party_1": [],
		"party_2": [],
		"party_3": [],
	},
	"active_expeditions": [],
	"appointments": {
		"guildmaster": "",
		"knight_commander": "",
		"governor": "",
		"general": "",
	},
	"last_combat_report": {},
	"next_adv_seq": 1,
	"expeditions_completed": 0,
	"bosses_defeated": {},
}

# Caravan & Trade Tycoon
var caravan: Dictionary = {
	"level": 1,
	"xp": 0.0,
	"transport_tier": 1, # 1=cart, 2=wagon, 3=ship, 4=arcane
	"transport_enhance": 0,
	"merchants": [],
	"active_trips": [],
	"market_prices": {}, # city_id -> {good_id -> multiplier}
	"contracts": [],
	"auctions": [],
	"royal_orders": [],
	"overseas_branches": {}, # city_id -> level
	"rival_standing": {}, # rival_id -> score
	"automation": {
		"enabled": false,
		"goods_filter": [],
		"max_budget_ratio": 0.35,
		"risk_tolerance": "medium", # low | medium | high
		"min_profit_margin": 0.15,
	},
	"trades_completed": 0,
}

# Hospital Tycoon
var hospital: Dictionary = {
	"level": 1,
	"xp": 0.0,
	"beds_capacity": 4,
	"surgery_level": 1,
	"rehab_level": 1,
	"staff": {
		"doctors": 1,
		"priests": 0,
		"alchemists": 0,
	},
	"patients": [], # PatientRecord dicts with immutable is_internal: bool
	"medicines": {}, # medicine_id -> int
	"medical_research": {}, # node_id -> true
	"health_policy": "balanced_care",
	"automation": {
		"enabled": false,
		"priority": "critical_first", # critical_first | internal_first | fastest_first
		"budget_cap_ratio": 0.25,
		"auto_craft_medicine": true,
	},
	"patients_healed_internal": 0,
	"patients_healed_external": 0,
	"next_patient_seq": 1,
}

# Augments (6 domain tracks)
var augments: Dictionary = {
	"domain_levels": {
		"blacksmith": 1,
		"adventurer": 1,
		"caravan": 1,
		"hospital": 1,
		"territory": 1,
		"kingdom": 1,
	},
	"domain_xp": {
		"blacksmith": 0.0,
		"adventurer": 0.0,
		"caravan": 0.0,
		"hospital": 0.0,
		"territory": 0.0,
		"kingdom": 0.0,
	},
	"pending_offers": [], # [{offer_id, domain, choices:[aug_id,...]}]
	"selected_augments": [], # Array of augment_id
	"augment_stacks": {}, # augment_id -> count
	"next_offer_seq": 1,
}

# Territory, Village, City, Fief, Kingdom, Empire, Transcendent
var territory: Dictionary = {
	"settlements": {
		"ironhearth_village": {
			"id": "ironhearth_village",
			"tier": "village",
			"population": 12,
			"max_population": 30,
			"satisfaction": 75.0,
			"security": 70.0,
			"tax_rate": 0.10,
			"specialization": "general",
		},
	},
	"buildings": {}, # instance_id -> {instance_id, building_id, settlement_id, level, build_progress, under_construction}
	"next_building_seq": 1,
	"policies": {}, # policy_id -> bool
	"laws": {}, # law_id -> bool
	"diplomacy": {
		"silvercrown_realm": {"relation": 50, "alliance": false, "trade_pact": false},
		"emberpeak_clans": {"relation": 60, "alliance": false, "trade_pact": true},
		"azure_maritime_league": {"relation": 45, "alliance": false, "trade_pact": false},
		"verdant_conclave": {"relation": 55, "alliance": false, "trade_pact": false},
		"obsidian_dominion": {"relation": 20, "alliance": false, "trade_pact": false},
	},
	"army_power": 0.0,
	"knight_order_level": 0,
	"capital_level": 0,
	"kingdom_prestige": 0.0,
	"national_treasures": [], # Array of item_uuid
	"vassal_territories": [],
	"ancient_ruins_excavated": 0,
	"specialization_scores": {
		"military": 0.0,
		"commercial": 0.0,
		"technological": 0.0,
		"medical": 0.0,
		"adventurer": 0.0,
	},
	"primary_specialization": "balanced",
	"world_time_of_day": 0.35, # 0.0..1.0 day/night cycle
	"weather": "clear", # clear | rain | snow | ember_wind
}

# 11-Stage Progression
var stages: Dictionary = {
	"current_stage": GameEnumsScript.Stage.STAGE_01_FORGE,
	"unlocked_stages": [GameEnumsScript.Stage.STAGE_01_FORGE],
	"completed_special_commissions": {},
}

# World, Quests, Research, Achievements, Events, Chronicle, Optional Family Succession
var world: Dictionary = {
	"active_quests": {}, # quest_id -> {progress, target, completed, claimed}
	"completed_quests": {}, # quest_id -> true
	"unlocked_achievements": {}, # ach_id -> {unlocked_unix, claimed}
	"completed_research": {}, # research_id -> true
	"active_research": {}, # {id, progress, required}
	"active_world_events": [], # [{id, remaining_sec, started_unix}]
	"world_event_cooldown_sec": 180.0,
	"relics": {}, # relic_id -> level
	"chronicle": [], # [{unix, year, title_key, detail_key, params}]
	"legacy": {
		"generation": 1,
		"heirloom_points": 0,
		"permanent_legacy_mult": 1.0,
		"heirloom_item_uuids": [],
	},
}

# Tutorial (skippable, fault-tolerant)
var tutorial: Dictionary = {
	"step": 0,
	"completed": false,
	"skipped": false,
}

# Automation (8 Hireable Managers)
var automation: Dictionary = {
	"managers": {
		"forge_manager": {"hired": false, "enabled": false, "auto_craft_recipe": "recipe_iron_sword", "auto_enhance_enabled": false},
		"guild_manager": {"hired": false, "enabled": false, "auto_dispatch": true},
		"caravan_manager": {"hired": false, "enabled": false, "auto_trade": true},
		"hospital_manager": {"hired": false, "enabled": false, "auto_heal": true},
		"construction_manager": {"hired": false, "enabled": false, "auto_upgrade": false},
		"resource_manager": {"hired": false, "enabled": false, "auto_balance": true},
		"treasury_manager": {"hired": false, "enabled": false, "auto_tax": true},
		"chancellor": {"hired": false, "enabled": false, "auto_policy": false},
	},
}

# Settings (Locale, Audio, Performance, Accessibility)
var settings: Dictionary = {
	"locale": "ko",
	"bgm_volume": 0.75,
	"sfx_volume": 0.85,
	"reduced_vfx": false,
	"graphics_quality": "medium", # low | medium | high
	"battery_saver": false,
	"max_fps": 60, # 30 | 60
	"combat_speed": 1, # 1 | 2 | 4
}

# Economy Ledger & Summary Stats
var ledger: Dictionary = {
	"external_revenue_gold": {"m": 0.0, "e": 0},
	"external_expense_gold": {"m": 0.0, "e": 0},
	"internal_expense_gold": {"m": 0.0, "e": 0},
	"hospital_external_revenue": {"m": 0.0, "e": 0},
	"hospital_internal_expense": {"m": 0.0, "e": 0},
	"recent_entries": [],
}

var rng_state: Dictionary = {"seed": 12345, "state": "0"}

func _init() -> void:
	reset_to_new_game()

func reset_to_new_game(now_unix: int = 0) -> void:
	save_version = CURRENT_SAVE_VERSION
	var ts: int = now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	created_unix_sec = ts
	last_saved_unix_sec = ts
	play_time_sec = 0.0
	claim_nonce = "nonce_%d_init" % ts
	last_daily_reset_day_index = int(floor(float(ts) / 86400.0))
	last_weekly_reset_week_index = int(floor(float(ts) / 604800.0))

	resources.clear()
	for r in GameEnumsScript.CORE_RESOURCES:
		resources[r] = BigNumberScript.zero()
	resources["gold"] = BigNumberScript.from_int(350)
	resources["minerals"] = BigNumberScript.from_int(40)
	resources["wood"] = BigNumberScript.from_int(30)
	resources["food"] = BigNumberScript.from_int(25)
	resources["herbs"] = BigNumberScript.from_int(15)

	materials = {
		"iron_ore": 25,
		"copper_ore": 15,
		"oak_timber": 15,
		"coal_chunk": 20,
		"basic_herb": 10,
		"enhance_stone_low": 15,
	}

	inventory_capacity = 120
	inventory.clear()
	overflow_inbox.clear()
	next_item_seq = 1
	auto_disposal_rules = {
		"enabled": false,
		"max_rarity": GameEnumsScript.Rarity.COMMON,
		"mode": "sell",
		"max_enhance_level": 0,
	}

	blacksmith = {
		"forge_tier": 1,
		"level": 1,
		"xp": 0.0,
		"crafted_total": 0,
		"enhanced_total": 0,
		"destroyed_total": 0,
		"researched_recipes": {
			"recipe_iron_sword": true,
			"recipe_iron_helm": true,
			"recipe_bronze_hammer": true,
			"recipe_mining_pickaxe": true,
		},
		"active_orders": [],
		"craft_queue": [],
		"auto_enhance_defaults": {
			"target_level": 10,
			"max_gold_spend": {"m": 1.0, "e": 5},
			"max_material_spend": 50,
			"allow_risk": false,
			"stop_on_fail": false,
		},
	}

	codex = {
		"discovered_items": {},
		"claimed_first_rewards": {},
		"claimed_collection_milestones": {},
		"claimed_enhance_milestones": {},
		"permanent_bonuses": {},
	}

	guild = {
		"level": 1,
		"xp": 0.0,
		"roster_capacity": 6,
		"adventurers": {},
		"candidates": [],
		"parties": {"party_1": [], "party_2": [], "party_3": []},
		"active_expeditions": [],
		"appointments": {"guildmaster": "", "knight_commander": "", "governor": "", "general": ""},
		"last_combat_report": {},
		"next_adv_seq": 1,
		"expeditions_completed": 0,
		"bosses_defeated": {},
	}

	caravan = {
		"level": 1,
		"xp": 0.0,
		"transport_tier": 1,
		"transport_enhance": 0,
		"merchants": [],
		"active_trips": [],
		"market_prices": {},
		"contracts": [],
		"auctions": [],
		"royal_orders": [],
		"overseas_branches": {},
		"rival_standing": {"golden_scale_guild": 0, "crimson_sail_consortium": 0},
		"automation": {
			"enabled": false,
			"goods_filter": [],
			"max_budget_ratio": 0.35,
			"risk_tolerance": "medium",
			"min_profit_margin": 0.15,
		},
		"trades_completed": 0,
	}

	hospital = {
		"level": 1,
		"xp": 0.0,
		"beds_capacity": 4,
		"surgery_level": 1,
		"rehab_level": 1,
		"staff": {"doctors": 1, "priests": 0, "alchemists": 0},
		"patients": [],
		"medicines": {"herb_poultice": 5, "antidote_vial": 2},
		"medical_research": {},
		"health_policy": "balanced_care",
		"automation": {
			"enabled": false,
			"priority": "critical_first",
			"budget_cap_ratio": 0.25,
			"auto_craft_medicine": true,
		},
		"patients_healed_internal": 0,
		"patients_healed_external": 0,
		"next_patient_seq": 1,
	}

	augments = {
		"domain_levels": {
			"blacksmith": 1,
			"adventurer": 1,
			"caravan": 1,
			"hospital": 1,
			"territory": 1,
			"kingdom": 1,
		},
		"domain_xp": {
			"blacksmith": 0.0,
			"adventurer": 0.0,
			"caravan": 0.0,
			"hospital": 0.0,
			"territory": 0.0,
			"kingdom": 0.0,
		},
		"pending_offers": [],
		"selected_augments": [],
		"augment_stacks": {},
		"next_offer_seq": 1,
	}

	territory = {
		"settlements": {
			"ironhearth_village": {
				"id": "ironhearth_village",
				"tier": "village",
				"population": 12,
				"max_population": 30,
				"satisfaction": 75.0,
				"security": 70.0,
				"tax_rate": 0.10,
				"specialization": "general",
			},
		},
		"buildings": {
			"bld_inst_1": {
				"instance_id": "bld_inst_1",
				"building_id": "bld_forge_workshop",
				"settlement_id": "ironhearth_village",
				"level": 1,
				"build_progress": 1.0,
				"under_construction": false,
			},
		},
		"next_building_seq": 2,
		"policies": {},
		"laws": {},
		"diplomacy": {
			"silvercrown_realm": {"relation": 50, "alliance": false, "trade_pact": false},
			"emberpeak_clans": {"relation": 60, "alliance": false, "trade_pact": true},
			"azure_maritime_league": {"relation": 45, "alliance": false, "trade_pact": false},
			"verdant_conclave": {"relation": 55, "alliance": false, "trade_pact": false},
			"obsidian_dominion": {"relation": 20, "alliance": false, "trade_pact": false},
		},
		"army_power": 0.0,
		"knight_order_level": 0,
		"capital_level": 0,
		"kingdom_prestige": 0.0,
		"national_treasures": [],
		"vassal_territories": [],
		"ancient_ruins_excavated": 0,
		"specialization_scores": {
			"military": 0.0,
			"commercial": 0.0,
			"technological": 0.0,
			"medical": 0.0,
			"adventurer": 0.0,
		},
		"primary_specialization": "balanced",
		"world_time_of_day": 0.35,
		"weather": "clear",
	}

	stages = {
		"current_stage": GameEnumsScript.Stage.STAGE_01_FORGE,
		"unlocked_stages": [GameEnumsScript.Stage.STAGE_01_FORGE],
		"completed_special_commissions": {},
	}

	world = {
		"active_quests": {},
		"completed_quests": {},
		"unlocked_achievements": {},
		"completed_research": {},
		"active_research": {},
		"active_world_events": [],
		"world_event_cooldown_sec": 180.0,
		"relics": {},
		"chronicle": [],
		"legacy": {
			"generation": 1,
			"heirloom_points": 0,
			"permanent_legacy_mult": 1.0,
			"heirloom_item_uuids": [],
		},
	}

	tutorial = {"step": 0, "completed": false, "skipped": false}

	automation = {
		"managers": {
			"forge_manager": {"hired": false, "enabled": false, "auto_craft_recipe": "recipe_iron_sword", "auto_enhance_enabled": false},
			"guild_manager": {"hired": false, "enabled": false, "auto_dispatch": true},
			"caravan_manager": {"hired": false, "enabled": false, "auto_trade": true},
			"hospital_manager": {"hired": false, "enabled": false, "auto_heal": true},
			"construction_manager": {"hired": false, "enabled": false, "auto_upgrade": false},
			"resource_manager": {"hired": false, "enabled": false, "auto_balance": true},
			"treasury_manager": {"hired": false, "enabled": false, "auto_tax": true},
			"chancellor": {"hired": false, "enabled": false, "auto_policy": false},
		},
	}

	ledger = {
		"external_revenue_gold": {"m": 0.0, "e": 0},
		"external_expense_gold": {"m": 0.0, "e": 0},
		"internal_expense_gold": {"m": 0.0, "e": 0},
		"hospital_external_revenue": {"m": 0.0, "e": 0},
		"hospital_internal_expense": {"m": 0.0, "e": 0},
		"recent_entries": [],
	}

func generate_item_uuid() -> String:
	var id: String = "item_%06d" % next_item_seq
	next_item_seq += 1
	return id

func find_item(uuid: String) -> Dictionary:
	for item in inventory:
		if str(item.get("uuid", "")) == uuid:
			return item
	return {}

func is_stage_unlocked(stage_num: int) -> bool:
	var arr: Array = stages.get("unlocked_stages", [])
	return arr.has(stage_num) or int(stages.get("current_stage", 1)) >= stage_num

func to_dict() -> Dictionary:
	var res_ser: Dictionary = {}
	for k in resources.keys():
		var bn: BigNumber = BigNumberScript.coerce(resources[k])
		res_ser[k] = bn.to_dict()
	return {
		"save_version": save_version,
		"last_saved_unix_sec": last_saved_unix_sec,
		"created_unix_sec": created_unix_sec,
		"play_time_sec": play_time_sec,
		"claim_nonce": claim_nonce,
		"last_daily_reset_day_index": last_daily_reset_day_index,
		"last_weekly_reset_week_index": last_weekly_reset_week_index,
		"resources": res_ser,
		"materials": materials.duplicate(true),
		"inventory_capacity": inventory_capacity,
		"inventory": inventory.duplicate(true),
		"overflow_inbox": overflow_inbox.duplicate(true),
		"next_item_seq": next_item_seq,
		"auto_disposal_rules": auto_disposal_rules.duplicate(true),
		"blacksmith": blacksmith.duplicate(true),
		"codex": codex.duplicate(true),
		"guild": guild.duplicate(true),
		"caravan": caravan.duplicate(true),
		"hospital": hospital.duplicate(true),
		"augments": augments.duplicate(true),
		"territory": territory.duplicate(true),
		"stages": stages.duplicate(true),
		"world": world.duplicate(true),
		"tutorial": tutorial.duplicate(true),
		"automation": automation.duplicate(true),
		"settings": settings.duplicate(true),
		"ledger": ledger.duplicate(true),
		"rng_state": rng_state.duplicate(true),
	}

func from_dict(d: Dictionary) -> void:
	reset_to_new_game(int(d.get("created_unix_sec", 0)))
	save_version = int(d.get("save_version", CURRENT_SAVE_VERSION))
	last_saved_unix_sec = int(d.get("last_saved_unix_sec", last_saved_unix_sec))
	created_unix_sec = int(d.get("created_unix_sec", created_unix_sec))
	play_time_sec = float(d.get("play_time_sec", 0.0))
	claim_nonce = str(d.get("claim_nonce", claim_nonce))
	last_daily_reset_day_index = int(d.get("last_daily_reset_day_index", last_daily_reset_day_index))
	last_weekly_reset_week_index = int(d.get("last_weekly_reset_week_index", last_weekly_reset_week_index))

	var res_in: Dictionary = d.get("resources", {})
	for r in GameEnumsScript.CORE_RESOURCES:
		if res_in.has(r):
			resources[r] = BigNumberScript.coerce(res_in[r]).clamp_min_zero()
		else:
			resources[r] = BigNumberScript.zero()

	if d.has("materials") and d["materials"] is Dictionary:
		materials = (d["materials"] as Dictionary).duplicate(true)
	inventory_capacity = int(d.get("inventory_capacity", 120))
	inventory.clear()
	for it in d.get("inventory", []):
		if it is Dictionary:
			inventory.append(it.duplicate(true))
	overflow_inbox.clear()
	for ov in d.get("overflow_inbox", []):
		if ov is Dictionary:
			overflow_inbox.append(ov.duplicate(true))
	next_item_seq = int(d.get("next_item_seq", inventory.size() + overflow_inbox.size() + 1))

	if d.has("auto_disposal_rules"): _merge_dict(auto_disposal_rules, d["auto_disposal_rules"])
	if d.has("blacksmith"): _merge_dict(blacksmith, d["blacksmith"])
	if d.has("codex"): _merge_dict(codex, d["codex"])
	if d.has("guild"): _merge_dict(guild, d["guild"])
	if d.has("caravan"): _merge_dict(caravan, d["caravan"])
	if d.has("hospital"): _merge_dict(hospital, d["hospital"])
	if d.has("augments"): _merge_dict(augments, d["augments"])
	if d.has("territory"): _merge_dict(territory, d["territory"])
	if d.has("stages"): _merge_dict(stages, d["stages"])
	if d.has("world"): _merge_dict(world, d["world"])
	if d.has("tutorial"): _merge_dict(tutorial, d["tutorial"])
	if d.has("automation"): _merge_dict(automation, d["automation"])
	if d.has("settings"): _merge_dict(settings, d["settings"])
	if d.has("ledger"): _merge_dict(ledger, d["ledger"])
	if d.has("rng_state"): _merge_dict(rng_state, d["rng_state"])

	# Normalize unlocked_stages elements to int (JSON parses numbers as float)
	var norm_stages: Array = []
	for s in stages.get("unlocked_stages", [1]):
		var si: int = int(s)
		if not norm_stages.has(si):
			norm_stages.append(si)
	stages["unlocked_stages"] = norm_stages
	stages["current_stage"] = int(stages.get("current_stage", 1))

static func _merge_dict(target: Dictionary, src: Variant) -> void:
	if not (src is Dictionary):
		return
	for k in (src as Dictionary).keys():
		var v: Variant = src[k]
		if target.has(k) and target[k] is Dictionary and v is Dictionary:
			target[k] = (v as Dictionary).duplicate(true)
		elif v is Array:
			target[k] = (v as Array).duplicate(true)
		elif v is Dictionary:
			target[k] = (v as Dictionary).duplicate(true)
		else:
			target[k] = v
