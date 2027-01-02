class_name FrontierTheme
extends RefCounted

# Hytale-inspired hand-drawn /unslop UI Design System for Star Wars: Wild Space.
# Single source of truth for EVERY panel, button, bar, input, keycap, divider & badge.
#
# Direction:
#   World:     Deep starport slate-navy + weathered Beskar brass/gold + warm parchment ink
#   Signature: Chamfered beveled brass borders with engraved diamond corner pins & hairline rules
#   Rhythm:    4px grid, sentence-case copy, zero emojis, zero neon/purple glow slop

const COL_BG_DEEP := Color(0.055, 0.075, 0.110, 0.96)
const COL_SURFACE := Color(0.085, 0.112, 0.160, 0.94)
const COL_SURFACE_RAISED := Color(0.125, 0.162, 0.228, 0.96)
const COL_SURFACE_HOVER := Color(0.160, 0.205, 0.285, 0.98)
const COL_INSET := Color(0.048, 0.064, 0.094, 0.95)

const COL_BRASS := Color(0.79, 0.60, 0.29, 1.0)
const COL_BRASS_BRIGHT := Color(0.92, 0.76, 0.44, 1.0)
const COL_BRASS_DEEP := Color(0.49, 0.36, 0.17, 1.0)
const COL_BRASS_DIM := Color(0.78, 0.62, 0.34, 0.34)
const COL_HAIRLINE := Color(0.94, 0.91, 0.85, 0.14)

const COL_INK := Color(0.94, 0.91, 0.85, 1.0)
const COL_INK_MUTED := Color(0.70, 0.67, 0.60, 0.92)
const COL_INK_SUBTLE := Color(0.49, 0.48, 0.45, 0.86)
const COL_INK_DARK := Color(0.10, 0.08, 0.05, 1.0)

const COL_HP := Color(0.82, 0.26, 0.22, 1.0)
const COL_STAM := Color(0.28, 0.68, 0.86, 1.0)
const COL_FUEL := Color(0.90, 0.64, 0.26, 1.0)
const COL_SHIELD := Color(0.32, 0.74, 0.95, 1.0)
const COL_OK := Color(0.35, 0.78, 0.52, 1.0)
const COL_ERR := Color(0.90, 0.34, 0.28, 1.0)

static var _tex_cache: Dictionary = {}
static var _global_theme: Theme = null
static var _book_font: SystemFont = null
static var _title_font: SystemFont = null
static var _blur_shader: Shader = null


static func make_book_font() -> SystemFont:
	if _book_font != null:
		return _book_font
	_book_font = SystemFont.new()
	_book_font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "serif"])
	_book_font.font_weight = 400
	return _book_font


static func make_title_font() -> SystemFont:
	if _title_font != null:
		return _title_font
	_title_font = SystemFont.new()
	_title_font.font_names = PackedStringArray(["Palatino Linotype", "Georgia", "Cambria", "Times New Roman", "serif"])
	_title_font.font_weight = 600
	return _title_font


static func make_blur_backdrop(tint: Color = Color(0.015, 0.024, 0.044, 0.80), blur_lod: float = 2.6) -> ColorRect:
	var cr := ColorRect.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.color = tint
	if not DisplayServer.get_name().begins_with("headless"):
		if _blur_shader == null and ResourceLoader.exists("res://assets/shaders/ui_backdrop_blur.gdshader"):
			_blur_shader = load("res://assets/shaders/ui_backdrop_blur.gdshader") as Shader
		if _blur_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = _blur_shader
			sm.set_shader_parameter("blur_lod", blur_lod)
			sm.set_shader_parameter("tint_color", tint)
			cr.material = sm
	return cr


static func _make_panel_9patch(bg: Color, outer_border: Color, inner_border: Color, pin_col: Color, size_px: int = 48, chamfer: int = 5, with_pins: bool = true) -> ImageTexture:
	var key := "p_%s_%s_%s_%s_%d_%d_%d" % [bg.to_html(), outer_border.to_html(), inner_border.to_html(), pin_col.to_html(), size_px, chamfer, int(with_pins)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px - 1) * 0.5
	for y in size_px:
		for x in size_px:
			var dx: int = mini(x, size_px - 1 - x)
			var dy: int = mini(y, size_px - 1 - y)
			var manh: int = dx + dy
			# Clean chamfered corner cut
			if manh < chamfer - 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# Subtle vertical painterly gradient & fine organic parchment grain
			var v_t: float = float(y) / float(size_px - 1)
			var grain: float = (sin(float(x) * 1.7 + float(y) * 2.3) * 0.5 + cos(float(x) * 3.1 - float(y) * 1.4) * 0.5) * 0.014
			var fill := Color(
				clampf(bg.r * (1.06 - 0.12 * v_t) + grain, 0.0, 1.0),
				clampf(bg.g * (1.06 - 0.12 * v_t) + grain, 0.0, 1.0),
				clampf(bg.b * (1.06 - 0.12 * v_t) + grain, 0.0, 1.0),
				bg.a
			)
			# Subtle hand-drawn dark ink outer outline + engraved bevel
			if manh == chamfer - 1 or dx == 0 or dy == 0:
				img.set_pixel(x, y, Color(0.03, 0.035, 0.048, outer_border.a))
				continue
			if manh == chamfer or dx == 1 or dy == 1:
				img.set_pixel(x, y, outer_border)
				continue
			if manh == chamfer + 1 or dx == 2 or dy == 2:
				img.set_pixel(x, y, outer_border.darkened(0.32))
				continue
			# Subtle inner double-rule filigree line (signature Hytale hand-drawn look!)
			if dx == 4 or dy == 4:
				if dx >= 4 and dy >= 4:
					img.set_pixel(x, y, inner_border)
					continue
			# Tiny hammered-brass corner diamond pins
			if with_pins:
				var cx: float = float(dx) - 6.0
				var cy: float = float(dy) - 6.0
				var pin_d: float = absf(cx) + absf(cy)
				if pin_d <= 1.65 and dx < 10 and dy < 10:
					img.set_pixel(x, y, pin_col.lightened(0.18) if pin_d < 0.8 else pin_col.darkened(0.18))
					continue
			# Soft inner top highlight bevel
			if dy == 2 and dx >= chamfer:
				fill = fill.lightened(0.08)
			elif dx == 2 and dy >= chamfer:
				fill = fill.lightened(0.04)
			elif (y == size_px - 3 or x == size_px - 3) and manh >= chamfer:
				fill = fill.darkened(0.12)
			# Keep unused variable warning away
			if half < 0.0:
				pass
			img.set_pixel(x, y, fill)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func panel_style(raised: bool = false, pad_h: int = 20, pad_v: int = 16, bg_override: Color = Color(0, 0, 0, 0)) -> StyleBoxTexture:
	var bg: Color = bg_override if bg_override.a > 0.01 else (COL_SURFACE_RAISED if raised else COL_SURFACE)
	var tex: ImageTexture = _make_panel_9patch(bg, COL_BRASS if raised else Color(0.72, 0.56, 0.30, 0.82), Color(0.94, 0.90, 0.82, 0.10), COL_BRASS_BRIGHT, 48, 5, true)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 12
	sb.texture_margin_right = 12
	sb.texture_margin_top = 12
	sb.texture_margin_bottom = 12
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func card_style(pad_h: int = 16, pad_v: int = 12, accent_border: bool = false) -> StyleBoxTexture:
	var ob: Color = COL_BRASS if accent_border else Color(0.68, 0.56, 0.36, 0.42)
	var tex: ImageTexture = _make_panel_9patch(COL_INSET, ob, Color(0.94, 0.90, 0.82, 0.06), COL_BRASS, 36, 4, accent_border)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 10
	sb.texture_margin_right = 10
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 10
	sb.content_margin_left = maxi(pad_h, 14)
	sb.content_margin_right = maxi(pad_h, 14)
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func keycap_style() -> StyleBoxTexture:
	var tex: ImageTexture = _make_panel_9patch(Color(0.11, 0.145, 0.21, 0.94), Color(0.79, 0.60, 0.29, 0.68), Color(0.94, 0.90, 0.82, 0.08), COL_BRASS, 24, 3, false)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 5
	sb.texture_margin_right = 5
	sb.texture_margin_top = 5
	sb.texture_margin_bottom = 5
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


static func button_style(state: String, primary: bool = false, pad_h: int = 16, pad_v: int = 8) -> StyleBoxTexture:
	var bg: Color
	var ob: Color
	var ib: Color
	var pin: Color
	if primary:
		match state:
			"hover":
				bg = Color(0.86, 0.67, 0.34, 1.0)
				ob = Color(0.97, 0.86, 0.56, 1.0)
				ib = Color(0.32, 0.22, 0.08, 0.32)
				pin = Color(1.0, 0.95, 0.78, 1.0)
			"pressed":
				bg = Color(0.64, 0.46, 0.19, 1.0)
				ob = Color(0.90, 0.74, 0.42, 1.0)
				ib = Color(0.20, 0.14, 0.04, 0.40)
				pin = COL_BRASS_BRIGHT
			"focus":
				bg = Color(0.84, 0.64, 0.32, 1.0)
				ob = Color(1.0, 0.92, 0.68, 1.0)
				ib = Color(0.28, 0.20, 0.06, 0.38)
				pin = Color(1.0, 0.96, 0.82, 1.0)
			"disabled":
				bg = Color(0.24, 0.23, 0.21, 0.72)
				ob = Color(0.45, 0.42, 0.36, 0.42)
				ib = Color(0.0, 0.0, 0.0, 0.0)
				pin = Color(0.45, 0.42, 0.36, 0.5)
			_:
				bg = Color(0.76, 0.57, 0.27, 1.0)
				ob = Color(0.93, 0.79, 0.48, 1.0)
				ib = Color(0.26, 0.18, 0.06, 0.28)
				pin = Color(0.99, 0.91, 0.68, 1.0)
	else:
		match state:
			"hover":
				bg = COL_SURFACE_HOVER
				ob = COL_BRASS_BRIGHT
				ib = Color(0.94, 0.91, 0.85, 0.14)
				pin = COL_BRASS_BRIGHT
			"pressed":
				bg = Color(0.068, 0.090, 0.132, 0.98)
				ob = COL_BRASS
				ib = Color(0.94, 0.91, 0.85, 0.08)
				pin = COL_BRASS
			"focus":
				bg = COL_SURFACE_HOVER
				ob = COL_BRASS_BRIGHT
				ib = Color(0.92, 0.76, 0.44, 0.24)
				pin = COL_BRASS_BRIGHT
			"disabled":
				bg = Color(0.075, 0.090, 0.120, 0.55)
				ob = Color(0.45, 0.45, 0.45, 0.25)
				ib = Color(0.0, 0.0, 0.0, 0.0)
				pin = Color(0.45, 0.45, 0.45, 0.3)
			_:
				bg = COL_SURFACE_RAISED
				ob = Color(0.74, 0.58, 0.32, 0.62)
				ib = Color(0.94, 0.91, 0.85, 0.07)
				pin = COL_BRASS
	var tex: ImageTexture = _make_panel_9patch(bg, ob, ib, pin, 36, 4, true)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 10
	sb.texture_margin_right = 10
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 10
	sb.content_margin_left = maxi(pad_h, 14)
	sb.content_margin_right = maxi(pad_h, 14)
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func input_style(focused: bool = false, pad_h: int = 12, pad_v: int = 8) -> StyleBoxTexture:
	var ob: Color = COL_BRASS_BRIGHT if focused else Color(0.68, 0.56, 0.36, 0.46)
	var tex: ImageTexture = _make_panel_9patch(COL_INSET, ob, Color(0.94, 0.91, 0.85, 0.05), COL_BRASS, 32, 3, false)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 8
	sb.texture_margin_right = 8
	sb.texture_margin_top = 8
	sb.texture_margin_bottom = 8
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func bar_bg_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.042, 0.056, 0.082, 0.88)
	sb.border_color = Color(0.79, 0.60, 0.29, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	return sb


static func bar_fill_style(fill_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = fill_col.lightened(0.28)
	sb.border_width_top = 1
	sb.set_corner_radius_all(1)
	return sb


static func apply_panel(panel: PanelContainer, raised: bool = false, pad_h: int = 20, pad_v: int = 16) -> void:
	if panel != null:
		panel.add_theme_stylebox_override("panel", panel_style(raised, pad_h, pad_v))


static func apply_button(btn: Button, primary: bool = false, pad_h: int = 14, pad_v: int = 7) -> void:
	if btn == null:
		return
	var fg: Color = COL_INK_DARK if primary else COL_INK
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg if primary else Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg if primary else Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", COL_INK_SUBTLE)
	btn.add_theme_stylebox_override("normal", button_style("normal", primary, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", button_style("hover", primary, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", button_style("pressed", primary, pad_h, pad_v))
	btn.add_theme_stylebox_override("focus", button_style("focus", primary, pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", button_style("disabled", primary, pad_h, pad_v))


static func apply_input(le: LineEdit) -> void:
	if le == null:
		return
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_INK_SUBTLE)
	le.add_theme_stylebox_override("normal", input_style(false))
	le.add_theme_stylebox_override("focus", input_style(true))


static func apply_bar(bar: ProgressBar, fill_col: Color) -> void:
	if bar == null:
		return
	bar.add_theme_stylebox_override("background", bar_bg_style())
	bar.add_theme_stylebox_override("fill", bar_fill_style(fill_col))


static func build_global_theme() -> Theme:
	if _global_theme != null:
		return _global_theme
	var th := Theme.new()
	th.set_stylebox("panel", "PanelContainer", panel_style(false, 16, 12))
	th.set_stylebox("normal", "Button", button_style("normal", false))
	th.set_stylebox("hover", "Button", button_style("hover", false))
	th.set_stylebox("pressed", "Button", button_style("pressed", false))
	th.set_stylebox("focus", "Button", button_style("focus", false))
	th.set_stylebox("disabled", "Button", button_style("disabled", false))
	th.set_color("font_color", "Button", COL_INK)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_focus_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", COL_INK_SUBTLE)
	th.set_stylebox("normal", "LineEdit", input_style(false))
	th.set_stylebox("focus", "LineEdit", input_style(true))
	th.set_color("font_color", "LineEdit", COL_INK)
	th.set_color("font_placeholder_color", "LineEdit", COL_INK_SUBTLE)
	th.set_stylebox("normal", "OptionButton", button_style("normal", false, 12, 6))
	th.set_stylebox("hover", "OptionButton", button_style("hover", false, 12, 6))
	th.set_stylebox("pressed", "OptionButton", button_style("pressed", false, 12, 6))
	th.set_stylebox("focus", "OptionButton", button_style("focus", false, 12, 6))
	th.set_color("font_color", "OptionButton", COL_INK)
	th.set_stylebox("panel", "TooltipPanel", panel_style(true, 14, 10, Color(COL_SURFACE_RAISED, 1.0)))
	th.set_color("font_color", "TooltipLabel", COL_INK)
	th.set_font_size("font_size", "TooltipLabel", 13)
	th.set_stylebox("panel", "PopupMenu", panel_style(true, 8, 6))
	th.set_color("font_color", "PopupMenu", COL_INK)
	th.set_color("font_hover_color", "PopupMenu", COL_BRASS_BRIGHT)
	var cb_empty := StyleBoxEmpty.new()
	cb_empty.content_margin_left = 6
	cb_empty.content_margin_right = 8
	cb_empty.content_margin_top = 4
	cb_empty.content_margin_bottom = 4
	var cb_hover := StyleBoxFlat.new()
	cb_hover.bg_color = Color(0.79, 0.60, 0.29, 0.12)
	cb_hover.border_color = COL_BRASS_DIM
	cb_hover.set_border_width_all(1)
	cb_hover.set_corner_radius_all(3)
	cb_hover.content_margin_left = 6
	cb_hover.content_margin_right = 8
	cb_hover.content_margin_top = 4
	cb_hover.content_margin_bottom = 4
	for cls_name in ["CheckBox", "CheckButton"]:
		th.set_stylebox("normal", cls_name, cb_empty)
		th.set_stylebox("pressed", cls_name, cb_empty)
		th.set_stylebox("hover", cls_name, cb_hover)
		th.set_stylebox("hover_pressed", cls_name, cb_hover)
		th.set_stylebox("focus", cls_name, cb_hover)
		th.set_stylebox("disabled", cls_name, cb_empty)
		th.set_color("font_color", cls_name, COL_INK)
		th.set_color("font_hover_color", cls_name, Color.WHITE)
		th.set_color("font_pressed_color", cls_name, COL_BRASS_BRIGHT)
		th.set_color("font_hover_pressed_color", cls_name, COL_BRASS_BRIGHT)
		th.set_color("font_focus_color", cls_name, Color.WHITE)
		th.set_color("font_disabled_color", cls_name, COL_INK_SUBTLE)
	th.set_color("font_color", "Label", COL_INK)
	th.set_stylebox("background", "ProgressBar", bar_bg_style())
	th.set_stylebox("fill", "ProgressBar", bar_fill_style(COL_BRASS))
	var sl_bg := StyleBoxFlat.new()
	sl_bg.bg_color = COL_INSET
	sl_bg.border_color = COL_BRASS_DIM
	sl_bg.set_border_width_all(1)
	sl_bg.set_corner_radius_all(2)
	sl_bg.content_margin_top = 3
	sl_bg.content_margin_bottom = 3
	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = COL_BRASS
	sl_fill.set_corner_radius_all(2)
	th.set_stylebox("slider", "HSlider", sl_bg)
	th.set_stylebox("grabber_area", "HSlider", sl_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", bar_fill_style(COL_BRASS_BRIGHT))
	_global_theme = th
	return th


class OrnateDivider extends Control:
	var line_color: Color = COL_BRASS_DIM
	var show_center: bool = true

	func _init(col: Color = COL_BRASS_DIM, center_pip: bool = true) -> void:
		line_color = col
		show_center = center_pip
		custom_minimum_size = Vector2(0, 10)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y: float = size.y * 0.5
		var w: float = size.x
		if w < 24.0:
			return
		var mid: float = w * 0.5
		if show_center:
			draw_line(Vector2(10.0, y), Vector2(mid - 9.0, y), line_color, 1.2)
			draw_line(Vector2(mid + 9.0, y), Vector2(w - 10.0, y), line_color, 1.2)
			_draw_diamond(Vector2(mid, y), 4.2, COL_BRASS)
		else:
			draw_line(Vector2(10.0, y), Vector2(w - 10.0, y), line_color, 1.2)
		_draw_diamond(Vector2(5.0, y), 3.0, COL_BRASS_DIM)
		_draw_diamond(Vector2(w - 5.0, y), 3.0, COL_BRASS_DIM)

	func _draw_diamond(ctr: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			ctr + Vector2(0.0, -r), ctr + Vector2(r, 0.0), ctr + Vector2(0.0, r), ctr + Vector2(-r, 0.0)
		]), col)


class CrestAvatar extends Control:
	var initial_char: String = "W"

	func _init(letter: String = "W") -> void:
		initial_char = letter.left(1).to_upper()
		custom_minimum_size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ctr: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		draw_circle(ctr, r, Color(0.11, 0.15, 0.22, 0.98))
		draw_arc(ctr, r, 0.0, TAU, 28, COL_BRASS_BRIGHT, 2.0)
		draw_arc(ctr, r - 3.5, 0.0, TAU, 24, Color(0.79, 0.60, 0.29, 0.35), 1.0)
		var f: Font = ThemeDB.fallback_font
		if f != null:
			var tsz: Vector2 = f.get_string_size(initial_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
			draw_string(f, ctr + Vector2(-tsz.x * 0.5, tsz.y * 0.28), initial_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_BRASS_BRIGHT)


static func make_ornate_divider(col: Color = COL_BRASS_DIM, center_pip: bool = true) -> Control:
	return OrnateDivider.new(col, center_pip)


static func make_callsign_badge(callsign: String, subtitle: String = "") -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", panel_style(false, 12, 6, Color(0.055, 0.075, 0.112, 0.86)))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(CrestAvatar.new(callsign if callsign != "" else "W"))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var name_l := Label.new()
	name_l.name = "CallsignName"
	name_l.text = callsign if callsign != "" else "Wanderer"
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.add_theme_color_override("font_color", COL_INK)
	v.add_child(name_l)
	if subtitle != "":
		var sub_l := Label.new()
		sub_l.name = "CallsignSub"
		sub_l.text = subtitle
		sub_l.add_theme_font_size_override("font_size", 10)
		sub_l.add_theme_color_override("font_color", COL_BRASS)
		v.add_child(sub_l)
	return p
