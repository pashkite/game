class_name LivingRealmCanvas
extends PanelContainer

const UIStyleScript = preload("res://scenes/ui/theme/ui_style.gd")

var _bg_rect: TextureRect
var _weather_rect: ColorRect
var _world_layer: Control
var _actors_layer: Control
var _caption_lbl: Label
var _building_nodes: Dictionary = {}
var _citizens: Array[Control] = []
var _wagon: Control
var _flag_banner: ColorRect
var _day_mat: ShaderMaterial
var _weather_mat: ShaderMaterial
var _anim_t: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, 440)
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
	_bg_rect.texture = AssetRegistry.get_texture("res://assets/art/backgrounds/bg_region_temperate.png")
	var dn_sh: Shader = load("res://shaders/day_night_tint.gdshader")
	if dn_sh != null:
		_day_mat = ShaderMaterial.new()
		_day_mat.shader = dn_sh
		_bg_rect.material = _day_mat
	root.add_child(_bg_rect)

	_world_layer = Control.new()
	_world_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_world_layer)

	_actors_layer = Control.new()
	_actors_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_actors_layer)

	# Moving citizens & wall guards (real character sprites — zero placeholder rectangles!)
	var citizen_sprites := [
		"res://assets/art/characters/class_warrior.png",
		"res://assets/art/characters/class_archer.png",
		"res://assets/art/characters/class_priest.png",
		"res://assets/art/characters/class_knight.png",
	]
	for i in range(4):
		var c := TextureRect.new()
		c.size = Vector2(46, 46)
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.texture = AssetRegistry.get_texture(citizen_sprites[i % citizen_sprites.size()])
		c.position = Vector2(90 + i * 210, 315 + (i % 2) * 28)
		_actors_layer.add_child(c)
		_citizens.append(c)

	# Moving Trade Wagon (real wheel/wagon sprite)
	var wagon_tr := TextureRect.new()
	wagon_tr.size = Vector2(56, 56)
	wagon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wagon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wagon_tr.texture = AssetRegistry.get_texture("res://assets/art/icons/unique/icon_aether_axle.png")
	wagon_tr.position = Vector2(140, 352)
	_actors_layer.add_child(wagon_tr)
	_wagon = wagon_tr

	# Waving Kingdom Banner with flag_wave.gdshader (real sovereign banner sprite)
	var flag_tr := TextureRect.new()
	flag_tr.size = Vector2(56, 56)
	flag_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flag_tr.texture = AssetRegistry.get_texture("res://assets/art/icons/unique/icon_steel_imperial_banner.png")
	flag_tr.position = Vector2(476, 86)
	var fw_sh: Shader = load("res://shaders/flag_wave.gdshader")
	if fw_sh != null:
		var fmat := ShaderMaterial.new()
		fmat.shader = fw_sh
		flag_tr.material = fmat
	_actors_layer.add_child(flag_tr)

	# Weather overlay (clear/rain/snow/ember_wind)
	_weather_rect = ColorRect.new()
	_weather_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weather_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w_sh: Shader = load("res://shaders/weather_overlay.gdshader")
	if w_sh != null:
		_weather_mat = ShaderMaterial.new()
		_weather_mat.shader = w_sh
		_weather_rect.material = _weather_mat
	root.add_child(_weather_rect)

	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12
	top_bar.offset_top = 10
	top_bar.offset_right = -12
	top_bar.offset_bottom = 62
	top_bar.add_theme_stylebox_override("panel", UIStyleScript.make_panel_box(Color(0.08, 0.09, 0.11, 0.80), UIStyleScript.COL_GOLD, 10, 2, 8))
	root.add_child(top_bar)
	_caption_lbl = UIStyleScript.make_label("철로 마을 · 살아있는 영토", 23, UIStyleScript.COL_GOLD, true)
	top_bar.add_child(_caption_lbl)

func _process(delta: float) -> void:
	if SettingsManager.is_reduced_vfx():
		return
	_anim_t += delta
	var w: float = maxf(600.0, size.x)
	# Animate citizens patrolling & walking
	for i in range(_citizens.size()):
		var c: Control = _citizens[i]
		c.position.x = fposmod(80.0 + float(i) * 145.0 + _anim_t * (22.0 + float(i % 3) * 8.0), w - 60.0)
	# Animate trade wagon along road
	_wagon.position.x = fposmod(40.0 + _anim_t * 48.0, w - 80.0)

func update_snapshot(snap: Dictionary, locale: String) -> void:
	var stage: int = int(snap.get("stage", 1))
	var pop: int = int(snap.get("population", 12))
	var spec: String = str(snap.get("primary_specialization", "balanced"))
	var tod: float = float(snap.get("time_of_day", 0.35))
	var weather: String = str(snap.get("weather", "clear"))

	if _day_mat != null:
		_day_mat.set_shader_parameter("time_of_day", tod)
	if _weather_mat != null:
		var wm: int = 0
		if weather == "rain": wm = 1
		elif weather == "snow": wm = 2
		elif weather == "ember_wind": wm = 3
		_weather_mat.set_shader_parameter("weather_mode", wm)
		_weather_mat.set_shader_parameter("intensity", 0.0 if SettingsManager.is_reduced_vfx() else 0.55)

	var spec_ko := {
		"balanced": "균형 발전", "smithy_empire": "강철 공업국", "merchant_republic": "상업 공화국",
		"medical_sanctuary": "의료 성역국", "adventurer_federation": "모험가 연방", "imperial_hegemony": "제국 패권국",
	}
	if locale == "en":
		_caption_lbl.text = "Stage %d Realm · Pop %d · Specialty: %s" % [stage, pop, spec.replace("_", " ").capitalize()]
	else:
		_caption_lbl.text = "%d단계 영토 · 인구 %d명 · 국가 특성: %s" % [stage, pop, str(spec_ko.get(spec, spec))]

	# Place / update visible isometric buildings dynamically!
	var blds: Array = snap.get("buildings", [])
	var slot_positions := [
		Vector2(370, 150), Vector2(120, 195), Vector2(640, 195),
		Vector2(230, 255), Vector2(530, 255), Vector2(760, 250),
		Vector2(80, 290), Vector2(390, 275), Vector2(690, 300),
	]
	for i in range(mini(blds.size(), slot_positions.size())):
		var b: Dictionary = blds[i]
		var key: String = str(b.get("instance_id", "b_%d" % i))
		var tex_node: TextureRect
		if _building_nodes.has(key):
			tex_node = _building_nodes[key]
		else:
			tex_node = TextureRect.new()
			tex_node.size = Vector2(185, 138)
			tex_node.position = slot_positions[i]
			tex_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_world_layer.add_child(tex_node)
			_building_nodes[key] = tex_node
		var sp_path: String = str(b.get("sprite", "res://assets/art/buildings/bld_village.png"))
		tex_node.texture = AssetRegistry.get_texture(sp_path)
		tex_node.modulate = Color(1, 1, 1, 0.65) if bool(b.get("under_construction", false)) else Color(1, 1, 1, 1)
