class_name ExpeditionEngine
extends RefCounted

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")

const ACTIVITIES := [
	"dungeon_explore",
	"monster_hunt",
	"boss_raid",
	"resource_gather",
	"ruin_excavation",
	"caravan_escort",
	"citizen_commission",
	"region_scout",
	"border_defense",
	"special_expedition",
]

static func is_valid_activity(act: String) -> bool:
	return ACTIVITIES.has(act)

static func base_duration_sec(activity: String, difficulty: int) -> float:
	match activity:
		"resource_gather", "citizen_commission", "region_scout":
			return 20.0 + float(difficulty) * 6.0
		"monster_hunt", "caravan_escort", "border_defense":
			return 30.0 + float(difficulty) * 8.0
		"dungeon_explore", "ruin_excavation":
			return 40.0 + float(difficulty) * 10.0
		"boss_raid", "special_expedition":
			return 55.0 + float(difficulty) * 12.0
		_:
			return 30.0
