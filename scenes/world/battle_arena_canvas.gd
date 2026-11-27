class_name BattleArenaCanvas
extends PanelContainer

const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")

var _bg: TextureRect
var _hero_row: HBoxContainer
var _enemy_row: HBoxContainer
var _log_lbl: Label
var _hit_vfx: CPUParticles2D

func _ready() -> void:
	custom_minimum_size = Vector2(0, 320)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_CRIMSON, 16, 3, 4))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	add_child(root)

	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.texture = AssetRegistry.get_texture("res://assets/art/backgrounds/bg_battle_arena.png")
	root.add_child(_bg)

	_hero_row = HBoxContainer.new()
	_hero_row.position = Vector2(36, 120)
	_hero_row.size = Vector2(400, 130)
	_hero_row.add_theme_constant_override("separation", 12)
	root.add_child(_hero_row)

	_enemy_row = HBoxContainer.new()
	_enemy_row.position = Vector2(560, 100)
	_enemy_row.size = Vector2(400, 150)
	_enemy_row.add_theme_constant_override("separation", 12)
	root.add_child(_enemy_row)

	_hit_vfx = CPUParticles2D.new()
	_hit_vfx.position = Vector2(640, 175)
	_hit_vfx.one_shot = true
	_hit_vfx.emitting = false
	_hit_vfx.explosiveness = 0.9
	_hit_vfx.amount = 18
	_hit_vfx.lifetime = 0.4
	_hit_vfx.spread = 180.0
	_hit_vfx.initial_velocity_min = 70.0
	_hit_vfx.initial_velocity_max = 180.0
	_hit_vfx.texture = AssetRegistry.get_texture("res://assets/art/vfx/vfx_star.png")
	root.add_child(_hit_vfx)

	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = -58
	bar.offset_bottom = -8
	bar.add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(Color(0.08, 0.09, 0.12, 0.86), UIStyleScript.COL_STEEL, 10, 2, 8))
	root.add_child(bar)
	_log_lbl = UIStyleScript.make_label("전투 준비 완료 — 원정을 파견하면 자동 전투가 펼쳐집니다.", 21, UIStyleScript.COL_IVORY)
	bar.add_child(_log_lbl)

func show_battle(party_classes: Array, enemy_sprite: String, report: Dictionary, locale: String) -> void:
	for c in _hero_row.get_children():
		c.queue_free()
	for c in _enemy_row.get_children():
		c.queue_free()

	var classes_to_show: Array = party_classes if not party_classes.is_empty() else ["warrior", "archer"]
	for cid in classes_to_show:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(108, 108)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = AssetRegistry.get_texture("res://assets/art/characters/class_%s.png" % str(cid))
		_hero_row.add_child(tr)

	var er := TextureRect.new()
	er.custom_minimum_size = Vector2(148, 148)
	er.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	er.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var es_path: String = enemy_sprite if not enemy_sprite.is_empty() else "res://assets/art/bosses/boss_boss_iron_golem.png"
	er.texture = AssetRegistry.get_texture(es_path)
	_enemy_row.add_child(er)

	if not report.is_empty():
		var sum: Dictionary = report.get("summary", {})
		var vic: bool = bool(report.get("victory", false))
		var rds: int = int(report.get("rounds", 0))
		if locale == "en":
			_log_lbl.text = "%s (%d rds) · DMG %d · Taken %d" % ["VICTORY" if vic else "RETREAT", rds, int(sum.get("total_dmg_dealt", 0)), int(sum.get("total_dmg_taken", 0))]
		else:
			_log_lbl.text = "%s (%d라운드) · 가한 피해 %d · 받은 피해 %d" % ["승리!" if vic else "후퇴", rds, int(sum.get("total_dmg_dealt", 0)), int(sum.get("total_dmg_taken", 0))]
		if not SettingsManager.is_reduced_vfx():
			_hit_vfx.restart()
			_hit_vfx.emitting = true
