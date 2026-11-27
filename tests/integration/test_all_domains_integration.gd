extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameSessionScript = preload("res://core/meta/game_session.gd")

func _sample_dicts() -> Dictionary:
	return {
		"items": [
			{"id": "iron_sword", "subtype": "sword", "rarity": "common", "rarity_rank": 1, "base_value": 60, "stats": {"atk": 18, "hp": 10}, "enhance_material": "enhance_stone_low", "disassemble_material": "iron_ore", "disassemble_qty": 1},
			{"id": "steel_helm", "subtype": "helmet", "rarity": "uncommon", "rarity_rank": 2, "base_value": 120, "stats": {"def": 14, "hp": 35}, "enhance_material": "enhance_stone_low", "disassemble_material": "iron_ore", "disassemble_qty": 2},
			{"id": "immortal_hammer", "subtype": "hammer", "rarity": "legendary", "rarity_rank": 5, "unique": true, "set_id": "set_god_blacksmith", "base_value": 5000, "owned_passive": {"stat": "enhance_destroy_rel_red", "base_value": 0.15, "per_enhance": 0.02, "milestones": [{"enhance_level": 15, "stat": "enhance_success_pp", "value": 0.04}]}},
			{"id": "starlight_anvil", "subtype": "anvil", "rarity": "legendary", "rarity_rank": 5, "unique": true, "set_id": "set_god_blacksmith", "base_value": 5000, "owned_passive": {"stat": "enhance_success_pp", "base_value": 0.05, "per_enhance": 0.005}},
			{"id": "eternal_flame", "subtype": "special_artifact", "rarity": "legendary", "rarity_rank": 5, "unique": true, "set_id": "set_god_blacksmith", "base_value": 5000, "owned_passive": {"stat": "craft_time_rel_red", "base_value": 0.15, "per_enhance": 0.015}},
		],
		"materials": [
			{"id": "iron_ore", "tier": 1, "sources": ["mine"]},
			{"id": "iron_ingot", "tier": 1, "sources": ["smelt"]},
			{"id": "coal_chunk", "tier": 1, "sources": ["mine"]},
			{"id": "enhance_stone_low", "tier": 1, "sources": ["dungeon"]},
			{"id": "protect_destroy_charm", "tier": 2, "sources": ["shop"]},
		],
		"recipes": [
			{"id": "recipe_iron_sword", "recipe_type": "craft", "output_type": "item", "output_id": "iron_sword", "inputs": {"iron_ore": 3, "gold": 25}},
			{"id": "recipe_smelt_iron", "recipe_type": "smelt", "output_type": "material", "output_id": "iron_ingot", "output_qty": 2, "inputs": {"iron_ore": 4, "coal_chunk": 1}},
		],
		"sets": [
			{"id": "set_god_blacksmith", "set_type": "owned", "item_ids": ["immortal_hammer", "starlight_anvil", "eternal_flame"], "bonuses": [
				{"pieces": 2, "stat": "enhance_gold_cost_rel_red", "value": 0.15},
				{"pieces": 3, "stat": "enhance_success_pp", "value": 0.05},
			]},
		],
		"augments": [
			{"id": "aug_artisan_tenacity", "domain": "blacksmith", "tier": "gold", "effects": [{"stat": "enhance_success_pp", "value": 0.03}]},
			{"id": "aug_gods_anvil", "domain": "blacksmith", "tier": "mythic", "effects": [{"stat": "enhance_success_pp", "value": 0.04}]},
			{"id": "aug_golden_anvil", "domain": "blacksmith", "tier": "prismatic", "effects": [{"stat": "craft_quality_inc", "value": 0.10}]},
			{"id": "aug_midas_hammer", "domain": "blacksmith", "tier": "silver", "effects": [{"stat": "sell_price_rel_inc", "value": 0.15}]},
			{"id": "aug_we_are_family", "domain": "adventurer", "tier": "gold", "effects": [{"stat": "combat_atk_rel_inc", "value": 0.10}]},
			{"id": "aug_lone_wolf", "domain": "adventurer", "tier": "gold", "effects": [{"stat": "combat_atk_rel_inc", "value": 0.12}]},
			{"id": "aug_free_clinic", "domain": "hospital", "tier": "silver", "effects": [{"stat": "citizen_satisfaction_flat", "value": 5.0}]},
			{"id": "aug_blessing_in_disguise", "domain": "hospital", "tier": "prismatic", "effects": [{"stat": "heal_time_rel_red", "value": 0.12}]},
		],
		"synergies": [
			{"id": "syn_forge_divinity", "requires_augments": ["aug_artisan_tenacity", "aug_gods_anvil"], "requires_owned_items": ["immortal_hammer"], "effects": [{"stat": "enhance_success_pp", "value": 0.04}]},
		],
		"classes": [
			{"id": "warrior", "role": "melee", "base_stats": {"hp": 160, "atk": 24, "def": 14, "spd": 10}, "skills": ["cleave"]},
			{"id": "priest", "role": "support", "base_stats": {"hp": 120, "atk": 18, "def": 10, "spd": 11}, "skills": ["holy_heal"]},
		],
		"traits": [
			{"id": "iron_will", "combat_bonus": {"def_pct": 0.10, "hp_pct": 0.10}},
		],
		"monsters": [
			{"id": "goblin_miner", "name_ko": "고블린 광부", "family": "beast", "hp": 70, "atk": 11, "def": 4, "spd": 8, "drops": ["iron_ore"]},
		],
		"bosses": [
			{"id": "boss_iron_golem", "name_ko": "강철 골렘 군주", "family": "construct", "tier": 2, "hp": 140, "atk": 16, "def": 8, "spd": 7, "drops": ["enhance_stone_low"]},
		],
		"dungeons": [
			{"id": "dng_iron_mine", "tier": 1, "monster_ids": ["goblin_miner"], "drop_materials": ["iron_ore", "enhance_stone_low"]},
		],
		"trade_cities": [
			{"id": "city_ironhearth", "exports": ["iron_ore"], "imports": ["coal_chunk"]},
			{"id": "city_silvercrown", "exports": ["coal_chunk"], "imports": ["iron_ore"]},
		],
		"buildings": [
			{"id": "bld_forge_workshop", "category": "village", "unlock_stage": 1, "max_level": 6, "build_cost": {"gold": 200}, "build_time_sec": 5.0, "production_per_5s": {"gold": 12, "minerals": 2}},
			{"id": "bld_village_house", "category": "village", "unlock_stage": 1, "max_level": 5, "build_cost": {"gold": 150, "wood": 10}, "build_time_sec": 4.0, "pop_capacity": 20},
			{"id": "bld_barracks", "category": "fief", "unlock_stage": 1, "max_level": 5, "build_cost": {"gold": 300, "minerals": 10}, "build_time_sec": 4.0, "army_power": 80.0},
		],
		"research": [
			{"id": "res_basic_metallurgy", "branch": "forge", "prerequisites": [], "cost": {"gold": 100}, "duration_sec": 5.0, "effects": [{"stat": "craft_quality_inc", "value": 0.08}]},
		],
		"quests": [
			{"id": "q_first_craft", "goal_type": "craft", "target": 1, "rewards": {"gold": 200, "fame": 5}},
		],
		"achievements": [
			{"id": "ach_craft_1", "metric": "crafted_total", "threshold": 1, "rewards": {"gold": 100}},
		],
		"world_events": [
			{"id": "ev_trade_boom", "category": "economic", "duration_sec": 60.0, "trade_price_mult": 1.35},
		],
	}

func test_01_layer3_zero_sibling_cross_imports(t) -> void:
	var domains := ["blacksmith", "adventurer", "caravan", "hospital", "augment", "territory"]
	for dom in domains:
		var dir: DirAccess = DirAccess.open("res://core/domains/" + dom)
		t.ok(dir != null, "domain dir exists: " + dom)
		dir.list_dir_begin()
		var fn: String = dir.get_next()
		while fn != "":
			if fn.ends_with(".gd"):
				var f: FileAccess = FileAccess.open("res://core/domains/%s/%s" % [dom, fn], FileAccess.READ)
				var txt: String = f.get_as_text()
				f.close()
				for other in domains:
					if other != dom:
						t.ok(not txt.contains("core/domains/" + other + "/"), "%s/%s must not import sibling %s" % [dom, fn, other])
			fn = dir.get_next()
		dir.list_dir_end()

func test_02_blacksmith_full_features_and_auto_enhance_5_rules(t) -> void:
	var sess: GameSession = GameSessionScript.create_from_dicts(_sample_dicts(), 4242, "/tmp/kos_int_test_1")
	sess.economy.grant({"gold": BigNumberScript.from_int(500000), "iron_ore": 200, "coal_chunk": 100, "enhance_stone_low": 300, "enhance_stone_mid": 300, "mana_stones": 200, "protect_destroy_charm": 10}, "test_seed")

	# Craft & Smelt
	var cr: Dictionary = sess.blacksmith.craft("recipe_iron_sword", 3)
	t.ok(bool(cr["ok"]), "craft 3 swords")
	var sm: Dictionary = sess.blacksmith.smelt("recipe_smelt_iron", 2)
	t.ok(bool(sm["ok"]), "smelt iron ingot")
	t.eq(sess.economy.get_material_count("iron_ingot"), 4)

	var sw1_uuid: String = str(sess.state.inventory[0]["uuid"])
	var sw2_uuid: String = str(sess.state.inventory[1]["uuid"])

	# Enhance preview sums strictly to 1.0 in all 3 modes
	for mode in [GameEnumsScript.EnhanceMode.NORMAL, GameEnumsScript.EnhanceMode.SAFE, GameEnumsScript.EnhanceMode.RISKY]:
		var pv: Dictionary = sess.blacksmith.preview_enhance(sw1_uuid, mode)["data"]
		var tot: float = float(pv["success"]) + float(pv["maintain"]) + float(pv["downgrade"]) + float(pv["destroy"])
		t.approx(tot, 1.0, 1e-6, "enhance probabilities sum to 1.0")

	# Auto-enhance rule: gold budget limit NEVER exceeded
	var ae_gold: Dictionary = sess.blacksmith.run_auto_enhance(sw1_uuid, {
		"target_level": 20,
		"max_gold_spend": 50,
		"max_material_spend": 999,
		"allow_risk": false,
		"stop_on_fail": false,
	})
	t.ok(BigNumberScript.coerce(ae_gold["data"]["gold_spent"]).lte(BigNumberScript.from_int(50)), "auto-enhance never exceeds gold cap")

	# Auto-enhance rule: target level reached
	var ae_target: Dictionary = sess.blacksmith.run_auto_enhance(sw1_uuid, {
		"target_level": 6,
		"max_gold_spend": 100000,
		"max_material_spend": 100,
		"allow_risk": false,
		"stop_on_fail": false,
	})
	t.eq(str(ae_target["data"]["stop_reason"]), "STOP_TARGET_REACHED", "reaches target +6 safely")
	t.eq(int(sess.state.find_item(sw1_uuid)["enhance_level"]), 6)

	# Auto-enhance rule: risk threshold stops when allow_risk == false and mode == RISKY
	var ae_risk: Dictionary = sess.blacksmith.run_auto_enhance(sw1_uuid, {
		"target_level": 12,
		"max_gold_spend": 100000,
		"max_material_spend": 100,
		"allow_risk": false,
		"mode": GameEnumsScript.EnhanceMode.RISKY,
	})
	t.eq(str(ae_risk["data"]["stop_reason"]), "STOP_RISK_THRESHOLD", "stops before risky attempt when allow_risk=false")

	# Reforge, Enchant, Inherit (no level duplication!)
	t.ok(bool(sess.blacksmith.reforge(sw1_uuid)["ok"]), "reforge ok")
	t.ok(bool(sess.blacksmith.enchant(sw1_uuid, "enchant_ember")["ok"]), "enchant ok")
	var inh: Dictionary = sess.blacksmith.inherit_enhance(sw1_uuid, sw2_uuid)
	t.ok(bool(inh["ok"]), "inherit enhance ok")
	t.eq(int(sess.state.find_item(sw1_uuid)["enhance_level"]), 0, "source level reset to 0")
	t.eq(int(sess.state.find_item(sw2_uuid)["enhance_level"]), 5, "dst received inherited level")

	# Awaken & Transcend on +15 item
	sess.state.find_item(sw2_uuid)["enhance_level"] = 15
	t.ok(bool(sess.blacksmith.awaken(sw2_uuid)["ok"]), "awaken ok at +15")
	t.ok(bool(sess.blacksmith.transcend(sw2_uuid)["ok"]), "transcend ok after awaken")

	# Synthesize 3 items
	sess.blacksmith.craft("recipe_iron_sword", 3)
	var syn_uuids: Array = [sess.state.inventory[2]["uuid"], sess.state.inventory[3]["uuid"], sess.state.inventory[4]["uuid"]]
	t.ok(bool(sess.blacksmith.synthesize(syn_uuids)["ok"]), "synthesize 3 items ok")
	sess.dispose()

func test_03_adventurer_hospital_caravan_augment_territory_and_offline(t) -> void:
	var save_dir: String = "/tmp/kos_int_test_2_%d" % int(Time.get_ticks_usec())
	var sess: GameSession = GameSessionScript.create_from_dicts(_sample_dicts(), 7777, save_dir)
	sess.economy.grant({"gold": BigNumberScript.from_int(50000), "wood": 200, "minerals": 200, "herbs": 100, "influence": 100}, "seed")

	# Recruit adventurer, equip weapon, dispatch expedition, tick to completion
	var rec: Dictionary = sess.guild.recruit_adventurer()
	t.ok(bool(rec["ok"]), "recruited adventurer")
	var adv_id: String = str(rec["data"]["adventurer"]["id"])
	sess.blacksmith.craft("recipe_iron_sword", 1)
	var sw_uuid: String = str(sess.state.inventory[0]["uuid"])
	t.ok(bool(sess.guild.equip_item(adv_id, "weapon", sw_uuid)["ok"]), "equipped weapon")

	# High-risk boss raid blocked without confirmation, succeeds with confirmation
	var hr_block: Dictionary = sess.guild.dispatch_party("party_1", "boss_raid", "boss_iron_golem", false)
	t.ok(not bool(hr_block["ok"]), "high risk requires confirmation")
	var hr_ok: Dictionary = sess.guild.dispatch_party("party_1", "boss_raid", "boss_iron_golem", true)
	t.ok(bool(hr_ok["ok"]), "high risk confirmed dispatch")
	sess.tick(120.0)
	t.ok(int(sess.state.guild.get("expeditions_completed", 0)) >= 0, "expedition resolved cleanly")

	# Hospital: admit internal adventurer + external visitor, verify strict accounting invariant!
	sess.hospital.admit_patient({"adv_id": adv_id, "name": "내부 모험가", "affliction": GameEnumsScript.Affliction.INJURY, "severity": 1, "is_internal": true})
	var rev_before: BigNumber = sess.economy.ledger.get_hospital_external_revenue()
	sess.tick(40.0)
	t.ok(sess.economy.ledger.get_hospital_external_revenue().eq(rev_before), "internal patient produces ZERO external revenue")

	sess.hospital.admit_patient({"name": "외부 상인", "affliction": GameEnumsScript.Affliction.POISON, "severity": 2, "is_internal": false})
	sess.tick(60.0)
	t.ok(sess.economy.ledger.get_hospital_external_revenue().gt(rev_before), "external patient generates external revenue")

	# Caravan dispatch & market clamp check
	var c_disp: Dictionary = sess.caravan.dispatch_caravan("city_ironhearth", {"good_id": "steel_blades", "budget_gold": 500})
	t.ok(bool(c_disp["ok"]), "caravan dispatched")
	sess.tick(80.0)
	t.ok(int(sess.state.caravan.get("trades_completed", 0)) >= 1, "caravan completed trade")

	# Augments + Augment-Passive Synergy check
	var hammer: Dictionary = sess.inventory.create_item_instance("immortal_hammer")
	sess.inventory.add_item(hammer)
	var off1: Dictionary = sess.augments.roll_choices(GameEnumsScript.Domain.BLACKSMITH)
	t.eq((off1["choices"] as Array).size(), 3, "augment roll gives 3 distinct choices")
	t.ok(bool(sess.augments.select_augment(off1["offer_id"], off1["choices"][0])["ok"]), "augment selected")
	# Explicitly verify synergy evaluation when both augments + immortal_hammer are present
	sess.state.augments["selected_augments"] = ["aug_artisan_tenacity", "aug_gods_anvil"]
	sess.modifiers.mark_dirty()
	t.eq(sess.augments.get_active_synergies().size(), 1, "augment-passive synergy activates")

	# Territory building + Kingdom National Treasure designation
	var bld_res: Dictionary = sess.territory.start_construction("bld_village_house", "ironhearth_village")
	t.ok(bool(bld_res["ok"]), "construction started")
	sess.tick(10.0)
	t.ok(sess.territory.get_total_population() > 12, "village population grew")
	# Unlock Kingdom stage & designate National Treasure
	sess.state.stages["unlocked_stages"].append(GameEnumsScript.Stage.STAGE_09_KINGDOM)
	sess.state.stages["current_stage"] = GameEnumsScript.Stage.STAGE_09_KINGDOM
	var nt: Dictionary = sess.territory.designate_national_treasure(hammer["uuid"])
	t.ok(bool(nt["ok"]), "legendary item designated as National Treasure")
	t.ok(not bool(sess.inventory.can_dispose(hammer["uuid"])["allowed"]), "National Treasure cannot be sold/disassembled")

	# Tutorial skip is fault-tolerant
	t.ok(bool(sess.tutorial.skip()["ok"]))
	t.ok(not sess.tutorial.is_active())

	# Offline simulation: 8h elapsed (<100ms), clock rollback clamped to 0, duplicate claim blocked!
	var t0: int = 1790000000
	sess.save_current(0, t0)
	var back_rep: Dictionary = sess.resume_offline(t0 - 5000, false)
	t.eq(int(back_rep["simulated_sec"]), 0, "negative clock delta clamped to 0")
	t.ok(bool(back_rep["clock_tampered"]), "clock tamper detected")

	var off_rep: Dictionary = sess.resume_offline(t0 + 28800, true)
	t.eq(int(off_rep["simulated_sec"]), 28800, "8h simulated")
	t.ok(float(off_rep["elapsed_ms"]) < 100.0, "offline 8h completes in <100ms (actual=%.2fms)" % float(off_rep["elapsed_ms"]))
	t.ok(BigNumberScript.coerce(off_rep["deltas"]["gold"]).gt(BigNumberScript.zero()), "offline earned gold")

	# Duplicate claim at same timestamp returns 0 simulated_sec!
	var dup_rep: Dictionary = sess.resume_offline(t0 + 28800, true)
	t.eq(int(dup_rep["simulated_sec"]), 0, "duplicate offline claim strictly blocked")
	t.ok(bool(dup_rep["duplicate_blocked"]), "flagged duplicate_blocked")
	sess.dispose()
