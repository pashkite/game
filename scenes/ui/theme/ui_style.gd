class_name UIStyle
extends RefCounted

# Master Color Palette (ART_DIRECTION.md Pillar 1 — WCAG AA Verified)
const COL_EMBER := Color("#E87A2B")
const COL_GOLD := Color("#F2B649")
const COL_HEARTH := Color("#B83B28")
const COL_OBSIDIAN := Color("#14171D")
const COL_CHARCOAL := Color("#1C1F26")
const COL_SLATE := Color("#2A303C")
const COL_STEEL := Color("#5B6678")
const COL_PARCHMENT := Color("#EFE6D5")
const COL_IVORY := Color("#FAF6EE")
const COL_INK := Color("#241D18")
const COL_SAGE := Color("#5E8B4C")
const COL_SAPPHIRE := Color("#2F5D9F")
const COL_CRIMSON := Color("#8C2D38")

const COL_SUCCESS := Color("#62CA7B")
const COL_WARNING := Color("#F2B649")
const COL_DANGER := Color("#FF7676")
const COL_INFO := Color("#6EB5FF")
const COL_LOCKED := Color("#9CA4B3")

const RARITY_FRAME_COLORS := {
	1: Color("#A0A6B1"),
	2: Color("#4FA866"),
	3: Color("#3E82D6"),
	4: Color("#8E54C9"),
	5: Color("#D98A2B"),
	6: Color("#C93B4B"),
	7: Color("#36B5B0"),
}

const RARITY_PIPS := {
	1: "●",
	2: "◆◆",
	3: "▲▲▲",
	4: "✦✦✦✦",
	5: "★★★★★",
	6: "❖❖❖❖❖❖",
	7: "✶✶✶✶✶✶✶",
}

const AUGMENT_TIER_COLORS := {
	"silver": Color("#B4BECB"),
	"gold": Color("#D8A23C"),
	"prismatic": Color("#68B8E8"),
	"mythic": Color("#D44452"),
}

static var _font_regular: Font = null
static var _font_semi: Font = null
static var _font_bold: Font = null
static var _font_display: Font = null

static func font_regular() -> Font:
	if _font_regular == null:
		_font_regular = load("res://assets/fonts/Pretendard-Regular.otf")
	return _font_regular

static func font_semi() -> Font:
	if _font_semi == null:
		_font_semi = load("res://assets/fonts/Pretendard-SemiBold.otf")
	return _font_semi

static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = load("res://assets/fonts/Pretendard-Bold.otf")
	return _font_bold

static func font_display() -> Font:
	if _font_display == null:
		_font_display = load("res://assets/fonts/GowunBatang-Bold.ttf")
	return _font_display

static func make_panel_box(bg: Color = COL_SLATE, border: Color = COL_STEEL, radius: int = 14, border_w: int = 3, pad: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func make_button(text: String, primary: bool = false, min_h: int = 108, font_sz: int = 28) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(108, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_font_size_override("font_size", maxi(20, font_sz))
	btn.add_theme_color_override("font_color", COL_IVORY)
	btn.add_theme_color_override("font_hover_color", COL_IVORY)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", COL_LOCKED)
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var bg: Color = COL_EMBER if primary else COL_SLATE
	var bd: Color = COL_GOLD if primary else COL_STEEL
	btn.add_theme_stylebox_override("normal", make_panel_box(bg, bd, 14, 3, 12))
	btn.add_theme_stylebox_override("hover", make_panel_box(bg.lightened(0.08), COL_GOLD, 14, 3, 12))
	btn.add_theme_stylebox_override("pressed", make_panel_box(bg.darkened(0.15), COL_GOLD, 14, 3, 12))
	btn.add_theme_stylebox_override("disabled", make_panel_box(COL_OBSIDIAN, COL_STEEL.darkened(0.35), 14, 2, 12))
	return btn

static func make_label(text: String, size: int = 26, color: Color = COL_PARCHMENT, display_font: bool = false, bold: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.clip_text = false
	var f: Font = font_display() if display_font else (font_bold() if bold else font_regular())
	lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", maxi(20, size))
	lbl.add_theme_color_override("font_color", color)
	return lbl

static func make_card(bg: Color = COL_SLATE, border: Color = COL_STEEL, pad: int = 16) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", make_panel_box(bg, border, 16, 3, pad))
	return pc

static func rarity_badge_text(rank: int, loc: RefCounted) -> String:
	var keys := {1: "rarity_common", 2: "rarity_uncommon", 3: "rarity_rare", 4: "rarity_epic", 5: "rarity_legendary", 6: "rarity_mythic", 7: "rarity_transcendent"}
	var label: String = loc.call("t", str(keys.get(rank, "rarity_common"))) if loc != null else str(rank)
	return "%s %s" % [str(RARITY_PIPS.get(rank, "●")), label]
