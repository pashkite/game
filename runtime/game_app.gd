extends Node

const GameSessionScript = preload("res://core/meta/game_session.gd")
const GameEnumsScript = preload("res://core/foundation/game_enums.gd")

signal state_changed
signal toast_requested(text: String, tone: String)
signal offline_report_ready(report: Dictionary)
signal augment_offer_ready(offer: Dictionary)
signal stage_unlocked_banner(stage_num: int)

var session: GameSession
var _ui_dirty: bool = false
var _ui_emit_accum: float = 0.0
var _sim_accum: float = 0.0
var _autosave_accum: float = 0.0
var _app_paused: bool = false

func _ready() -> void:
	session = GameSessionScript.create_new("res://data", int(Time.get_unix_time_from_system()) % 1000000, "user://saves", "res://assets/localization")
	_connect_session_events()
	# Load slot 0 automatically if save exists
	var load_res: Dictionary = session.load_into_session(0)
	if bool(load_res.get("ok", false)):
		SettingsManager.apply_from_state(session.state.settings)
		if bool(load_res["data"].get("recovered_from_backup", false)):
			toast_requested.emit("손상된 저장 파일을 백업에서 자동 복구했습니다.", "warning")
		var now_ts: int = int(Time.get_unix_time_from_system())
		var rep: Dictionary = session.resume_offline(now_ts, true)
		if int(rep.get("simulated_sec", 0)) >= 60:
			offline_report_ready.emit(rep)
	else:
		SettingsManager.apply_from_state(session.state.settings)
	mark_ui_dirty()

func _connect_session_events() -> void:
	session.bus.subscribe(GameEnumsScript.EventName.AUGMENT_OFFERED, func(p):
		AudioManager.play_sfx("augment_appear")
		augment_offer_ready.emit(p)
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.STAGE_UNLOCKED, func(p):
		AudioManager.play_sfx("kingdom_fanfare" if int(p.get("stage", 1)) >= 9 else "level_up")
		stage_unlocked_banner.emit(int(p.get("stage", 1)))
		save_now()
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.ITEM_ENHANCED, func(p):
		var out: int = int(p.get("outcome", 1))
		if out == GameEnumsScript.EnhanceOutcome.SUCCESS:
			AudioManager.play_sfx("enhance_success")
		elif out == GameEnumsScript.EnhanceOutcome.DESTROY and not bool(p.get("recovered", false)):
			AudioManager.play_sfx("item_destroy")
		else:
			AudioManager.play_sfx("enhance_fail")
		save_now()
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.BUILDING_UPGRADED, func(_p):
		AudioManager.play_sfx("build_complete")
		save_now()
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.TRADE_COMPLETED, func(_p):
		AudioManager.play_sfx("caravan_bell")
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.PATIENT_HEALED, func(_p):
		AudioManager.play_sfx("heal_chime")
		mark_ui_dirty()
	)
	session.bus.subscribe(GameEnumsScript.EventName.ITEM_CRAFTED, func(_p):
		AudioManager.play_sfx("hammer_strike")
		mark_ui_dirty()
	)

func _process(delta: float) -> void:
	if _app_paused or session == null:
		return
	_sim_accum += delta
	if _sim_accum >= 0.25:
		session.tick(_sim_accum)
		_sim_accum = 0.0
		_ui_dirty = true

	# Batch UI refreshes to <= 10 Hz per performance budget
	_ui_emit_accum += delta
	if _ui_dirty and _ui_emit_accum >= 0.12:
		_ui_emit_accum = 0.0
		_ui_dirty = false
		state_changed.emit()

	# Periodic 60-second autosave
	_autosave_accum += delta
	if _autosave_accum >= 60.0:
		_autosave_accum = 0.0
		save_now()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_app_paused = true
			AudioManager.pause_all(true)
			save_now()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _app_paused:
				_app_paused = false
				AudioManager.pause_all(false)
				var rep: Dictionary = session.resume_offline(int(Time.get_unix_time_from_system()), true)
				if int(rep.get("simulated_sec", 0)) >= 60:
					offline_report_ready.emit(rep)
				mark_ui_dirty()
		NOTIFICATION_WM_CLOSE_REQUEST:
			save_now()
			if session != null:
				session.dispose()

func _exit_tree() -> void:
	if session != null:
		session.dispose()
		session = null

func mark_ui_dirty() -> void:
	_ui_dirty = true

func save_now(slot: int = -1) -> Dictionary:
	if session == null:
		return {"ok": false}
	return session.save_current(slot)

func start_new_game_in_slot(slot: int) -> void:
	session.saves.reset_slot(slot, true)
	session.active_slot = slot
	session.state.reset_to_new_game()
	session.modifiers.mark_dirty()
	session.save_current(slot)
	mark_ui_dirty()

func load_slot(slot: int) -> Dictionary:
	var res: Dictionary = session.load_into_session(slot)
	if bool(res.get("ok", false)):
		SettingsManager.apply_from_state(session.state.settings)
		mark_ui_dirty()
	return res

func set_locale(locale_code: String) -> void:
	session.state.settings["locale"] = locale_code
	session.loc.set_locale(locale_code)
	SettingsManager.update_setting("locale", locale_code)
	save_now()
	mark_ui_dirty()

func t(key: String) -> String:
	return session.loc.t(key)

func fmt(key: String, params: Dictionary = {}) -> String:
	return session.loc.fmt(key, params)
