class_name SettingsPanel
extends PanelContainer

# M6.3 Complete /unslop Settings & Keybinding Menu.
# Shared by Main Menu, Ground HUD, and Flight HUD pause menus.
# Fits cleanly at 1280x720, 1707x720, and 1280x960 with 4 structured tabs:
#   Controls · Keybindings · Graphics & Camera · Audio

signal closed()

const COL_BG := FrontierTheme.COL_BG_DEEP
const COL_SURFACE := FrontierTheme.COL_SURFACE_RAISED
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_KEYCAP := Color(0.11, 0.145, 0.21, 0.96)

const TAB_NAMES: PackedStringArray = ["Controls", "Keybindings", "Graphics & Camera", "Audio"]  # same order as GameSettings.SETTINGS_TABS

var _tabs: TabContainer
var _tab_buttons: Array[Button] = []
var _active_tab: int = 0

# Controls tab
var _flight_sens_slider: HSlider
var _flight_sens_lbl: Label
var _invert_y_chk: CheckBox
var _auto_bank_chk: CheckBox
var _ground_sens_slider: HSlider
var _ground_sens_lbl: Label
var _jetpack_flight_chk: CheckBox
var _dev_mode_chk: CheckBox

# Keybindings tab
var _bind_status_lbl: Label
var _bind_buttons: Dictionary = {}  # StringName -> Button
var _listening_action: StringName = &""

# Graphics & Camera tab
var _preset_buttons: Dictionary = {}  # String -> Button
var _fov_slider: HSlider
var _fov_lbl: Label
var _head_bob_chk: CheckBox
var _shake_chk: CheckBox
var _flash_chk: CheckBox

# Audio tab (all 6 buses)
var _audio_sliders: Dictionary = {}  # key -> HSlider
var _audio_labels: Dictionary = {}   # key -> Label
var _ptt_chk: CheckBox
var _mic_bar: HSlider  # how loud the microphone is right now
var _mic_note: Label

var _back_btn: Button
var _reset_btn: Button
var _syncing: bool = false
var _confirm_overlay: ColorRect
var _confirm_lbl: Label
var _confirm_pending_kind: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(600, 480)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	sync_from_settings()
	if GameSettings != null and not GameSettings.keybindings_changed.is_connected(_refresh_binding_labels):
		GameSettings.keybindings_changed.connect(_refresh_binding_labels)


func grab_initial_focus() -> void:
	if _back_btn != null:
		_back_btn.grab_focus()


func set_active_tab(idx: int) -> void:
	_active_tab = clampi(idx, 0, 3)
	if _tabs != null:
		_tabs.current_tab = _active_tab
	for i in _tab_buttons.size():
		var active: bool = (i == _active_tab)
		var b: Button = _tab_buttons[i]
		FrontierTheme.apply_button(b, active, 12, 6)
	if _reset_btn != null:
		_reset_btn.text = "Reset %s" % TAB_NAMES[_active_tab].to_lower()


func _input(event: InputEvent) -> void:
	if _listening_action == &"" or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		get_viewport().set_input_as_handled()
		if k.keycode == KEY_ESCAPE:
			_cancel_listening("Rebind cancelled")
			return
		_commit_rebind(k)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		get_viewport().set_input_as_handled()
		_commit_rebind(mb)
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		get_viewport().set_input_as_handled()
		_commit_rebind(jb)


func _commit_rebind(ev: InputEvent) -> void:
	var target: StringName = _listening_action
	_listening_action = &""
	if GameSettings == null:
		_refresh_binding_labels()
		return
	var res: Dictionary = GameSettings.rebind_action(target, ev, true)
	_refresh_binding_labels()
	var swapped: String = str(res.get("swapped_label", ""))
	if _bind_status_lbl != null:
		if swapped != "":
			_bind_status_lbl.text = "Bound to %s · swapped with %s" % [GameSettings.get_action_binding_label(target), swapped]
		else:
			_bind_status_lbl.text = "Bound to %s" % GameSettings.get_action_binding_label(target)


func _cancel_listening(msg: String) -> void:
	_listening_action = &""
	_refresh_binding_labels()
	if _bind_status_lbl != null:
		_bind_status_lbl.text = msg


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 12) -> StyleBoxTexture:
	var _unused_r: int = radius
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.6, pad, int(maxf(4.0, pad * 0.65)), bg)


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, true, 24, 20)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	add_child(root_v)

	# Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	root_v.add_child(head)

	var title := Label.new()
	title.text = "Settings"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COL_INK)
	head.add_child(title)

	var meta := Label.new()
	meta.text = "Saved automatically"
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", COL_MUTED)
	head.add_child(meta)
	root_v.add_child(FrontierTheme.make_ornate_divider())

	# Tab Bar
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_row)
	_tab_buttons.clear()
	for i in TAB_NAMES.size():
		var tb := _make_btn(TAB_NAMES[i], false)
		tb.custom_minimum_size = Vector2(0, 32)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx_cap: int = i
		tb.pressed.connect(func() -> void:
			_cancel_listening("Click any keycap to rebind")
			set_active_tab(idx_cap))
		tab_row.add_child(tb)
		_tab_buttons.append(tb)

	# Tab Content Container
	_tabs = TabContainer.new()
	_tabs.tabs_visible = false
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.custom_minimum_size = Vector2(560, 336)
	var empty_sb := StyleBoxEmpty.new()
	_tabs.add_theme_stylebox_override("panel", empty_sb)
	root_v.add_child(_tabs)

	_build_controls_tab()
	_build_keybindings_tab()
	_build_graphics_tab()
	_build_audio_tab()

	# Footer Actions
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	root_v.add_child(btns)

	_reset_btn = _make_btn("", false)
	_reset_btn.custom_minimum_size = Vector2(210, 38)
	_reset_btn.pressed.connect(func() -> void:
		_listening_action = &""
		_prompt_reset_confirm(GameSettings.SETTINGS_TABS[_active_tab], "Set everything under %s back to default? The other categories stay as they are." % TAB_NAMES[_active_tab]))
	btns.add_child(_reset_btn)
	set_active_tab(0)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(spacer)

	_back_btn = _make_btn("Done", true)
	_back_btn.custom_minimum_size = Vector2(140, 38)
	_back_btn.pressed.connect(func() -> void:
		_listening_action = &""
		if _confirm_overlay != null:
			_confirm_overlay.visible = false
		closed.emit())
	btns.add_child(_back_btn)

	# In-panel Reset Confirmation Modal (never silently wipes user preferences!)
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.name = "ResetConfirmOverlay"
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.02, 0.03, 0.05, 0.80)
	_confirm_overlay.visible = false
	add_child(_confirm_overlay)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(cc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	FrontierTheme.apply_panel(card, true, 26, 22)
	cc.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)
	var ctitle := Label.new()
	ctitle.text = "Confirm reset"
	ctitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctitle.add_theme_font_size_override("font_size", 18)
	ctitle.add_theme_color_override("font_color", COL_ACCENT)
	cv.add_child(ctitle)
	cv.add_child(FrontierTheme.make_ornate_divider())
	_confirm_lbl = Label.new()
	_confirm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_lbl.add_theme_font_size_override("font_size", 13)
	_confirm_lbl.add_theme_color_override("font_color", COL_INK)
	cv.add_child(_confirm_lbl)
	var c_btns := HBoxContainer.new()
	c_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	c_btns.add_theme_constant_override("separation", 12)
	cv.add_child(c_btns)
	var c_cancel := _make_btn("Cancel", false)
	c_cancel.custom_minimum_size = Vector2(130, 36)
	c_cancel.pressed.connect(func() -> void:
		_confirm_pending_kind = ""
		_confirm_overlay.visible = false)
	c_btns.add_child(c_cancel)
	var c_ok := _make_btn("Confirm reset", true)
	c_ok.name = "ConfirmResetButton"
	c_ok.custom_minimum_size = Vector2(150, 36)
	c_ok.pressed.connect(_execute_confirmed_reset)
	c_btns.add_child(c_ok)


func _prompt_reset_confirm(kind: String, message: String) -> void:
	_confirm_pending_kind = kind
	if _confirm_lbl != null:
		_confirm_lbl.text = message
	if _confirm_overlay != null:
		_confirm_overlay.visible = true


func _execute_confirmed_reset() -> void:
	var kind: String = _confirm_pending_kind
	_confirm_pending_kind = ""
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	if GameSettings == null or kind == "":
		return
	GameSettings.reset_defaults(kind)
	sync_from_settings()
	if kind == "keys" and _bind_status_lbl != null:
		_bind_status_lbl.text = "Keybindings reset to defaults"


func _make_scroll_tab(tab_name: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	return v


func _build_controls_tab() -> void:
	var v := _make_scroll_tab("Controls")
	v.add_child(_section_label("Flight controls"))
	var fs_row: Array = _slider_row(v, "Flight sensitivity", 0.20, 3.0, 0.05)
	_flight_sens_slider = fs_row[0]
	_flight_sens_lbl = fs_row[1]
	_flight_sens_slider.value_changed.connect(_on_changed)

	_invert_y_chk = _make_checkbox("Invert flight pitch (Y-axis)", COL_INK)
	v.add_child(_invert_y_chk)
	_auto_bank_chk = _make_checkbox("Lean into turns", COL_INK)
	v.add_child(_auto_bank_chk)

	v.add_child(_section_label("Ground controls"))
	var gs_row: Array = _slider_row(v, "Ground sensitivity", 0.25, 3.0, 0.05)
	_ground_sens_slider = gs_row[0]
	_ground_sens_lbl = gs_row[1]
	_ground_sens_slider.value_changed.connect(_on_changed)

	_jetpack_flight_chk = _make_checkbox("Jetpack flight mode (off = vertical hover)", COL_INK)
	v.add_child(_jetpack_flight_chk)

	v.add_child(_section_label("Developer"))
	_dev_mode_chk = _make_checkbox("Developer mode (cheats F9, free flying F10, right-click the map to teleport)", COL_ACCENT)
	v.add_child(_dev_mode_chk)


func _build_keybindings_tab() -> void:
	var v := _make_scroll_tab("Keybindings")
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	v.add_child(top_row)

	_bind_status_lbl = Label.new()
	_bind_status_lbl.text = "Click any keycap to rebind"
	_bind_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_status_lbl.add_theme_font_size_override("font_size", 12)
	_bind_status_lbl.add_theme_color_override("font_color", COL_MUTED)
	top_row.add_child(_bind_status_lbl)

	_bind_buttons.clear()
	var last_group: String = ""
	for entry in GameSettings.REBINDABLE_ACTIONS:
		if entry["action"] == "droid_command" and not CompanionDroid.ENABLED:
			continue
		var grp: String = str(entry["group"])
		if grp != last_group:
			last_group = grp
			v.add_child(_section_label(grp))
		var act := StringName(entry["action"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)

		var lbl := Label.new()
		lbl.text = str(entry["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", COL_INK)
		row.add_child(lbl)

		var kb := Button.new()
		kb.custom_minimum_size = Vector2(148, 28)
		kb.add_theme_font_size_override("font_size", 12)
		kb.add_theme_color_override("font_color", COL_INK)
		kb.add_theme_stylebox_override("normal", FrontierTheme.keycap_style())
		kb.add_theme_stylebox_override("hover", FrontierTheme.button_style("hover", false, 8, 4))
		kb.add_theme_stylebox_override("focus", FrontierTheme.button_style("focus", false, 8, 4))
		var act_cap: StringName = act
		kb.pressed.connect(func() -> void:
			_listening_action = act_cap
			_refresh_binding_labels()
			_bind_status_lbl.text = "Press key, mouse, or gamepad button (Esc cancels)")
		row.add_child(kb)
		_bind_buttons[act] = kb


func _build_graphics_tab() -> void:
	var v := _make_scroll_tab("Graphics")
	v.add_child(_section_label("Quality preset"))
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	v.add_child(prow)
	_preset_buttons.clear()
	for spec in [
		["igpu",      "Potato"],
		["balanced",  "Balanced"],
		["cinematic", "Cinematic"],
	]:
		var pid: String = spec[0]
		var pb := _make_btn(spec[1], false)
		pb.custom_minimum_size = Vector2(0, 34)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(func() -> void:
			if GameSettings != null:
				GameSettings.apply_graphics_preset(pid, true)
			_refresh_preset_buttons())
		prow.add_child(pb)
		_preset_buttons[pid] = pb

	var pnote := Label.new()
	pnote.text = "Potato runs fastest, for computers without a separate graphics card. Balanced looks better. Cinematic looks best and needs a strong graphics card."
	pnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pnote.add_theme_font_size_override("font_size", 11)
	pnote.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(pnote)

	v.add_child(_section_label("Camera"))
	var fov_row: Array = _slider_row(v, "Field of view", 65.0, 105.0, 1.0)
	_fov_slider = fov_row[0]
	_fov_lbl = fov_row[1]
	_fov_slider.value_changed.connect(_on_changed)

	_head_bob_chk = _make_checkbox("First-person walk head-bob", COL_INK)
	v.add_child(_head_bob_chk)

	v.add_child(_section_label("Accessibility"))
	_shake_chk = _make_checkbox("Camera shake on hits and explosions", COL_INK)
	v.add_child(_shake_chk)
	_flash_chk = _make_checkbox("Screen flashes, also during hyperspace jumps", COL_INK)
	v.add_child(_flash_chk)


func _build_audio_tab() -> void:
	var v := _make_scroll_tab("Audio")
	v.add_child(_section_label("Audio mixer"))
	_audio_sliders.clear()
	_audio_labels.clear()
	for spec in [
		["master_volume",   "Master"],
		["music_volume",    "Music"],
		["sfx_volume",      "SFX"],
		["ambience_volume", "Ambience"],
		["voice_volume",    "Voice"],
		["ui_volume",       "UI"],
	]:
		var key: String = spec[0]
		var pair: Array = _slider_row(v, spec[1], 0.0, 1.0, 0.05)
		var sl: HSlider = pair[0]
		var lb: Label = pair[1]
		sl.value_changed.connect(_on_changed)
		_audio_sliders[key] = sl
		_audio_labels[key] = lb

	v.add_child(_section_label("Voice chat"))
	_ptt_chk = _make_checkbox("Push-to-talk (off = your voice is sent when you speak)", COL_INK)
	v.add_child(_ptt_chk)
	var mic: Array = _slider_row(v, "Loud enough from", 0.0, 1.0, 0.05)
	mic[0].value_changed.connect(_on_changed)
	_audio_sliders["mic_threshold"] = mic[0]
	_audio_labels["mic_threshold"] = mic[1]
	_mic_bar = _slider_row(v, "You right now", 0.0, 1.0, 0.01)[0]
	_mic_bar.editable = false
	_mic_note = Label.new()
	_mic_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mic_note.add_theme_font_size_override("font_size", 11)
	_mic_note.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_mic_note)


func _process(_delta: float) -> void:
	if _mic_bar.is_visible_in_tree():
		_mic_bar.value = CommsVoice.level


func _make_checkbox(text_val: String, color: Color) -> CheckBox:
	var chk := CheckBox.new()
	chk.text = text_val
	chk.add_theme_font_size_override("font_size", 12)
	chk.add_theme_color_override("font_color", color)
	chk.toggled.connect(_on_toggled)
	return chk


func _section_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", COL_ACCENT)
	return l


func _slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(144, 0)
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
	val_lbl.custom_minimum_size = Vector2(52, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 11)
	val_lbl.add_theme_color_override("font_color", COL_MUTED)
	row.add_child(val_lbl)
	return [slider, val_lbl]


func _make_btn(label_text: String, primary: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 32)
	btn.add_theme_font_size_override("font_size", 12)
	FrontierTheme.apply_button(btn, primary, 12, 6)
	return btn


func sync_from_settings() -> void:
	if GameSettings == null:
		return
	_syncing = true
	_flight_sens_slider.value = GameSettings.flight_sensitivity
	_invert_y_chk.button_pressed = GameSettings.flight_invert_y
	_auto_bank_chk.button_pressed = GameSettings.flight_auto_bank
	_ground_sens_slider.value = GameSettings.ground_sensitivity
	_jetpack_flight_chk.button_pressed = GameSettings.jetpack_flight_mode
	_dev_mode_chk.button_pressed = GameSettings.dev_mode
	_fov_slider.value = GameSettings.fov_deg
	_head_bob_chk.button_pressed = GameSettings.fp_head_bob
	_shake_chk.button_pressed = GameSettings.camera_shake_enabled
	_flash_chk.button_pressed = GameSettings.flash_effects_enabled
	_ptt_chk.button_pressed = GameSettings.push_to_talk
	for key in _audio_sliders.keys():
		(_audio_sliders[key] as HSlider).value = float(GameSettings.get(key))
	_refresh_preset_buttons()
	_refresh_binding_labels()
	_update_labels()
	_syncing = false


func _refresh_preset_buttons() -> void:
	var cur: String = GameSettings.graphics_preset if GameSettings != null else "balanced"
	for pid in _preset_buttons.keys():
		var active: bool = (str(pid) == cur)
		var b: Button = _preset_buttons[pid]
		FrontierTheme.apply_button(b, active, 12, 6)


func _refresh_binding_labels() -> void:
	for act in _bind_buttons.keys():
		var b: Button = _bind_buttons[act]
		if act == _listening_action:
			b.text = "Press key..."
			b.add_theme_stylebox_override("normal", FrontierTheme.button_style("focus", false, 8, 4))
		else:
			b.text = GameSettings.get_action_binding_label(act) if GameSettings != null else "—"
			b.add_theme_stylebox_override("normal", FrontierTheme.keycap_style())


func _update_labels() -> void:
	_flight_sens_lbl.text = "%.2fx" % _flight_sens_slider.value
	_ground_sens_lbl.text = "%.2fx" % _ground_sens_slider.value
	_fov_lbl.text = "%d°" % int(round(_fov_slider.value))
	for key in _audio_sliders.keys():
		var sl: HSlider = _audio_sliders[key]
		var lb: Label = _audio_labels[key]
		lb.text = "%d%%" % int(round(sl.value * 100.0))
	(_audio_sliders["mic_threshold"] as HSlider).editable = not _ptt_chk.button_pressed
	if _audio_sliders["mic_threshold"].value == 0.0:
		_audio_labels["mic_threshold"].text = "Always"
	_mic_note.text = ("Hold %s to talk." % GameSettings.get_action_binding_label(&"voice_ptt") if _ptt_chk.button_pressed \
			else "The lower bar moves while you are in co-op. At 0 your voice is always sent. Headphones keep your friends from hearing themselves.")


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
	GameSettings.flight_invert_y = _invert_y_chk.button_pressed
	GameSettings.flight_auto_bank = _auto_bank_chk.button_pressed
	GameSettings.ground_sensitivity = _ground_sens_slider.value
	GameSettings.jetpack_flight_mode = _jetpack_flight_chk.button_pressed
	GameSettings.dev_mode = _dev_mode_chk.button_pressed
	if not GameSettings.dev_mode:
		GameSettings.clear_dev_toggles()
	GameSettings.fov_deg = _fov_slider.value
	GameSettings.fp_head_bob = _head_bob_chk.button_pressed
	GameSettings.camera_shake_enabled = _shake_chk.button_pressed
	GameSettings.flash_effects_enabled = _flash_chk.button_pressed
	GameSettings.push_to_talk = _ptt_chk.button_pressed
	for key in _audio_sliders.keys():
		GameSettings.set(key, (_audio_sliders[key] as HSlider).value)
	GameSettings.apply_audio()
	GameSettings.settings_changed.emit()
	GameSettings.save_settings()
