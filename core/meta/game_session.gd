class_name GameSession
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const DeterministicRNGScript = preload("res://core/foundation/deterministic_rng.gd")
const DomainEventBusScript = preload("res://core/foundation/domain_event_bus.gd")
const LocScript = preload("res://core/foundation/loc.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")
const GameStateScript = preload("res://core/state/game_state.gd")
const ModifierAggregatorScript = preload("res://core/state/modifier_aggregator.gd")
const EconomyEngineScript = preload("res://core/economy/economy_engine.gd")
const InventoryEngineScript = preload("res://core/inventory/inventory_engine.gd")
const CodexAndSetEngineScript = preload("res://core/inventory/codex_set_engine.gd")
const SaveManagerScript = preload("res://core/persistence/save_manager.gd")
const BlacksmithEngineScript = preload("res://core/domains/blacksmith/blacksmith_engine.gd")
const GuildAndCombatEngineScript = preload("res://core/domains/adventurer/guild_engine.gd")
const CaravanEngineScript = preload("res://core/domains/caravan/caravan_engine.gd")
const HospitalEngineScript = preload("res://core/domains/hospital/hospital_engine.gd")
const AugmentEngineScript = preload("res://core/domains/augment/augment_engine.gd")
const TerritoryAndRealmEngineScript = preload("res://core/domains/territory/territory_engine.gd")
const StageProgressionEngineScript = preload("res://core/meta/stage_progression_engine.gd")
const WorldAndQuestEngineScript = preload("res://core/meta/world_quest_engine.gd")
const TutorialEngineScript = preload("res://core/meta/tutorial_engine.gd")
const AutomationDirectorScript = preload("res://core/meta/automation_director.gd")
const OfflineSimulatorScript = preload("res://core/meta/offline_simulator.gd")

# All 17 public domain facades matching PROJECT.md & TECHNICAL_DESIGN.md §3.6
var state: GameState
var catalog: CatalogRepository
var modifiers: ModifierAggregator
var economy: EconomyEngine
var inventory: InventoryEngine
var codex: CodexAndSetEngine
var blacksmith: BlacksmithEngine
var guild: GuildAndCombatEngine
var caravan: CaravanEngine
var hospital: HospitalEngine
var augments: AugmentEngine
var territory: TerritoryAndRealmEngine
var stages: StageProgressionEngine
var world: WorldAndQuestEngine
var tutorial: TutorialEngine
var automation: AutomationDirector
var saves: SaveManager

# Utility facades
var rng: DeterministicRNG
var bus: DomainEventBus
var loc: Loc
var active_slot: int = 0

static func create_new(
	catalog_dir: String = "res://data",
	seed_val: int = 12345,
	save_dir: String = "user://saves",
	loc_dir: String = "res://assets/localization"
) -> GameSession:
	var sess := GameSession.new()
	sess._bootstrap(catalog_dir, {}, seed_val, save_dir, loc_dir)
	return sess

static func create_from_dicts(
	catalog_dicts: Dictionary,
	seed_val: int = 12345,
	save_dir: String = "user://saves"
) -> GameSession:
	var sess := GameSession.new()
	sess._bootstrap("", catalog_dicts, seed_val, save_dir, "")
	return sess

func _bootstrap(catalog_dir: String, catalog_dicts: Dictionary, seed_val: int, save_dir: String, loc_dir: String) -> void:
	rng = DeterministicRNGScript.new(seed_val)
	bus = DomainEventBusScript.new()
	loc = LocScript.new()
	if not loc_dir.is_empty():
		loc.load_directory(loc_dir)

	catalog = CatalogRepositoryScript.new()
	if not catalog_dicts.is_empty():
		catalog.load_from_dicts(catalog_dicts)
	elif not catalog_dir.is_empty():
		catalog.load_from_dir(catalog_dir)

	state = GameStateScript.new()
	state.rng_state = rng.to_dict()
	modifiers = ModifierAggregatorScript.new(state, catalog)
	economy = EconomyEngineScript.new(state)
	inventory = InventoryEngineScript.new(state, catalog, modifiers, economy, bus)
	codex = CodexAndSetEngineScript.new(state, catalog, modifiers, economy, bus)
	saves = SaveManagerScript.new(save_dir)

	blacksmith = BlacksmithEngineScript.new(state, catalog, modifiers, economy, inventory, codex, rng, bus)
	guild = GuildAndCombatEngineScript.new(state, catalog, modifiers, economy, inventory, codex, rng, bus)
	caravan = CaravanEngineScript.new(state, catalog, modifiers, economy, rng, bus)
	hospital = HospitalEngineScript.new(state, catalog, modifiers, economy, rng, bus)
	augments = AugmentEngineScript.new(state, catalog, modifiers, rng, bus)
	territory = TerritoryAndRealmEngineScript.new(state, catalog, modifiers, economy, bus)

	stages = StageProgressionEngineScript.new(state, catalog, economy, bus)
	world = WorldAndQuestEngineScript.new(state, catalog, modifiers, economy, rng, bus)
	tutorial = TutorialEngineScript.new(state)
	automation = AutomationDirectorScript.new(state, economy)

	_wire_cross_domain_xp_and_tutorial()

func _wire_cross_domain_xp_and_tutorial() -> void:
	var wr: WeakRef = weakref(self)
	bus.subscribe(GameEnumsScript.EventName.ITEM_CRAFTED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.BLACKSMITH, 18.0)
		s.tutorial.notify_action("craft_first_gear")
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.ITEM_ENHANCED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.BLACKSMITH, 14.0)
		s.tutorial.notify_action("enhance_first_gear")
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.EXPEDITION_COMPLETED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.ADVENTURER, 25.0)
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.TRADE_COMPLETED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.CARAVAN, 25.0)
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.PATIENT_HEALED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.HOSPITAL, 22.0)
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.BUILDING_UPGRADED, func(_p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		s.augments.grant_domain_xp(GameEnumsScript.Domain.TERRITORY, 28.0)
		s.territory.compute_national_specialization()
		s.stages.evaluate_and_unlock_eligible()
	)
	bus.subscribe(GameEnumsScript.EventName.STAGE_UNLOCKED, func(p):
		var s: GameSession = wr.get_ref() as GameSession
		if s == null: return
		if int(p.get("stage", 1)) >= GameEnumsScript.Stage.STAGE_09_KINGDOM:
			s.augments.grant_domain_xp(GameEnumsScript.Domain.KINGDOM, 120.0)
	)

func dispose() -> void:
	if bus != null:
		bus.clear()

func tick(dt_sec: float) -> void:
	if dt_sec <= 0.0:
		return
	state.play_time_sec += dt_sec
	guild.tick(dt_sec)
	caravan.tick(dt_sec)
	hospital.tick(dt_sec)
	territory.tick(dt_sec)
	world.tick(dt_sec)
	automation.tick(dt_sec, self)
	stages.evaluate_and_unlock_eligible()

func resume_offline(now_unix_sec: int, persist_commit: bool = true) -> Dictionary:
	return OfflineSimulatorScript.simulate(self, now_unix_sec, active_slot, persist_commit)

func save_current(slot: int = -1, now_unix: int = 0) -> Dictionary:
	var target_slot: int = active_slot if slot < 0 else slot
	state.rng_state = rng.to_dict()
	return saves.save_slot(target_slot, state, now_unix)

func load_into_session(slot: int) -> Dictionary:
	var res: Dictionary = saves.load_slot(slot)
	if not bool(res["ok"]):
		return res
	active_slot = slot
	var loaded_state: GameState = res["data"]["state"]
	state.from_dict(loaded_state.to_dict())
	rng.from_dict(state.rng_state)
	modifiers.mark_dirty()
	loc.set_locale(str(state.settings.get("locale", "ko")))
	return res
