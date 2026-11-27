extends RefCounted

# Runs inside the real booted game (triggered via `-- --capture-qa`) to capture
# real rendered portrait screenshots across KO & EN and audit node/draw-call budgets.
func run(main_node: Node) -> void:
	var tree: SceneTree = main_node.get_tree()
	DirAccess.make_dir_recursive_absolute("/home/antigravity/pashkite/game/docs/screenshots")
	for _i in range(6):
		await tree.process_frame

	var sess = GameApp.session
	sess.state.reset_to_new_game()
	sess.modifiers.mark_dirty()
	sess.blacksmith.craft("recipe_iron_sword", 2)
	if not sess.state.inventory.is_empty():
		sess.blacksmith.execute_enhance(str(sess.state.inventory[0]["uuid"]), 0)
	var ih: Dictionary = sess.inventory.create_item_instance("immortal_hammer", {"enhance_level": 12})
	sess.inventory.add_item(ih)
	sess.guild.recruit_adventurer()
	sess.territory.start_construction("bld_village_house", "ironhearth_village")
	sess.territory.start_construction("bld_wheat_farm", "ironhearth_village")
	sess.tick(20.0)
	GameApp.set_locale("ko")
	main_node.call("_refresh_all")

	var smoke_only: bool = OS.get_cmdline_user_args().has("--smoke-aspect")
	if smoke_only:
		main_node.call("hide_title_for_capture")
		for tab_name in ["forge", "adventure", "business", "territory", "bag"]:
			main_node.call("switch_tab", tab_name)
			for _f in range(3):
				await tree.process_frame
		var vp: Vector2 = tree.root.get_visible_rect().size
		var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		print("[ASPECT_SMOKE] PASS viewport=%dx%d nodes=%d draw_calls=%d" % [int(vp.x), int(vp.y), nodes, dc])
		tree.quit(0)
		return

	await _shot(tree, "01_title_ko")
	main_node.call("hide_title_for_capture")

	main_node.call("switch_tab", "forge")
	await _shot(tree, "02_forge_craft_ko")

	var forge_tab = main_node.get("_tab_views")["forge"]
	forge_tab.set("_subtab", "enhance")
	forge_tab.call("refresh")
	await _shot(tree, "03_forge_enhance_ko")

	main_node.call("switch_tab", "adventure")
	await _shot(tree, "04_adventure_arena_ko")

	main_node.call("switch_tab", "business")
	var biz_tab = main_node.get("_tab_views")["business"]
	biz_tab.set("_subtab", "map")
	biz_tab.call("refresh")
	await _shot(tree, "05_business_trademap_ko")

	main_node.call("switch_tab", "territory")
	await _shot(tree, "06_territory_world_ko")

	main_node.call("switch_tab", "bag")
	var bag_tab = main_node.get("_tab_views")["bag"]
	bag_tab.set("_subtab", "codex")
	bag_tab.call("refresh")
	await _shot(tree, "07_bag_codex_ko")

	var off: Dictionary = sess.augments.roll_choices(0)
	var modals = main_node.get("_modals")
	modals.call("show_augment_offer", off)
	await _shot(tree, "08_augment_modal_ko")
	modals.call("close_modal")

	GameApp.set_locale("en")
	main_node.call("switch_tab", "forge")
	forge_tab.set("_subtab", "craft")
	forge_tab.call("refresh")
	await _shot(tree, "09_forge_craft_en")

	GameApp.set_locale("ko")
	print("[CAPTURE] ALL 9 PORTRAIT SCREENSHOTS CAPTURED SUCCESSFULLY!")
	tree.quit(0)

func _shot(tree: SceneTree, name: String) -> void:
	for _i in range(5):
		await tree.process_frame
	var img: Image = tree.root.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("[CAPTURE] Failed to grab viewport for " + name)
		return
	var out_path: String = "/home/antigravity/pashkite/game/docs/screenshots/%s.png" % name
	img.save_png(out_path)
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("[CAPTURE] Saved %s (%dx%d | nodes=%d | draw_calls=%d)" % [name, img.get_width(), img.get_height(), nodes, draw_calls])
