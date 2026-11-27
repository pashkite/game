extends Control

const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")
const TabForgeScript = preload("res://scripts/ui/tab_forge.gd")
const TabAdventureScript = preload("res://scripts/ui/tab_adventure.gd")
const TabBusinessScript = preload("res://scripts/ui/tab_business.gd")
const TabTerritoryScript = preload("res://scripts/ui/tab_territory.gd")
const TabBagScript = preload("res://scripts/ui/tab_bag.gd")
const GameModalsScript = preload("res://scripts/ui/game_modals.gd")

var _safe_margin: MarginContainer
var _root_vbox: VBoxContainer
var _hud_stage_lbl: Label
var _hud_res_lbl: Label
var _hud_aug_btn: Button
var _hud_chronicle_btn: Button
var _hud_settings_btn: Button
var _tutorial_card: PanelContainer
var _tutorial_lbl: Label
var _tutorial_skip_btn: Button
var _scroll: ScrollContainer
var _tab_host: VBoxContainer
var _bottom_bar: HBoxContainer
var _modals: GameModals
var _title_overlay: Control
var _title_logo: TextureRect
var _title_play_btn: Button

var _tab_views: Dictionary = {}
var _active_tab: String = "forge"
var _qa_runner: RefCounted = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = UIStyleScript.COL_CHARCOAL
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_margin)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.add_theme_constant_override("separation", 10)
	_safe_margin.add_child(_root_vbox)

	_build_top_hud()
	_build_tutorial_banner()
	_build_body()
	_build_bottom_nav()

	_modals = GameModalsScript.new()
	add_child(_modals)

	_build_title_overlay()

	GameApp.state_changed.connect(_refresh_all)
	GameApp.offline_report_ready.connect(func(rep): _modals.show_offline_report(rep))
	GameApp.augment_offer_ready.connect(func(off): _modals.show_augment_offer(off))
	AudioManager.play_bgm("main")
	_refresh_all()
	if OS.get_cmdline_user_args().has("--capture-qa") or OS.get_cmdline_user_args().has("--smoke-aspect"):
		_qa_runner = load("res://tests/ui/capture_screens.gd").new()
		_qa_runner.call_deferred("run", self)

func _apply_safe_area() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var top_px: int = 16
	var bot_px: int = 16
	if win_size.y > 0 and safe.size.y > 0 and safe.size.y <= win_size.y:
		var scale_y: float = vp_size.y / float(win_size.y)
		top_px = maxi(16, int(round(float(safe.position.y) * scale_y)))
		var raw_bot: int = win_size.y - (safe.position.y + safe.size.y)
		bot_px = maxi(16, int(round(float(raw_bot) * scale_y)))
	_safe_margin.add_theme_constant_override("margin_left", 16)
	_safe_margin.add_theme_constant_override("margin_right", 16)
	_safe_margin.add_theme_constant_override("margin_top", top_px)
	_safe_margin.add_theme_constant_override("margin_bottom", bot_px)

func _build_top_hud() -> void:
	var hud := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 12)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	hud.add_child(v)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	v.add_child(top_row)
	_hud_stage_lbl = UIStyleScript.make_label("강철의 왕국 · 1단계: 대장간", 24, UIStyleScript.COL_GOLD, true)
	_hud_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_hud_stage_lbl)

	_hud_aug_btn = UIStyleScript.make_button("✦ 증강!", true, 74, 21)
	_hud_aug_btn.custom_minimum_size = Vector2(138, 74)
	_hud_aug_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hud_aug_btn.visible = false
	_hud_aug_btn.pressed.connect(func():
		var offs: Array = GameApp.session.augments.get_pending_offers()
		if not offs.is_empty():
			_modals.show_augment_offer(offs[0])
	)
	top_row.add_child(_hud_aug_btn)

	_hud_chronicle_btn = UIStyleScript.make_button("연대기", false, 74, 21)
	_hud_chronicle_btn.custom_minimum_size = Vector2(132, 74)
	_hud_chronicle_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hud_chronicle_btn.pressed.connect(func(): AudioManager.play_sfx("ui_click"); _modals.show_quests_and_chronicle())
	top_row.add_child(_hud_chronicle_btn)

	_hud_settings_btn = UIStyleScript.make_button("설정", false, 74, 21)
	_hud_settings_btn.custom_minimum_size = Vector2(124, 74)
	_hud_settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hud_settings_btn.pressed.connect(func(): AudioManager.play_sfx("ui_click"); _modals.show_settings_and_saves())
	top_row.add_child(_hud_settings_btn)

	_hud_res_lbl = UIStyleScript.make_label("골드 350 · 광물 40 · 목재 30 · 약초 15 · 명성 0", 22, UIStyleScript.COL_IVORY, false, true)
	v.add_child(_hud_res_lbl)
	_root_vbox.add_child(hud)

func _build_tutorial_banner() -> void:
	_tutorial_card = UIStyleScript.make_card(UIStyleScript.COL_SAPPHIRE, UIStyleScript.COL_GOLD, 10)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_tutorial_card.add_child(h)
	_tutorial_lbl = UIStyleScript.make_label("", 21, UIStyleScript.COL_IVORY, false, true)
	_tutorial_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_tutorial_lbl)
	_tutorial_skip_btn = UIStyleScript.make_button("건너뛰기", false, 76, 20)
	_tutorial_skip_btn.custom_minimum_size = Vector2(142, 76)
	_tutorial_skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_tutorial_skip_btn.pressed.connect(func(): GameApp.session.tutorial.skip(); GameApp.mark_ui_dirty())
	h.add_child(_tutorial_skip_btn)
	_root_vbox.add_child(_tutorial_card)

func _build_body() -> void:
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.add_child(_scroll)

	_tab_host = VBoxContainer.new()
	_tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_host.add_theme_constant_override("separation", 12)
	_scroll.add_child(_tab_host)

	_tab_views["forge"] = TabForgeScript.new()
	_tab_views["adventure"] = TabAdventureScript.new()
	_tab_views["business"] = TabBusinessScript.new()
	_tab_views["territory"] = TabTerritoryScript.new()
	_tab_views["bag"] = TabBagScript.new()

	for k in _tab_views.keys():
		var node: Control = _tab_views[k]
		node.visible = (k == _active_tab)
		_tab_host.add_child(node)

func _build_bottom_nav() -> void:
	var nav_card := UIStyleScript.make_card(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_STEEL, 8)
	nav_card.custom_minimum_size = Vector2(0, 146)
	_bottom_bar = HBoxContainer.new()
	_bottom_bar.add_theme_constant_override("separation", 10)
	nav_card.add_child(_bottom_bar)
	_root_vbox.add_child(nav_card)

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title_overlay)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = AssetRegistry.get_texture("res://assets/art/branding/title_bg.png")
	_title_overlay.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 72
	vbox.offset_right = -72
	vbox.offset_top = 140
	vbox.offset_bottom = -160
	vbox.add_theme_constant_override("separation", 24)
	_title_overlay.add_child(vbox)

	_title_logo = TextureRect.new()
	_title_logo.custom_minimum_size = Vector2(0, 260)
	_title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_logo.texture = AssetRegistry.get_texture("res://assets/art/branding/logo_ko.png")
	vbox.add_child(_title_logo)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_title_play_btn = UIStyleScript.make_button("여정 시작 / 이어하기", true, 140, 34)
	_title_play_btn.pressed.connect(func():
		AudioManager.play_sfx("kingdom_fanfare")
		_title_overlay.visible = false
		AudioManager.play_bgm("forge")
		_refresh_all()
	)
	vbox.add_child(_title_play_btn)

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 16)
	var b_ko := UIStyleScript.make_button("한국어 (기본)", false, 108, 24)
	b_ko.pressed.connect(func(): GameApp.set_locale("ko"); _title_logo.texture = AssetRegistry.get_texture("res://assets/art/branding/logo_ko.png"))
	var b_en := UIStyleScript.make_button("English", false, 108, 24)
	b_en.pressed.connect(func(): GameApp.set_locale("en"); _title_logo.texture = AssetRegistry.get_texture("res://assets/art/branding/logo_en.png"))
	lang_row.add_child(b_ko)
	lang_row.add_child(b_en)
	vbox.add_child(lang_row)

func switch_tab(tab_key: String) -> void:
	if not _tab_views.has(tab_key):
		return
	_active_tab = tab_key
	for k in _tab_views.keys():
		(_tab_views[k] as Control).visible = (k == tab_key)
	if tab_key == "forge": AudioManager.play_bgm("forge")
	elif tab_key == "adventure": AudioManager.play_bgm("adventure")
	elif tab_key == "territory": AudioManager.play_bgm("kingdom")
	_refresh_all()

func hide_title_for_capture() -> void:
	_title_overlay.visible = false
	_refresh_all()

func _refresh_all() -> void:
	var sess: RefCounted = GameApp.session
	if sess == null:
		return
	var locale: String = sess.loc.get_locale()
	if _title_logo != null:
		_title_logo.texture = AssetRegistry.get_texture("res://assets/art/branding/logo_%s.png" % locale)
	if _title_play_btn != null:
		_title_play_btn.text = "여정 시작 / 이어하기" if locale == "ko" else "Start / Continue Journey"
	if _hud_chronicle_btn != null:
		_hud_chronicle_btn.text = "연대기" if locale == "ko" else "Chronicle"
	if _hud_settings_btn != null:
		_hud_settings_btn.text = "설정" if locale == "ko" else "Settings"
	if _tutorial_skip_btn != null:
		_tutorial_skip_btn.text = "건너뛰기" if locale == "ko" else "Skip"

	var st_num: int = int(sess.state.stages["current_stage"])
	var st_def: Dictionary = sess.catalog.get_stage_by_number(st_num)
	var st_name: String = sess.loc.t(str(st_def.get("name_key", "stage_stage_01_forge_name")))
	_hud_stage_lbl.text = ("%s · %s" % ["강철의 왕국" if locale == "ko" else "Kingdom of Steel", st_name])
	_hud_aug_btn.text = "✦ 증강!" if locale == "ko" else "✦ Augment"

	_hud_res_lbl.text = "%s %s · %s %s · %s %s · %s %s · %s %s" % [
		sess.loc.t("res_gold"), sess.economy.get_balance("gold").format(locale),
		sess.loc.t("res_minerals"), sess.economy.get_balance("minerals").format(locale),
		sess.loc.t("res_wood"), sess.economy.get_balance("wood").format(locale),
		sess.loc.t("res_herbs"), sess.economy.get_balance("herbs").format(locale),
		sess.loc.t("res_fame"), sess.economy.get_balance("fame").format(locale),
	]

	var pending_augs: Array = sess.augments.get_pending_offers()
	_hud_aug_btn.visible = not pending_augs.is_empty()

	# Tutorial Banner
	var tut: Dictionary = sess.tutorial.get_current_step()
	_tutorial_card.visible = bool(tut.get("active", false))
	if _tutorial_card.visible:
		_tutorial_lbl.text = "[%d/%d] %s — %s" % [int(tut["step"]) + 1, int(tut["total"]), sess.loc.t(str(tut["title_key"])), sess.loc.t(str(tut["desc_key"]))]

	# Rebuild 5-Tab Bottom Bar with active highlight
	for c in _bottom_bar.get_children():
		c.queue_free()
	var nav_items := [
		["forge", sess.loc.t("tab_forge")],
		["adventure", sess.loc.t("tab_adventure")],
		["business", sess.loc.t("tab_business")],
		["territory", sess.loc.t("tab_territory")],
		["bag", sess.loc.t("tab_bag")],
	]
	for item in nav_items:
		var k: String = str(item[0])
		var b := UIStyleScript.make_button(str(item[1]), _active_tab == k, 124, 24)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			switch_tab(k)
		)
		_bottom_bar.add_child(b)

	# Refresh currently visible tab only (prevents unnecessary hidden redraws!)
	if _tab_views.has(_active_tab):
		_tab_views[_active_tab].call("refresh")
