class_name TabForgeView
extends VBoxContainer

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")
const LivingForgeCanvasScript = preload("res://scenes/world/living_forge_canvas.gd")

var _forge_canvas: LivingForgeCanvas
var _subtab_bar: HBoxContainer
var _content_box: VBoxContainer
var _subtab: String = "craft" # craft | enhance | ops | orders
var _selected_item_uuid: String = ""
var _enhance_mode: int = GameEnumsScript.EnhanceMode.NORMAL
var _use_protect_destroy: bool = false
var _use_protect_downgrade: bool = false
var _auto_target_lv: int = 10
var _auto_allow_risk: bool = false
var _auto_stop_fail: bool = false
var _last_feedback: String = ""

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	_forge_canvas = LivingForgeCanvasScript.new()
	_forge_canvas.anvil_tapped.connect(_on_anvil_tapped)
	add_child(_forge_canvas)

	# Sub-tab selector (Craft / Enhance / Forge Ops / Special Orders & Research)
	_subtab_bar = HBoxContainer.new()
	_subtab_bar.add_theme_constant_override("separation", 10)
	add_child(_subtab_bar)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	add_child(_content_box)

func _on_anvil_tapped() -> void:
	# Tactile tap gives quick starter iron_ore + small gold spark & advances tutorial step 0!
	GameApp.session.economy.grant({"iron_ore": 2, "coal_chunk": 1, "gold": BigNumberScript.from_int(8)}, "anvil_tap", GameEnumsScript.Domain.BLACKSMITH, false)
	GameApp.session.tutorial.notify_action("gather_ore")
	_last_feedback = "모루 타격! 철광석 +2, 석탄 +1, 8G 확보" if _loc() == "ko" else "Anvil Strike! +2 Iron Ore, +1 Coal, +8G"
	GameApp.mark_ui_dirty()

func _loc() -> String:
	return GameApp.session.loc.get_locale()

func refresh() -> void:
	var sess: RefCounted = GameApp.session
	var locale: String = _loc()
	_forge_canvas.update_visual(int(sess.state.blacksmith.get("forge_tier", 1)), locale)

	# Rebuild sub-tab buttons
	for c in _subtab_bar.get_children():
		c.queue_free()
	var tabs := [
		["craft", "제작" if locale == "ko" else "Craft"],
		["enhance", "강화" if locale == "ko" else "Enhance"],
		["ops", "제련·각성" if locale == "ko" else "Smelt/Up"],
		["orders", "특별주문" if locale == "ko" else "Orders"],
	]
	for t_pair in tabs:
		var btn: Button = UIStyleScript.make_button(str(t_pair[1]), _subtab == str(t_pair[0]), 96, 24)
		var key: String = str(t_pair[0])
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_subtab = key
			refresh()
		)
		_subtab_bar.add_child(btn)

	for c in _content_box.get_children():
		c.queue_free()

	if not _last_feedback.is_empty():
		var fb_card := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 12)
		fb_card.add_child(UIStyleScript.make_label(_last_feedback, 22, UIStyleScript.COL_GOLD, false, true))
		_content_box.add_child(fb_card)

	match _subtab:
		"craft": _build_craft_panel(sess, locale)
		"enhance": _build_enhance_panel(sess, locale)
		"ops": _build_ops_panel(sess, locale)
		"orders": _build_orders_panel(sess, locale)

func _build_craft_panel(sess: RefCounted, locale: String) -> void:
	# Forge Tier Upgrade Card
	var tier: int = int(sess.state.blacksmith.get("forge_tier", 1))
	var lv: int = int(sess.state.blacksmith.get("level", 1))
	var head_card := UIStyleScript.make_card()
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	head_card.add_child(hv)
	hv.add_child(UIStyleScript.make_label(
		("대장간 Lv.%d · 시설 Tier %d/6 · 누적 제작 %d개" % [lv, tier, int(sess.state.blacksmith.get("crafted_total", 0))]) if locale == "ko"
		else ("Forge Lv.%d · Tier %d/6 · Crafted %d" % [lv, tier, int(sess.state.blacksmith.get("crafted_total", 0))]),
		25, UIStyleScript.COL_IVORY, false, true
	))
	var mat_line: String = ("철광석 %d · 구리 %d · 석탄 %d · 참나무 %d · 강화석 %d" % [
		sess.economy.get_material_count("iron_ore"),
		sess.economy.get_material_count("copper_ore"),
		sess.economy.get_material_count("coal_chunk"),
		sess.economy.get_material_count("oak_timber"),
		sess.economy.get_material_count("enhance_stone_low"),
	]) if locale == "ko" else ("Iron %d · Copper %d · Coal %d · Oak %d · Stones %d" % [
		sess.economy.get_material_count("iron_ore"),
		sess.economy.get_material_count("copper_ore"),
		sess.economy.get_material_count("coal_chunk"),
		sess.economy.get_material_count("oak_timber"),
		sess.economy.get_material_count("enhance_stone_low"),
	])
	hv.add_child(UIStyleScript.make_label(mat_line, 22, UIStyleScript.COL_PARCHMENT))
	if tier < 6:
		var up_btn := UIStyleScript.make_button(("대장간 시설 진화 (Tier %d → %d)" % [tier, tier + 1]) if locale == "ko" else ("Evolve Forge (Tier %d -> %d)" % [tier, tier + 1]), false, 108, 24)
		up_btn.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.upgrade_forge_tier()
			_last_feedback = ("대장간 Tier %d 진화 완료!" % (tier + 1)) if bool(r["ok"]) else ("재료/골드가 부족합니다 (%s)" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		hv.add_child(up_btn)
	_content_box.add_child(head_card)

	# Craftable Recipes List (Starter + Unlocked + Owned-Passive Showcase)
	var featured_ids := [
		"recipe_iron_sword", "recipe_iron_helm", "recipe_iron_armor", "recipe_iron_shield",
		"recipe_mining_pickaxe", "recipe_bronze_hammer", "recipe_steel_sword", "recipe_immortal_hammer",
		"recipe_starlight_anvil", "recipe_eternal_flame", "recipe_lucky_ring", "recipe_founders_crown",
	]
	for rid in featured_ids:
		var rec: Dictionary = sess.catalog.get_recipe_def(rid)
		if rec.is_empty():
			continue
		var idef: Dictionary = sess.catalog.get_item_def(str(rec["output_id"]))
		var rank: int = int(idef.get("rarity_rank", 1))
		var locked: bool = bool(rec.get("requires_research", false)) and not bool(sess.state.blacksmith["researched_recipes"].get(rid, false))
		var card := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.RARITY_FRAME_COLORS.get(rank, UIStyleScript.COL_STEEL), 14)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = AssetRegistry.get_texture(str(idef.get("icon_path", "")))
		row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		row.add_child(info)
		var iname: String = sess.loc.t(str(idef.get("name_key", rid)))
		var badge: String = UIStyleScript.rarity_badge_text(rank, sess.loc)
		if idef.has("owned_passive"):
			badge += " · ★" + sess.loc.t("lbl_owned_passive")
		info.add_child(UIStyleScript.make_label(iname, 25, UIStyleScript.COL_IVORY, false, true))
		info.add_child(UIStyleScript.make_label(badge, 20, UIStyleScript.RARITY_FRAME_COLORS.get(rank, UIStyleScript.COL_PARCHMENT), false, true))
		var cost_parts: Array[String] = []
		for ck in (rec.get("inputs", {}) as Dictionary).keys():
			var cks: String = str(ck)
			var cname: String = sess.loc.t("res_" + cks) if GameEnumsScript.CORE_RESOURCES.has(cks) else sess.loc.t("mat_" + cks + "_name")
			cost_parts.append("%s %d" % [cname, int(round(float(rec["inputs"][ck])))])
		info.add_child(UIStyleScript.make_label(" · ".join(cost_parts), 20, UIStyleScript.COL_PARCHMENT))

		if locked:
			var rbtn := UIStyleScript.make_button("제작법 연구" if locale == "ko" else "Research", false, 108, 22)
			rbtn.custom_minimum_size = Vector2(180, 108)
			rbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
			rbtn.pressed.connect(func():
				var res: Dictionary = sess.blacksmith.research_recipe(rid)
				_last_feedback = ("제작법 해금 완료: " + iname) if bool(res["ok"]) else ("연구 자원이 부족합니다 (%s)" % str(res["code"]))
				GameApp.mark_ui_dirty()
			)
			row.add_child(rbtn)
		else:
			var cbtn := UIStyleScript.make_button("제작" if locale == "ko" else "Forge", true, 108, 24)
			cbtn.custom_minimum_size = Vector2(160, 108)
			cbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
			cbtn.pressed.connect(func():
				_forge_canvas.trigger_hammer_strike()
				var res: Dictionary = sess.blacksmith.craft(rid, 1)
				if bool(res["ok"]):
					var created: Array = res["data"].get("items", [])
					if not created.is_empty():
						_selected_item_uuid = str(created[0]["item"]["uuid"])
					_last_feedback = ("%s 제작 성공! (총 %d개)" % [iname, int(res["data"].get("produced", 1))]) if locale == "ko" else ("Crafted %s x%d!" % [iname, int(res["data"].get("produced", 1))])
				else:
					_last_feedback = ("재료 또는 골드 부족 (%s)" % str(res["code"])) if locale == "ko" else ("Insufficient materials/gold (%s)" % str(res["code"]))
				GameApp.mark_ui_dirty()
			)
			row.add_child(cbtn)
		_content_box.add_child(card)

func _build_enhance_panel(sess: RefCounted, locale: String) -> void:
	if sess.state.inventory.is_empty():
		var empty_c := UIStyleScript.make_card()
		empty_c.add_child(UIStyleScript.make_label("강화할 장비가 없습니다. 먼저 제작 탭에서 장비를 단조해 주세요!" if locale == "ko" else "No gear to enhance yet. Forge an item first!", 24, UIStyleScript.COL_WARNING))
		_content_box.add_child(empty_c)
		return

	# Ensure valid selected item
	var sel_item: Dictionary = sess.state.find_item(_selected_item_uuid)
	if sel_item.is_empty():
		sel_item = sess.state.inventory[0]
		_selected_item_uuid = str(sel_item["uuid"])

	# Quick Item Selector strip
	var pick_card := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_STEEL, 12)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	pick_card.add_child(ph)
	for i in range(mini(4, sess.state.inventory.size())):
		var it: Dictionary = sess.state.inventory[i]
		var idef: Dictionary = sess.catalog.get_item_def(str(it["def_id"]))
		var lbl: String = "%s +%d" % [sess.loc.t(str(idef.get("name_key", it["def_id"]))).left(8), int(it.get("enhance_level", 0))]
		var pb := UIStyleScript.make_button(lbl, str(it["uuid"]) == _selected_item_uuid, 92, 20)
		var u: String = str(it["uuid"])
		pb.pressed.connect(func():
			_selected_item_uuid = u
			refresh()
		)
		ph.add_child(pb)
	_content_box.add_child(pick_card)

	var prot_ids: Array = []
	if _use_protect_destroy: prot_ids.append("protect_destroy_charm")
	if _use_protect_downgrade: prot_ids.append("protect_downgrade_seal")
	var prev_res: Dictionary = sess.blacksmith.preview_enhance(_selected_item_uuid, _enhance_mode, prot_ids)
	if not bool(prev_res["ok"]):
		return
	var pv: Dictionary = prev_res["data"]
	var sel_def: Dictionary = sess.catalog.get_item_def(str(sel_item["def_id"]))

	# Full Transparency Panel (§7 & §21 mandatory requirement!)
	var t_card := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.COL_GOLD, 16)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 12)
	t_card.add_child(tv)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	tv.add_child(top_h)
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(112, 112)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = AssetRegistry.get_texture(str(sel_def.get("icon_path", "")))
	top_h.add_child(ic)
	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(title_v)
	title_v.add_child(UIStyleScript.make_label("%s  +%d → +%d" % [sess.loc.t(str(sel_def.get("name_key", ""))), int(pv["current_level"]), int(pv["next_level"])], 28, UIStyleScript.COL_GOLD, true))
	title_v.add_child(UIStyleScript.make_label(
		("안전구간: %s · 하락바닥: +%d · 연속실패 보정: +%.1f%%p" % ["예" if bool(pv["is_safe_zone"]) else "아니오", int(pv["downgrade_floor"]), float(pv["pity_pp"]) * 100.0]) if locale == "ko"
		else ("Safe Zone: %s · Floor: +%d · Pity: +%.1f%%p" % ["Yes" if bool(pv["is_safe_zone"]) else "No", int(pv["downgrade_floor"]), float(pv["pity_pp"]) * 100.0]),
		21, UIStyleScript.COL_PARCHMENT
	))

	# 4-Outcome Probability Grid (strictly sums to 100.0%, full-width columns!)
	var prob_grid := GridContainer.new()
	prob_grid.columns = 2
	prob_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prob_grid.add_theme_constant_override("h_separation", 16)
	prob_grid.add_theme_constant_override("v_separation", 10)
	tv.add_child(prob_grid)
	for entry in [
		["▲ " + sess.loc.fmt("lbl_success_rate", {"rate": "%.1f" % (float(pv["success"]) * 100.0)}), UIStyleScript.COL_SUCCESS],
		["● " + sess.loc.fmt("lbl_maintain_rate", {"rate": "%.1f" % (float(pv["maintain"]) * 100.0)}), UIStyleScript.COL_INFO],
		["▼ " + sess.loc.fmt("lbl_downgrade_rate", {"rate": "%.1f" % (float(pv["downgrade"]) * 100.0)}), UIStyleScript.COL_WARNING],
		["✕ " + sess.loc.fmt("lbl_destroy_rate", {"rate": "%.1f" % (float(pv["destroy"]) * 100.0)}), UIStyleScript.COL_DANGER],
	]:
		var pl := UIStyleScript.make_label(str(entry[0]), 23, entry[1], false, true)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.autowrap_mode = TextServer.AUTOWRAP_OFF
		prob_grid.add_child(pl)

	# Cost & Active Owned Passives Transparency Breakdown
	var gold_bn: BigNumber = pv["gold_cost"]
	var mat_str_arr: Array[String] = []
	for mk in (pv["material_costs"] as Dictionary).keys():
		var mks: String = str(mk)
		mat_str_arr.append("%s x%d" % [sess.loc.t("mat_" + mks + "_name"), int(pv["material_costs"][mk])])
	tv.add_child(UIStyleScript.make_label(
		("비용: %s G · 재료: %s" % [gold_bn.format(locale), ", ".join(mat_str_arr)]) if locale == "ko"
		else ("Cost: %s G · Mats: %s" % [gold_bn.format(locale), ", ".join(mat_str_arr)]),
		22, UIStyleScript.COL_IVORY, false, true
	))
	var ap_count: int = (pv.get("applied_passives", []) as Array).size()
	tv.add_child(UIStyleScript.make_label(
		("적용 패시브: %d종 (성공 +%.1f%%p · 파괴 상대감소 %.1f%% · 하락 상대감소 %.1f%%)" % [ap_count, float(pv["passive_pp"]) * 100.0, float(pv["destroy_rel_red"]) * 100.0, float(pv["downgrade_rel_red"]) * 100.0]) if locale == "ko"
		else ("Active Passives: %d (Success +%.1f%%p · Break Red %.1f%% · Down Red %.1f%%)" % [ap_count, float(pv["passive_pp"]) * 100.0, float(pv["destroy_rel_red"]) * 100.0, float(pv["downgrade_rel_red"]) * 100.0]),
		20, UIStyleScript.COL_PARCHMENT
	))

	# Mode Selector: Normal / Safe / Risky
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 10)
	tv.add_child(mrow)
	for pair in [[GameEnumsScript.EnhanceMode.NORMAL, sess.loc.t("mode_normal")], [GameEnumsScript.EnhanceMode.SAFE, sess.loc.t("mode_safe")], [GameEnumsScript.EnhanceMode.RISKY, sess.loc.t("mode_risky")]]:
		var mb := UIStyleScript.make_button(str(pair[1]), _enhance_mode == int(pair[0]), 96, 22)
		var mval: int = int(pair[0])
		mb.pressed.connect(func():
			_enhance_mode = mval
			refresh()
		)
		mrow.add_child(mb)

	# Protection Item Toggles
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	tv.add_child(prow)
	var b_pd := UIStyleScript.make_button(("파괴방지 부적: " + ("ON" if _use_protect_destroy else "OFF")) if locale == "ko" else ("Break Ward: " + ("ON" if _use_protect_destroy else "OFF")), _use_protect_destroy, 90, 20)
	b_pd.pressed.connect(func(): _use_protect_destroy = not _use_protect_destroy; refresh())
	var b_ps := UIStyleScript.make_button(("하락방지 인장: " + ("ON" if _use_protect_downgrade else "OFF")) if locale == "ko" else ("Down Seal: " + ("ON" if _use_protect_downgrade else "OFF")), _use_protect_downgrade, 90, 20)
	b_ps.pressed.connect(func(): _use_protect_downgrade = not _use_protect_downgrade; refresh())
	prow.add_child(b_pd)
	prow.add_child(b_ps)

	# Primary Execute Enhance & Auto-Enhance CTA
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 12)
	tv.add_child(cta_row)
	var exec_btn := UIStyleScript.make_button(sess.loc.t("btn_enhance"), true, 128, 30)
	exec_btn.pressed.connect(func():
		_forge_canvas.trigger_hammer_strike()
		var r: Dictionary = sess.blacksmith.execute_enhance(_selected_item_uuid, _enhance_mode, prot_ids)
		if bool(r["ok"]):
			var d: Dictionary = r["data"]
			var out_i: int = int(d["outcome"])
			var tags_ko := {0: "강화 성공!", 1: "단계 유지", 2: "단계 하락", 3: "장비 파괴!"}
			var tags_en := {0: "SUCCESS!", 1: "Maintained", 2: "Downgraded", 3: "DESTROYED!"}
			_last_feedback = "%s (+%d → +%d)" % [str(tags_ko[out_i] if locale == "ko" else tags_en[out_i]), int(d["old_level"]), int(d["new_level"])]
		else:
			_last_feedback = "강화 불가: %s" % str(r["code"])
		GameApp.mark_ui_dirty()
	)
	var auto_btn := UIStyleScript.make_button(sess.loc.t("btn_auto_enhance") + " (+%d)" % _auto_target_lv, false, 128, 24)
	auto_btn.pressed.connect(func():
		var ar: Dictionary = sess.blacksmith.run_auto_enhance(_selected_item_uuid, {
			"target_level": _auto_target_lv,
			"max_gold_spend": BigNumberScript.from_int(250000),
			"max_material_spend": 60,
			"allow_risk": _auto_allow_risk,
			"stop_on_fail": _auto_stop_fail,
			"mode": _enhance_mode,
			"protection_ids": prot_ids,
		})
		var ad: Dictionary = ar["data"]
		_last_feedback = ("자동강화 종료 (%s): %d회 시도, %d회 성공" % [str(ad["stop_reason"]), int(ad["attempts"]), int(ad["successes"])]) if locale == "ko" else ("Auto-Enhance (%s): %d tries, %d ok" % [str(ad["stop_reason"]), int(ad["attempts"]), int(ad["successes"])])
		GameApp.mark_ui_dirty()
	)
	cta_row.add_child(exec_btn)
	cta_row.add_child(auto_btn)
	_content_box.add_child(t_card)

func _build_ops_panel(sess: RefCounted, locale: String) -> void:
	var card := UIStyleScript.make_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(UIStyleScript.make_label("제련 · 재련 · 마법부여 · 각성 · 초월 · 계승" if locale == "ko" else "Smelt · Reforge · Enchant · Awaken · Transcend · Inherit", 25, UIStyleScript.COL_GOLD, true))

	var smelt_btn := UIStyleScript.make_button("철 주괴 제련 (철광석 3 + 석탄 1)" if locale == "ko" else "Smelt Iron Ingot (3 Iron + 1 Coal)", true, 108, 24)
	smelt_btn.pressed.connect(func():
		var r: Dictionary = sess.blacksmith.smelt("recipe_smelt_iron", 1)
		_last_feedback = "철 주괴 제련 완료!" if bool(r["ok"]) else ("제련 실패: %s" % str(r["code"]))
		GameApp.mark_ui_dirty()
	)
	v.add_child(smelt_btn)

	if not sess.state.inventory.is_empty():
		var u0: String = str(sess.state.inventory[0]["uuid"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var b_ref := UIStyleScript.make_button("재련" if locale == "ko" else "Reforge", false, 108, 22)
		b_ref.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.reforge(u0)
			_last_feedback = "재련 완료!" if bool(r["ok"]) else str(r["code"])
			GameApp.mark_ui_dirty()
		)
		var b_enc := UIStyleScript.make_button("불씨 마법부여" if locale == "ko" else "Enchant", false, 108, 22)
		b_enc.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.enchant(u0, "enchant_ember")
			_last_feedback = "마법 부여 완료!" if bool(r["ok"]) else str(r["code"])
			GameApp.mark_ui_dirty()
		)
		var b_awk := UIStyleScript.make_button("각성 (+10↑)" if locale == "ko" else "Awaken (+10)", false, 108, 22)
		b_awk.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.awaken(u0)
			_last_feedback = "각성 완료!" if bool(r["ok"]) else str(r["code"])
			GameApp.mark_ui_dirty()
		)
		row.add_child(b_ref)
		row.add_child(b_enc)
		row.add_child(b_awk)

		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		v.add_child(row2)
		var b_tr := UIStyleScript.make_button("초월 (+15↑)" if locale == "ko" else "Transcend", false, 108, 22)
		b_tr.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.transcend(u0)
			_last_feedback = "초월 완료!" if bool(r["ok"]) else str(r["code"])
			GameApp.mark_ui_dirty()
		)
		var b_syn := UIStyleScript.make_button("장비 3종 합성" if locale == "ko" else "Synthesize x3", false, 108, 22)
		b_syn.pressed.connect(func():
			if sess.state.inventory.size() >= 3:
				var r: Dictionary = sess.blacksmith.synthesize([sess.state.inventory[0]["uuid"], sess.state.inventory[1]["uuid"], sess.state.inventory[2]["uuid"]])
				_last_feedback = "상위 희귀도 합성 성공!" if bool(r["ok"]) else str(r["code"])
			else:
				_last_feedback = "합성에는 장비 3개가 필요합니다."
			GameApp.mark_ui_dirty()
		)
		var b_inh := UIStyleScript.make_button("강화 계승" if locale == "ko" else "Inherit +Lv", false, 108, 22)
		b_inh.pressed.connect(func():
			if sess.state.inventory.size() >= 2:
				var r: Dictionary = sess.blacksmith.inherit_enhance(sess.state.inventory[0]["uuid"], sess.state.inventory[1]["uuid"])
				_last_feedback = "강화 계승 완료!" if bool(r["ok"]) else str(r["code"])
			else:
				_last_feedback = "계승할 대상 장비가 필요합니다."
			GameApp.mark_ui_dirty()
		)
		row2.add_child(b_tr)
		row2.add_child(b_syn)
		row2.add_child(b_inh)
	_content_box.add_child(card)

func _build_orders_panel(sess: RefCounted, locale: String) -> void:
	for ord in sess.state.blacksmith.get("active_orders", []):
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label(("특별 주문: %s (+%d 이상)" % [str(ord["target_subtype"]), int(ord["min_enhance"])]) if locale == "ko" else ("Order: %s (+%d+)" % [str(ord["target_subtype"]), int(ord["min_enhance"])]), 24, UIStyleScript.COL_GOLD, false, true))
		v.add_child(UIStyleScript.make_label("보상: %d G · 명성 +%d" % [int(ord["reward_gold"]), int(ord["reward_fame"])], 21, UIStyleScript.COL_PARCHMENT))
		var btn := UIStyleScript.make_button("납품" if locale == "ko" else "Deliver", true, 108, 24)
		btn.custom_minimum_size = Vector2(160, 108)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		var oid: String = str(ord["id"])
		btn.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.fulfill_special_order(oid)
			_last_feedback = "특별 주문 납품 완료!" if bool(r["ok"]) else ("조건에 맞는 장비가 부족합니다 (%s)" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		h.add_child(btn)
		_content_box.add_child(c)
