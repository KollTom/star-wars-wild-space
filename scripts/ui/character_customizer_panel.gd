class_name CharacterCustomizerPanel
extends PanelContainer

# Reusable /unslop Character Customization panel (M6.1.6).
# Modes:
#   - Embedded compact mode (inside Main Menu Hero Creator — external turntable)
#   - Standalone modal mode (In-World Wardrobe Mirror Locker — includes 3D turntable + Save/Cancel!)

signal appearance_changed(appearance: Dictionary)
signal confirmed(appearance: Dictionary)
signal cancelled()

const COL_BG := FrontierTheme.COL_BG_DEEP
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS

var standalone_modal: bool = false
var _draft: Dictionary = HeroAppearance.default_appearance()
var _preview: HeroPreviewViewport
var _poncho_chk: CheckButton
var _swatch_buttons: Dictionary = {}  # field -> Array[{key, btn}]
var _style_buttons: Dictionary = {}   # style_key -> Button
var _kyber_label: Label
var _has_force: bool = true
var _model_path: String = ""
var _equipped_gear: Dictionary = {}


func _init(is_modal: bool = false) -> void:
	standalone_modal = is_modal


func _ready() -> void:
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, standalone_modal, 18 if standalone_modal else 14, 14 if standalone_modal else 10)
	if standalone_modal:
		custom_minimum_size = Vector2(760, 490)
	_build_ui()
	set_appearance(_draft, false)


func _make_style(bg: Color, border: Color, radius: int, pad: int) -> StyleBoxTexture:
	var _unused_r: int = radius
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.5, pad, pad, bg)


func _build_ui() -> void:
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	if standalone_modal:
		var head := HBoxContainer.new()
		root_v.add_child(head)
		var title := Label.new()
		title.text = "Wardrobe Mirror — Character Customization"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", COL_INK)
		head.add_child(title)
		var sub := Label.new()
		sub.text = "Updates 3P body, 1P gloves & co-op squadmates"
		sub.add_theme_font_size_override("font_size", 11)
		sub.add_theme_color_override("font_color", COL_MUTED)
		head.add_child(sub)

	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 14)
	root_v.add_child(body_h)

	if standalone_modal:
		var pv_frame := PanelContainer.new()
		pv_frame.custom_minimum_size = Vector2(300, 360)
		pv_frame.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.050, 0.048, 0.90), COL_HAIRLINE, 8, 6))
		body_h.add_child(pv_frame)
		_preview = HeroPreviewViewport.new()
		_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pv_frame.add_child(_preview)
		if _model_path != "":
			_preview.set_model_path(_model_path)
		if not _equipped_gear.is_empty():
			_preview.set_equipped_gear(_equipped_gear)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if not standalone_modal:
		scroll.custom_minimum_size = Vector2(0, 290)
	body_h.add_child(scroll)

	var cols := VBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	scroll.add_child(cols)

	_add_swatch_row(cols, "Skin Tone", "skin_id", HeroAppearance.SKIN_ORDER, HeroAppearance.SKIN_SWATCHES)
	_add_hair_style_row(cols)
	_add_swatch_row(cols, "Hair Color", "hair_color", HeroAppearance.HAIR_COLOR_ORDER, HeroAppearance.HAIR_COLORS)
	_add_swatch_row(cols, "Eye Color", "eye_color", HeroAppearance.EYE_ORDER, HeroAppearance.EYE_SWATCHES)
	_add_swatch_row(cols, "Outfit Primary", "outfit_primary", HeroAppearance.OUTFIT_PRIMARY_ORDER, HeroAppearance.OUTFIT_PRIMARY_SWATCHES)
	_add_swatch_row(cols, "Outfit Accent / Poncho", "outfit_accent", HeroAppearance.OUTFIT_ACCENT_ORDER, HeroAppearance.OUTFIT_ACCENT_SWATCHES)
	_add_swatch_row(cols, "Glove Leather (1P Hands)", "glove_color", HeroAppearance.GLOVE_ORDER, HeroAppearance.GLOVE_SWATCHES)
	_kyber_label = _add_swatch_row(cols, "Lightsaber Kyber", "kyber_id", HeroAppearance.KYBER_ORDER, HeroAppearance.KYBER_SWATCHES)

	_poncho_chk = CheckButton.new()
	_poncho_chk.text = "Wear Frontier Poncho"
	_poncho_chk.add_theme_font_size_override("font_size", 12)
	_poncho_chk.add_theme_color_override("font_color", COL_INK)
	_poncho_chk.toggled.connect(func(on: bool) -> void:
		_draft["show_poncho"] = on
		_notify_changed())
	cols.add_child(_poncho_chk)

	var rand_btn := Button.new()
	rand_btn.text = "Randomize Look"
	rand_btn.custom_minimum_size = Vector2(0, 30)
	rand_btn.add_theme_font_size_override("font_size", 12)
	rand_btn.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.115, 0.105, 0.94), COL_HAIRLINE, 6, 8))
	rand_btn.add_theme_color_override("font_color", COL_INK)
	rand_btn.pressed.connect(func() -> void:
		set_appearance(HeroAppearance.randomize_appearance(), true))
	cols.add_child(rand_btn)

	if standalone_modal:
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 10)
		root_v.add_child(foot)
		var cancel_btn := Button.new()
		cancel_btn.text = "Cancel"
		cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel_btn.custom_minimum_size = Vector2(0, 36)
		cancel_btn.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.11, 0.10, 0.94), COL_HAIRLINE, 6, 10))
		cancel_btn.add_theme_color_override("font_color", COL_INK)
		cancel_btn.pressed.connect(func() -> void: cancelled.emit())
		foot.add_child(cancel_btn)

		var save_btn := Button.new()
		save_btn.text = "Save & Equip Look"
		save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_btn.custom_minimum_size = Vector2(0, 36)
		save_btn.add_theme_stylebox_override("normal", _make_style(COL_ACCENT, COL_ACCENT, 6, 10))
		save_btn.add_theme_stylebox_override("hover", _make_style(COL_ACCENT.lightened(0.08), COL_ACCENT, 6, 10))
		save_btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04))
		save_btn.pressed.connect(func() -> void: confirmed.emit(_draft.duplicate(true)))
		foot.add_child(save_btn)


func _add_swatch_row(parent: VBoxContainer, label_text: String, field: String, order: PackedStringArray, table: Dictionary) -> Label:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_MUTED)
	parent.add_child(lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var list: Array = []
	for key in order:
		var info: Dictionary = table[key]
		var col: Color = info["color"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(28, 24)
		btn.tooltip_text = str(info["name"])
		btn.add_theme_stylebox_override("normal", _make_style(col, COL_HAIRLINE, 5, 2))
		btn.add_theme_stylebox_override("hover", _make_style(col.lightened(0.10), Color.WHITE, 5, 2))
		btn.add_theme_stylebox_override("focus", _make_style(col, COL_ACCENT, 5, 2))
		var k_cap: String = str(key)
		btn.pressed.connect(func() -> void:
			_draft[field] = k_cap
			_refresh_active_highlights()
			_notify_changed())
		row.add_child(btn)
		list.append({"key": k_cap, "btn": btn, "col": col})
	_swatch_buttons[field] = list
	return lbl


func _add_hair_style_row(parent: VBoxContainer) -> void:
	var lbl := Label.new()
	lbl.text = "Hair / Species Style"
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_MUTED)
	parent.add_child(lbl)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	for sk in HeroAppearance.HAIR_STYLE_ORDER:
		var sinfo: Dictionary = HeroAppearance.HAIR_STYLES[sk]
		var btn := Button.new()
		btn.text = str(sinfo["name"])
		btn.custom_minimum_size = Vector2(0, 26)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", COL_INK)
		var sk_cap: String = str(sk)
		btn.pressed.connect(func() -> void:
			_draft["hair_style"] = sk_cap
			_refresh_active_highlights()
			_notify_changed())
		grid.add_child(btn)
		_style_buttons[sk_cap] = btn


func set_appearance(appearance_raw: Variant, emit_sig: bool = false) -> void:
	_draft = HeroAppearance.sanitize(appearance_raw)
	if _poncho_chk != null:
		_poncho_chk.set_pressed_no_signal(bool(_draft["show_poncho"]))
	_refresh_active_highlights()
	if _preview != null:
		_preview.set_appearance(_draft)
	if emit_sig:
		appearance_changed.emit(_draft.duplicate(true))


func get_appearance() -> Dictionary:
	return _draft.duplicate(true)


func set_has_force(has_force: bool) -> void:
	_has_force = has_force
	if _kyber_label != null:
		_kyber_label.text = "Lightsaber Kyber" if has_force else "Lightsaber Kyber (requires Force access)"
	if _swatch_buttons.has("kyber_id"):
		for entry in _swatch_buttons["kyber_id"]:
			var btn: Button = entry["btn"]
			btn.disabled = not has_force
			btn.modulate.a = 1.0 if has_force else 0.35
	if _preview != null:
		_preview.set_has_force(has_force)


func set_preview_closeup(on: bool) -> void:
	if _preview != null:
		_preview.set_closeup(on)


func set_model_path(path: String) -> void:
	_model_path = path
	if _preview != null and _model_path != "":
		_preview.set_model_path(_model_path)


func set_equipped_gear(equipped_gear: Dictionary) -> void:
	_equipped_gear = equipped_gear.duplicate(true)
	if _preview != null:
		_preview.set_equipped_gear(_equipped_gear)


func _refresh_active_highlights() -> void:
	for field in _swatch_buttons.keys():
		var cur_k: String = str(_draft.get(field, ""))
		for entry in _swatch_buttons[field]:
			var btn: Button = entry["btn"]
			var col: Color = entry["col"]
			var active: bool = (str(entry["key"]) == cur_k)
			var sb := StyleBoxFlat.new()
			sb.bg_color = col
			sb.border_color = FrontierTheme.COL_BRASS_BRIGHT if active else FrontierTheme.COL_BRASS_DIM
			sb.set_border_width_all(2 if active else 1)
			sb.set_corner_radius_all(3)
			sb.content_margin_left = 2
			sb.content_margin_right = 2
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			btn.add_theme_stylebox_override("normal", sb)
	var cur_style: String = str(_draft.get("hair_style", "frontier"))
	for sk in _style_buttons.keys():
		var btn: Button = _style_buttons[sk]
		var active: bool = (str(sk) == cur_style)
		FrontierTheme.apply_button(btn, active, 10, 5)


func _notify_changed() -> void:
	if _preview != null:
		_preview.set_appearance(_draft)
	appearance_changed.emit(_draft.duplicate(true))
