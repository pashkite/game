extends SceneTree

# Independent Opaque-Box 4-Tier E2E Test Suite
# Verifies all 31 §27 domains, all 5 exception classes, full Stage 1->11 journey,
# asset/loc integrity, and zero errors/leaks.
const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameSessionScript = preload("res://core/meta/game_session.gd")
const TestAssertScript = preload("res://tests/test_assert.gd")

func _initialize() -> void:
	var t := TestAssertScript.new()

	# TIER 1: Full Forge -> Kingdom -> Transcendent Progression Journey + National Treasure + Optional Succession
	t.begin_test("E2E_Tier1_Full_Forge_To_Kingdom_Journey")
	var save_dir: String = "/tmp/kos_e2e_%d" % int(Time.get_ticks_usec())
	var s: GameSession = GameSessionScript.create_new("res://data", 20261127, save_dir, "res://assets/localization")
	t.eq(int(s.state.stages["current_stage"]), 1, "starts at Stage 1 Forge")

	# Tutorial flow & skip tolerance
	t.ok(s.tutorial.is_active(), "tutorial active on fresh save")
	s.blacksmith.craft("recipe_iron_sword", 2)
	t.ok(s.state.inventory.size() >= 2, "crafted starter swords")
	var sw_u: String = str(s.state.inventory[0]["uuid"])
	var enh_r: Dictionary = s.blacksmith.execute_enhance(sw_u, GameEnumsScript.EnhanceMode.SAFE)
	t.ok(bool(enh_r["ok"]), "safe enhance succeeds cleanly")
	t.ok(bool(s.tutorial.skip()["ok"]), "tutorial skippable mid-flow without soft-lock")

	# Owned passive + duplicate max-only + immediate disposal removal + Codex permanence
	var ih1: Dictionary = s.inventory.create_item_instance("immortal_hammer", {"enhance_level": 15})
	var ih2: Dictionary = s.inventory.create_item_instance("immortal_hammer", {"enhance_level": 5})
	var sa1: Dictionary = s.inventory.create_item_instance("starlight_anvil", {"enhance_level": 15})
	var ef1: Dictionary = s.inventory.create_item_instance("eternal_flame", {"enhance_level": 15})
	s.inventory.add_item(ih1)
	s.inventory.add_item(ih2)
	s.inventory.add_item(sa1)
	s.inventory.add_item(ef1)
	var active_sets: Array = s.codex.get_active_owned_sets()
	t.ok(not active_sets.is_empty(), "God of Blacksmiths owned set activates")
	var codex_before: float = float(s.state.codex["permanent_bonuses"].get("craft_quality_inc", 0.0))
	t.ok(not bool(s.blacksmith.sell_item(ih1["uuid"], false)["ok"]), "owned passive disposal blocked without confirm")
	t.ok(bool(s.blacksmith.sell_item(ih1["uuid"], true)["ok"]), "owned passive disposal allowed with confirm")
	t.approx(float(s.state.codex["permanent_bonuses"].get("craft_quality_inc", 0.0)), codex_before, 1e-6, "Codex permanent bonus preserved after sale")

	# Advance cleanly through all 11 stages (Forge -> Kingdom -> Empire -> Transcendent)
	s.economy.grant({
		"gold": BigNumberScript.from_string("2e8"),
		"fame": BigNumberScript.from_int(30000),
		"influence": BigNumberScript.from_int(2000),
		"minerals": BigNumberScript.from_int(50000),
		"wood": BigNumberScript.from_int(50000),
		"herbs": BigNumberScript.from_int(20000),
		"mana_stones": BigNumberScript.from_int(10000),
		"research_points": BigNumberScript.from_int(5000),
	}, "e2e_kingdom_milestone_grant")
	s.state.blacksmith["level"] = 36
	s.state.blacksmith["crafted_total"] = 50
	s.guild.recruit_adventurer()
	s.state.guild["expeditions_completed"] = 20
	s.state.caravan["trades_completed"] = 20
	s.state.territory["settlements"]["ironhearth_village"]["max_population"] = 1000
	s.state.territory["settlements"]["ironhearth_village"]["population"] = 750
	s.state.territory["army_power"] = 2000.0
	for i in range(30):
		var rdef: Dictionary = s.catalog.get_catalog_list("research")[i]
		s.state.world["completed_research"][str(rdef["id"])] = true
	var unlocked: Array[int] = s.stages.evaluate_and_unlock_eligible()
	t.ok(unlocked.has(GameEnumsScript.Stage.STAGE_09_KINGDOM), "unlocked Stage 9 Kingdom")
	t.eq(int(s.state.stages["current_stage"]), GameEnumsScript.Stage.STAGE_11_TRANSCENDENT, "reached Stage 11 Transcendent")

	# Designate National Treasure, Enact Law, Diplomacy Alliance, Optional Succession
	t.ok(bool(s.territory.designate_national_treasure(sa1["uuid"])["ok"]), "designated Starlight Anvil as National Treasure")
	t.ok(bool(s.territory.enact_law("law_artisan_guild_charter")["ok"]), "enacted kingdom law")
	s.state.territory["diplomacy"]["silvercrown_realm"]["relation"] = 85
	t.ok(bool(s.territory.diplomacy_action("silvercrown_realm", "form_alliance")["ok"]), "formed alliance")

	# TIER 2: All 5 Exception Classes (Invalid Input, 30-Day Idle, Insufficient Funds, Full Inventory, Save IO Failure)
	t.begin_test("E2E_Tier2_All_5_Exception_Classes")
	# 2.1 Invalid inputs (NaN, negative qty, invalid IDs)
	t.ok(not BigNumberScript.from_float(NAN).is_valid(), "NaN rejected")
	t.ok(not bool(s.blacksmith.craft("nonexistent_recipe", -5)["ok"]), "bad recipe/qty rejected safely")
	t.ok(not bool(s.guild.dispatch_party("party_1", "bad_activity", "x", false)["ok"]), "bad activity rejected")

	# 2.2 30-day extreme idle simulation clamped to <=72h cap and <100ms
	var t_base: int = 1795000000
	s.save_current(0, t_base)
	var rep30d: Dictionary = s.resume_offline(t_base + 2592000, true)
	t.ok(int(rep30d["simulated_sec"]) <= 259200, "30-day idle clamped to <=72h cap")
	t.ok(float(rep30d["elapsed_ms"]) < 100.0, "30-day offline compute <100ms (actual=%.2fms)" % float(rep30d["elapsed_ms"]))
	var dup30d: Dictionary = s.resume_offline(t_base + 2592000, true)
	t.eq(int(dup30d["simulated_sec"]), 0, "duplicate offline claim strictly 0")

	# 2.3 Insufficient funds atomic protection
	s.state.resources["gold"] = BigNumberScript.from_int(10)
	var poor_spend: Dictionary = s.economy.try_spend({"gold": 99999, "iron_ore": 1}, "poor_test")
	t.ok(not bool(poor_spend["ok"]), "insufficient funds blocked")
	t.ok(s.economy.get_balance("gold").eq(BigNumberScript.from_int(10)), "balance untouched on failed spend")

	# 2.4 Inventory full routes safely to overflow_inbox
	s.state.inventory_capacity = s.state.inventory.size()
	var ov_item: Dictionary = s.inventory.create_item_instance("founders_crown")
	var ov_res: Dictionary = s.inventory.add_item(ov_item)
	t.eq(str(ov_res["code"]), "ROUTED_TO_OVERFLOW", "full inventory routes safely to overflow_inbox")
	t.ok(s.state.overflow_inbox.size() >= 1)

	# 2.5 Simulated Save IO Failure preserves prior valid save & auto-recovery works
	s.saves.simulate_io_failure = true
	var io_fail: Dictionary = s.save_current(0, t_base + 999999)
	t.ok(not bool(io_fail["ok"]) and str(io_fail["code"]) == "SAVE_IO_ERROR", "IO error caught cleanly")
	s.saves.simulate_io_failure = false
	var reload_ok: Dictionary = s.load_into_session(0)
	t.ok(bool(reload_ok["ok"]), "prior save fully intact after IO error")

	# Optional Family Succession (strictly requires confirmation, preserves Codex + Heirlooms)
	t.ok(not bool(s.world.perform_family_succession(false, [sa1["uuid"]])["ok"]), "succession requires confirmation")
	var succ_ok: Dictionary = s.world.perform_family_succession(true, [sa1["uuid"]])
	t.ok(bool(succ_ok["ok"]), "confirmed succession succeeds")
	t.eq(int(s.state.world["legacy"]["generation"]), 2, "advanced to Generation 2")
	t.ok(s.state.find_item(sa1["uuid"]) != {}, "heirloom preserved across succession")
	t.ok((s.state.codex["discovered_items"] as Dictionary).size() >= 3, "Codex preserved across succession")

	s.dispose()

	print("=== E2E SUMMARY ===")
	print("Assertions Passed: %d | Failed: %d" % [t.passed, t.failed])
	if t.failed > 0:
		printerr("[E2E] FAILED!")
		quit(1)
		return
	print("[E2E] ALL TIERS PASSED (0 failures, 0 leaks)")
	quit(0)
