class_name SettingsPanel
extends PanelContainer

# Reusable /unslop Settings Panel shared by Ground HUD and Flight HUD Pause Menus.

signal closed()

const COL_BG := Color(0.085, 0.080, 0.075, 0.97)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.16)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)

var _flight_sens_slider: HSlider
var _flight_sens_lbl: Label
var _invert_y_chk: CheckBox
var _mouse_roll_chk: CheckBox
var _auto_bank_chk: CheckBox
var _ground_sens_slider: HSlider
var _ground_sens_lbl: Label
var _head_bob_chk: CheckBox
var _dev_mode_chk: CheckBox
var _master_slider: HSlider
var _master_lbl: Label
var _sfx_slider: HSlider
var _sfx_lbl: Label
var _music_slider: HSlider
var _music_lbl: Label
var _back_btn: Button
var _syncing: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(420, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	sync_from_settings()


func grab_initial_focus() -> void:
	if _back_btn != null:
		_back_btn.grab_focus()


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.8
	sb.content_margin_bottom = pad * 0.8
	return sb


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _make_style(COL_BG, COL_HAIRLINE, 10, 18))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(390, 440)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)

	var title := Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", COL_INK)
	v.add_child(title)

	v.add_child(_section_label("Flight controls"))
	var fs_row: Array = _slider_row(v, "Flight sensitivity", 0.20, 3.0, 0.05)
	_flight_sens_slider = fs_row[0]
	_flight_sens_lbl = fs_row[1]
	_flight_sens_slider.value_changed.connect(_on_changed)

	_mouse_roll_chk = CheckBox.new()
	_mouse_roll_chk.text = "Mouse X rolls ship (Flight-Sim mode)"
	_mouse_roll_chk.add_theme_font_size_override("font_size", 12)
	_mouse_roll_chk.add_theme_color_override("font_color", COL_INK)
	_mouse_roll_chk.toggled.connect(_on_toggled)
	v.add_child(_mouse_roll_chk)

	_invert_y_chk = CheckBox.new()
	_invert_y_chk.text = "Invert flight pitch (Y-axis)"
	_invert_y_chk.add_theme_font_size_override("font_size", 12)
	_invert_y_chk.add_theme_color_override("font_color", COL_INK)
	_invert_y_chk.toggled.connect(_on_toggled)
	v.add_child(_invert_y_chk)

	_auto_bank_chk = CheckBox.new()
	_auto_bank_chk.text = "Auto-bank into turns (classic mode)"
	_auto_bank_chk.add_theme_font_size_override("font_size", 12)
	_auto_bank_chk.add_theme_color_override("font_color", COL_INK)
	_auto_bank_chk.toggled.connect(_on_toggled)
	v.add_child(_auto_bank_chk)

	v.add_child(_section_label("Ground controls"))
	var gs_row: Array = _slider_row(v, "Ground sensitivity", 0.25, 3.0, 0.05)
	_ground_sens_slider = gs_row[0]
	_ground_sens_lbl = gs_row[1]
	_ground_sens_slider.value_changed.connect(_on_changed)

	_head_bob_chk = CheckBox.new()
	_head_bob_chk.text = "First-person walk head-bob"
	_head_bob_chk.add_theme_font_size_override("font_size", 12)
	_head_bob_chk.add_theme_color_override("font_color", COL_INK)
	_head_bob_chk.toggled.connect(_on_toggled)
	v.add_child(_head_bob_chk)

	v.add_child(_section_label("Audio"))
	var m_row: Array = _slider_row(v, "Master volume", 0.0, 1.0, 0.05)
	_master_slider = m_row[0]
	_master_lbl = m_row[1]
	_master_slider.value_changed.connect(_on_changed)

	var s_row: Array = _slider_row(v, "SFX volume", 0.0, 1.0, 0.05)
	_sfx_slider = s_row[0]
	_sfx_lbl = s_row[1]
	_sfx_slider.value_changed.connect(_on_changed)

	var mu_row: Array = _slider_row(v, "Music volume", 0.0, 1.0, 0.05)
	_music_slider = mu_row[0]
	_music_lbl = mu_row[1]
	_music_slider.value_changed.connect(_on_changed)

	v.add_child(_section_label("Developer (temporary alpha)"))
	_dev_mode_chk = CheckBox.new()
	_dev_mode_chk.text = "Enable Developer Mode (unlocks & cheats [F9])"
	_dev_mode_chk.add_theme_font_size_override("font_size", 12)
	_dev_mode_chk.add_theme_color_override("font_color", COL_ACCENT)
	_dev_mode_chk.toggled.connect(_on_toggled)
	v.add_child(_dev_mode_chk)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	v.add_child(btns)

	var reset_btn := _make_btn("Reset defaults", false)
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.pressed.connect(func() -> void:
		if GameSettings != null:
			GameSettings.reset_defaults()
		sync_from_settings())
	btns.add_child(reset_btn)

	_back_btn = _make_btn("Back", true)
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_btn.pressed.connect(func() -> void: closed.emit())
	btns.add_child(_back_btn)


func _section_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", COL_ACCENT)
	return l


func _slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(138, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COL_INK)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(46, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 11)
	val_lbl.add_theme_color_override("font_color", COL_MUTED)
	row.add_child(val_lbl)
	return [slider, val_lbl]


func _make_btn(label_text: String, primary: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 34)
	btn.add_theme_font_size_override("font_size", 12)
	var bg: Color = COL_ACCENT if primary else Color(0.13, 0.125, 0.118, 0.95)
	var fg: Color = Color(0.08, 0.06, 0.04) if primary else COL_INK
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	var sn := _make_style(bg, COL_ACCENT if primary else COL_HAIRLINE, 6, 10)
	btn.add_theme_stylebox_override("normal", sn)
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.08), COL_ACCENT, 6, 10))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.10), COL_ACCENT, 6, 10))
	return btn


func sync_from_settings() -> void:
	if GameSettings == null:
		return
	_syncing = true
	_flight_sens_slider.value = GameSettings.flight_sensitivity
	_mouse_roll_chk.button_pressed = GameSettings.flight_mouse_roll
	_invert_y_chk.button_pressed = GameSettings.flight_invert_y
	_auto_bank_chk.button_pressed = GameSettings.flight_auto_bank
	_ground_sens_slider.value = GameSettings.ground_sensitivity
	_head_bob_chk.button_pressed = GameSettings.fp_head_bob
	_dev_mode_chk.button_pressed = GameSettings.dev_mode
	_master_slider.value = GameSettings.master_volume
	_sfx_slider.value = GameSettings.sfx_volume
	_music_slider.value = GameSettings.music_volume
	_update_labels()
	_syncing = false


func _update_labels() -> void:
	_flight_sens_lbl.text = "%.2fx" % _flight_sens_slider.value
	_ground_sens_lbl.text = "%.2fx" % _ground_sens_slider.value
	_master_lbl.text = "%d%%" % int(round(_master_slider.value * 100.0))
	_sfx_lbl.text = "%d%%" % int(round(_sfx_slider.value * 100.0))
	_music_lbl.text = "%d%%" % int(round(_music_slider.value * 100.0))


func _on_changed(_val: float) -> void:
	if _syncing:
		return
	_apply_and_save()


func _on_toggled(_pressed: bool) -> void:
	if _syncing:
		return
	_apply_and_save()


func _apply_and_save() -> void:
	_update_labels()
	if GameSettings == null:
		return
	GameSettings.flight_sensitivity = _flight_sens_slider.value
	GameSettings.flight_mouse_roll = _mouse_roll_chk.button_pressed
	GameSettings.flight_invert_y = _invert_y_chk.button_pressed
	GameSettings.flight_auto_bank = _auto_bank_chk.button_pressed
	GameSettings.ground_sensitivity = _ground_sens_slider.value
	GameSettings.fp_head_bob = _head_bob_chk.button_pressed
	GameSettings.dev_mode = _dev_mode_chk.button_pressed
	if not GameSettings.dev_mode:
		GameSettings.dev_unlock_all = false
		GameSettings.dev_god_mode = false
	GameSettings.master_volume = _master_slider.value
	GameSettings.sfx_volume = _sfx_slider.value
	GameSettings.music_volume = _music_slider.value
	GameSettings.apply_audio()
	GameSettings.settings_changed.emit()
	GameSettings.save_settings()
