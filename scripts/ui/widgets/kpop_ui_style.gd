class_name KpopUiStyle
extends RefCounted

## KpopIdol-RPG 首尔霓虹 × 拟物暖夜 UI 样式工厂

const COL_BG := Color(0.06, 0.05, 0.11, 1.0)
const COL_GLASS := Color(0.10, 0.09, 0.19, 0.90)
const COL_CARD := Color(0.13, 0.12, 0.23, 0.96)
const COL_CARD_HI := Color(0.19, 0.16, 0.31, 0.98)
const COL_PINK := Color(0.94, 0.34, 0.62, 1.0)
const COL_CYAN := Color(0.32, 0.86, 0.95, 1.0)
const COL_GOLD := Color(0.99, 0.82, 0.36, 1.0)
const COL_VIOLET := Color(0.68, 0.48, 0.98, 1.0)
const COL_GREEN := Color(0.42, 0.88, 0.58, 1.0)
const COL_DANGER := Color(0.96, 0.32, 0.38, 1.0)
const COL_TEXT := Color(0.96, 0.95, 0.99, 1.0)
const COL_SUB := Color(0.74, 0.74, 0.86, 1.0)


static func make_panel(bg: Color = COL_CARD, border: Color = Color(0.36, 0.34, 0.56, 0.75), radius: int = 12, pad: int = 12, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func make_pill(bg: Color, border: Color, pad_x: int = 12, pad_y: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_button(btn: Button, accent: Color = COL_CYAN, filled: bool = false, radius: int = 10) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := StyleBoxFlat.new()
	n.bg_color = Color(accent.r * 0.36, accent.g * 0.36, accent.b * 0.36, 0.94) if filled else Color(0.13, 0.12, 0.23, 0.90)
	n.border_color = accent
	n.set_border_width_all(2 if filled else 1)
	n.set_corner_radius_all(radius)
	n.set_content_margin_all(9)

	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(accent.r * 0.52, accent.g * 0.52, accent.b * 0.52, 0.98) if filled else Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.96)
	h.set_border_width_all(2)

	var d: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	d.bg_color = Color(0.11, 0.11, 0.16, 0.50)
	d.border_color = Color(0.32, 0.32, 0.42, 0.40)

	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", n)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.50, 0.58))


static func make_label(txt: String, size: int = 14, col: Color = COL_TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func act_color_for_card(card: Dictionary) -> Color:
	if bool(card.get("underdog_only", false)):
		return COL_DANGER
	var wins: Array = card.get("act_windows", [])
	if wins.size() >= 2:
		return COL_GOLD
	if not wins.is_empty():
		var w0: int = int(wins[0])
		if w0 == 1:
			return COL_PINK
		if w0 == 2:
			return COL_CYAN
		if w0 == 3:
			return COL_VIOLET
	return COL_CYAN
