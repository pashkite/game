class_name LivingForgeCanvas
extends PanelContainer

const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")

signal anvil_tapped

const TIER_NAMES_KO := {
	1: "Tier 1 · 낡은 목조 대장간",
	2: "Tier 2 · 석조 대장간",
	3: "Tier 3 · 전문 공방",
	4: "Tier 4 · 마법 제련소",
	5: "Tier 5 · 왕실 대장간",
	6: "Tier 6 · 신화급 제련 시설",
}
const TIER_NAMES_EN := {
	1: "Tier 1 · Old Wooden Smithy",
	2: "Tier 2 · Stone Smithy",
	3: "Tier 3 · Master Workshop",
	4: "Tier 4 · Arcane Foundry",
	5: "Tier 5 · Royal Grand Forge",
	6: "Tier 6 · Mythic Crucible",
}

var _bg_rect: TextureRect
var _fire_rect: ColorRect
var _hammer_sprite: TextureRect
var _sparks: CPUParticles2D
var _smoke: CPUParticles2D
var _tier_label: Label
var _tap_btn: Button
var _current_tier: int = 0
var _hammer_timer: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, 390)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(UIStyleScript.COL_OBSIDIAN, UIStyleScript.COL_GOLD, 16, 3, 4))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	add_child(root)

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(_bg_rect)

	# Warm Rising Hearth Embers (CPUParticles2D ONLY — complements hand-painted hearth fire cleanly!)
	var hearth_embers := CPUParticles2D.new()
	hearth_embers.position = Vector2(390, 235)
	hearth_embers.amount = 14
	hearth_embers.lifetime = 1.8
	hearth_embers.direction = Vector2(0.05, -1.0)
	hearth_embers.spread = 32.0
	hearth_embers.initial_velocity_min = 24.0
	hearth_embers.initial_velocity_max = 65.0
	hearth_embers.gravity = Vector2(0, -18)
	hearth_embers.scale_amount_min = 0.16
	hearth_embers.scale_amount_max = 0.34
	hearth_embers.texture = AssetRegistry.get_texture("res://assets/art/vfx/vfx_ember.png")
	hearth_embers.color = Color(1.0, 0.78, 0.38, 0.85)
	root.add_child(hearth_embers)

	# Chimney rising smoke (CPUParticles2D ONLY!)
	_smoke = CPUParticles2D.new()
	_smoke.position = Vector2(500, 90)
	_smoke.amount = 14
	_smoke.lifetime = 2.4
	_smoke.direction = Vector2(0.15, -1.0)
	_smoke.spread = 22.0
	_smoke.initial_velocity_min = 18.0
	_smoke.initial_velocity_max = 38.0
	_smoke.gravity = Vector2(0, -10)
	_smoke.scale_amount_min = 0.45
	_smoke.scale_amount_max = 1.0
	_smoke.texture = AssetRegistry.get_texture("res://assets/art/vfx/vfx_smoke.png")
	_smoke.color = Color(0.85, 0.85, 0.90, 0.32)
	root.add_child(_smoke)

	# Anvil Sparks (CPUParticles2D ONLY!)
	_sparks = CPUParticles2D.new()
	_sparks.position = Vector2(520, 275)
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.88
	_sparks.amount = 22
	_sparks.lifetime = 0.55
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 75.0
	_sparks.initial_velocity_min = 120.0
	_sparks.initial_velocity_max = 260.0
	_sparks.gravity = Vector2(0, 420)
	_sparks.scale_amount_min = 0.22
	_sparks.scale_amount_max = 0.48
	_sparks.texture = AssetRegistry.get_texture("res://assets/art/vfx/vfx_spark.png")
	root.add_child(_sparks)

	# Animated Hammer over Anvil
	_hammer_sprite = TextureRect.new()
	_hammer_sprite.position = Vector2(545, 195)
	_hammer_sprite.size = Vector2(104, 104)
	_hammer_sprite.pivot_offset = Vector2(20, 88)
	_hammer_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hammer_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hammer_sprite.texture = AssetRegistry.get_texture("res://assets/art/icons/unique/icon_immortal_hammer.png")
	root.add_child(_hammer_sprite)

	# Top banner overlay showing current Forge Tier
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12
	top_bar.offset_top = 10
	top_bar.offset_right = -12
	top_bar.offset_bottom = 64
	top_bar.add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(Color(0.08, 0.09, 0.11, 0.82), UIStyleScript.COL_GOLD, 10, 2, 8))
	root.add_child(top_bar)
	_tier_label = UIStyleScript.make_label(TIER_NAMES_KO[1], 24, UIStyleScript.COL_GOLD, true)
	top_bar.add_child(_tier_label)

	# Interactive transparent tap overlay for tactile anvil hammering
	_tap_btn = Button.new()
	_tap_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tap_btn.flat = true
	_tap_btn.modulate = Color(1, 1, 1, 0.0)
	_tap_btn.pressed.connect(func():
		trigger_hammer_strike()
		anvil_tapped.emit()
	)
	root.add_child(_tap_btn)

	update_visual(1, "ko")

func _process(delta: float) -> void:
	_hammer_timer += delta
	if _hammer_timer >= 2.2:
		_hammer_timer = 0.0
		trigger_hammer_strike(false)

func trigger_hammer_strike(play_sound: bool = true) -> void:
	var reduced: bool = SettingsManager.is_reduced_vfx()
	if play_sound:
		AudioManager.play_sfx("hammer_strike")
	_sparks.amount = 4 if reduced else mini(26, SettingsManager.get_particle_budget())
	_sparks.restart()
	_sparks.emitting = true
	var tw := create_tween()
	tw.tween_property(_hammer_sprite, "rotation_degrees", -36.0, 0.10)
	tw.tween_property(_hammer_sprite, "rotation_degrees", 14.0, 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_hammer_sprite, "rotation_degrees", 0.0, 0.14)

func update_visual(forge_tier: int, locale: String) -> void:
	var clamped: int = clampi(forge_tier, 1, 6)
	if clamped != _current_tier:
		_current_tier = clamped
		_bg_rect.texture = AssetRegistry.get_texture("res://assets/art/buildings/forge_interior_%d.png" % clamped)
	_tier_label.text = str(TIER_NAMES_EN[clamped] if locale == "en" else TIER_NAMES_KO[clamped])
	_smoke.visible = not SettingsManager.is_reduced_vfx()
