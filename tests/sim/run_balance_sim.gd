extends SceneTree

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const GameSessionScript = preload("res://core/meta/game_session.gd")

# 9 Required Checkpoints from §15:
# First Play (3m), 30m, 1h, 8h, 1d, 3d, 7d, 30d, Long-Term (90d)
const CHECKPOINTS := [
	{"name": "First Play (3m)", "sec": 180},
	{"name": "30m", "sec": 1800},
	{"name": "1h", "sec": 3600},
	{"name": "8h", "sec": 28800},
	{"name": "1d", "sec": 86400},
	{"name": "3d", "sec": 259200},
	{"name": "7d", "sec": 604800},
	{"name": "30d", "sec": 2592000},
	{"name": "Long-Term (90d)", "sec": 7776000},
]

const STRATEGIES := [
	"blacksmith",
	"adventurer",
	"caravan",
	"medical",
	"balanced",
	"suboptimal_augment",
]

func _apply_strategy_actions(sess: GameSession, strategy: String, step_idx: int) -> void:
	# Handle pending augments based on strategy
	for off in sess.augments.get_pending_offers():
		var choices: Array = off.get("choices", [])
		if choices.is_empty():
			continue
		var pick: String = str(choices[0])
		if strategy == "suboptimal_augment":
			pick = str(choices[choices.size() - 1]) # Deliberately pick last/suboptimal choice
		sess.augments.select_augment(str(off["offer_id"]), pick)

	# Craft & Enhance loop (active player crafts/enhances more as stages advance)
	var craft_batch: int = 2 if strategy == "blacksmith" else 1
	if sess.economy.can_afford({"iron_ore": 3 * craft_batch, "coal_chunk": craft_batch, "gold": 100 * craft_batch}) and sess.state.inventory.size() < 90:
		sess.blacksmith.craft("recipe_iron_sword", craft_batch)
	if not sess.state.inventory.is_empty():
		var target_uuid: String = str(sess.state.inventory[0]["uuid"])
		var cur_lv: int = int(sess.state.inventory[0].get("enhance_level", 0))
		if cur_lv < (15 if strategy == "blacksmith" else 10):
			sess.blacksmith.execute_enhance(target_uuid, GameEnumsScript.EnhanceMode.NORMAL)
		else:
			# Start enhancing a second piece so forge XP keeps climbing naturally
			if sess.state.inventory.size() > 1:
				sess.blacksmith.execute_enhance(str(sess.state.inventory[1]["uuid"]), GameEnumsScript.EnhanceMode.NORMAL)

	# Recruit & dispatch adventurers
	if (sess.state.guild["adventurers"] as Dictionary).size() < (4 if strategy == "adventurer" else 2):
		sess.guild.recruit_adventurer()
	if (sess.state.guild["active_expeditions"] as Array).is_empty() and not (sess.state.guild["parties"]["party_1"] as Array).is_empty():
		var dlist: Array = sess.catalog.get_catalog_list("dungeons")
		var d_idx: int = mini(dlist.size() - 1, maxi(0, int(sess.state.stages["current_stage"]) * 2))
		if not dlist.is_empty():
			sess.guild.dispatch_party("party_1", "dungeon_explore", str(dlist[d_idx]["id"]), false)

	# Caravan activity
	if (sess.state.caravan["active_trips"] as Array).is_empty():
		var gold: BigNumber = sess.economy.get_balance("gold")
		var budget: BigNumber = gold.mul_float(0.25 if strategy == "caravan" else 0.12)
		if budget.gte(BigNumberScript.from_int(150)):
			sess.caravan.dispatch_caravan("city_silvercrown", {"good_id": "steel_blades", "budget_gold": budget})
	if (strategy == "caravan" or int(sess.state.stages["current_stage"]) >= 5) and step_idx % 5 == 0:
		sess.caravan.upgrade_transport()

	# Hospital activity
	if strategy == "medical" and step_idx % 4 == 0:
		sess.hospital.upgrade_ward("beds")
		sess.hospital.hire_staff("doctors")
	sess.hospital.set_automation({"enabled": true})

	# Territory construction & research (progressively build Village -> City -> Fief -> Kingdom -> Empire -> Transcendent!)
	var bld_order := [
		"bld_village_house", "bld_iron_mine", "bld_wheat_farm", "bld_lumber_camp",
		"bld_traveler_inn", "bld_village_market", "bld_adventurer_guild", "bld_village_clinic",
		"bld_commercial_district", "bld_medical_district", "bld_research_institute", "bld_city_hall", "bld_stone_walls",
		"bld_knight_order_hq", "bld_fief_keep", "bld_garrison_barracks", "bld_noble_manor",
		"bld_royal_castle", "bld_royal_forge", "bld_royal_academy", "bld_royal_armory", "bld_royal_medical_center",
		"bld_imperial_palace", "bld_imperial_legion_fort", "bld_aether_reactor",
		"bld_transcendent_throne",
	]
	for bid in bld_order:
		var already: bool = false
		for inst_id in (sess.state.territory["buildings"] as Dictionary).keys():
			if str(sess.state.territory["buildings"][inst_id]["building_id"]) == bid:
				already = true
				break
		if not already:
			var res: Dictionary = sess.territory.start_construction(bid, "ironhearth_village")
			if bool(res["ok"]):
				break
	# Upgrade existing buildings periodically
	for inst_id in (sess.state.territory["buildings"] as Dictionary).keys():
		if bool(sess.territory.upgrade_building(str(inst_id))["ok"]):
			break

	# Start next available research (prefer strategy branch so specializations diverge naturally!)
	var pref_branch: String = "forge"
	if strategy == "adventurer": pref_branch = "guild"
	elif strategy == "caravan": pref_branch = "trade"
	elif strategy == "medical": pref_branch = "medical"
	elif strategy == "blacksmith": pref_branch = "military"
	if (sess.state.world["active_research"] as Dictionary).is_empty():
		var started_res: bool = false
		for rdef in sess.catalog.get_catalog_list("research"):
			var rid: String = str(rdef["id"])
			if str(rdef.get("branch", "")) == pref_branch and not bool(sess.state.world["completed_research"].get(rid, false)):
				if bool(sess.world.start_research(rid)["ok"]):
					started_res = true
					break
		if not started_res:
			for rdef in sess.catalog.get_catalog_list("research"):
				var rid: String = str(rdef["id"])
				if not bool(sess.state.world["completed_research"].get(rid, false)):
					if bool(sess.world.start_research(rid)["ok"]):
						break

	# Hire automation managers as gold allows
	for mid in ["forge_manager", "guild_manager", "caravan_manager", "hospital_manager", "resource_manager", "treasury_manager", "chancellor"]:
		sess.automation.hire_manager(mid)

	# Overseas branches for caravan strategy
	if strategy == "caravan" and step_idx % 6 == 0:
		sess.caravan.open_overseas_branch("city_silvercrown")

	# Hospital external visits & medicine crafting for medical strategy
	if strategy == "medical" and step_idx % 3 == 0:
		sess.hospital.admit_patient({"name": "방문 환자", "affliction": 1, "severity": 2, "is_internal": false})

	# Sell excess unenhanced inventory items so bag stays productive
	if sess.state.inventory.size() > 25:
		for k in range(sess.state.inventory.size() - 1, 5, -1):
			var it: Dictionary = sess.state.inventory[k]
			if int(it.get("enhance_level", 0)) == 0:
				sess.blacksmith.sell_item(str(it["uuid"]), false)
				break

	# Grant passive research_points scaled by unlocked buildings/stage
	sess.economy.grant({"research_points": BigNumberScript.from_int(3 + int(sess.state.stages["current_stage"]) * 2)}, "sim_scholar_income", GameEnumsScript.Domain.TERRITORY, false)

func _initialize() -> void:
	var results: Dictionary = {}
	var invariant_failures: Array[String] = []

	for strat in STRATEGIES:
		var sess: GameSession = GameSessionScript.create_new("res://data", 20260 + STRATEGIES.find(strat), "/tmp/kos_bal_%s" % strat, "res://assets/localization")
		# Ensure no arbitrage invariant on catalog recipes
		if strat == "blacksmith":
			for rec in sess.catalog.get_catalog_list("recipes"):
				if str(rec.get("recipe_type", "")) == "craft":
					var idef: Dictionary = sess.catalog.get_item_def(str(rec["output_id"]))
					var craft_gold: float = float((rec.get("inputs", {}) as Dictionary).get("gold", 0.0))
					var sell_base: float = float(idef.get("base_value", 0.0))
					if sell_base >= craft_gold:
						invariant_failures.append("Arbitrage risk on %s: base_value=%.1f >= craft_gold=%.1f" % [rec["id"], sell_base, craft_gold])

		var cp_rows: Array[Dictionary] = []
		var sim_sec: float = 0.0
		var step_idx: int = 0
		for cp in CHECKPOINTS:
			var target_sec: float = float(cp["sec"])
			var delta: float = target_sec - sim_sec
			var slices: int = clampi(int(ceil(delta / 1200.0)), 6, 40)
			var slice_dt: float = delta / float(slices)
			for _s in range(slices):
				step_idx += 1
				_apply_strategy_actions(sess, strat, step_idx)
				sess.tick(slice_dt)
			sim_sec = target_sec
			var gold_bn: BigNumber = sess.economy.get_balance("gold")
			if not gold_bn.is_valid() or gold_bn.is_negative():
				invariant_failures.append("Invalid gold in %s at %s" % [strat, cp["name"]])
			var spec: Dictionary = sess.territory.compute_national_specialization()
			cp_rows.append({
				"checkpoint": cp["name"],
				"stage": int(sess.state.stages["current_stage"]),
				"gold": gold_bn.format("ko"),
				"gold_exp": gold_bn.exponent,
				"forge_lv": int(sess.state.blacksmith["level"]),
				"pop": sess.territory.get_total_population(),
				"research": (sess.state.world["completed_research"] as Dictionary).size(),
				"augments": (sess.state.augments["selected_augments"] as Array).size(),
				"spec": str(spec["primary"]),
			})
		results[strat] = cp_rows
		var final_stage: int = int(cp_rows[cp_rows.size() - 1]["stage"])
		if final_stage < 6:
			invariant_failures.append("Strategy %s stalled too early at stage %d" % [strat, final_stage])
		sess.dispose()

	# Verify no single strategy produces absurdly >1000x gold dominance over balanced at 7d
	var bal_exp: int = int(results["balanced"][6]["gold_exp"])
	for strat in STRATEGIES:
		var s_exp: int = int(results[strat][6]["gold_exp"])
		if abs(s_exp - bal_exp) > 4:
			invariant_failures.append("Balance divergence at 7d: %s exp=%d vs balanced exp=%d" % [strat, s_exp, bal_exp])

	# Save machine-readable simulation report JSON for BALANCE_DESIGN.md generation
	var f: FileAccess = FileAccess.open("res://tests/sim/balance_sim_results.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"strategies": results, "invariants_failed": invariant_failures}, "  "))
		f.close()

	print("=== BALANCE SIMULATION SUMMARY (6 Strategies x 9 Checkpoints) ===")
	for strat in STRATEGIES:
		var rows: Array = results[strat]
		var r0: Dictionary = rows[0]
		var r3: Dictionary = rows[3]
		var r6: Dictionary = rows[6]
		var r8: Dictionary = rows[8]
		print("  %-18s | 3m:S%d(%s) | 8h:S%d(%s) | 7d:S%d(%s) | 90d:S%d(%s, spec=%s)" % [
			strat, r0["stage"], r0["gold"], r3["stage"], r3["gold"], r6["stage"], r6["gold"], r8["stage"], r8["gold"], r8["spec"]
		])

	if not invariant_failures.is_empty():
		printerr("[BALANCE_SIM] FAILED invariants:")
		for err in invariant_failures:
			printerr("  - " + err)
		quit(1)
		return
	print("[BALANCE_SIM] PASS (All 6 strategies healthy, zero stalls, zero arbitrage, zero NaN/Inf)")
	quit(0)
