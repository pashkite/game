extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const InventoryEngineScript = preload("res://core/inventory/inventory_engine.gd")
const CodexAndSetEngineScript = preload("res://core/inventory/codex_set_engine.gd")
const SaveManagerScript = preload("res://core/persistence/save_manager.gd")
const SaveSerializerScript = preload("res://core/persistence/save_serializer.gd")

func _build_test_catalog() -> CatalogRepository:
	var cat := CatalogRepositoryScript.new()
	cat.load_from_dicts({
		"items": [
			{
				"id": "iron_sword",
				"subtype": "sword",
				"rarity": "common",
				"rarity_rank": 1,
				"base_value": 50,
				"disassemble_material": "iron_ore",
				"disassemble_qty": 1,
			},
			{
				"id": "immortal_hammer",
				"subtype": "hammer",
				"rarity": "legendary",
				"rarity_rank": 5,
				"unique": true,
				"set_id": "set_god_blacksmith",
				"base_value": 5000,
				"owned_passive": {
					"stat": "enhance_destroy_rel_red",
					"base_value": 0.15,
					"per_enhance": 0.02,
				},
			},
			{
				"id": "starlight_anvil",
				"subtype": "anvil",
				"rarity": "legendary",
				"rarity_rank": 5,
				"unique": true,
				"set_id": "set_god_blacksmith",
				"base_value": 5000,
				"owned_passive": {
					"stat": "enhance_success_pp",
					"base_value": 0.04,
					"per_enhance": 0.005,
				},
			},
		],
		"sets": [
			{
				"id": "set_god_blacksmith",
				"set_type": "owned",
				"item_ids": ["immortal_hammer", "starlight_anvil"],
				"bonuses": [
					{"pieces": 2, "stat": "enhance_gold_cost_rel_red", "value": 0.15},
				],
			},
		],
	})
	return cat

func test_01_economy_atomic_and_hospital_internal_accounting(t) -> void:
	var state := GameStateScript.new()
	var eco := EconomyEngineScript.new(state)
	var before_gold: BigNumber = eco.get_balance("gold")
	var before_ore: int = eco.get_material_count("iron_ore")

	# Attempt spend where gold succeeds but material fails -> MUST NOT deduct gold!
	var res: Dictionary = eco.try_spend({"gold": 100, "iron_ore": 99999}, "atomic_test", GameEnumsScript.Domain.BLACKSMITH)
	t.ok(not bool(res["ok"]), "insufficient materials rejects transaction")
	t.ok(eco.get_balance("gold").eq(before_gold), "gold unchanged on failed atomic spend")
	t.eq(eco.get_material_count("iron_ore"), before_ore, "ore unchanged")

	# Internal hospital expense MUST NOT count as external revenue!
	var spend_int: Dictionary = eco.try_spend({"gold": 50}, "internal_treatment", GameEnumsScript.Domain.HOSPITAL, true)
	t.ok(bool(spend_int["ok"]))
	eco.grant({"gold": 50}, "internal_transfer", GameEnumsScript.Domain.HOSPITAL, true)
	t.ok(eco.ledger.get_hospital_external_revenue().is_zero(), "internal hospital activity produces 0 external revenue")
	t.ok(eco.ledger.get_hospital_internal_expense().eq(BigNumberScript.from_int(50)), "internal expense tracked separately")

	# External hospital patient DOES count as external revenue
	eco.grant({"gold": 120}, "external_patient_fee", GameEnumsScript.Domain.HOSPITAL, false)
	t.ok(eco.ledger.get_hospital_external_revenue().eq(BigNumberScript.from_int(120)), "external hospital revenue counted")

func test_02_inventory_overflow_auto_disposal_and_passive_guard(t) -> void:
	var cat := _build_test_catalog()
	var state := GameStateScript.new()
	state.inventory_capacity = 2
	var bus := DomainEventBusScript.new()
	var agg := ModifierAggregatorScript.new(state, cat)
	var eco := EconomyEngineScript.new(state)
	var inv := InventoryEngineScript.new(state, cat, agg, eco, bus)
	var codex := CodexAndSetEngineScript.new(state, cat, agg, eco, bus)

	# Enable auto-sell for common items
	inv.set_auto_disposal_rules({"enabled": true, "max_rarity": GameEnumsScript.Rarity.COMMON, "mode": "sell"})
	var common_sword: Dictionary = inv.create_item_instance("iron_sword")
	var add_c: Dictionary = inv.add_item(common_sword)
	t.eq(str(add_c["code"]), "AUTO_SOLD", "common sword auto-sold")
	t.eq(state.inventory.size(), 0, "auto-sold item did not consume slot")

	# Add owned-passive items -> NEVER auto-sold, triggers Codex + Owned Set!
	var hammer: Dictionary = inv.create_item_instance("immortal_hammer")
	var anvil: Dictionary = inv.create_item_instance("starlight_anvil")
	t.eq(str(inv.add_item(hammer)["code"]), "ADDED")
	t.eq(str(inv.add_item(anvil)["code"]), "ADDED")
	t.approx(agg.get_value(GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED), 0.15, 1e-5, "owned passive active")
	t.approx(agg.get_value(GameEnumsScript.StatId.ENHANCE_GOLD_COST_REL_RED), 0.15, 1e-5, "owned 2-piece set active")

	# Capacity full (2/2): third item goes to overflow_inbox instead of silent drop!
	inv.set_auto_disposal_rules({"enabled": false})
	var extra_sword: Dictionary = inv.create_item_instance("iron_sword")
	var ov_res: Dictionary = inv.add_item(extra_sword)
	t.eq(str(ov_res["code"]), "ROUTED_TO_OVERFLOW", "overflow routed safely")
	t.eq(state.overflow_inbox.size(), 1)

	# Disposing owned-passive item without confirmation MUST be blocked with warning
	var check: Dictionary = inv.can_dispose(hammer["uuid"])
	t.ok(bool(check["requires_warning"]), "warning required for owned passive")
	t.ok(not (check["lost_sets"] as Array).is_empty(), "warns about losing owned set")
	var fail_sell: Dictionary = inv.sell_item(hammer["uuid"], false)
	t.ok(not bool(fail_sell["ok"]), "disposal blocked without force_confirm_passive")

	# Record permanent Codex bonus before selling
	var codex_bonus_before: float = float(state.codex["permanent_bonuses"].get("craft_quality_inc", 0.0))
	t.ok(codex_bonus_before > 0.0, "codex permanent bonus granted on discovery")

	# Confirm disposal -> owned passive & owned set vanish IMMEDIATELY, while Codex permanent bonus REMAINS!
	var ok_sell: Dictionary = inv.sell_item(hammer["uuid"], true)
	t.ok(bool(ok_sell["ok"]), "confirmed disposal succeeds")
	t.approx(agg.get_value(GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED), 0.0, 1e-5, "owned passive removed immediately")
	t.approx(agg.get_value(GameEnumsScript.StatId.ENHANCE_GOLD_COST_REL_RED), 0.0, 1e-5, "owned set bonus removed immediately")
	var codex_bonus_after: float = float(state.codex["permanent_bonuses"].get("craft_quality_inc", 0.0))
	t.approx(codex_bonus_after, codex_bonus_before, 1e-6, "permanent Codex bonus strictly preserved after sale")
	t.eq(codex.get_collection_summary()["discovered"], 2, "codex discovery count preserved")

func test_03_save_backup_recovery_migration_export_import_reset(t) -> void:
	var test_dir: String = "/tmp/kos_test_saves_%d" % int(Time.get_ticks_usec())
	var sm := SaveManagerScript.new(test_dir)
	var s1 := GameStateScript.new()
	s1.resources["gold"] = BigNumberScript.from_string("9.87e42")
	s1.inventory.append({"uuid": "item_000001", "def_id": "immortal_hammer", "enhance_level": 12})

	# Save twice so bak1 exists
	t.ok(bool(sm.save_slot(0, s1, 1700000100)["ok"]), "first save")
	s1.resources["gold"] = BigNumberScript.from_string("1.23e45")
	t.ok(bool(sm.save_slot(0, s1, 1700000200)["ok"]), "second save creates bak1")

	# Export & import into slot 1
	var exported: String = sm.export_slot(0)
	t.ok(not exported.is_empty(), "export non-empty")
	var imp_ok: Dictionary = sm.import_slot(1, exported)
	t.ok(bool(imp_ok["ok"]), "import valid payload succeeds")
	var loaded1: Dictionary = sm.load_slot(1)
	t.ok(bool(loaded1["ok"]))
	t.ok((loaded1["data"]["state"] as GameState).resources["gold"].eq(BigNumberScript.from_string("1.23e45")), "imported BigNumber intact")

	# Corrupt import must NOT overwrite slot 1!
	var imp_bad: Dictionary = sm.import_slot(1, "not_valid_base64_or_json!!!")
	t.ok(not bool(imp_bad["ok"]), "corrupt import rejected")
	var loaded1_after: Dictionary = sm.load_slot(1)
	t.ok((loaded1_after["data"]["state"] as GameState).resources["gold"].eq(BigNumberScript.from_string("1.23e45")), "slot 1 preserved after rejected import")

	# Corrupt primary slot_0.sav -> MUST auto-recover from bak1!
	var cf: FileAccess = FileAccess.open(test_dir.path_join("slot_0.sav"), FileAccess.WRITE)
	cf.store_string("{corrupted_json_bytes!!!")
	cf.close()
	var rec: Dictionary = sm.load_slot(0)
	t.ok(bool(rec["ok"]), "recovered from bak1")
	t.ok(bool(rec["data"]["recovered_from_backup"]), "flagged recovered_from_backup")
	t.ok((rec["data"]["state"] as GameState).resources["gold"].eq(BigNumberScript.from_string("9.87e42")), "bak1 state intact")

	# Migration v1 -> v2 test
	var v1_payload := {
		"save_version": 1,
		"last_saved_unix_sec": 1700000000,
		"resources": {"gold": 54321},
		"inventory": [{"uuid": "legacy_1", "def_id": "iron_sword", "enhance_level": 7}],
	}
	var v1_raw: String = SaveSerializerScript.pack_envelope(v1_payload, 1, 1700000000, "")
	var vf: FileAccess = FileAccess.open(test_dir.path_join("slot_2.sav"), FileAccess.WRITE)
	vf.store_string(v1_raw)
	vf.close()
	var mig_load: Dictionary = sm.load_slot(2)
	t.ok(bool(mig_load["ok"]), "v1 save loaded and migrated")
	var mig_state: GameState = mig_load["data"]["state"]
	t.eq(mig_state.save_version, SaveManagerScript.CURRENT_SAVE_VERSION, "migrated to current version")
	t.ok(mig_state.resources["gold"].eq(BigNumberScript.from_int(54321)), "v1 scalar gold migrated to BigNumber")
	t.eq(mig_state.inventory.size(), 1, "v1 inventory preserved")

	# Simulated I/O failure does not corrupt existing save
	sm.simulate_io_failure = true
	var io_err: Dictionary = sm.save_slot(1, s1)
	t.ok(not bool(io_err["ok"]) and str(io_err["code"]) == "SAVE_IO_ERROR", "IO failure handled cleanly")
	sm.simulate_io_failure = false

	# Reset without confirmation rejected; with confirmation succeeds
	t.ok(not bool(sm.reset_slot(1, false)["ok"]), "reset requires confirmation")
	t.ok(bool(sm.reset_slot(1, true)["ok"]), "confirmed reset succeeds")
	t.ok(not bool(sm.load_slot(1)["ok"]), "reset slot is now empty")
