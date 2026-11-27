class_name CombatSimulator
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")

const ROLE_MATCHUP := {
	"melee": {"beast": 1.15, "undead": 1.0, "arcane": 0.90, "construct": 1.10, "dragon": 1.05},
	"ranged": {"beast": 1.20, "undead": 0.95, "arcane": 1.10, "construct": 0.90, "dragon": 1.15},
	"magic": {"beast": 1.0, "undead": 1.25, "arcane": 1.05, "construct": 1.20, "dragon": 1.10},
	"support": {"beast": 1.0, "undead": 1.20, "arcane": 1.15, "construct": 1.0, "dragon": 1.0},
}

static func compute_adventurer_power(adv: Dictionary, state: GameState, catalog: CatalogRepository, modifiers: ModifierAggregator) -> Dictionary:
	var base_stats: Dictionary = adv.get("stats", {"hp": 120, "atk": 18, "def": 10, "spd": 10})
	var lv: int = int(adv.get("level", 1))
	var grade_mult: float = 1.0 + float(int(adv.get("grade", 1)) - 1) * 0.25
	var hp: float = float(base_stats.get("hp", 120)) * (1.0 + 0.14 * float(lv - 1)) * grade_mult
	var atk: float = float(base_stats.get("atk", 18)) * (1.0 + 0.12 * float(lv - 1)) * grade_mult
	var defense: float = float(base_stats.get("def", 10)) * (1.0 + 0.11 * float(lv - 1)) * grade_mult
	var spd: float = float(base_stats.get("spd", 10)) * (1.0 + 0.03 * float(lv - 1))

	# Gear bonuses
	var eq: Dictionary = adv.get("equipment", {})
	var eq_defs: Dictionary = {}
	for slot in eq.keys():
		var uuid: String = str(eq[slot])
		if uuid.is_empty():
			continue
		var item: Dictionary = state.find_item(uuid)
		if item.is_empty():
			continue
		var idef: Dictionary = catalog.get_item_def(str(item.get("def_id", "")))
		eq_defs[str(item.get("def_id", ""))] = true
		var enh: int = int(item.get("enhance_level", 0))
		var awk: int = int(item.get("awaken_level", 0))
		var trn: int = int(item.get("transcend_level", 0))
		var qual: float = float(item.get("quality", 1.0))
		var mult: float = (1.0 + 0.18 * float(enh) + 0.35 * float(awk) + 0.60 * float(trn)) * qual
		var istats: Dictionary = idef.get("stats", {})
		atk += float(istats.get("atk", 0.0)) * mult
		defense += float(istats.get("def", 0.0)) * mult
		hp += float(istats.get("hp", 0.0)) * mult
		spd += float(istats.get("spd", 0.0)) * (1.0 + 0.05 * float(enh))
		if not str(item.get("enchant_id", "")).is_empty():
			atk *= 1.08
			defense *= 1.06

	# Equipped set bonuses
	for sdef in catalog.get_catalog_list("sets"):
		if str(sdef.get("set_type", "equipped")) != "equipped":
			continue
		var cnt: int = 0
		for pid in sdef.get("item_ids", []):
			if eq_defs.has(pid):
				cnt += 1
		for bonus in sdef.get("bonuses", []):
			if cnt >= int(bonus.get("pieces", 2)):
				var bstat: String = str(bonus.get("stat", ""))
				var bval: float = float(bonus.get("value", 0.0))
				if bstat == "combat_atk_rel_inc":
					atk *= (1.0 + bval)
				elif bstat == "combat_def_rel_inc":
					defense *= (1.0 + bval)

	# Trait bonuses
	for tid in adv.get("traits", []):
		var tdef: Dictionary = catalog.get_trait_def(str(tid))
		var teff: Dictionary = tdef.get("combat_bonus", {})
		atk *= (1.0 + float(teff.get("atk_pct", 0.0)))
		defense *= (1.0 + float(teff.get("def_pct", 0.0)))
		hp *= (1.0 + float(teff.get("hp_pct", 0.0)))

	# Global modifiers & fatigue penalty
	var atk_mod: float = modifiers.get_value(GameEnumsScript.StatId.COMBAT_ATK_REL_INC)
	var def_mod: float = modifiers.get_value(GameEnumsScript.StatId.COMBAT_DEF_REL_INC)
	var fatigue: float = clampf(float(adv.get("fatigue", 0.0)), 0.0, 100.0)
	var fatigue_mult: float = clampf(1.0 - fatigue * 0.004, 0.55, 1.0)
	atk *= (1.0 + atk_mod) * fatigue_mult
	defense *= (1.0 + def_mod) * fatigue_mult

	return {
		"hp": maxf(20.0, hp),
		"atk": maxf(5.0, atk),
		"def": maxf(2.0, defense),
		"spd": maxf(5.0, spd),
		"power": hp * 0.25 + atk * 3.0 + defense * 2.0 + spd * 1.5,
	}

static func simulate(
	party_ids: Array,
	encounter: Dictionary,
	state: GameState,
	catalog: CatalogRepository,
	modifiers: ModifierAggregator,
	rng: DeterministicRNG
) -> Dictionary:
	var selected_augs: Array = state.augments.get("selected_augments", [])
	var lone_wolf: bool = selected_augs.has("aug_lone_wolf") and party_ids.size() == 1
	var we_are_family: bool = selected_augs.has("aug_we_are_family")
	var unyielding: bool = selected_augs.has("aug_unyielding_expedition")
	var greedy_exp: bool = selected_augs.has("aug_greedy_expedition")

	var heroes: Array[Dictionary] = []
	for aid_var in party_ids:
		var aid: String = str(aid_var)
		var adv: Dictionary = state.guild.get("adventurers", {}).get(aid, {})
		if adv.is_empty():
			continue
		if int(adv.get("affliction", GameEnumsScript.Affliction.NONE)) != GameEnumsScript.Affliction.NONE:
			continue
		var cdef: Dictionary = catalog.get_class_def(str(adv.get("class_id", "warrior")))
		var p: Dictionary = compute_adventurer_power(adv, state, catalog, modifiers)
		var mult: float = 1.0
		if lone_wolf:
			mult *= 1.55
		# Relationship bond bonus (amplified by "우리는 가족" augment)
		var rels: Dictionary = adv.get("relationships", {})
		var bond_sum: float = 0.0
		for other_id in party_ids:
			var os: String = str(other_id)
			if os != aid and rels.has(os):
				bond_sum += float(rels[os])
		if bond_sum > 0.0:
			mult *= (1.0 + minf(0.45, bond_sum * (0.008 if we_are_family else 0.003)))
		heroes.append({
			"id": aid,
			"name": str(adv.get("name", aid)),
			"role": str(cdef.get("role", "melee")),
			"max_hp": float(p["hp"]) * mult,
			"hp": float(p["hp"]) * mult,
			"atk": float(p["atk"]) * mult,
			"def": float(p["def"]) * mult,
			"spd": float(p["spd"]),
			"skills": adv.get("skills", ["power_strike"]),
		})

	if heroes.is_empty():
		return {"victory": false, "rounds": 0, "timeline": [], "afflicted": [], "summary": {"reason": "NO_HEALTHY_HEROES"}}

	var enemies: Array[Dictionary] = []
	var enemy_list: Array = encounter.get("enemies", [])
	if enemy_list.is_empty():
		enemy_list = [{"id": "goblin_raider", "name": "고블린 약탈자", "family": "beast", "hp": 90, "atk": 14, "def": 6, "spd": 9}]
	for i in range(enemy_list.size()):
		var ed: Dictionary = enemy_list[i]
		enemies.append({
			"id": "%s_%d" % [str(ed.get("id", "foe")), i],
			"def_id": str(ed.get("id", "foe")),
			"name": str(ed.get("name", "몬스터")),
			"family": str(ed.get("family", "beast")),
			"max_hp": maxf(20.0, float(ed.get("hp", 100.0))),
			"hp": maxf(20.0, float(ed.get("hp", 100.0))),
			"atk": maxf(4.0, float(ed.get("atk", 15.0))),
			"def": maxf(1.0, float(ed.get("def", 6.0))),
			"spd": maxf(4.0, float(ed.get("spd", 9.0))),
			"is_boss": bool(ed.get("is_boss", false)),
		})

	var timeline: Array[Dictionary] = []
	var max_rounds: int = 25
	var total_dmg_dealt: float = 0.0
	var total_dmg_taken: float = 0.0
	var round_num: int = 0

	while round_num < max_rounds:
		round_num += 1
		var alive_h: Array[Dictionary] = []
		for h in heroes:
			if float(h["hp"]) > 0.0:
				alive_h.append(h)
		var alive_e: Array[Dictionary] = []
		for e in enemies:
			if float(e["hp"]) > 0.0:
				alive_e.append(e)
		if alive_h.is_empty() or alive_e.is_empty():
			break

		# Heroes act
		for h in alive_h:
			alive_e = []
			for e in enemies:
				if float(e["hp"]) > 0.0:
					alive_e.append(e)
			if alive_e.is_empty():
				break
			var role: String = str(h["role"])
			if role == "support" and round_num % 2 == 0:
				# Heal lowest-HP ally
				var lowest: Dictionary = alive_h[0]
				for cand in alive_h:
					if float(cand["hp"]) / float(cand["max_hp"]) < float(lowest["hp"]) / float(lowest["max_hp"]):
						lowest = cand
				var heal_amt: float = float(h["atk"]) * 1.15
				lowest["hp"] = minf(float(lowest["max_hp"]), float(lowest["hp"]) + heal_amt)
				timeline.append({"round": round_num, "actor": h["id"], "target": lowest["id"], "action": "heal", "amount": int(round(heal_amt))})
			else:
				var target: Dictionary = alive_e[0]
				var matchup: float = float((ROLE_MATCHUP.get(role, {}) as Dictionary).get(str(target["family"]), 1.0))
				var is_skill: bool = round_num % 3 == 0
				var skill_mult: float = 1.45 if is_skill else 1.0
				var variance: float = rng.next_float_range(0.92, 1.08)
				var raw_dmg: float = maxf(2.0, (float(h["atk"]) * matchup * skill_mult - float(target["def"]) * 0.45) * variance)
				target["hp"] = maxf(0.0, float(target["hp"]) - raw_dmg)
				total_dmg_dealt += raw_dmg
				timeline.append({
					"round": round_num,
					"actor": h["id"],
					"target": target["id"],
					"action": "skill" if is_skill else "attack",
					"amount": int(round(raw_dmg)),
					"target_hp_after": int(round(float(target["hp"]))),
				})

		# Enemies act
		for e in enemies:
			if float(e["hp"]) <= 0.0:
				continue
			alive_h = []
			for h in heroes:
				if float(h["hp"]) > 0.0:
					alive_h.append(h)
			if alive_h.is_empty():
				break
			var target_h: Dictionary = alive_h[rng.next_int_range(0, alive_h.size() - 1)]
			var risk_mult: float = 1.25 if greedy_exp else 1.0
			var e_dmg: float = maxf(1.0, (float(e["atk"]) * risk_mult - float(target_h["def"]) * 0.50) * rng.next_float_range(0.90, 1.10))
			target_h["hp"] = maxf(0.0, float(target_h["hp"]) - e_dmg)
			total_dmg_taken += e_dmg
			timeline.append({
				"round": round_num,
				"actor": e["id"],
				"target": target_h["id"],
				"action": "enemy_attack",
				"amount": int(round(e_dmg)),
				"target_hp_after": int(round(float(target_h["hp"]))),
			})

	var victory: bool = true
	for e in enemies:
		if float(e["hp"]) > 0.0:
			victory = false
			break

	# Compute hospital-linked afflictions
	var injury_red: float = modifiers.get_value(GameEnumsScript.StatId.ADV_INJURY_REL_RED)
	var is_high_risk: bool = bool(encounter.get("high_risk", false))
	var afflicted: Array[Dictionary] = []
	for h in heroes:
		var hp_ratio: float = float(h["hp"]) / maxf(1.0, float(h["max_hp"]))
		var base_chance: float = 0.0
		if hp_ratio <= 0.0:
			base_chance = 0.70 if is_high_risk else 0.45
		elif hp_ratio < 0.45:
			base_chance = 0.25 if is_high_risk else 0.14
		elif not victory:
			base_chance = 0.35
		if greedy_exp:
			base_chance *= 1.30
		var final_chance: float = base_chance * (1.0 - injury_red)
		if unyielding:
			# "불굴의 원정대" prevents fatal/severe afflictions (fracture/curse) & halves chance
			final_chance *= 0.45
		if final_chance > 0.0 and rng.roll_chance(final_chance):
			var pool := [GameEnumsScript.Affliction.INJURY, GameEnumsScript.Affliction.EXHAUSTION, GameEnumsScript.Affliction.POISON]
			if not unyielding:
				pool.append(GameEnumsScript.Affliction.FRACTURE)
				if is_high_risk:
					pool.append(GameEnumsScript.Affliction.CURSE)
			var aff: int = pool[rng.next_int_range(0, pool.size() - 1)]
			afflicted.append({"adv_id": h["id"], "affliction": aff})

	return {
		"victory": victory,
		"rounds": round_num,
		"timeline": timeline,
		"afflicted": afflicted,
		"summary": {
			"total_dmg_dealt": int(round(total_dmg_dealt)),
			"total_dmg_taken": int(round(total_dmg_taken)),
			"heroes_standing": heroes.filter(func(x): return float(x["hp"]) > 0.0).size(),
			"heroes_total": heroes.size(),
			"loot_multiplier": 1.35 if greedy_exp else 1.0,
		},
	}
