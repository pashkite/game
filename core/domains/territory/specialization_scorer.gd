class_name SpecializationScorer
extends RefCounted

const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")

const SPECIALIZATIONS := ["military", "commercial", "technological", "medical", "adventurer"]

static func compute(state: GameState, catalog: CatalogRepository) -> Dictionary:
	var scores := {
		"military": 0.0,
		"commercial": 0.0,
		"technological": 0.0,
		"medical": 0.0,
		"adventurer": 0.0,
	}

	# 1. Augments drive specialization organically
	for aid in state.augments.get("selected_augments", []):
		var adef: Dictionary = catalog.get_augment_def(str(aid))
		var dom: String = str(adef.get("domain", ""))
		match dom:
			"blacksmith":
				scores["military"] += 4.0
				scores["technological"] += 3.0
			"adventurer":
				scores["adventurer"] += 7.0
				scores["military"] += 2.0
			"caravan":
				scores["commercial"] += 8.0
			"hospital":
				scores["medical"] += 8.0
			"territory", "kingdom":
				var tag: String = str(adef.get("spec_tag", "technological"))
				if scores.has(tag):
					scores[tag] += 6.0

	# 2. Research nodes
	for rid in (state.world.get("completed_research", {}) as Dictionary).keys():
		if not bool(state.world["completed_research"][rid]):
			continue
		var rdef: Dictionary = catalog.get_research_def(str(rid))
		var branch: String = str(rdef.get("branch", "technological"))
		if branch == "forge" or branch == "ancient":
			scores["technological"] += 5.0
		elif branch == "military":
			scores["military"] += 5.0
		elif branch == "trade":
			scores["commercial"] += 5.0
		elif branch == "medical":
			scores["medical"] += 5.0
		elif branch == "guild":
			scores["adventurer"] += 5.0
		else:
			scores["technological"] += 3.0

	# 3. Buildings & operational stats
	scores["military"] += float(state.territory.get("army_power", 0.0)) * 0.02 + float(state.territory.get("knight_order_level", 0)) * 6.0
	scores["commercial"] += float(state.caravan.get("trades_completed", 0)) * 1.5 + float((state.caravan.get("overseas_branches", {}) as Dictionary).size()) * 8.0
	scores["medical"] += float(state.hospital.get("patients_healed_internal", 0) + state.hospital.get("patients_healed_external", 0)) * 1.2 + float(state.hospital.get("surgery_level", 1)) * 5.0
	scores["adventurer"] += float(state.guild.get("expeditions_completed", 0)) * 1.5 + float((state.guild.get("adventurers", {}) as Dictionary).size()) * 4.0
	scores["technological"] += float((state.world.get("completed_research", {}) as Dictionary).size()) * 4.0 + float(state.blacksmith.get("forge_tier", 1)) * 5.0

	var primary: String = "balanced"
	var best_val: float = 10.0
	for k in SPECIALIZATIONS:
		if float(scores[k]) > best_val:
			best_val = float(scores[k])
			primary = k

	state.territory["specialization_scores"] = scores
	state.territory["primary_specialization"] = primary
	return {"primary": primary, "scores": scores}
