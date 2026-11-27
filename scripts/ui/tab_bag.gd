class_name TabBagView
extends VBoxContainer

const GameEnumsScript = preload("res://core/foundation/game_enums.gd")
const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")

const PAGE_SIZE: int = 12 # Virtualized pagination keeps active scene node count well under budget!

var _subtab_bar: HBoxContainer
var _content: VBoxContainer
var _subtab: String = "inventory" # inventory | codex | augments
var _page: int = 0
var _pending_dispose_uuid: String = ""
var _pending_dispose_mode: String = "" # sell | disassemble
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
	for p in [["inventory", "인벤토리" if locale == "ko" else "Inventory"], ["codex", "도감·세트" if locale == "ko" else "Codex/Sets"], ["augments", "증강·시너지" if locale == "ko" else "Augments"]]:
		var b := UIStyleScript.make_button(str(p[1]), _subtab == str(p[0]), 96, 22)
		var k: String = str(p[0])
		b.pressed.connect(func(): AudioManager.play_sfx("ui_click"); _subtab = k; _pending_dispose_uuid = ""; refresh())
		_subtab_bar.add_child(b)

	for c in _content.get_children():
		c.queue_free()
	if not _feedback.is_empty():
		var fc := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 12)
		fc.add_child(UIStyleScript.make_label(_feedback, 22, UIStyleScript.COL_GOLD, false, true))
		_content.add_child(fc)

	match _subtab:
		"inventory": _build_inventory(sess, locale)
		"codex": _build_codex_and_sets(sess, locale)
		"augments": _build_augments(sess, locale)

func _build_inventory(sess: RefCounted, locale: String) -> void:
	var inv: Array = sess.state.inventory
	var ov: Array = sess.state.overflow_inbox
	var head := UIStyleScript.make_card()
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	head.add_child(hv)
	hv.add_child(UIStyleScript.make_label("가방: %d / %d · 초과 보관함: %d" % [inv.size(), int(sess.state.inventory_capacity), ov.size()], 24, UIStyleScript.COL_IVORY, false, true))
	var auto_on: bool = bool(sess.state.auto_disposal_rules.get("enabled", false))
	var b_auto := UIStyleScript.make_button(("일반 장비 자동 판매: " + ("ON (소유패시브/잠금 보호)" if auto_on else "OFF")) if locale == "ko" else ("Auto-Sell Common: " + ("ON" if auto_on else "OFF")), auto_on, 96, 21)
	b_auto.pressed.connect(func(): sess.blacksmith.set_auto_disposal_rules({"enabled": not auto_on}); GameApp.mark_ui_dirty())
	hv.add_child(b_auto)
	_content.add_child(head)

	# Confirmation Guard Banner for Owned-Passive Disposal
	if not _pending_dispose_uuid.is_empty():
		var warn := UIStyleScript.make_card(UIStyleScript.COL_HEARTH, UIStyleScript.COL_GOLD, 14)
		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 8)
		warn.add_child(wv)
		wv.add_child(UIStyleScript.make_label("⚠ " + sess.loc.t("warn_owned_passive_disposal"), 22, UIStyleScript.COL_IVORY, false, true))
		var wr := HBoxContainer.new()
		wr.add_theme_constant_override("separation", 12)
		wv.add_child(wr)
		var ok_b := UIStyleScript.make_button("패시브 상실 감수하고 처분" if locale == "ko" else "Confirm Disposal", true, 96, 21)
		ok_b.pressed.connect(func():
			if _pending_dispose_mode == "sell":
				sess.blacksmith.sell_item(_pending_dispose_uuid, true)
			else:
				sess.blacksmith.disassemble(_pending_dispose_uuid, true)
			_pending_dispose_uuid = ""
			_feedback = "처분 완료 (소유 패시브 즉시 갱신됨)"
			GameApp.mark_ui_dirty()
		)
		var cn_b := UIStyleScript.make_button("취소" if locale == "ko" else "Cancel", false, 96, 21)
		cn_b.pressed.connect(func(): _pending_dispose_uuid = ""; refresh())
		wr.add_child(ok_b)
		wr.add_child(cn_b)
		_content.add_child(warn)

	var total_pages: int = maxi(1, int(ceil(float(inv.size()) / float(PAGE_SIZE))))
	_page = clampi(_page, 0, total_pages - 1)
	var start_i: int = _page * PAGE_SIZE
	var end_i: int = mini(inv.size(), start_i + PAGE_SIZE)

	for i in range(start_i, end_i):
		var it: Dictionary = inv[i]
		var idef: Dictionary = sess.catalog.get_item_def(str(it["def_id"]))
		var rank: int = int(it.get("rarity_rank", 1))
		var u: String = str(it["uuid"])
		var card := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.RARITY_FRAME_COLORS.get(rank, UIStyleScript.COL_STEEL), 12)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		card.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		v.add_child(h)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(88, 88)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = AssetRegistry.get_texture(str(idef.get("icon_path", "")))
		h.add_child(ic)
		var iv := VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(iv)
		var tags: String = ""
		if bool(it.get("locked", false)): tags += " [잠금]"
		if bool(it.get("is_national_treasure", false)): tags += " [국보]"
		if idef.has("owned_passive"): tags += " [★보유효과]"
		iv.add_child(UIStyleScript.make_label("%s +%d%s" % [sess.loc.t(str(idef.get("name_key", it["def_id"]))), int(it.get("enhance_level", 0)), tags], 23, UIStyleScript.COL_IVORY, false, true))
		iv.add_child(UIStyleScript.make_label(UIStyleScript.rarity_badge_text(rank, sess.loc) + (" · 품질 %.0f%%" % (float(it.get("quality", 1.0)) * 100.0)), 20, UIStyleScript.RARITY_FRAME_COLORS.get(rank, UIStyleScript.COL_PARCHMENT)))

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 8)
		v.add_child(act_row)
		var b_lock := UIStyleScript.make_button("잠금해제" if bool(it.get("locked", false)) else "잠금", false, 88, 20)
		b_lock.pressed.connect(func(): sess.blacksmith.set_lock(u, not bool(it.get("locked", false))); GameApp.mark_ui_dirty())
		var b_sell := UIStyleScript.make_button("판매" if locale == "ko" else "Sell", false, 88, 20)
		b_sell.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.sell_item(u, false)
			if not bool(r["ok"]) and str(r["code"]) == "PASSIVE_CONFIRM_REQUIRED":
				_pending_dispose_uuid = u
				_pending_dispose_mode = "sell"
				refresh()
			elif bool(r["ok"]):
				sess.tutorial.notify_action("sell_first_gear")
				_feedback = "장비 판매 완료!"
				GameApp.mark_ui_dirty()
			else:
				_feedback = "판매 불가: %s" % str(r["code"])
				refresh()
		)
		var b_dis := UIStyleScript.make_button("분해" if locale == "ko" else "Salvage", false, 88, 20)
		b_dis.pressed.connect(func():
			var r: Dictionary = sess.blacksmith.disassemble(u, false)
			if not bool(r["ok"]) and str(r["code"]) == "PASSIVE_CONFIRM_REQUIRED":
				_pending_dispose_uuid = u
				_pending_dispose_mode = "disassemble"
				refresh()
			elif bool(r["ok"]):
				_feedback = "장비 분해 완료!"
				GameApp.mark_ui_dirty()
			else:
				_feedback = "분해 불가: %s" % str(r["code"])
				refresh()
		)
		act_row.add_child(b_lock)
		act_row.add_child(b_sell)
		act_row.add_child(b_dis)
		if rank >= GameEnumsScript.Rarity.LEGENDARY and not bool(it.get("is_national_treasure", false)):
			var b_nt := UIStyleScript.make_button("국보 지정", true, 88, 20)
			b_nt.pressed.connect(func():
				var r: Dictionary = sess.territory.designate_national_treasure(u)
				_feedback = "국보로 등재되었습니다!" if bool(r["ok"]) else ("왕국(9단계) 해금 필요 (%s)" % str(r["code"]))
				GameApp.mark_ui_dirty()
			)
			act_row.add_child(b_nt)
		_content.add_child(card)

	if total_pages > 1:
		var prow := HBoxContainer.new()
		prow.add_theme_constant_override("separation", 12)
		var prev_b := UIStyleScript.make_button("◀ 이전", false, 88, 22)
		prev_b.disabled = _page <= 0
		prev_b.pressed.connect(func(): _page -= 1; refresh())
		var next_b := UIStyleScript.make_button("다음 ▶", false, 88, 22)
		next_b.disabled = _page >= total_pages - 1
		next_b.pressed.connect(func(): _page += 1; refresh())
		prow.add_child(prev_b)
		prow.add_child(UIStyleScript.make_label("%d / %d" % [_page + 1, total_pages], 23, UIStyleScript.COL_GOLD, false, true))
		prow.add_child(next_b)
		_content.add_child(prow)

func _stat_label(stat_key: String, locale: String) -> String:
	var ko_map := {
		"craft_quality_inc": "제작 품질 상승",
		"craft_speed_inc": "제작 속도 증가",
		"craft_cost_rel_red": "제작 비용 절감",
		"enhance_success_pp": "강화 성공 확률(+%p)",
		"enhance_destroy_rel_red": "강화 파괴 확률 상대감소",
		"enhance_downgrade_rel_red": "강화 하락 확률 상대감소",
		"enhance_cost_rel_red": "강화 비용 절감",
		"sell_price_inc": "장비 판매가 증가",
		"material_save_pp": "재료 절약 확률",
		"combat_atk_inc": "모험가 공격력",
		"combat_def_inc": "모험가 방어력",
		"combat_hp_inc": "모험가 체력",
		"loot_drop_inc": "던전 전리품 증가",
		"expedition_speed_inc": "원정 속도 증가",
		"trade_profit_inc": "무역 수익 증가",
		"caravan_speed_inc": "상단 이동 속도",
		"heal_speed_inc": "병원 치유 속도",
		"medical_herb_save_pp": "약초 절약 확률",
		"resource_prod_rel_inc": "영토 자원 생산량",
		"tax_income_inc": "국가 세수 증가",
		"build_speed_inc": "건설 속도 증가",
		"research_speed_inc": "연구 속도 증가",
		"fame_gain_inc": "명성 획득량",
		"offline_eff_inc": "오프라인 효율",
	}
	if locale == "ko" and ko_map.has(stat_key):
		return str(ko_map[stat_key])
	return stat_key.replace("_", " ").capitalize()

func _build_codex_and_sets(sess: RefCounted, locale: String) -> void:
	var csum: Dictionary = sess.codex.get_collection_summary()
	var active_op: Array = sess.modifiers.get_active_owned_passives()

	# Strictly separate Permanent Codex vs Active Owned Passives (§9 requirement!)
	var c1 := UIStyleScript.make_card(UIStyleScript.COL_PARCHMENT, UIStyleScript.COL_INK, 16)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 6)
	c1.add_child(v1)
	v1.add_child(UIStyleScript.make_label("[영구] " + sess.loc.t("lbl_codex_permanent") + (" (수집률 %.1f%% · %d/%d)" % [float(csum["pct"]), int(csum["discovered"]), int(csum["total"])]), 24, UIStyleScript.COL_INK, true))
	var perm_parts: Array[String] = []
	var perm_map: Dictionary = csum.get("permanent_bonuses", {})
	for pk in perm_map.keys():
		perm_parts.append("%s +%.1f%%" % [_stat_label(str(pk), locale), float(perm_map[pk]) * 100.0])
	var perm_str: String = " · ".join(perm_parts) if not perm_parts.is_empty() else ("없음" if locale == "ko" else "None")
	v1.add_child(UIStyleScript.make_label(("장비를 판매·분해해도 영구 유지: " if locale == "ko" else "Permanent (kept after sale): ") + perm_str, 21, UIStyleScript.COL_INK))
	_content.add_child(c1)

	var c2 := UIStyleScript.make_card(UIStyleScript.COL_SLATE, UIStyleScript.COL_GOLD, 16)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 6)
	c2.add_child(v2)
	v2.add_child(UIStyleScript.make_label("★ " + sess.loc.t("lbl_owned_passive") + (" (현재 보유 중 발동 %d종)" % active_op.size()), 24, UIStyleScript.COL_GOLD, true))
	v2.add_child(UIStyleScript.make_label("실제 인벤토리에 보유 중일 때만 적용되며, 동일 아이템은 최고 강화 1개만 발동합니다." if locale == "ko" else "Active only while held in inventory; highest enhanced copy applies per item.", 20, UIStyleScript.COL_PARCHMENT))
	for op in active_op:
		var op_name: String = sess.loc.t("item_" + str(op["def_id"]) + "_name")
		v2.add_child(UIStyleScript.make_label("• %s (+%d): %s %.1f%%" % [op_name, int(op["enhance_level"]), _stat_label(str(op["stat"]), locale), float(op["value"]) * 100.0], 21, UIStyleScript.COL_SUCCESS))
	_content.add_child(c2)

func _build_augments(sess: RefCounted, locale: String) -> void:
	var sel: Array = sess.state.augments.get("selected_augments", [])
	var syns: Array = sess.augments.get_active_synergies()
	var c := UIStyleScript.make_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	v.add_child(UIStyleScript.make_label("획득 증강 (%d) · 활성 시너지 (%d)" % [sel.size(), syns.size()], 25, UIStyleScript.COL_GOLD, true))
	var lv_map: Dictionary = sess.state.augments.get("domain_levels", {})
	v.add_child(UIStyleScript.make_label("분야 레벨 — 대장간 Lv.%d · 길드 Lv.%d · 상단 Lv.%d · 병원 Lv.%d · 영토 Lv.%d · 국가 Lv.%d" % [
		int(lv_map.get("blacksmith", 1)), int(lv_map.get("adventurer", 1)), int(lv_map.get("caravan", 1)),
		int(lv_map.get("hospital", 1)), int(lv_map.get("territory", 1)), int(lv_map.get("kingdom", 1)),
	], 20, UIStyleScript.COL_INFO))
	for aid in sel:
		var adef: Dictionary = sess.catalog.get_augment_def(str(aid))
		v.add_child(UIStyleScript.make_label("✦ [%s] %s — %s" % [str(adef.get("tier", "silver")).to_upper(), sess.loc.t(str(adef.get("name_key", aid))), sess.loc.t(str(adef.get("desc_key", "")))], 21, UIStyleScript.COL_IVORY))
	for s in syns:
		v.add_child(UIStyleScript.make_label("★ 시너지 활성: %s" % sess.loc.t(str(s.get("name_key", s.get("id", "")))), 22, UIStyleScript.COL_SUCCESS, false, true))
	_content.add_child(c)
