class_name TutorialEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const GameStateScript = preload("res://core/state/game_state.gd")

const STEPS := [
	{"id": "gather_ore", "title_key": "tut_step_0_title", "desc_key": "tut_step_0_desc"},
	{"id": "craft_first_gear", "title_key": "tut_step_1_title", "desc_key": "tut_step_1_desc"},
	{"id": "enhance_first_gear", "title_key": "tut_step_2_title", "desc_key": "tut_step_2_desc"},
	{"id": "sell_first_gear", "title_key": "tut_step_3_title", "desc_key": "tut_step_3_desc"},
	{"id": "recruit_adventurer", "title_key": "tut_step_4_title", "desc_key": "tut_step_4_desc"},
	{"id": "equip_adventurer", "title_key": "tut_step_5_title", "desc_key": "tut_step_5_desc"},
	{"id": "dispatch_expedition", "title_key": "tut_step_6_title", "desc_key": "tut_step_6_desc"},
]

var _state: GameState

func _init(p_state: GameState) -> void:
	_state = p_state

func is_active() -> bool:
	return not bool(_state.tutorial.get("completed", false)) and not bool(_state.tutorial.get("skipped", false))

func get_current_step() -> Dictionary:
	if not is_active():
		return {"active": false, "step": STEPS.size(), "completed": true}
	var idx: int = clampi(int(_state.tutorial.get("step", 0)), 0, STEPS.size() - 1)
	var out: Dictionary = STEPS[idx].duplicate(true)
	out["active"] = true
	out["step"] = idx
	out["total"] = STEPS.size()
	return out

func notify_action(action_id: String) -> Dictionary:
	if not is_active():
		return GameEnumsScript.result_ok("INACTIVE")
	var idx: int = int(_state.tutorial.get("step", 0))
	if idx < STEPS.size() and str(STEPS[idx]["id"]) == action_id:
		idx += 1
		_state.tutorial["step"] = idx
		if idx >= STEPS.size():
			_state.tutorial["completed"] = true
			return GameEnumsScript.result_ok("TUTORIAL_COMPLETED", "msg_tutorial_done")
		return GameEnumsScript.result_ok("TUTORIAL_ADVANCED", "", get_current_step())
	return GameEnumsScript.result_ok("NO_CHANGE", "", get_current_step())

func skip() -> Dictionary:
	# Fault-tolerant: skipping at ANY point never blocks any gameplay or progression!
	_state.tutorial["skipped"] = true
	_state.tutorial["completed"] = true
	return GameEnumsScript.result_ok("TUTORIAL_SKIPPED", "msg_tutorial_skipped")
