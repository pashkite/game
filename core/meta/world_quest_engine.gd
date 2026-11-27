class_name WorldAndQuestEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")

var _state: GameState
var _catalog: CatalogRepository
var _modifiers: ModifierAggregator
var _economy: EconomyEngine
var _rng: DeterministicRNG
var _bus: DomainEventBus

func _init(
	p_state: GameState,
	p_catalog: CatalogRepository,
	p_modifiers: ModifierAggregator,
	p_economy: EconomyEngine,
	p_rng: DeterministicRNG,
	p_bus: DomainEventBus
) -> void:
	_state = p_state
	_catalog = p_catalog
	_modifiers = p_modifiers
	_economy = p_economy
	_rng = p_rng
	_bus = p_bus
	_subscribe_events()
	_seed_initial_quests()

func _subscribe_events() -> void:
	_bus.subscribe(GameEnumsScript.EventName.ITEM_CRAFTED, Callable(self, "_on_craft"))
	_bus.subscribe(GameEnumsScript.EventName.ITEM_ENHANCED, Callable(self, "_on_enhance"))
	_bus.subscribe(GameEnumsScript.EventName.EXPEDITION_COMPLETED, Callable(self, "_on_expedition"))
	_bus.subscribe(GameEnumsScript.EventName.TRADE_COMPLETED, Callable(self, "_on_trade"))
	_bus.subscribe(GameEnumsScript.EventName.PATIENT_HEALED, Callable(self, "_on_heal"))
	_bus.subscribe(GameEnumsScript.EventName.STAGE_UNLOCKED, Callable(self, "_on_stage"))
	_bus.subscribe(GameEnumsScript.EventName.CHRONICLE_RECORDED, Callable(self, "_on_chronicle"))

func _seed_initial_quests() -> void:
	var active: Dictionary = _state.world.get("active_quests", {})
	if not active.is_empty():
		return
	var qlist: Array = _catalog.get_catalog_list("quests")
	for i in range(mini(5, qlist.size())):
		var q: Dictionary = qlist[i]
		var qid: String = str(q["id"])
		active[qid] = {
			"id": qid,
			"goal_type": str(q.get("goal_type", "craft")),
			"progress": 0,
			"target": maxi(1, int(q.get("target", 1))),
			"completed": false,
			"claimed": false,
		}
	_state.world["active_quests"] = active

func _progress_quests(goal_type: String, delta: int) -> void:
	var active: Dictionary = _state.world.get("active_quests", {})
	for qid in active.keys():
		var q: Dictionary = active[qid]
		if bool(q.get("completed", false)):
			continue
		if str(q.get("goal_type", "")) == goal_type:
			q["progress"] = mini(int(q["target"]), int(q.get("progress", 0)) + delta)
			if int(q["progress"]) >= int(q["target"]):
				q["completed"] = true
				_bus.emit_event(GameEnumsScript.EventName.QUEST_COMPLETED, {"quest_id": qid})

func _on_craft(payload: Dictionary) -> void:
	_progress_quests("craft", int(payload.get("count", 1)))
	check_achievements()

func _on_enhance(payload: Dictionary) -> void:
	if int(payload.get("outcome", -1)) == GameEnumsScript.EnhanceOutcome.SUCCESS:
		_progress_quests("enhance", 1)
	check_achievements()

func _on_expedition(payload: Dictionary) -> void:
	if bool(payload.get("victory", false)):
		_progress_quests("expedition", 1)
	check_achievements()

func _on_trade(_payload: Dictionary) -> void:
	_progress_quests("trade", 1)
	check_achievements()

func _on_heal(_payload: Dictionary) -> void:
	_progress_quests("heal", 1)
	check_achievements()

func _on_stage(_payload: Dictionary) -> void:
	_progress_quests("stage", 1)
	check_achievements()

func _on_chronicle(payload: Dictionary) -> void:
	var arr: Array = _state.world.get("chronicle", [])
	var year: int = 1 + int(floor(_state.play_time_sec / 600.0))
	arr.append({
		"unix": int(Time.get_unix_time_from_system()),
		"year": year,
		"title_key": str(payload.get("title_key", "chron_event")),
		"payload": payload.duplicate(true),
	})
	while arr.size() > 200:
		arr.pop_front()
	_state.world["chronicle"] = arr

func claim_quest(quest_id: String) -> Dictionary:
	var active: Dictionary = _state.world.get("active_quests", {})
	if not active.has(quest_id):
		return GameEnumsScript.result_err("QUEST_NOT_FOUND", "err_quest_not_found")
	var q: Dictionary = active[quest_id]
	if not bool(q.get("completed", false)):
		return GameEnumsScript.result_err("QUEST_INCOMPLETE", "err_quest_incomplete")
	if bool(q.get("claimed", false)):
		return GameEnumsScript.result_err("QUEST_ALREADY_CLAIMED", "err_quest_claimed")
	q["claimed"] = true
	_state.world["completed_quests"][quest_id] = true
	var qdef: Dictionary = _catalog.get_quest_def(quest_id)
	var rewards: Dictionary = qdef.get("rewards", {"gold": 200, "fame": 3})
	_economy.grant(rewards, "quest_reward:" + quest_id, GameEnumsScript.Domain.TERRITORY, false)
	return GameEnumsScript.result_ok("QUEST_CLAIMED", "msg_quest_claimed", {"quest_id": quest_id, "rewards": rewards})

func start_research(research_id: String) -> Dictionary:
	var rdef: Dictionary = _catalog.get_research_def(research_id)
	if rdef.is_empty():
		return GameEnumsScript.result_err("RESEARCH_NOT_FOUND", "err_research_not_found")
	if bool(_state.world["completed_research"].get(research_id, false)):
		return GameEnumsScript.result_err("ALREADY_RESEARCHED", "err_already_researched")
	for pre in rdef.get("prerequisites", []):
		if not bool(_state.world["completed_research"].get(str(pre), false)):
			return GameEnumsScript.result_err("PREREQ_UNMET", "err_prereq_unmet", {"missing": str(pre)})
	var cost: Dictionary = rdef.get("cost", {"gold": 300, "research_points": 5})
	var sp: Dictionary = _economy.try_spend(cost, "research:" + research_id, GameEnumsScript.Domain.TERRITORY, false)
	if not bool(sp["ok"]):
		return sp
	var req_sec: float = maxf(2.0, float(rdef.get("duration_sec", 20.0)))
	_state.world["active_research"] = {"id": research_id, "progress": 0.0, "required": req_sec}
	return GameEnumsScript.result_ok("RESEARCH_STARTED", "msg_research_started", _state.world["active_research"])

func check_achievements() -> Array[String]:
	var newly: Array[String] = []
	var unlocked: Dictionary = _state.world.get("unlocked_achievements", {})
	for ach in _catalog.get_catalog_list("achievements"):
		var aid: String = str(ach["id"])
		if unlocked.has(aid):
			continue
		var metric: String = str(ach.get("metric", "crafted_total"))
		var threshold: float = float(ach.get("threshold", 1.0))
		var cur: float = _metric_value(metric)
		if cur >= threshold:
			unlocked[aid] = {"unlocked_unix": int(Time.get_unix_time_from_system()), "claimed": false}
			newly.append(aid)
			var rew: Dictionary = ach.get("rewards", {"gold": 150, "fame": 2})
			_economy.grant(rew, "achievement:" + aid, GameEnumsScript.Domain.TERRITORY, false)
			_bus.emit_event(GameEnumsScript.EventName.ACHIEVEMENT_UNLOCKED, {"achievement_id": aid})
	_state.world["unlocked_achievements"] = unlocked
	return newly

func _metric_value(metric: String) -> float:
	match metric:
		"crafted_total": return float(_state.blacksmith.get("crafted_total", 0))
		"enhanced_total": return float(_state.blacksmith.get("enhanced_total", 0))
		"expeditions_completed": return float(_state.guild.get("expeditions_completed", 0))
		"trades_completed": return float(_state.caravan.get("trades_completed", 0))
		"patients_healed": return float(int(_state.hospital.get("patients_healed_internal", 0)) + int(_state.hospital.get("patients_healed_external", 0)))
		"current_stage": return float(_state.stages.get("current_stage", 1))
		"codex_discovered": return float((_state.codex.get("discovered_items", {}) as Dictionary).size())
		"research_completed": return float((_state.world.get("completed_research", {}) as Dictionary).size())
		"augments_selected": return float((_state.augments.get("selected_augments", []) as Array).size())
		_: return 0.0

func trigger_world_event(event_id: String = "") -> Dictionary:
	var events: Array = _catalog.get_catalog_list("world_events")
	if events.is_empty():
		return GameEnumsScript.result_err("NO_EVENTS", "err_no_events")
	var chosen: Dictionary = {}
	if not event_id.is_empty():
		chosen = _catalog.get_world_event_def(event_id)
	else:
		chosen = events[_rng.next_int_range(0, events.size() - 1)]
	if chosen.is_empty():
		return GameEnumsScript.result_err("EVENT_NOT_FOUND", "err_event_not_found")
	var rec := {
		"id": str(chosen["id"]),
		"category": str(chosen.get("category", "economic")),
		"remaining_sec": float(chosen.get("duration_sec", 120.0)),
		"started_unix": int(Time.get_unix_time_from_system()),
	}
	(_state.world["active_world_events"] as Array).append(rec)
	# Apply immediate multi-industry impact (e.g., disaster/invasion/festival)
	var cat: String = str(chosen.get("category", "economic"))
	if cat == "festival":
		for sid in (_state.territory["settlements"] as Dictionary).keys():
			var st: Dictionary = _state.territory["settlements"][sid]
			st["satisfaction"] = minf(100.0, float(st.get("satisfaction", 75.0)) + 8.0)
	elif cat == "disaster" or cat == "invasion":
		_state.territory["weather"] = "ember_wind" if cat == "invasion" else "rain"
	_bus.emit_event(GameEnumsScript.EventName.WORLD_EVENT_STARTED, rec)
	_bus.emit_event(GameEnumsScript.EventName.CHRONICLE_RECORDED, {"title_key": "chron_world_event", "event_id": rec["id"]})
	return GameEnumsScript.result_ok("EVENT_STARTED", "msg_world_event_started", rec)

func check_monotonic_calendar_resets(now_unix: int) -> Dictionary:
	# Monotonic guard: NEVER resets if device clock is rolled backwards!
	var day_idx: int = int(floor(float(now_unix) / 86400.0))
	var week_idx: int = int(floor(float(now_unix) / 604800.0))
	var daily_reset: bool = false
	var weekly_reset: bool = false
	if day_idx > _state.last_daily_reset_day_index:
		_state.last_daily_reset_day_index = day_idx
		daily_reset = true
	if week_idx > _state.last_weekly_reset_week_index:
		_state.last_weekly_reset_week_index = week_idx
		weekly_reset = true
	return {"daily_reset": daily_reset, "weekly_reset": weekly_reset}

func perform_family_succession(confirmed: bool, heirloom_uuids: Array = []) -> Dictionary:
	# Strictly optional long-term legacy system (NEVER forced!)
	if not confirmed:
		return GameEnumsScript.result_err("CONFIRM_REQUIRED", "warn_succession_confirm")
	if not _state.is_stage_unlocked(GameEnumsScript.Stage.STAGE_09_KINGDOM):
		return GameEnumsScript.result_err("KINGDOM_REQUIRED", "err_requires_kingdom_stage")

	var preserved_items: Array[Dictionary] = []
	for u in heirloom_uuids:
		var it: Dictionary = _state.find_item(str(u))
		if not it.is_empty():
			preserved_items.append(it.duplicate(true))

	var gen: int = int(_state.world["legacy"].get("generation", 1)) + 1
	var points_gain: int = 10 + int(_state.stages.get("current_stage", 1)) * 5 + int(_state.territory.get("kingdom_prestige", 0.0) / 25.0)
	var total_pts: int = int(_state.world["legacy"].get("heirloom_points", 0)) + points_gain
	var new_mult: float = 1.0 + float(total_pts) * 0.015

	var preserved_codex: Dictionary = _state.codex.duplicate(true)
	var preserved_ach: Dictionary = _state.world["unlocked_achievements"].duplicate(true)
	var preserved_chron: Array = _state.world["chronicle"].duplicate(true)

	_state.reset_to_new_game()
	_state.codex = preserved_codex
	_state.world["unlocked_achievements"] = preserved_ach
	_state.world["chronicle"] = preserved_chron
	_state.world["legacy"] = {
		"generation": gen,
		"heirloom_points": total_pts,
		"permanent_legacy_mult": new_mult,
		"heirloom_item_uuids": heirloom_uuids.duplicate(),
	}
	for it in preserved_items:
		it["equipped_by"] = ""
		_state.inventory.append(it)
	_modifiers.mark_dirty()
	_bus.emit_event(GameEnumsScript.EventName.CHRONICLE_RECORDED, {"title_key": "chron_succession", "generation": gen})
	return GameEnumsScript.result_ok("SUCCESSION_DONE", "msg_succession_done", _state.world["legacy"])

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	# Research progress + passive research points generation
	var res_speed: float = _modifiers.get_value(GameEnumsScript.StatId.RESEARCH_SPEED_REL_INC)
	var active_res: Dictionary = _state.world.get("active_research", {})
	if not active_res.is_empty():
		active_res["progress"] = float(active_res.get("progress", 0.0)) + dt_sec * (1.0 + res_speed)
		if float(active_res["progress"]) >= float(active_res.get("required", 20.0)):
			var rid: String = str(active_res["id"])
			_state.world["completed_research"][rid] = true
			_state.world["active_research"] = {}
			_modifiers.mark_dirty()
			check_achievements()

	# Tick active world events & spawn periodic new ones
	var active_evs: Array = _state.world.get("active_world_events", [])
	var remain: Array = []
	for ev in active_evs:
		ev["remaining_sec"] = float(ev.get("remaining_sec", 0.0)) - dt_sec
		if float(ev["remaining_sec"]) <= 0.0:
			_bus.emit_event(GameEnumsScript.EventName.WORLD_EVENT_ENDED, ev)
			_state.territory["weather"] = "clear"
		else:
			remain.append(ev)
	_state.world["active_world_events"] = remain

	var cd: float = float(_state.world.get("world_event_cooldown_sec", 180.0)) - dt_sec
	if cd <= 0.0:
		_state.world["world_event_cooldown_sec"] = 240.0
		if remain.size() < 2 and not _catalog.get_catalog_list("world_events").is_empty():
			trigger_world_event()
	else:
		_state.world["world_event_cooldown_sec"] = cd
