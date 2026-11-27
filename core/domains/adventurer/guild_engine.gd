class_name GuildAndCombatEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const InventoryEngineScript = preload("res://core/inventory/inventory_engine.gd")
const CodexAndSetEngineScript = preload("res://core/inventory/codex_set_engine.gd")
const CombatSimulatorScript = preload("res://core/domains/adventurer/combat_simulator.gd")
const ExpeditionEngineScript = preload("res://core/domains/adventurer/expedition_engine.gd")

const SAMPLE_NAMES := ["카엘", "세라", "가렌", "리나", "토린", "아리아", "발드릭", "미라", "로안", "엘레나", "브람", "실비아"]
const SAMPLE_ORIGINS := ["철로 협곡", "은빛 왕도", "푸른 항구", "붉은 성채", "고대 숲", "북방 광산촌"]
const SAMPLE_PERSONALITIES := ["용감함", "신중함", "헌신적", "탐구심", "호승심", "침착함"]
const VALID_OFFICES := ["guildmaster", "knight_commander", "governor", "general"]

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _inventory: InventoryEngine
var _codex: CodexAndSetEngine
var _rng: DeterministicRNG
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_economy: EconomyEngine,
	p_inventory: InventoryEngine,
	p_codex: CodexAndSetEngine,
	p_rng: DeterministicRNG,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_economy = p_economy
	_inventory = p_inventory
	_codex = p_codex
	_rng = p_rng
	_bus = p_bus
	if (_state.guild.get("candidates", []) as Array).is_empty():
		refresh_candidates()

func refresh_candidates() -> Array:
	var classes: Array = _catalog.get_catalog_list("classes")
	var traits: Array = _catalog.get_catalog_list("traits")
	var pool: Array = []
	for i in range(4):
		var cid: String = "warrior"
		var base_stats := {"hp": 140, "atk": 20, "def": 12, "spd": 10}
		var skills := ["heavy_slash"]
		if not classes.is_empty():
			var cdef: Dictionary = classes[_rng.next_int_range(0, classes.size() - 1)]
			cid = str(cdef.get("id", "warrior"))
			base_stats = (cdef.get("base_stats", base_stats) as Dictionary).duplicate(true)
			skills = (cdef.get("skills", skills) as Array).duplicate(true)
		var chosen_traits: Array = []
		if not traits.is_empty():
			var t1: Dictionary = traits[_rng.next_int_range(0, traits.size() - 1)]
			chosen_traits.append(str(t1.get("id", "brave")))
		var grade: int = 1
		var roll: float = _rng.next_float()
		if roll > 0.92:
			grade = 4
		elif roll > 0.72:
			grade = 3
		elif roll > 0.40:
			grade = 2
		var cand_id: String = "cand_%d_%d" % [int(_state.guild.get("next_adv_seq", 1)), i]
		pool.append({
			"candidate_id": cand_id,
			"name": SAMPLE_NAMES[_rng.next_int_range(0, SAMPLE_NAMES.size() - 1)],
			"portrait_path": "res://assets/art/characters/portrait_%s.png" % cid,
			"origin": SAMPLE_ORIGINS[_rng.next_int_range(0, SAMPLE_ORIGINS.size() - 1)],
			"class_id": cid,
			"grade": grade,
			"level": 1,
			"xp": 0.0,
			"stats": base_stats,
			"personality": SAMPLE_PERSONALITIES[_rng.next_int_range(0, SAMPLE_PERSONALITIES.size() - 1)],
			"traits": chosen_traits,
			"skills": skills,
			"equipment": {"weapon": "", "armor": "", "accessory": ""},
			"fatigue": 0.0,
			"loyalty": 65.0,
			"relationships": {},
			"feats": [],
			"affliction": GameEnumsScript.Affliction.NONE,
			"hire_cost": 150 * grade,
		})
	_state.guild["candidates"] = pool
	return pool

func recruit_adventurer(candidate_id: String = "") -> Dictionary:
	var roster: Dictionary = _state.guild.get("adventurers", {})
	if roster.size() >= int(_state.guild.get("roster_capacity", 6)):
		return GameEnumsScript.result_err("ROSTER_FULL", "err_roster_full")
	var cands: Array = _state.guild.get("candidates", [])
	if cands.is_empty():
		cands = refresh_candidates()
	var idx: int = 0
	if not candidate_id.is_empty():
		idx = -1
		for i in range(cands.size()):
			if str(cands[i].get("candidate_id", "")) == candidate_id:
				idx = i
				break
		if idx < 0:
			return GameEnumsScript.result_err("CANDIDATE_NOT_FOUND", "err_candidate_not_found")
	var cand: Dictionary = cands[idx].duplicate(true)
	var cost: int = int(cand.get("hire_cost", 150))
	var sp: Dictionary = _economy.try_spend({"gold": BigNumberScript.from_int(cost)}, "recruit_adventurer", GameEnumsScript.Domain.ADVENTURER, false)
	if not bool(sp["ok"]):
		return sp

	var seq: int = int(_state.guild.get("next_adv_seq", 1))
	_state.guild["next_adv_seq"] = seq + 1
	var adv_id: String = "adv_%04d" % seq
	cand["id"] = adv_id
	cand.erase("candidate_id")
	cand.erase("hire_cost")
	roster[adv_id] = cand
	_state.guild["adventurers"] = roster
	cands.remove_at(idx)
	if cands.is_empty():
		refresh_candidates()

	# Auto-add to party_1 if space available
	var p1: Array = _state.guild["parties"].get("party_1", [])
	if p1.size() < 4:
		p1.append(adv_id)
		_state.guild["parties"]["party_1"] = p1

	return GameEnumsScript.result_ok("RECRUITED", "msg_adv_recruited", {"adventurer": cand})

func equip_item(adv_id: String, slot: String, item_uuid: String) -> Dictionary:
	var roster: Dictionary = _state.guild.get("adventurers", {})
	if not roster.has(adv_id):
		return GameEnumsScript.result_err("ADV_NOT_FOUND", "err_adv_not_found")
	var adv: Dictionary = roster[adv_id]
	var eq: Dictionary = adv.get("equipment", {"weapon": "", "armor": "", "accessory": ""})
	if not eq.has(slot):
		return GameEnumsScript.result_err("INVALID_SLOT", "err_invalid_equip_slot")

	# Unequip previous item in slot
	var prev_uuid: String = str(eq.get(slot, ""))
	if not prev_uuid.is_empty():
		var prev_item: Dictionary = _state.find_item(prev_uuid)
		if not prev_item.is_empty():
			prev_item["equipped_by"] = ""
		eq[slot] = ""

	if item_uuid.is_empty():
		adv["equipment"] = eq
		_modifiers.mark_dirty()
		return GameEnumsScript.result_ok("UNEQUIPPED", "msg_unequipped", {"adv_id": adv_id, "slot": slot})

	var item: Dictionary = _state.find_item(item_uuid)
	if item.is_empty():
		return GameEnumsScript.result_err("ITEM_NOT_FOUND", "err_item_not_found")
	var prev_owner: String = str(item.get("equipped_by", ""))
	if not prev_owner.is_empty() and prev_owner != adv_id and roster.has(prev_owner):
		var po_eq: Dictionary = roster[prev_owner].get("equipment", {})
		for sk in po_eq.keys():
			if str(po_eq[sk]) == item_uuid:
				po_eq[sk] = ""

	item["equipped_by"] = adv_id
	eq[slot] = item_uuid
	adv["equipment"] = eq
	_codex.record_item_provenance(item_uuid, "owner", str(adv.get("name", adv_id)))
	_modifiers.mark_dirty()
	return GameEnumsScript.result_ok("EQUIPPED", "msg_equipped", {"adv_id": adv_id, "slot": slot, "item_uuid": item_uuid})

func set_party(party_id: String, adv_ids: Array) -> Dictionary:
	var parties: Dictionary = _state.guild.get("parties", {})
	if not parties.has(party_id):
		parties[party_id] = []
	if adv_ids.size() > 4:
		return GameEnumsScript.result_err("PARTY_TOO_LARGE", "err_party_max_4")
	var roster: Dictionary = _state.guild.get("adventurers", {})
	var clean: Array = []
	for aid_var in adv_ids:
		var aid: String = str(aid_var)
		if not roster.has(aid):
			return GameEnumsScript.result_err("ADV_NOT_FOUND", "err_adv_not_found", {"adv_id": aid})
		if not clean.has(aid):
			clean.append(aid)
	parties[party_id] = clean
	_state.guild["parties"] = parties
	return GameEnumsScript.result_ok("PARTY_SET", "msg_party_updated", {"party_id": party_id, "members": clean})

func simulate_combat(party_ids: Array, encounter_id: String, rng: DeterministicRNG = null) -> Dictionary:
	var use_rng: DeterministicRNG = rng if rng != null else _rng
	var encounter: Dictionary = _build_encounter(encounter_id, false)
	var report: Dictionary = CombatSimulatorScript.simulate(party_ids, encounter, _state, _catalog, _modifiers, use_rng)
	_state.guild["last_combat_report"] = report
	return report

func _build_encounter(target_id: String, high_risk: bool) -> Dictionary:
	var dungeon: Dictionary = _catalog.get_dungeon_def(target_id)
	var boss: Dictionary = _catalog.get_boss_def(target_id)
	var enemies: Array = []
	var diff: int = 1
	if not boss.is_empty():
		diff = int(boss.get("tier", 3))
		enemies.append({
			"id": boss["id"],
			"name": str(boss.get("name_ko", boss["id"])),
			"family": str(boss.get("family", "dragon")),
			"hp": float(boss.get("hp", 350.0)),
			"atk": float(boss.get("atk", 28.0)),
			"def": float(boss.get("def", 14.0)),
			"spd": float(boss.get("spd", 11.0)),
			"is_boss": true,
		})
	elif not dungeon.is_empty():
		diff = int(dungeon.get("tier", 1))
		for mid in dungeon.get("monster_ids", []):
			var mdef: Dictionary = _catalog.get_monster_def(str(mid))
			if not mdef.is_empty():
				enemies.append({
					"id": mdef["id"],
					"name": str(mdef.get("name_ko", mdef["id"])),
					"family": str(mdef.get("family", "beast")),
					"hp": float(mdef.get("hp", 95.0)),
					"atk": float(mdef.get("atk", 15.0)),
					"def": float(mdef.get("def", 6.0)),
					"spd": float(mdef.get("spd", 9.0)),
					"is_boss": false,
				})
	if enemies.is_empty():
		enemies.append({"id": "goblin_scout", "name": "고블린 정찰병", "family": "beast", "hp": 80.0, "atk": 13.0, "def": 5.0, "spd": 9.0, "is_boss": false})
	return {"target_id": target_id, "difficulty": diff, "high_risk": high_risk, "enemies": enemies}

func dispatch_party(party_id: String, activity: String, target_id: String, high_risk_confirmed: bool = false) -> Dictionary:
	if not ExpeditionEngineScript.is_valid_activity(activity):
		return GameEnumsScript.result_err("INVALID_ACTIVITY", "err_invalid_activity")
	var members: Array = _state.guild.get("parties", {}).get(party_id, [])
	if members.is_empty():
		return GameEnumsScript.result_err("EMPTY_PARTY", "err_empty_party")
	var is_high_risk: bool = activity == "boss_raid" or activity == "special_expedition"
	if is_high_risk and not high_risk_confirmed:
		return GameEnumsScript.result_err("HIGH_RISK_CONFIRM_REQUIRED", "warn_high_risk_expedition", {"activity": activity, "target_id": target_id})

	# Check party not already active & has at least 1 non-afflicted member
	for exp in _state.guild.get("active_expeditions", []):
		if str(exp.get("party_id", "")) == party_id:
			return GameEnumsScript.result_err("PARTY_BUSY", "err_party_busy")
	var healthy: Array = []
	for aid in members:
		var adv: Dictionary = _state.guild["adventurers"].get(str(aid), {})
		if not adv.is_empty() and int(adv.get("affliction", 0)) == GameEnumsScript.Affliction.NONE:
			healthy.append(str(aid))
	if healthy.is_empty():
		return GameEnumsScript.result_err("PARTY_INJURED", "err_party_all_injured")

	var enc: Dictionary = _build_encounter(target_id, is_high_risk)
	var dur: float = ExpeditionEngineScript.base_duration_sec(activity, int(enc["difficulty"]))
	var exp_rec := {
		"party_id": party_id,
		"member_ids": healthy,
		"activity": activity,
		"target_id": target_id,
		"high_risk": is_high_risk,
		"remaining_sec": dur,
		"total_sec": dur,
	}
	(_state.guild["active_expeditions"] as Array).append(exp_rec)
	return GameEnumsScript.result_ok("DISPATCHED", "msg_expedition_started", exp_rec)

func appoint_veteran(adv_id: String, office_role: String) -> Dictionary:
	if not VALID_OFFICES.has(office_role):
		return GameEnumsScript.result_err("INVALID_OFFICE", "err_invalid_office")
	var adv: Dictionary = _state.guild.get("adventurers", {}).get(adv_id, {})
	if adv.is_empty():
		return GameEnumsScript.result_err("ADV_NOT_FOUND", "err_adv_not_found")
	if int(adv.get("level", 1)) < 5:
		return GameEnumsScript.result_err("LEVEL_TOO_LOW", "err_veteran_req_lv5")
	_state.guild["appointments"][office_role] = adv_id
	(adv["feats"] as Array).append("임명: %s" % office_role)
	_modifiers.mark_dirty()
	return GameEnumsScript.result_ok("APPOINTED", "msg_veteran_appointed", {"adv_id": adv_id, "office_role": office_role})

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	# Rest idle adventurers to recover fatigue
	var busy_ids: Dictionary = {}
	var active: Array = _state.guild.get("active_expeditions", [])
	for exp in active:
		for mid in exp.get("member_ids", []):
			busy_ids[str(mid)] = true
	for aid in (_state.guild.get("adventurers", {}) as Dictionary).keys():
		if not busy_ids.has(aid):
			var adv: Dictionary = _state.guild["adventurers"][aid]
			if int(adv.get("affliction", 0)) == GameEnumsScript.Affliction.NONE:
				adv["fatigue"] = maxf(0.0, float(adv.get("fatigue", 0.0)) - dt_sec * 0.45)

	# Advance active expeditions
	var still_running: Array = []
	for exp in active:
		exp["remaining_sec"] = float(exp.get("remaining_sec", 0.0)) - dt_sec
		if float(exp["remaining_sec"]) <= 0.0:
			_resolve_expedition(exp)
		else:
			still_running.append(exp)
	_state.guild["active_expeditions"] = still_running

func _resolve_expedition(exp: Dictionary) -> void:
	var member_ids: Array = exp.get("member_ids", [])
	var target_id: String = str(exp.get("target_id", ""))
	var is_high_risk: bool = bool(exp.get("high_risk", false))
	var enc: Dictionary = _build_encounter(target_id, is_high_risk)
	var report: Dictionary = CombatSimulatorScript.simulate(member_ids, enc, _state, _catalog, _modifiers, _rng)
	_state.guild["last_combat_report"] = report

	var victory: bool = bool(report.get("victory", false))
	var diff: int = int(enc.get("difficulty", 1))
	var loot_inc: float = _modifiers.get_value(GameEnumsScript.StatId.LOOT_YIELD_REL_INC)
	var xp_inc: float = _modifiers.get_value(GameEnumsScript.StatId.ADV_XP_REL_INC)
	var loot_mult: float = (1.0 + loot_inc) * float((report.get("summary", {}) as Dictionary).get("loot_multiplier", 1.0))

	var rewards: Dictionary = {}
	if victory:
		var gold_gain: float = (85.0 + float(diff) * 65.0) * (2.5 if is_high_risk else 1.0) * loot_mult
		rewards["gold"] = BigNumberScript.from_float(floor(gold_gain))
		rewards["minerals"] = BigNumberScript.from_int(maxi(2, int(round((4.0 + float(diff) * 2.0) * loot_mult))))
		rewards["herbs"] = BigNumberScript.from_int(maxi(1, int(round((2.0 + float(diff)) * loot_mult))))
		rewards["fame"] = BigNumberScript.from_int(maxi(1, diff * (3 if is_high_risk else 1)))
		rewards["iron_ore"] = BigNumberScript.from_int(maxi(2, int(round(3.0 * loot_mult))))
		rewards["enhance_stone_low"] = BigNumberScript.from_int(maxi(1, int(round(1.5 * loot_mult))))
		# Add dungeon/boss drops if present in catalog
		var ddef: Dictionary = _catalog.get_dungeon_def(target_id)
		for mid in ddef.get("drop_materials", []):
			rewards[str(mid)] = BigNumberScript.from_int(maxi(1, int(round(2.0 * loot_mult))))
		var bdef: Dictionary = _catalog.get_boss_def(target_id)
		if not bdef.is_empty():
			_state.guild["bosses_defeated"][target_id] = int(_state.guild["bosses_defeated"].get(target_id, 0)) + 1
			for mid in bdef.get("drops", []):
				rewards[str(mid)] = BigNumberScript.from_int(maxi(1, int(round(2.0 * loot_mult))))
			# Record boss kill on equipped gear provenance!
			for aid in member_ids:
				var adv: Dictionary = _state.guild["adventurers"].get(str(aid), {})
				for slot in (adv.get("equipment", {}) as Dictionary).keys():
					var u: String = str(adv["equipment"][slot])
					if not u.is_empty():
						_codex.record_item_provenance(u, "boss", str(bdef.get("name_ko", target_id)))
		_economy.grant(rewards, "expedition:" + target_id, GameEnumsScript.Domain.ADVENTURER, false)
		_state.guild["expeditions_completed"] = int(_state.guild.get("expeditions_completed", 0)) + 1
	else:
		# Small consolation salvage on defeat (no unfair permanent loss)
		rewards["gold"] = BigNumberScript.from_int(25 * diff)
		_economy.grant(rewards, "expedition_retreat:" + target_id, GameEnumsScript.Domain.ADVENTURER, false)

	# Grant XP, fatigue, loyalty, and inter-party bonds
	var base_xp: float = (35.0 + float(diff) * 20.0) * (1.0 if victory else 0.35) * (1.0 + xp_inc)
	for aid in member_ids:
		var adv: Dictionary = _state.guild["adventurers"].get(str(aid), {})
		if adv.is_empty():
			continue
		adv["xp"] = float(adv.get("xp", 0.0)) + base_xp
		var lv: int = int(adv.get("level", 1))
		var req: float = 60.0 * pow(1.28, float(lv - 1))
		while float(adv["xp"]) >= req:
			adv["xp"] = float(adv["xp"]) - req
			lv += 1
			adv["level"] = lv
			req = 60.0 * pow(1.28, float(lv - 1))
		adv["fatigue"] = minf(100.0, float(adv.get("fatigue", 0.0)) + (18.0 if is_high_risk else 10.0))
		adv["loyalty"] = minf(100.0, float(adv.get("loyalty", 65.0)) + (2.0 if victory else 0.5))
		var rels: Dictionary = adv.get("relationships", {})
		for other in member_ids:
			if str(other) != str(aid):
				rels[str(other)] = minf(100.0, float(rels.get(str(other), 0.0)) + 3.0)
		adv["relationships"] = rels

	# Apply hospital-linked afflictions & emit ADVENTURER_AFFLICTED
	for aff_rec in report.get("afflicted", []):
		var aid: String = str(aff_rec["adv_id"])
		var aff: int = int(aff_rec["affliction"])
		var adv: Dictionary = _state.guild["adventurers"].get(aid, {})
		if not adv.is_empty():
			adv["affliction"] = aff
			_bus.emit_event(GameEnumsScript.EventName.ADVENTURER_AFFLICTED, {
				"adv_id": aid,
				"name": str(adv.get("name", aid)),
				"affliction": aff,
				"is_internal": true,
			})

	_bus.emit_event(GameEnumsScript.EventName.EXPEDITION_COMPLETED, {
		"party_id": exp["party_id"],
		"activity": exp["activity"],
		"target_id": target_id,
		"victory": victory,
		"rewards": rewards,
		"afflicted_count": (report.get("afflicted", []) as Array).size(),
	})
