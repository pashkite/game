extends Control

const COLOR_CHARCOAL := Color(0.109804, 0.121569, 0.14902, 1.0)
const COLOR_SLATE := Color(0.164706, 0.188235, 0.235294, 1.0)
const COLOR_STEEL := Color(0.356863, 0.4, 0.470588, 1.0)
const COLOR_STEEL_LIGHT := Color(0.662745, 0.705882, 0.768627, 1.0)
const COLOR_EMBER := Color(0.909804, 0.478431, 0.168627, 1.0)
const COLOR_GOLD := Color(0.94902, 0.713726, 0.286275, 1.0)
const COLOR_HEARTH_RED := Color(0.721569, 0.231373, 0.156863, 1.0)
const COLOR_PARCHMENT := Color(0.937255, 0.901961, 0.835294, 1.0)

@onready var _hearth_backdrop: Control = $HearthBackdrop
@onready var _ember_particles: CPUParticles2D = $EmberParticles
@onready var _safe_margin: MarginContainer = $SafeAreaMargin
@onready var _emblem_canvas: Control = $SafeAreaMargin/LayoutVBox/TitleCard/CardVBox/EmblemCanvas
@onready var _status_label: Label = $SafeAreaMargin/LayoutVBox/TitleCard/CardVBox/StatusLabel


func _ready() -> void:
	_hearth_backdrop.draw.connect(_on_hearth_backdrop_draw)
	_emblem_canvas.draw.connect(_on_emblem_draw)
	resized.connect(_on_layout_changed)
	get_viewport().size_changed.connect(_on_layout_changed)
	_on_layout_changed()
	_update_status_text()


func _on_layout_changed() -> void:
	_apply_safe_area_insets()
	var vp_size: Vector2 = get_viewport_rect().size
	_ember_particles.position = Vector2(vp_size.x * 0.5, vp_size.y * 0.88)
	_ember_particles.emission_rect_extents = Vector2(maxf(120.0, vp_size.x * 0.36), 20.0)
	_hearth_backdrop.queue_redraw()
	_emblem_canvas.queue_redraw()


func _apply_safe_area_insets() -> void:
	const BASE_H := 48
	const BASE_V := 64
	var top_pad := BASE_V
	var bottom_pad := BASE_V
	var left_pad := BASE_H
	var right_pad := BASE_H

	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var vp_size: Vector2 = get_viewport_rect().size
		var scale_x: float = vp_size.x / float(win_size.x)
		var scale_y: float = vp_size.y / float(win_size.y)
		left_pad = maxi(BASE_H, int(round(float(maxi(0, safe.position.x)) * scale_x)) + 24)
		top_pad = maxi(BASE_V, int(round(float(maxi(0, safe.position.y)) * scale_y)) + 24)
		var right_inset: int = maxi(0, win_size.x - (safe.position.x + safe.size.x))
		var bottom_inset: int = maxi(0, win_size.y - (safe.position.y + safe.size.y))
		right_pad = maxi(BASE_H, int(round(float(right_inset) * scale_x)) + 24)
		bottom_pad = maxi(BASE_V, int(round(float(bottom_inset) * scale_y)) + 24)

	_safe_margin.add_theme_constant_override("margin_left", left_pad)
	_safe_margin.add_theme_constant_override("margin_top", top_pad)
	_safe_margin.add_theme_constant_override("margin_right", right_pad)
	_safe_margin.add_theme_constant_override("margin_bottom", bottom_pad)


func _update_status_text() -> void:
	var ver: Dictionary = Engine.get_version_info()
	var ver_str := "%d.%d.%d-%s" % [
		int(ver.get("major", 4)),
		int(ver.get("minor", 6)),
		int(ver.get("patch", 0)),
		String(ver.get("status", "stable")),
	]
	var vp_size: Vector2i = Vector2i(get_viewport_rect().size)
	var bus_names: PackedStringArray = PackedStringArray()
	for i in range(AudioServer.bus_count):
		bus_names.append(AudioServer.get_bus_name(i))
	_status_label.text = "Godot %s · gl_compatibility · %dx%d\nAudio Buses: %s" % [
		ver_str,
		vp_size.x,
		vp_size.y,
		" / ".join(bus_names),
	]


func _on_hearth_backdrop_draw() -> void:
	var rect: Rect2 = _hearth_backdrop.get_rect()
	var center_bottom := Vector2(rect.size.x * 0.5, rect.size.y * 0.86)
	var max_r: float = rect.size.x * 0.78
	# Layered warm forge hearth glow at bottom of screen
	_hearth_backdrop.draw_circle(center_bottom, max_r, Color(COLOR_HEARTH_RED.r, COLOR_HEARTH_RED.g, COLOR_HEARTH_RED.b, 0.14))
	_hearth_backdrop.draw_circle(center_bottom, max_r * 0.68, Color(COLOR_EMBER.r, COLOR_EMBER.g, COLOR_EMBER.b, 0.16))
	_hearth_backdrop.draw_circle(center_bottom, max_r * 0.38, Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.12))

	# Subtle top vignette steel arch accent
	var top_center := Vector2(rect.size.x * 0.5, rect.size.y * 0.12)
	_hearth_backdrop.draw_circle(top_center, rect.size.x * 0.55, Color(COLOR_SLATE.r, COLOR_SLATE.g, COLOR_SLATE.b, 0.25))

	# Outer steel border frame
	var inset := Rect2(Vector2(20, 20), rect.size - Vector2(40, 40))
	_hearth_backdrop.draw_rect(inset, Color(COLOR_STEEL.r, COLOR_STEEL.g, COLOR_STEEL.b, 0.45), false, 2.0)


func _on_emblem_draw() -> void:
	var s: Vector2 = _emblem_canvas.size
	var cx: float = s.x * 0.5
	var cy: float = s.y * 0.55

	# Warm hearth halo behind anvil crest
	_emblem_canvas.draw_circle(Vector2(cx, cy - 6.0), 112.0, Color(COLOR_HEARTH_RED.r, COLOR_HEARTH_RED.g, COLOR_HEARTH_RED.b, 0.22))
	_emblem_canvas.draw_circle(Vector2(cx, cy - 6.0), 84.0, Color(COLOR_EMBER.r, COLOR_EMBER.g, COLOR_EMBER.b, 0.28))
	_emblem_canvas.draw_circle(Vector2(cx, cy - 6.0), 54.0, Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.20))

	# Sovereign steel-and-gold crown above anvil
	var crown_pts := PackedVector2Array([
		Vector2(cx - 52.0, cy - 52.0),
		Vector2(cx - 60.0, cy - 96.0),
		Vector2(cx - 24.0, cy - 72.0),
		Vector2(cx, cy - 110.0),
		Vector2(cx + 24.0, cy - 72.0),
		Vector2(cx + 60.0, cy - 96.0),
		Vector2(cx + 52.0, cy - 52.0),
	])
	_emblem_canvas.draw_colored_polygon(crown_pts, COLOR_GOLD)
	_emblem_canvas.draw_polyline(crown_pts + PackedVector2Array([crown_pts[0]]), COLOR_EMBER, 3.0, true)
	_emblem_canvas.draw_rect(Rect2(cx - 50.0, cy - 58.0, 100.0, 10.0), COLOR_EMBER, true)

	# Medieval blacksmith anvil silhouette (horn, flat face, waist, splayed foot)
	var anvil_pts := PackedVector2Array([
		Vector2(cx - 126.0, cy + 4.0),   # Horn tip
		Vector2(cx - 64.0, cy - 18.0),   # Horn top shoulder
		Vector2(cx + 96.0, cy - 18.0),   # Flat anvil face right
		Vector2(cx + 96.0, cy + 8.0),    # Heel underside
		Vector2(cx + 46.0, cy + 20.0),   # Right waist top
		Vector2(cx + 42.0, cy + 54.0),   # Right waist bottom
		Vector2(cx + 88.0, cy + 78.0),   # Right base corner
		Vector2(cx + 88.0, cy + 92.0),   # Right base sole
		Vector2(cx - 76.0, cy + 92.0),   # Left base sole
		Vector2(cx - 76.0, cy + 78.0),   # Left base corner
		Vector2(cx - 32.0, cy + 54.0),   # Left waist bottom
		Vector2(cx - 38.0, cy + 22.0),   # Left waist top
		Vector2(cx - 82.0, cy + 16.0),   # Horn belly
	])
	_emblem_canvas.draw_colored_polygon(anvil_pts, COLOR_STEEL)
	_emblem_canvas.draw_polyline(anvil_pts + PackedVector2Array([anvil_pts[0]]), COLOR_CHARCOAL, 3.5, true)
	# Metallic bevel highlight along top anvil face
	_emblem_canvas.draw_line(Vector2(cx - 60.0, cy - 14.0), Vector2(cx + 92.0, cy - 14.0), COLOR_PARCHMENT, 4.0, true)
	_emblem_canvas.draw_line(Vector2(cx - 114.0, cy + 3.0), Vector2(cx - 62.0, cy - 13.0), COLOR_STEEL_LIGHT, 3.0, true)

	# Forging hammer resting diagonally over anvil
	_emblem_canvas.draw_line(Vector2(cx - 12.0, cy - 14.0), Vector2(cx + 92.0, cy - 68.0), Color(0.55, 0.34, 0.18, 1.0), 11.0, true)
	_emblem_canvas.draw_line(Vector2(cx - 12.0, cy - 16.0), Vector2(cx + 90.0, cy - 70.0), COLOR_EMBER, 3.0, true)
	var hammer_head := PackedVector2Array([
		Vector2(cx - 40.0, cy - 34.0),
		Vector2(cx - 10.0, cy - 50.0),
		Vector2(cx + 12.0, cy - 12.0),
		Vector2(cx - 18.0, cy + 4.0),
	])
	_emblem_canvas.draw_colored_polygon(hammer_head, COLOR_SLATE)
	_emblem_canvas.draw_polyline(hammer_head + PackedVector2Array([hammer_head[0]]), COLOR_STEEL_LIGHT, 3.0, true)

	# Crisp forge spark accents at anvil strike point
	var sparks: Array[Vector2] = [
		Vector2(cx - 34.0, cy - 26.0),
		Vector2(cx - 56.0, cy - 42.0),
		Vector2(cx + 32.0, cy - 34.0),
		Vector2(cx + 68.0, cy - 26.0),
	]
	for sp in sparks:
		var diamond := PackedVector2Array([
			sp + Vector2(0, -7),
			sp + Vector2(6, 0),
			sp + Vector2(0, 7),
			sp + Vector2(-6, 0),
		])
		_emblem_canvas.draw_colored_polygon(diamond, COLOR_GOLD)
