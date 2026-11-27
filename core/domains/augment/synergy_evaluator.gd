class_name SynergyEvaluator
extends RefCounted

const GameStateScript = preload("res://core/state/game_state.gd")
const CatalogRepositoryScript = preload("res://core/data/catalog_repository.gd")

static func evaluate(state: GameState, catalog: CatalogRepository) -> Array[Dictionary]:
	var selected: Dictionary = {}
	for aid in state.augments.get("selected_augments", []):
		selected[str(aid)] = true

	var owned_items: Dictionary = {}
	for item in state.inventory:
		owned_items[str(item.get("def_id", ""))] = true

	var active: Array[Dictionary] = []
	for syn in catalog.get_augment_synergies():
		var req_augs: Array = syn.get("requires_augments", [])
		var req_items: Array = syn.get("requires_owned_items", [])
		var ok: bool = true
		for ra in req_augs:
			if not selected.has(str(ra)):
				ok = false
				break
		if ok:
			for ri in req_items:
				if not owned_items.has(str(ri)):
					ok = false
					break
		if ok:
			active.append(syn.duplicate(true))
	return active
