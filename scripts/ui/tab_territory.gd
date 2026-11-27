class_name TabTerritoryView
extends VBoxContainer

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")
const LivingRealmCanvasScript = preload("res://scenes/world/living_realm_canvas.gd")

var _world_canvas: LivingRealmCanvas
var _subtab_bar: HBoxContainer
var _content: VBoxContainer
var _subtab: String = "buildings" # buildings | kingdom | research | managers
var _admire_mode: bool = false
var _feedback: String = ""

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	_world_canvas = LivingRealmCanvasScript.new()
	add_child(_world_canvas)
	_subtab_bar = HBoxContainer.new()
	_subtab_bar.add_theme_constant_override("separation", 10)
	add_child(_subtab_bar)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	add_child(_content)

func refresh() -> void:
	var sess: RefCounted = GameApp.session
	var locale: String = sess.loc.get_locale()
	var snap: Dictionary = sess.territory.get_visual_world_snapshot()
	_world_canvas.update_snapshot(snap, locale)
	_world_canvas.custom_minimum_size = Vector2(0, 780 if _admire_mode else 430)

	for c in _subtab_bar.get_children():
		c.queue_free()
	var tabs := [
		["buildings", "마을·건설" if locale == "ko" else "Build"],
		["kingdom", "왕국·정책" if locale == "ko" else "Kingdom"],
		["research", "연구 트리" if locale == "ko" else "Research"],
		["managers", "관리자·단계" if locale == "ko" else "Managers"],
	]
	for p in tabs:
		var btn := UIStyleScript.make_button(str(p[1]), _subtab == str(p[0]), 96, 21)
		var k: String = str(p[0])
		btn.pressed.connect(func(): AudioManager.play_sfx("ui_click"); _subtab = k; _admire_mode = false; refresh())
		_subtab_bar.add_child(btn)

	for c in _content.get_children():
		c.queue_free()
	var admire_btn := UIStyleScript.make_button(("영토 감상 모드 해제" if _admire_mode else "살아있는 영토 감상 모드") if locale == "ko" else ("Exit Admire Mode" if _admire_mode else "Admire Living World"), _admire_mode, 96, 22)
	admire_btn.pressed.connect(func(): _admire_mode = not _admire_mode; refresh())
	_content.add_child(admire_btn)
	if _admire_mode:
		return

	if not _feedback.is_empty():
		var fc := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 12)
		fc.add_child(UIStyleScript.make_label(_feedback, 22, UIStyleScript.COL_GOLD, false, true))
		_content.add_child(fc)

	match _subtab:
		"buildings": _build_construction(sess, locale)
		"kingdom": _build_kingdom(sess, locale)
		"research": _build_research(sess, locale)
		"managers": _build_managers_and_stages(sess, locale)

func _build_construction(sess: RefCounted, locale: String) -> void:
	# Existing buildings upgrades
	for inst_id in (sess.state.territory["buildings"] as Dictionary).keys():
		var inst: Dictionary = sess.state.territory["buildings"][inst_id]
		var bdef: Dictionary = sess.catalog.get_building_def(str(inst["building_id"]))
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		c.add_child(h)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(92, 92)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = AssetRegistry.get_texture(str(bdef.get("icon_path", "res://assets/art/buildings/bld_village.png")))
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label("%s · Lv.%d" % [sess.loc.t(str(bdef.get("name_key", inst["building_id"]))), int(inst["level"])], 24, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("건설 중..." if bool(inst.get("under_construction", false)) else "운영 중 · 자원 및 보너스 생산", 20, UIStyleScript.COL_SUCCESS))
		var ub := UIStyleScript.make_button("증축" if locale == "ko" else "Upgrade", true, 100, 22)
		ub.custom_minimum_size = Vector2(150, 100)
		ub.size_flags_horizontal = Control.SIZE_SHRINK_END
		var key: String = str(inst_id)
		ub.pressed.connect(func():
			var r: Dictionary = sess.territory.upgrade_building(key)
			_feedback = "건축물 증축 완료!" if bool(r["ok"]) else ("증축 불가: %s" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		h.add_child(ub)
		_content.add_child(c)

	# Available new buildings
	var cur_stage: int = int(sess.state.stages["current_stage"])
	var shown: int = 0
	for bdef in sess.catalog.get_catalog_list("buildings"):
		var bid: String = str(bdef["id"])
		var already: bool = false
		for inst_id in (sess.state.territory["buildings"] as Dictionary).keys():
			if str(sess.state.territory["buildings"][inst_id]["building_id"]) == bid:
				already = true
				break
		if already:
			continue
		if shown >= 8:
			break
		shown += 1
		var req_st: int = int(bdef.get("unlock_stage", 1))
		var locked: bool = req_st > cur_stage
		var c := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN if locked else UIStyleScript.COL_SLATE, UIStyleScript.COL_LOCKED if locked else UIStyleScript.COL_STEEL)
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label(sess.loc.t(str(bdef["name_key"])) + (" [잠김 · %d단계 해금]" % req_st if locked else ""), 23, UIStyleScript.COL_LOCKED if locked else UIStyleScript.COL_GOLD, false, true))
		var bcost_parts: Array[String] = []
		var bc: Dictionary = bdef.get("build_cost", {})
		for ck in bc.keys():
			bcost_parts.append("%s %d" % [sess.loc.t("res_" + str(ck)), int(round(float(bc[ck])))])
		v.add_child(UIStyleScript.make_label(("비용: " if locale == "ko" else "Cost: ") + " · ".join(bcost_parts), 20, UIStyleScript.COL_PARCHMENT))
		var bb := UIStyleScript.make_button("건설" if locale == "ko" else "Build", not locked, 100, 22)
		bb.disabled = locked
		bb.custom_minimum_size = Vector2(150, 100)
		bb.size_flags_horizontal = Control.SIZE_SHRINK_END
		bb.pressed.connect(func():
			var r: Dictionary = sess.territory.start_construction(bid, "ironhearth_village")
			_feedback = "건설 착공!" if bool(r["ok"]) else ("자원 부족: %s" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		h.add_child(bb)
		_content.add_child(c)

func _build_kingdom(sess: RefCounted, locale: String) -> void:
	var spec: Dictionary = sess.territory.compute_national_specialization()
	var card := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.COL_GOLD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(UIStyleScript.make_label("국가 통치 · 외교 · 법률 · 국보 지정" if locale == "ko" else "Kingdom Governance · Diplomacy · Laws · Treasures", 25, UIStyleScript.COL_GOLD, true))
	v.add_child(UIStyleScript.make_label(
		"군사력 %.0f · 위신 %.0f · 국보 %d점 · 국가 성향: %s" % [
			float(sess.state.territory["army_power"]), float(sess.state.territory["kingdom_prestige"]),
			(sess.state.territory["national_treasures"] as Array).size(), str(spec["primary"])
		], 22, UIStyleScript.COL_IVORY
	))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var b_law := UIStyleScript.make_button("장인 길드 칙령 제정" if locale == "ko" else "Enact Guild Charter", true, 108, 21)
	b_law.pressed.connect(func():
		var r: Dictionary = sess.territory.enact_law("law_artisan_guild_charter")
		_feedback = "왕국 법률 제정 완료!" if bool(r["ok"]) else str(r["code"])
		GameApp.mark_ui_dirty()
	)
	var b_dip := UIStyleScript.make_button("은빛 왕국 외교 사절" if locale == "ko" else "Send Diplomatic Gift", false, 108, 21)
	b_dip.pressed.connect(func():
		var r: Dictionary = sess.territory.diplomacy_action("silvercrown_realm", "send_gift")
		_feedback = "외교 우호도 상승!" if bool(r["ok"]) else str(r["code"])
		GameApp.mark_ui_dirty()
	)
	row.add_child(b_law)
	row.add_child(b_dip)
	_content.add_child(card)

func _build_research(sess: RefCounted, locale: String) -> void:
	var active: Dictionary = sess.state.world.get("active_research", {})
	var comp: Dictionary = sess.state.world.get("completed_research", {})
	var head := UIStyleScript.make_card()
	head.add_child(UIStyleScript.make_label(
		("완료 연구: %d / 108 · 진행 중: %s" % [comp.size(), str(active.get("id", "없음"))]) if locale == "ko"
		else ("Completed Research: %d / 108 · Active: %s" % [comp.size(), str(active.get("id", "None"))]),
		23, UIStyleScript.COL_INFO, false, true
	))
	_content.add_child(head)

	var shown: int = 0
	for rdef in sess.catalog.get_catalog_list("research"):
		var rid: String = str(rdef["id"])
		if bool(comp.get(rid, false)):
			continue
		var prereqs_met: bool = true
		for pr in rdef.get("prerequisites", []):
			if not bool(comp.get(str(pr), false)):
				prereqs_met = false
				break
		if not prereqs_met:
			continue
		if shown >= 6:
			break
		shown += 1
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label(sess.loc.t(str(rdef["name_key"])), 23, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("비용: %s" % str(rdef.get("cost", {})), 20, UIStyleScript.COL_PARCHMENT))
		var rb := UIStyleScript.make_button("연구" if locale == "ko" else "Study", true, 100, 22)
		rb.custom_minimum_size = Vector2(145, 100)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_END
		rb.pressed.connect(func():
			var r: Dictionary = sess.world.start_research(rid)
			_feedback = "연구 시작!" if bool(r["ok"]) else ("자원 부족: %s" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		h.add_child(rb)
		_content.add_child(c)

func _build_managers_and_stages(sess: RefCounted, locale: String) -> void:
	# Next Stage Compound Unlock Progress Card
	var cur_st: int = int(sess.state.stages["current_stage"])
	if cur_st < 11:
		var prog: Dictionary = sess.stages.get_unlock_progress(cur_st + 1)
		var sc := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.COL_GOLD)
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 6)
		sc.add_child(sv)
		sv.add_child(UIStyleScript.make_label("다음 시대 해금 진행도 (Stage %d → %d)" % [cur_st, cur_st + 1], 24, UIStyleScript.COL_GOLD, true))
		for cond in prog.get("conditions", []):
			var mark: String = "✓" if bool(cond["met"]) else "○"
			sv.add_child(UIStyleScript.make_label("%s %s: %.0f / %.0f" % [mark, str(cond["metric"]), float(cond["current"]), float(cond["target"])], 21, UIStyleScript.COL_SUCCESS if bool(cond["met"]) else UIStyleScript.COL_PARCHMENT))
		_content.add_child(sc)

	# 8 Automation Managers
	var mgr_names := {
		"forge_manager": "대장간 관리자", "guild_manager": "길드 관리자",
		"caravan_manager": "상단 관리자", "hospital_manager": "병원 관리자",
		"construction_manager": "건설 관리자", "resource_manager": "자원 관리자",
		"treasury_manager": "재무 관리자", "chancellor": "국가 재상",
	}
	for mid in mgr_names.keys():
		var mrec: Dictionary = sess.state.automation["managers"].get(mid, {})
		var hired: bool = bool(mrec.get("hired", false))
		var en: bool = bool(mrec.get("enabled", false))
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		c.add_child(h)
		var pt := TextureRect.new()
		pt.custom_minimum_size = Vector2(84, 84)
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture = AssetRegistry.get_texture("res://assets/art/npcs/npc_%s.png" % mid)
		h.add_child(pt)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label(str(mgr_names[mid]), 23, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("상태: " + (("자동화 ON" if en else "일시중지") if hired else "미고용"), 20, UIStyleScript.COL_SUCCESS if (hired and en) else UIStyleScript.COL_LOCKED))
		var btn := UIStyleScript.make_button(("중단" if en else "재개") if hired else "고용", not hired, 96, 21)
		btn.custom_minimum_size = Vector2(150, 96)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		var key: String = str(mid)
		btn.pressed.connect(func():
			if hired:
				sess.automation.configure_manager(key, {"enabled": not en})
			else:
				var r: Dictionary = sess.automation.hire_manager(key)
				_feedback = "관리자 고용 완료!" if bool(r["ok"]) else ("골드 부족: %s" % str(r["code"]))
			GameApp.mark_ui_dirty()
		)
		h.add_child(btn)
		_content.add_child(c)
