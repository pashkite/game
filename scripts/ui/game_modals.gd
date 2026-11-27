class_name GameModals
extends Control

const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")

var _dim: ColorRect
var _panel: PanelContainer
var _scroll_box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.05, 0.06, 0.08, 0.82)
	add_child(_dim)

	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 44)
	mc.add_theme_constant_override("margin_right", 44)
	mc.add_theme_constant_override("margin_top", 140)
	mc.add_theme_constant_override("margin_bottom", 140)
	add_child(mc)

	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(UIStyleScript.COL_CHARCOAL, UIStyleScript.COL_GOLD, 20, 4, 24))
	mc.add_child(_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(sc)

	_scroll_box = VBoxContainer.new()
	_scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_box.add_theme_constant_override("separation", 16)
	sc.add_child(_scroll_box)

func close_modal() -> void:
	visible = false
	for c in _scroll_box.get_children():
		c.queue_free()

func _open_clean() -> void:
	for c in _scroll_box.get_children():
		c.queue_free()
	visible = true

func _domain_label(dom: String, locale: String) -> String:
	var ko_map := {
		"blacksmith": "대장간·제련", "adventurer": "모험가·길드", "caravan": "상단·무역",
		"hospital": "병원·의료", "territory": "영토·도시", "kingdom": "국가·왕국",
		"0": "대장간·제련", "1": "모험가·길드", "2": "상단·무역",
		"3": "병원·의료", "4": "영토·도시", "5": "국가·왕국",
	}
	var en_map := {
		"blacksmith": "Blacksmith", "adventurer": "Adventurers", "caravan": "Caravan & Trade",
		"hospital": "Hospital & Care", "territory": "Territory & City", "kingdom": "Kingdom & Empire",
		"0": "Blacksmith", "1": "Adventurers", "2": "Caravan & Trade",
		"3": "Hospital & Care", "4": "Territory & City", "5": "Kingdom & Empire",
	}
	return str(ko_map.get(dom, dom)) if locale == "ko" else str(en_map.get(dom, dom.capitalize()))

func _tier_label(tier: String, locale: String) -> String:
	if locale != "ko":
		return tier.to_upper()
	var tmap := {"silver": "실버", "gold": "골드", "prism": "프리즘", "mythic": "신화"}
	return str(tmap.get(tier, tier.to_upper()))

func show_augment_offer(offer: Dictionary) -> void:
	_open_clean()
	var sess: RefCounted = GameApp.session
	var locale: String = sess.loc.get_locale()
	_scroll_box.add_child(UIStyleScript.make_label("✦ " + sess.loc.t("lbl_augment_title"), 34, UIStyleScript.COL_GOLD, true))
	var dom_lbl: String = _domain_label(str(offer.get("domain", "blacksmith")), locale)
	var sub_txt: String = ("분야: %s — 아래 3종의 증강 중 1개를 선택하세요." % dom_lbl) if locale == "ko" else ("Domain: %s — Choose 1 of 3 augments below." % dom_lbl)
	_scroll_box.add_child(UIStyleScript.make_label(sub_txt, 22, UIStyleScript.COL_PARCHMENT))

	var offer_id: String = str(offer.get("offer_id", ""))
	for aid_var in offer.get("choices", []):
		var aid: String = str(aid_var)
		var adef: Dictionary = sess.catalog.get_augment_def(aid)
		var tier: String = str(adef.get("tier", "silver"))
		var col: Color = UIStyleScript.AUGMENT_TIER_COLORS.get(tier, UIStyleScript.COL_GOLD)
		var card := UIStyleScript.make_card(UIStyleScript.COL_SLATE, col, 16)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		card.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		v.add_child(h)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(92, 92)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = AssetRegistry.get_texture(str(adef.get("icon_path", "")))
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(UIStyleScript.make_label("[%s] %s" % [_tier_label(tier, locale), sess.loc.t(str(adef.get("name_key", aid)))], 26, col, true))
		tv.add_child(UIStyleScript.make_label(sess.loc.t(str(adef.get("desc_key", ""))), 22, UIStyleScript.COL_IVORY))
		var pick_btn := UIStyleScript.make_button("이 증강 선택" if locale == "ko" else "Select Augment", true, 108, 24)
		pick_btn.pressed.connect(func():
			AudioManager.play_sfx("level_up")
			sess.augments.select_augment(offer_id, aid)
			GameApp.save_now()
			GameApp.mark_ui_dirty()
			close_modal()
		)
		v.add_child(pick_btn)
		_scroll_box.add_child(card)

func show_offline_report(report: Dictionary) -> void:
	_open_clean()
	var sess: RefCounted = GameApp.session
	var locale: String = sess.loc.get_locale()
	var hrs: float = float(report.get("simulated_sec", 0)) / 3600.0
	_scroll_box.add_child(UIStyleScript.make_label(sess.loc.t("lbl_offline_title"), 34, UIStyleScript.COL_GOLD, true))
	_scroll_box.add_child(UIStyleScript.make_label(sess.loc.fmt("lbl_offline_summary", {"hours": "%.1f" % hrs}), 24, UIStyleScript.COL_IVORY))
	var deltas: Dictionary = report.get("deltas", {})
	var acts: Dictionary = report.get("activities", {})
	var g_bn: BigNumber = BigNumberScript.coerce(deltas.get("gold", BigNumberScript.zero()))
	var m_bn: BigNumber = BigNumberScript.coerce(deltas.get("minerals", BigNumberScript.zero()))
	_scroll_box.add_child(UIStyleScript.make_label("획득 골드: +%s G · 광물: +%s" % [g_bn.format(locale), m_bn.format(locale)], 24, UIStyleScript.COL_SUCCESS, false, true))
	_scroll_box.add_child(UIStyleScript.make_label("제작 %d · 탐험 %d · 무역 %d · 치료 %d · 연구 %d" % [
		int(acts.get("crafted", 0)), int(acts.get("expeditions", 0)), int(acts.get("trades", 0)),
		int(acts.get("healed", 0)), int(acts.get("research", 0))
	], 22, UIStyleScript.COL_PARCHMENT))
	var close_b := UIStyleScript.make_button("보상 수령 및 복귀" if locale == "ko" else "Claim & Resume", true, 120, 26)
	close_b.pressed.connect(close_modal)
	_scroll_box.add_child(close_b)

func show_quests_and_chronicle() -> void:
	_open_clean()
	var sess: RefCounted = GameApp.session
	var locale: String = sess.loc.get_locale()
	_scroll_box.add_child(UIStyleScript.make_label("퀘스트 · 업적 · 국가 연대기" if locale == "ko" else "Quests · Achievements · Chronicle", 32, UIStyleScript.COL_GOLD, true))
	for qid in (sess.state.world["active_quests"] as Dictionary).keys():
		var q: Dictionary = sess.state.world["active_quests"][qid]
		var qdef: Dictionary = sess.catalog.get_quest_def(str(qid))
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label(sess.loc.t(str(qdef.get("name_key", qid))), 23, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("진행: %d / %d" % [int(q["progress"]), int(q["target"])], 20, UIStyleScript.COL_PARCHMENT))
		if bool(q.get("completed", false)) and not bool(q.get("claimed", false)):
			var cb := UIStyleScript.make_button("수령" if locale == "ko" else "Claim", true, 96, 22)
			cb.custom_minimum_size = Vector2(140, 96)
			cb.size_flags_horizontal = Control.SIZE_SHRINK_END
			var key: String = str(qid)
			cb.pressed.connect(func(): sess.world.claim_quest(key); show_quests_and_chronicle())
			h.add_child(cb)
		_scroll_box.add_child(c)

	_scroll_box.add_child(UIStyleScript.make_label("달성 업적: %d / 108" % (sess.state.world["unlocked_achievements"] as Dictionary).size(), 24, UIStyleScript.COL_SUCCESS, false, true))
	var chron: Array = sess.state.world.get("chronicle", [])
	_scroll_box.add_child(UIStyleScript.make_label("국가 연대기 기록 (%d건)" % chron.size(), 24, UIStyleScript.COL_GOLD, true))
	for i in range(maxi(0, chron.size() - 6), chron.size()):
		var ch: Dictionary = chron[i]
		_scroll_box.add_child(UIStyleScript.make_label("제%d년 — %s" % [int(ch.get("year", 1)), sess.loc.t(str(ch.get("title_key", "")))], 21, UIStyleScript.COL_PARCHMENT))

	var close_b := UIStyleScript.make_button("닫기" if locale == "ko" else "Close", false, 108, 24)
	close_b.pressed.connect(close_modal)
	_scroll_box.add_child(close_b)

func show_settings_and_saves() -> void:
	_open_clean()
	var sess: RefCounted = GameApp.session
	var locale: String = sess.loc.get_locale()
	_scroll_box.add_child(UIStyleScript.make_label("설정 · 저장 관리 · 접근성 · 가문 계승" if locale == "ko" else "Settings · Saves · Accessibility · Legacy", 30, UIStyleScript.COL_GOLD, true))

	# Language toggle (KO / EN)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 12)
	var b_ko := UIStyleScript.make_button("한국어", locale == "ko", 108, 24)
	b_ko.pressed.connect(func(): GameApp.set_locale("ko"); show_settings_and_saves())
	var b_en := UIStyleScript.make_button("English", locale == "en", 108, 24)
	b_en.pressed.connect(func(): GameApp.set_locale("en"); show_settings_and_saves())
	lrow.add_child(b_ko)
	lrow.add_child(b_en)
	_scroll_box.add_child(lrow)

	# BGM / SFX Volume Sliders
	for pair in [["bgm_volume", "배경 음악 음량 (BGM)"], ["sfx_volume", "효과음 음량 (SFX)"]]:
		var key: String = str(pair[0])
		_scroll_box.add_child(UIStyleScript.make_label(str(pair[1]), 22, UIStyleScript.COL_IVORY))
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.custom_minimum_size = Vector2(0, 48)
		sl.value = float(SettingsManager.current.get(key, 0.8))
		sl.value_changed.connect(func(v: float):
			sess.state.settings[key] = v
			SettingsManager.update_setting(key, v)
		)
		_scroll_box.add_child(sl)

	# Accessibility & Performance toggles (Reduced VFX, Battery Saver, 30/60 FPS)
	var rvfx: bool = bool(SettingsManager.current.get("reduced_vfx", false))
	var b_rvfx := UIStyleScript.make_button("시각효과·화면흔들림 줄이기: " + ("ON" if rvfx else "OFF"), rvfx, 100, 22)
	b_rvfx.pressed.connect(func(): sess.state.settings["reduced_vfx"] = not rvfx; SettingsManager.update_setting("reduced_vfx", not rvfx); show_settings_and_saves())
	_scroll_box.add_child(b_rvfx)

	var bsav: bool = bool(SettingsManager.current.get("battery_saver", false))
	var b_bsav := UIStyleScript.make_button("절전 모드 (30 FPS / 경량 셰이더): " + ("ON" if bsav else "OFF"), bsav, 100, 22)
	b_bsav.pressed.connect(func(): sess.state.settings["battery_saver"] = not bsav; SettingsManager.update_setting("battery_saver", not bsav); show_settings_and_saves())
	_scroll_box.add_child(b_bsav)

	# Save / Backup / Export
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	var b_save := UIStyleScript.make_button("수동 저장" if locale == "ko" else "Save Now", true, 108, 23)
	b_save.pressed.connect(func(): GameApp.save_now(); show_settings_and_saves())
	var b_exp := UIStyleScript.make_button("저장 문자열 복사" if locale == "ko" else "Export Save", false, 108, 22)
	b_exp.pressed.connect(func():
		var s: String = sess.saves.export_slot(sess.active_slot)
		DisplayServer.clipboard_set(s)
	)
	srow.add_child(b_save)
	srow.add_child(b_exp)
	_scroll_box.add_child(srow)

	var close_b := UIStyleScript.make_button("닫기" if locale == "ko" else "Close", false, 108, 24)
	close_b.pressed.connect(close_modal)
	_scroll_box.add_child(close_b)
