class_name UITheme
extends RefCounted

const CYAN := Color(0.18, 0.92, 1.0)
const MAGENTA := Color(1.0, 0.22, 0.68)
const ORANGE := Color(1.0, 0.45, 0.16)
const GOLD := Color(1.0, 0.84, 0.22)
const PANEL_BG := Color(0.05, 0.07, 0.12, 0.88)
const PANEL_DARK := Color(0.03, 0.04, 0.08, 0.94)
const TEXT_LIGHT := Color(0.94, 0.97, 1.0)
const TEXT_MUTED := Color(0.65, 0.74, 0.86)


static func make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(ttf_path)
	fv.fallbacks = [
		load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
		load("res://assets/fonts/NotoEmoji-Regular.ttf"),
	]
	return fv


static func display_font() -> FontVariation:
	return make_font("res://assets/fonts/Silkscreen-Bold.ttf")


static func bold_font() -> FontVariation:
	return make_font("res://assets/fonts/ChakraPetch-Bold.ttf")


static func body_font() -> FontVariation:
	return make_font("res://assets/fonts/ChakraPetch-Regular.ttf")


static func make_panel_style(bg: Color = PANEL_BG, border: Color = CYAN, border_w: int = 2, radius: int = 4, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_button_style(bg: Color, border: Color, border_w: int = 2, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func style_button(btn: Button, accent: Color = CYAN, font_size: int = 16) -> void:
	btn.add_theme_font_override("font", bold_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", accent)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.5, 0.58))
	btn.add_theme_stylebox_override("normal", make_button_style(Color(0.08, 0.11, 0.18, 0.95), accent.darkened(0.25), 2))
	btn.add_theme_stylebox_override("hover", make_button_style(accent.darkened(0.65), accent, 2))
	btn.add_theme_stylebox_override("pressed", make_button_style(accent.darkened(0.75), Color.WHITE, 2))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.06, 0.07, 0.1, 0.7), Color(0.22, 0.25, 0.32), 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func style_progress_bar(bar: ProgressBar, fill_color: Color, bg_color: Color = Color(0.06, 0.08, 0.13, 0.95)) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.border_color = fill_color.darkened(0.5)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
