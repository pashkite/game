class_name TabAdventureView
extends VBoxContainer

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")
const BattleArenaCanvasScript = preload("res://scenes/world/battle_arena_canvas.gd")

var _arena: BattleArenaCanvas
var _subtab_bar: HBoxContainer
var _content: VBoxContainer
var _subtab: String = "expedition" # expedition | roster | recruit
var _combat_speed: int = 1
var _feedback: String = ""

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	_arena = BattleArenaCanvasScript.new()
	add_child(_arena)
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

	# Update Battle Arena Canvas
	var p1: Array = sess.state.guild["parties"].get("party_1", [])
	var party_classes: Array = []
	for aid in p1:
		var adv: Dictionary = sess.state.guild["adventurers"].get(str(aid), {})
		if not adv.is_empty():
			party_classes.append(str(adv.get("class_id", "warrior")))
	_arena.show_battle(party_classes, "", sess.state.guild.get("last_combat_report", {}), locale)

	for c in _subtab_bar.get_children():
		c.queue_free()
	for pair in [["expedition", "던전·원정" if locale == "ko" else "Expedition"], ["roster", "모험가·파티" if locale == "ko" else "Roster"], ["recruit", "길드 고용" if locale == "ko" else "Recruit"]]:
		var btn := UIStyleScript.make_button(str(pair[1]), _subtab == str(pair[0]), 96, 23)
		var k: String = str(pair[0])
		btn.pressed.connect(func(): AudioManager.play_sfx("ui_click"); _subtab = k; refresh())
		_subtab_bar.add_child(btn)

	for c in _content.get_children():
		c.queue_free()

	if not _feedback.is_empty():
		var fc := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 12)
		fc.add_child(UIStyleScript.make_label(_feedback, 22, UIStyleScript.COL_GOLD, false, true))
		_content.add_child(fc)

	match _subtab:
		"expedition": _build_expeditions(sess, locale)
		"roster": _build_roster(sess, locale)
		"recruit": _build_recruit(sess, locale)

func _build_expeditions(sess: RefCounted, locale: String) -> void:
	# Combat speed toggle & Active Expeditions
	var ctrl := UIStyleScript.make_card()
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	ctrl.add_child(cv)
	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 10)
	cv.add_child(spd_row)
	var spd_lbl := UIStyleScript.make_label("전투 배속:" if locale == "ko" else "Speed:", 23, UIStyleScript.COL_IVORY, false, true)
	spd_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	spd_lbl.custom_minimum_size = Vector2(148, 0)
	spd_row.add_child(spd_lbl)
	for sp in [1, 2, 4]:
		var sb := UIStyleScript.make_button("%dx" % sp, _combat_speed == sp, 88, 22)
		sb.pressed.connect(func(): _combat_speed = sp; SettingsManager.update_setting("combat_speed", sp); refresh())
		spd_row.add_child(sb)

	var active: Array = sess.state.guild.get("active_expeditions", [])
	cv.add_child(UIStyleScript.make_label(
		("진행 중 원정: %d건 · 누적 완수: %d회" % [active.size(), int(sess.state.guild.get("expeditions_completed", 0))]) if locale == "ko"
		else ("Active Expeditions: %d · Completed: %d" % [active.size(), int(sess.state.guild.get("expeditions_completed", 0))]),
		22, UIStyleScript.COL_PARCHMENT
	))
	_content.add_child(ctrl)

	# Show top 6 unlocked Dungeons + Boss Raid option
	var dlist: Array = sess.catalog.get_catalog_list("dungeons")
	for i in range(mini(6, dlist.size())):
		var dng: Dictionary = dlist[i]
		var card := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label("%s (Tier %d)" % [sess.loc.t(str(dng["name_key"])), int(dng["tier"])], 24, UIStyleScript.COL_IVORY, false, true))
		var loc_drops: Array[String] = []
		for dm in dng.get("drop_materials", []):
			loc_drops.append(sess.loc.t("mat_" + str(dm) + "_name"))
		v.add_child(UIStyleScript.make_label(("전리품: " if locale == "ko" else "Drops: ") + ", ".join(loc_drops), 20, UIStyleScript.COL_PARCHMENT))
		var dbtn := UIStyleScript.make_button("탐험 파견" if locale == "ko" else "Explore", true, 108, 23)
		dbtn.custom_minimum_size = Vector2(180, 108)
		dbtn.size_flags_horizontal = Control.SIZE_SHRINK_END
		var did: String = str(dng["id"])
		dbtn.pressed.connect(func():
			var r: Dictionary = sess.guild.dispatch_party("party_1", "dungeon_explore", did, false)
			_feedback = "원정대 출격!" if bool(r["ok"]) else ("출격 불가: %s" % str(r["code"]))
			if bool(r["ok"]): sess.tutorial.notify_action("dispatch_expedition")
			GameApp.mark_ui_dirty()
		)
		h.add_child(dbtn)
		_content.add_child(card)

func _build_roster(sess: RefCounted, locale: String) -> void:
	var roster: Dictionary = sess.state.guild.get("adventurers", {})
	if roster.is_empty():
		var c := UIStyleScript.make_card()
		c.add_child(UIStyleScript.make_label("고용된 모험가가 없습니다. '길드 고용' 탭에서 첫 모험가를 영입하세요!" if locale == "ko" else "No adventurers recruited yet. Visit Recruit!", 24, UIStyleScript.COL_WARNING))
		_content.add_child(c)
		return
	for aid in roster.keys():
		var adv: Dictionary = roster[aid]
		var card := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var pt := TextureRect.new()
		pt.custom_minimum_size = Vector2(104, 104)
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture = AssetRegistry.get_texture(str(adv.get("portrait_path", "res://assets/art/characters/portrait_warrior.png")))
		h.add_child(pt)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var aff: int = int(adv.get("affliction", 0))
		var status_txt: String = "건강" if aff == 0 else ("상태이상 #%d (치료 필요)" % aff)
		v.add_child(UIStyleScript.make_label("%s · Lv.%d (%s)" % [str(adv["name"]), int(adv["level"]), str(adv["class_id"])], 25, UIStyleScript.COL_GOLD, false, true))
		v.add_child(UIStyleScript.make_label("출신: %s · 성격: %s · 충성도 %.0f · %s" % [str(adv["origin"]), str(adv["personality"]), float(adv["loyalty"]), status_txt], 20, UIStyleScript.COL_PARCHMENT))
		var eq_btn := UIStyleScript.make_button("최상 장비 지급" if locale == "ko" else "Equip Best", false, 108, 21)
		eq_btn.custom_minimum_size = Vector2(195, 108)
		eq_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		var adv_key: String = str(aid)
		eq_btn.pressed.connect(func():
			for it in sess.state.inventory:
				if str(it.get("equipped_by", "")).is_empty():
					sess.guild.equip_item(adv_key, "weapon", str(it["uuid"]))
					sess.tutorial.notify_action("equip_adventurer")
					_feedback = "장비를 모험가에게 지급했습니다!"
					break
			GameApp.mark_ui_dirty()
		)
		h.add_child(eq_btn)
		_content.add_child(card)

func _build_recruit(sess: RefCounted, locale: String) -> void:
	for cand in sess.state.guild.get("candidates", []):
		var card := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var pt := TextureRect.new()
		pt.custom_minimum_size = Vector2(96, 96)
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture = AssetRegistry.get_texture(str(cand.get("portrait_path", "")))
		h.add_child(pt)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label("%s · ★%d (%s)" % [str(cand["name"]), int(cand["grade"]), str(cand["class_id"])], 24, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("출신: %s · 계약금: %d G" % [str(cand["origin"]), int(cand.get("hire_cost", 150))], 21, UIStyleScript.COL_PARCHMENT))
		var btn := UIStyleScript.make_button("고용" if locale == "ko" else "Hire", true, 108, 24)
		btn.custom_minimum_size = Vector2(150, 108)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		var cid: String = str(cand["candidate_id"])
		btn.pressed.connect(func():
			var r: Dictionary = sess.guild.recruit_adventurer(cid)
			_feedback = "모험가 영입 완료!" if bool(r["ok"]) else ("고용 실패: %s" % str(r["code"]))
			if bool(r["ok"]): sess.tutorial.notify_action("recruit_adventurer")
			GameApp.mark_ui_dirty()
		)
		h.add_child(btn)
		_content.add_child(card)
