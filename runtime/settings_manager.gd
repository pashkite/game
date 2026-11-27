extends Node

signal settings_changed(settings: Dictionary)

var current: Dictionary = {
	"locale": "ko",
	"bgm_volume": 0.75,
	"sfx_volume": 0.85,
	"reduced_vfx": false,
	"graphics_quality": "medium", # low | medium | high
	"battery_saver": false,
	"max_fps": 60,
	"combat_speed": 1,
}

func apply_from_state(state_settings: Dictionary) -> void:
	for k in state_settings.keys():
		current[k] = state_settings[k]
	_apply_engine_settings()
	settings_changed.emit(current.duplicate(true))

func update_setting(key: String, value: Variant) -> void:
	current[key] = value
	_apply_engine_settings()
	settings_changed.emit(current.duplicate(true))

func _apply_engine_settings() -> void:
	var fps: int = int(current.get("max_fps", 60))
	if bool(current.get("battery_saver", false)):
		fps = 30
	Engine.max_fps = clampi(fps, 30, 60)

	var bgm_idx: int = AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0:
		var v: float = clampf(float(current.get("bgm_volume", 0.75)), 0.0, 1.0)
		AudioServer.set_bus_mute(bgm_idx, v <= 0.001)
		AudioServer.set_bus_volume_db(bgm_idx, linear_to_db(maxf(0.001, v)))

	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		var vs: float = clampf(float(current.get("sfx_volume", 0.85)), 0.0, 1.0)
		AudioServer.set_bus_mute(sfx_idx, vs <= 0.001)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.001, vs)))

func is_reduced_vfx() -> bool:
	return bool(current.get("reduced_vfx", false)) or bool(current.get("battery_saver", false))

func get_particle_budget() -> int:
	if bool(current.get("battery_saver", false)):
		return 12
	var q: String = str(current.get("graphics_quality", "medium"))
	if q == "low":
		return 24
	if q == "high":
		return 100
	return 54
