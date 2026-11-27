extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const ModifierMathScript = preload("res://core/foundation/modifier_math.gd")
const LocScript = preload("res://core/foundation/loc.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")

func _scan_gd_files(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if dir.current_is_dir():
			if not name.begins_with("."):
				_scan_gd_files(dir_path.path_join(name), out)
		elif name.ends_with(".gd"):
			out.append(dir_path.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()

func test_01_core_pure_refcounted_invariant(t) -> void:
	var files: Array[String] = []
	_scan_gd_files("res://core", files)
	t.ok(files.size() >= 10, "expected core scripts to exist")
	var forbidden := ["extends Node", "extends Control", "extends Node2D", "get_tree(", "SceneTree", "Engine.get_main_loop"]
	for fp in files:
		var f: FileAccess = FileAccess.open(fp, FileAccess.READ)
		t.ok(f != null, "readable " + fp)
		var txt: String = f.get_as_text()
		f.close()
		t.ok(txt.contains("extends RefCounted"), "%s must extend RefCounted" % fp)
		for bad in forbidden:
			t.ok(not txt.contains(bad), "%s must not reference %s" % [fp, bad])

func test_02_bignumber_extreme_precision_and_guards(t) -> void:
	var a: BigNumber = BigNumberScript.from_string("5.5e600")
	var b: BigNumber = BigNumberScript.from_string("4.5e600")
	t.ok(a.is_valid() and b.is_valid(), "1e600 valid")
	var c: BigNumber = a.add(b)
	t.eq(c.exponent, 601, "5.5e600 + 4.5e600 == 1e601")
	t.approx(c.mantissa, 1.0, 1e-6, "mantissa == 1.0")

	var prod: BigNumber = a.mul(BigNumberScript.from_string("2e200"))
	t.eq(prod.exponent, 801, "1e801 multiplication without IEEE-754 overflow")
	t.approx(prod.mantissa, 1.1, 1e-6)

	var tiny_add: BigNumber = a.add(BigNumberScript.from_int(42))
	t.ok(tiny_add.eq(a), "large exponent diff guard avoids overflow/loss")

	var nan_bn: BigNumber = BigNumberScript.from_float(NAN)
	var inf_bn: BigNumber = BigNumberScript.from_float(INF)
	var str_bad: BigNumber = BigNumberScript.from_string("NaN")
	t.ok(not nan_bn.is_valid(), "NAN rejected")
	t.ok(not inf_bn.is_valid(), "INF rejected")
	t.ok(not str_bad.is_valid(), "string NaN rejected")

	var div_zero: BigNumber = a.div(BigNumberScript.zero())
	t.ok(div_zero.is_zero() and div_zero.is_valid(), "div by zero safe")

	# Formatting in KO and EN
	t.eq(BigNumberScript.from_int(15000).format("ko"), "1.5만", "ko 1.5만")
	t.eq(BigNumberScript.from_string("2.5e8").format("ko"), "2.5억", "ko 2.5억")
	t.eq(BigNumberScript.from_string("3.2e12").format("ko"), "3.2조", "ko 3.2조")
	t.eq(BigNumberScript.from_int(1500).format("en"), "1.5K", "en 1.5K")
	t.eq(BigNumberScript.from_string("2.5e9").format("en"), "2.5B", "en 2.5B")

func test_03_deterministic_rng_and_serialization(t) -> void:
	var r1 := DeterministicRNGScript.new(9991)
	var r2 := DeterministicRNGScript.new(9991)
	for _i in range(5):
		t.approx(r1.next_float(), r2.next_float(), 1e-9, "same seed yields same sequence")
	var snap: Dictionary = r1.to_dict()
	var v_next: int = r1.next_int_range(1, 100000)
	var r3 := DeterministicRNGScript.new(1)
	r3.from_dict(snap)
	t.eq(r3.next_int_range(1, 100000), v_next, "restored RNG state matches exactly")

func test_04_modifier_math_and_probability_normalization(t) -> void:
	# Relative reductions multiply: 20% and 50% -> 1 - (0.8 * 0.5) = 0.60
	var red: float = ModifierMathScript.combine_relative_reductions([0.20, 0.50])
	t.approx(red, 0.60, 1e-6, "multiplicative relative reduction")

	var norm: Dictionary = ModifierMathScript.normalize_enhance_probabilities(0.75, 0.20, 0.15)
	var sum_p: float = float(norm["success"]) + float(norm["maintain"]) + float(norm["downgrade"]) + float(norm["destroy"])
	t.approx(sum_p, 1.0, 1e-6, "4 outcomes always sum to 1.0")
	t.approx(float(norm["success"]), 0.75, 1e-6)
	t.approx(float(norm["maintain"]), 0.0, 1e-6)
	t.approx(float(norm["downgrade"]), 0.10, 1e-6, "downgrade trimmed before destroy")
	t.approx(float(norm["destroy"]), 0.15, 1e-6)

func test_05_modifier_aggregator_owned_passive_max_only_and_caps(t) -> void:
	var catalog := CatalogRepositoryScript.new()
	catalog.load_from_dicts({
		"items": [
			{
				"id": "immortal_hammer",
				"subtype": "hammer",
				"rarity": "legendary",
				"rarity_rank": 5,
				"owned_passive": {
					"stat": "enhance_destroy_rel_red",
					"base_value": 0.10,
					"per_enhance": 0.02,
					"milestones": [{"enhance_level": 15, "stat": "enhance_success_pp", "value": 0.03}],
				},
			},
			{
				"id": "starlight_anvil",
				"subtype": "anvil",
				"rarity": "legendary",
				"rarity_rank": 5,
				"owned_passive": {
					"stat": "enhance_destroy_rel_red",
					"base_value": 0.25,
					"per_enhance": 0.01,
				},
			},
		],
	})
	var state := GameStateScript.new()
	# Add TWO copies of immortal_hammer (+5 and +15): ONLY +15 should apply!
	state.inventory.append({"uuid": "u1", "def_id": "immortal_hammer", "enhance_level": 5})
	state.inventory.append({"uuid": "u2", "def_id": "immortal_hammer", "enhance_level": 15})
	# Plus a DIFFERENT item (starlight_anvil +0 -> 25%): different items multiply!
	state.inventory.append({"uuid": "u3", "def_id": "starlight_anvil", "enhance_level": 0})

	var agg := ModifierAggregatorScript.new(state, catalog)
	var dest: Dictionary = agg.get_effective_stat(GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED)
	# immortal_hammer +15 = 0.10 + 15*0.02 = 0.40; starlight_anvil +0 = 0.25
	# Combined multiplicative: 1 - (1 - 0.40)*(1 - 0.25) = 1 - 0.45 = 0.55
	t.approx(float(dest["capped_final"]), 0.55, 1e-5, "duplicate max-only + distinct multiplicative")
	t.eq((dest["sources_owned_passive"] as Array).size(), 2, "only 2 distinct owned passive items counted")

	# +15 milestone unlocked +0.03 enhance_success_pp
	var succ: Dictionary = agg.get_effective_stat(GameEnumsScript.StatId.ENHANCE_SUCCESS_PP)
	t.approx(float(succ["capped_final"]), 0.03, 1e-5, "+15 milestone bonus active")

	# Remove +15 copy -> immediate fallback to +5 copy (0.10 + 5*0.02 = 0.20) & milestone disappears!
	state.inventory.remove_at(1)
	agg.mark_dirty()
	var dest2: Dictionary = agg.get_effective_stat(GameEnumsScript.StatId.ENHANCE_DESTROY_REL_RED)
	# 1 - (1 - 0.20)*(1 - 0.25) = 1 - 0.60 = 0.40
	t.approx(float(dest2["capped_final"]), 0.40, 1e-5, "fallback to second-highest copy on disposal")
	var succ2: Dictionary = agg.get_effective_stat(GameEnumsScript.StatId.ENHANCE_SUCCESS_PP)
	t.approx(float(succ2["capped_final"]), 0.0, 1e-5, "+15 milestone removed when +15 copy gone")

func test_06_loc_fallback_and_named_placeholders(t) -> void:
	var loc := LocScript.new()
	loc.add_entry("forge_success", "{item} +{level} 강화 성공!", "{item} enhanced to +{level}!")
	loc.add_entry("ko_only_key", "한국어 전용 폴백", "")
	loc.set_locale("ko")
	t.eq(loc.fmt("forge_success", {"item": "강철검", "level": 7}), "강철검 +7 강화 성공!")
	loc.set_locale("en")
	t.eq(loc.fmt("forge_success", {"item": "Steel Sword", "level": 7}), "Steel Sword enhanced to +7!")
	t.eq(loc.t("ko_only_key"), "한국어 전용 폴백", "missing English falls back to ko")

func test_07_loc_compiled_translation_resources(t) -> void:
	var loc := LocScript.new()
	for stem in LocScript.DEFAULT_LOC_STEMS:
		t.ok(loc.load_translation_resource("res://assets/localization/%s.ko.translation" % stem, "ko"), "load ko translation: " + stem)
		t.ok(loc.load_translation_resource("res://assets/localization/%s.en.translation" % stem, "en"), "load en translation: " + stem)
	loc.set_locale("ko")
	t.eq(loc.t("app_title"), "강철의 왕국 : 대장장이 키우기", "official KO title from .translation")
	t.ok(loc.has_key("item_immortal_hammer_name", "ko"), "items.ko.translation lookup")
	t.ok(loc.has_key("stage_stage_01_forge_name", "ko"), "world.ko.translation lookup")
	loc.set_locale("en")
	t.eq(loc.t("app_title"), "Kingdom of Steel: Idle Blacksmith", "official EN title from .translation")
	t.ok(loc.has_key("item_immortal_hammer_name", "en"), "items.en.translation lookup")
	t.ok(loc.has_key("stage_stage_01_forge_name", "en"), "world.en.translation lookup")
