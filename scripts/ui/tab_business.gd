class_name TabBusinessView
extends VBoxContainer

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const BigNumberScript = preload("res://core/foundation/big_number.gd")
const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")

var _subtab_bar: HBoxContainer
var _content: VBoxContainer
var _subtab: String = "caravan" # caravan | map | hospital | patients
var _feedback: String = ""

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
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

	for c in _subtab_bar.get_children():
		c.queue_free()
	for pair in [["caravan", "상단" if locale == "ko" else "Caravan"], ["map", "무역 지도" if locale == "ko" else "Trade Map"], ["hospital", "병원" if locale == "ko" else "Hospital"], ["patients", "환자 목록" if locale == "ko" else "Patients"]]:
		var btn := UIStyleScript.make_button(str(pair[1]), _subtab == str(pair[0]), 96, 22)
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
		"caravan": _build_caravan(sess, locale)
		"map": _build_trade_map(sess, locale)
		"hospital": _build_hospital(sess, locale)
		"patients": _build_patients(sess, locale)

func _build_caravan(sess: RefCounted, locale: String) -> void:
	var cv: Dictionary = sess.state.caravan
	var tier_names := {1: "수레", 2: "마차", 3: "무역선", 4: "마법 운송함"}
	var card := UIStyleScript.make_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(UIStyleScript.make_label(
		("상단 운송: %s (Tier %d) · 상인 %d명 · 운행 중 %d건 · 누적 %d회" % [str(tier_names.get(int(cv["transport_tier"]), "수레")), int(cv["transport_tier"]), (cv["merchants"] as Array).size(), (cv["active_trips"] as Array).size(), int(cv["trades_completed"])]) if locale == "ko"
		else ("Caravan Tier %d · Merchants %d · Active %d · Completed %d" % [int(cv["transport_tier"]), (cv["merchants"] as Array).size(), (cv["active_trips"] as Array).size(), int(cv["trades_completed"])]),
		24, UIStyleScript.COL_GOLD, false, true
	))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var b_disp := UIStyleScript.make_button("상단 파견 (300G)" if locale == "ko" else "Send Caravan (300G)", true, 112, 23)
	b_disp.pressed.connect(func():
		var r: Dictionary = sess.caravan.dispatch_caravan("city_silvercrown", {"good_id": "steel_blades", "budget_gold": 300})
		_feedback = "은빛 왕도로 상단 파견!" if bool(r["ok"]) else ("파견 실패: %s" % str(r["code"]))
		GameApp.mark_ui_dirty()
	)
	var b_upg := UIStyleScript.make_button("운송 수단 강화" if locale == "ko" else "Upgrade Vehicle", false, 112, 22)
	b_upg.pressed.connect(func():
		var r: Dictionary = sess.caravan.upgrade_transport()
		_feedback = "운송 수단 업그레이드!" if bool(r["ok"]) else ("비용 부족: %s" % str(r["code"]))
		GameApp.mark_ui_dirty()
	)
	row.add_child(b_disp)
	row.add_child(b_upg)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	v.add_child(row2)
	var b_merch := UIStyleScript.make_button("상인 고용" if locale == "ko" else "Hire Merchant", false, 108, 22)
	b_merch.pressed.connect(func():
		var r: Dictionary = sess.caravan.hire_merchant()
		_feedback = "상인 고용 완료!" if bool(r["ok"]) else str(r["code"])
		GameApp.mark_ui_dirty()
	)
	var auto_on: bool = bool(cv["automation"].get("enabled", false))
	var b_auto := UIStyleScript.make_button(("상단 자동화: " + ("ON" if auto_on else "OFF")) if locale == "ko" else ("Auto Trade: " + ("ON" if auto_on else "OFF")), auto_on, 108, 22)
	b_auto.pressed.connect(func():
		sess.caravan.set_automation({"enabled": not auto_on})
		GameApp.mark_ui_dirty()
	)
	row2.add_child(b_merch)
	row2.add_child(b_auto)
	_content.add_child(card)

func _build_trade_map(sess: RefCounted, locale: String) -> void:
	var map_card := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 4)
	var mtr := TextureRect.new()
	mtr.custom_minimum_size = Vector2(0, 340)
	mtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mtr.texture = AssetRegistry.get_texture("res://assets/art/backgrounds/bg_trade_map.png")
	map_card.add_child(mtr)
	_content.add_child(map_card)

	var cities: Array = sess.catalog.get_catalog_list("trade_cities")
	for i in range(mini(6, cities.size())):
		var ct: Dictionary = cities[i]
		var cid: String = str(ct["id"])
		var pm: Dictionary = sess.state.caravan["market_prices"].get(cid, {})
		var mult: float = float(pm.get("steel_blades", 1.10))
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label("%s (Tier %d)" % [sess.loc.t(str(ct["name_key"])), int(ct["tier"])], 23, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("강철검 시세 배율: %.2fx" % mult if locale == "ko" else "Steel Blades Price: %.2fx" % mult, 21, UIStyleScript.COL_SUCCESS if mult >= 1.15 else UIStyleScript.COL_PARCHMENT))
		var b := UIStyleScript.make_button("지점 설립" if locale == "ko" else "Open Branch", false, 96, 21)
		b.custom_minimum_size = Vector2(165, 96)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.pressed.connect(func():
			var r: Dictionary = sess.caravan.open_overseas_branch(cid)
			_feedback = "해외 지점 설립!" if bool(r["ok"]) else str(r["code"])
			GameApp.mark_ui_dirty()
		)
		h.add_child(b)
		_content.add_child(c)

func _build_hospital(sess: RefCounted, locale: String) -> void:
	var hst: Dictionary = sess.state.hospital
	var macro: Dictionary = sess.hospital.get_macro_bonuses()
	var card := UIStyleScript.make_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(UIStyleScript.make_label("왕립 의료원 경영 현황" if locale == "ko" else "Medical Hospital Tycoon", 26, UIStyleScript.COL_SUCCESS, true))
	v.add_child(UIStyleScript.make_label(
		("병상 %d · 수술실 Lv.%d · 재활실 Lv.%d · 의사 %d / 사제 %d / 연금술사 %d" % [
			int(hst["beds_capacity"]), int(hst["surgery_level"]), int(hst["rehab_level"]),
			int(hst["staff"]["doctors"]), int(hst["staff"]["priests"]), int(hst["staff"]["alchemists"])
		]) if locale == "ko" else ("Beds %d · Surgery Lv.%d · Rehab Lv.%d · Staff %d/%d/%d" % [
			int(hst["beds_capacity"]), int(hst["surgery_level"]), int(hst["rehab_level"]),
			int(hst["staff"]["doctors"]), int(hst["staff"]["priests"]), int(hst["staff"]["alchemists"])
		]), 21, UIStyleScript.COL_IVORY
	))
	v.add_child(UIStyleScript.make_label(
		("회계 분리: 외부 진료 수익 %s G | 내부 치료 지출 %s G (중복 미계산)" % [
			sess.economy.ledger.get_hospital_external_revenue().format(locale),
			sess.economy.ledger.get_hospital_internal_expense().format(locale),
		]) if locale == "ko" else ("Accounting: External Rev %s G | Internal Upkeep %s G" % [
			sess.economy.ledger.get_hospital_external_revenue().format(locale),
			sess.economy.ledger.get_hospital_internal_expense().format(locale),
		]), 20, UIStyleScript.COL_INFO
	))
	v.add_child(UIStyleScript.make_label(
		"거시 효과: 모험효율 +%.0f%% · 만족도 +%.0f · 노동생산 +%.0f%% · 군사력 +%.0f%%" % [
			float(macro["adventurer_efficiency"]) * 100.0, float(macro["citizen_satisfaction"]),
			float(macro["labor_productivity"]) * 100.0, float(macro["military_power"]) * 100.0
		], 20, UIStyleScript.COL_PARCHMENT
	))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	v.add_child(r1)
	var b_bed := UIStyleScript.make_button("병상 확장" if locale == "ko" else "+2 Beds", true, 108, 22)
	b_bed.pressed.connect(func(): _feedback = "병상 확장!" if bool(sess.hospital.upgrade_ward("beds")["ok"]) else "비용 부족"; GameApp.mark_ui_dirty())
	var b_doc := UIStyleScript.make_button("의사 고용" if locale == "ko" else "Hire Doctor", false, 108, 22)
	b_doc.pressed.connect(func(): _feedback = "의료진 고용!" if bool(sess.hospital.hire_staff("doctors")["ok"]) else "비용 부족"; GameApp.mark_ui_dirty())
	var b_med := UIStyleScript.make_button("치료제 제작" if locale == "ko" else "Craft Medicine", false, 108, 22)
	b_med.pressed.connect(func(): _feedback = "약초 찜질제 제작!" if bool(sess.hospital.craft_medicine("herb_poultice", 1)["ok"]) else "약초/골드 부족"; GameApp.mark_ui_dirty())
	r1.add_child(b_bed)
	r1.add_child(b_doc)
	r1.add_child(b_med)
	_content.add_child(card)

func _build_patients(sess: RefCounted, locale: String) -> void:
	var pats: Array = sess.state.hospital.get("patients", [])
	if pats.is_empty():
		var c := UIStyleScript.make_card()
		c.add_child(UIStyleScript.make_label("현재 입원 중인 환자가 없습니다. (외부 환자 방문 또는 원정 부상 시 자동 입원)" if locale == "ko" else "No active patients currently admitted.", 23, UIStyleScript.COL_PARCHMENT))
		_content.add_child(c)
		return
	for pat in pats:
		var c := UIStyleScript.make_card()
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UIStyleScript.make_label("%s (%s)" % [str(pat["name"]), "내부 소속" if bool(pat["is_internal"]) else "외부 방문"], 24, UIStyleScript.COL_IVORY, false, true))
		v.add_child(UIStyleScript.make_label("남은 치료 시간: %.0f초 · 진단: %s" % [float(pat["remaining_sec"]), "완료" if bool(pat["diagnosed"]) else "대기"], 20, UIStyleScript.COL_PARCHMENT))
		var pid: String = str(pat["patient_id"])
		var b_em := UIStyleScript.make_button("응급 완치" if locale == "ko" else "Emergency", true, 100, 21)
		b_em.custom_minimum_size = Vector2(165, 100)
		b_em.size_flags_horizontal = Control.SIZE_SHRINK_END
		b_em.pressed.connect(func(): _feedback = "응급 치료 완료!" if bool(sess.hospital.emergency_treat(pid)["ok"]) else "자원 부족"; GameApp.mark_ui_dirty())
		h.add_child(b_em)
		_content.add_child(c)
