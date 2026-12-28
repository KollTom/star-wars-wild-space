class_name MainMenuUI
extends Control

# Unslopped Main Menu, Account Sign-In, Locked Hero Creator (up to 6 slots),
# and Co-op Galaxy Invite-Code Lobby over a calm live Mos Vespera backdrop.

const COL_SURFACE := Color(0.075, 0.072, 0.068, 0.88)
const COL_SURFACE_RAISED := Color(0.115, 0.110, 0.102, 0.94)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.14)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_ERR := Color(0.88, 0.36, 0.28, 1.0)

const ARCHETYPE_PERKS: Dictionary[String, String] = {
	"Force Exile": "Bonus Force stamina (+15) and stronger Force Push",
	"Slicer / Engineer": "Faster stamina recovery (30/s) for sustained combat",
	"Frontier Hunter": "Extra vitality (+20 HP) and faster blaster cycle",
	"Ace Drifter": "Expanded jetpack fuel tank (+25) for aerial mobility",
}

var _status_lbl: Label
var _error_lbl: Label
var _connect_section: VBoxContainer
var _roster_section: VBoxContainer
var _create_section: VBoxContainer
var _hero_list_box: VBoxContainer
var _user_edit: LineEdit
var _pass_edit: LineEdit
var _hero_name_edit: LineEdit
var _arch_opt: OptionButton
var _arch_desc_lbl: Label
var _kyber_opt: OptionButton
var _preset_buttons: Array[Button] = []
var _attr_vals: Dictionary = {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}
var _attr_val_labels: Dictionary = {}
var _attr_pool_lbl: Label
var _attr_preview_lbl: Label
var _invite_edit: LineEdit
var _offline_btn: Button
var _coop_create_btn: Button
var _coop_join_row: HBoxContainer
var _solo_enter_btn: Button
var _selected_hero_id: String = ""
var _heroes: Array = []
var _is_online_mode: bool = false
var _pending_login: bool = false
var _draft_appearance: Dictionary = HeroAppearance.default_appearance()
var _hero_preview: HeroPreviewViewport
var _customizer_panel: CharacterCustomizerPanel
var _cr_tab_stats_btn: Button
var _cr_tab_app_btn: Button
var _cr_stats_scroll: ScrollContainer
var _settings_overlay: ColorRect
var _settings_panel: SettingsPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_backdrop()
	_build_ui()

	if HolonetNet != null:
		HolonetNet.connection_status_changed.connect(_on_conn_status)
		HolonetNet.login_completed.connect(_on_login_completed)
		HolonetNet.heroes_updated.connect(_on_heroes_updated)
		HolonetNet.room_entered.connect(_on_room_entered)
		HolonetNet.room_error.connect(_on_room_error)

	if _offline_btn != null:
		_offline_btn.grab_focus()


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _make_btn(label: String, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 36)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	var bg_norm: Color = COL_ACCENT if primary else COL_SURFACE_RAISED
	var fg_norm: Color = Color(0.08, 0.06, 0.04) if primary else COL_INK
	btn.add_theme_color_override("font_color", fg_norm)
	btn.add_theme_color_override("font_hover_color", fg_norm)
	btn.add_theme_color_override("font_focus_color", fg_norm)
	var s_norm := _make_style(bg_norm, COL_ACCENT if primary else COL_HAIRLINE, 6, 10)
	s_norm.content_margin_top = 6
	s_norm.content_margin_bottom = 6
	var s_hov := _make_style(bg_norm.lightened(0.08), COL_ACCENT if primary else Color(0.92, 0.87, 0.79, 0.3), 6, 10)
	s_hov.content_margin_top = 6
	s_hov.content_margin_bottom = 6
	var s_foc := _make_style(bg_norm.lightened(0.10), COL_ACCENT, 6, 10)
	s_foc.content_margin_top = 6
	s_foc.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", s_norm)
	btn.add_theme_stylebox_override("hover", s_hov)
	btn.add_theme_stylebox_override("pressed", s_foc)
	btn.add_theme_stylebox_override("focus", s_foc)
	return btn


func _make_input(placeholder: String, secret: bool = false) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.secret = secret
	le.custom_minimum_size = Vector2(0, 36)
	le.add_theme_font_size_override("font_size", 13)
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_MUTED)
	le.add_theme_stylebox_override("normal", _make_style(Color(0.055, 0.052, 0.048, 0.94), COL_HAIRLINE, 6, 10))
	le.add_theme_stylebox_override("focus", _make_style(Color(0.065, 0.060, 0.055, 0.96), COL_ACCENT, 6, 10))
	return le


func _build_backdrop() -> void:
	# Smooth warm dusk gradient matching Mos Vespera twilight (no harsh rectangular splits)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.11, 0.088, 0.115, 1.0),
		Color(0.18, 0.115, 0.095, 1.0),
		Color(0.12, 0.082, 0.068, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.2, 0.0)
	gtex.fill_to = Vector2(0.85, 1.0)
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = gtex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var hsplit := HBoxContainer.new()
	hsplit.add_theme_constant_override("separation", 32)
	margin.add_child(hsplit)

	# Left column: title + active panel (compact, unclipped at 1280x720+)
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(396, 0)
	left_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_col.add_theme_constant_override("separation", 16)
	hsplit.add_child(left_col)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 4)
	left_col.add_child(title_box)

	var title := Label.new()
	title.text = "Star Wars: Wild Space"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", COL_INK)
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "Kessara frontier · Holonet %s:%d" % [ServerConfig.get_host(), ServerConfig.get_port()]
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", COL_MUTED)
	title_box.add_child(sub)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(COL_SURFACE, COL_HAIRLINE, 10, 20))
	left_col.add_child(card)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 12)
	card.add_child(card_v)

	# ---- SECTION 1: Connect / Play Offline ----
	_connect_section = VBoxContainer.new()
	_connect_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_connect_section)

	_offline_btn = _make_btn("Play offline solo", true)
	_offline_btn.pressed.connect(_on_play_offline)
	_connect_section.add_child(_offline_btn)

	var div_lbl := Label.new()
	div_lbl.text = "Or sign in to central co-op server"
	div_lbl.add_theme_font_size_override("font_size", 12)
	div_lbl.add_theme_color_override("font_color", COL_MUTED)
	_connect_section.add_child(div_lbl)

	_user_edit = _make_input("Callsign (2–24 chars)")
	_connect_section.add_child(_user_edit)
	_pass_edit = _make_input("Passkey (auto-registers new callsign)", true)
	_connect_section.add_child(_pass_edit)

	var login_btn := _make_btn("Sign in to Holonet")
	login_btn.pressed.connect(_on_sign_in_online)
	_connect_section.add_child(login_btn)

	var settings_btn := _make_btn("Settings")
	settings_btn.pressed.connect(_open_settings)
	_connect_section.add_child(settings_btn)

	# ---- SECTION 2: Hero Roster + Launch ----
	_roster_section = VBoxContainer.new()
	_roster_section.visible = false
	_roster_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_roster_section)

	var r_head := HBoxContainer.new()
	_roster_section.add_child(r_head)
	var r_title := Label.new()
	r_title.text = "Heroes"
	r_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_title.add_theme_font_size_override("font_size", 14)
	r_title.add_theme_color_override("font_color", COL_INK)
	r_head.add_child(r_title)

	var new_hero_btn := _make_btn("New hero")
	new_hero_btn.custom_minimum_size = Vector2(96, 30)
	new_hero_btn.pressed.connect(_open_create_hero)
	r_head.add_child(new_hero_btn)

	_hero_list_box = VBoxContainer.new()
	_hero_list_box.add_theme_constant_override("separation", 6)
	_roster_section.add_child(_hero_list_box)

	_solo_enter_btn = _make_btn("Enter Mos Vespera", true)
	_solo_enter_btn.pressed.connect(_on_enter_solo)
	_roster_section.add_child(_solo_enter_btn)

	_coop_create_btn = _make_btn("Open co-op galaxy room", true)
	_coop_create_btn.visible = false
	_coop_create_btn.pressed.connect(_on_create_room)
	_roster_section.add_child(_coop_create_btn)

	_coop_join_row = HBoxContainer.new()
	_coop_join_row.visible = false
	_coop_join_row.add_theme_constant_override("separation", 8)
	_roster_section.add_child(_coop_join_row)
	_invite_edit = _make_input("Invite code (e.g. WLD-482)")
	_invite_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coop_join_row.add_child(_invite_edit)
	var join_btn := _make_btn("Join")
	join_btn.custom_minimum_size = Vector2(84, 36)
	join_btn.pressed.connect(_on_join_room)
	_coop_join_row.add_child(join_btn)

	var back_btn := _make_btn("Back")
	back_btn.pressed.connect(_on_back_to_connect)
	_roster_section.add_child(back_btn)

	# ---- SECTION 3: Create Locked Hero (5 Presets + 13-pt Buy) ----
	_create_section = VBoxContainer.new()
	_create_section.visible = false
	_create_section.add_theme_constant_override("separation", 8)
	card_v.add_child(_create_section)

	var cr_title := Label.new()
	cr_title.text = "Create locked hero"
	cr_title.add_theme_font_size_override("font_size", 14)
	cr_title.add_theme_color_override("font_color", COL_INK)
	_create_section.add_child(cr_title)

	var cr_tabs := HBoxContainer.new()
	cr_tabs.add_theme_constant_override("separation", 6)
	_create_section.add_child(cr_tabs)
	_cr_tab_stats_btn = _make_btn("Identity & Stats", true)
	_cr_tab_stats_btn.custom_minimum_size = Vector2(0, 30)
	_cr_tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_stats_btn.pressed.connect(func() -> void: _set_create_tab(false))
	cr_tabs.add_child(_cr_tab_stats_btn)
	_cr_tab_app_btn = _make_btn("Appearance", false)
	_cr_tab_app_btn.custom_minimum_size = Vector2(0, 30)
	_cr_tab_app_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_app_btn.pressed.connect(func() -> void: _set_create_tab(true))
	cr_tabs.add_child(_cr_tab_app_btn)

	_cr_stats_scroll = ScrollContainer.new()
	_cr_stats_scroll.custom_minimum_size = Vector2(0, 300)
	_cr_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_create_section.add_child(_cr_stats_scroll)

	var cr_inner := VBoxContainer.new()
	cr_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr_inner.add_theme_constant_override("separation", 7)
	_cr_stats_scroll.add_child(cr_inner)

	_customizer_panel = CharacterCustomizerPanel.new(false)
	_customizer_panel.name = "MainMenuCustomizer"
	_customizer_panel.visible = false
	_customizer_panel.appearance_changed.connect(_on_customizer_changed)
	_create_section.add_child(_customizer_panel)

	var preset_lbl := Label.new()
	preset_lbl.text = "Presets (1-click fill)"
	preset_lbl.add_theme_font_size_override("font_size", 11)
	preset_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(preset_lbl)

	var preset_grid := GridContainer.new()
	preset_grid.columns = 2
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 4)
	cr_inner.add_child(preset_grid)
	for p_dict in HeroStats.PRESETS:
		var pb := _make_btn(str(p_dict["name"]))
		pb.custom_minimum_size = Vector2(0, 28)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.tooltip_text = "%s — %s" % [str(p_dict["archetype"]), str(p_dict["summary"])]
		var pid: String = str(p_dict["id"])
		pb.pressed.connect(func() -> void: _apply_preset(pid))
		preset_grid.add_child(pb)
		_preset_buttons.append(pb)

	_hero_name_edit = _make_input("Hero name")
	cr_inner.add_child(_hero_name_edit)

	_arch_opt = OptionButton.new()
	_arch_opt.custom_minimum_size = Vector2(0, 32)
	for arch in AccountStore.VALID_ARCHETYPES:
		_arch_opt.add_item(arch)
	_arch_opt.item_selected.connect(_on_arch_selected)
	cr_inner.add_child(_arch_opt)

	_arch_desc_lbl = Label.new()
	_arch_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arch_desc_lbl.add_theme_font_size_override("font_size", 11)
	_arch_desc_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(_arch_desc_lbl)
	_on_arch_selected(0)

	_kyber_opt = OptionButton.new()
	_kyber_opt.custom_minimum_size = Vector2(0, 32)
	for kid in HeroAppearance.KYBER_ORDER:
		var kinfo: Dictionary = HeroAppearance.KYBER_SWATCHES[kid]
		_kyber_opt.add_item("Kyber: " + str(kinfo["name"]))
		_kyber_opt.set_item_metadata(_kyber_opt.item_count - 1, str(kid))
	_kyber_opt.item_selected.connect(func(idx: int) -> void:
		var k_id: String = str(_kyber_opt.get_item_metadata(idx))
		_draft_appearance["kyber_id"] = k_id
		if _customizer_panel != null:
			_customizer_panel.set_appearance(_draft_appearance, false)
		if _hero_preview != null:
			_hero_preview.set_appearance(_draft_appearance))
	cr_inner.add_child(_kyber_opt)

	_attr_pool_lbl = Label.new()
	_attr_pool_lbl.add_theme_font_size_override("font_size", 11)
	_attr_pool_lbl.add_theme_color_override("font_color", COL_ACCENT)
	cr_inner.add_child(_attr_pool_lbl)

	for ak in HeroStats.ATTR_KEYS:
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 6)
		cr_inner.add_child(arow)

		var albl := Label.new()
		albl.text = str(HeroStats.ATTR_LABELS[ak])
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		albl.add_theme_font_size_override("font_size", 12)
		albl.add_theme_color_override("font_color", COL_INK)
		arow.add_child(albl)

		var ak_cap: String = str(ak)
		var minus_b := _make_btn("-")
		minus_b.custom_minimum_size = Vector2(30, 26)
		minus_b.pressed.connect(func() -> void: _adjust_attr(ak_cap, -1))
		arow.add_child(minus_b)

		var vlbl := Label.new()
		vlbl.custom_minimum_size = Vector2(24, 0)
		vlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vlbl.add_theme_font_size_override("font_size", 12)
		vlbl.add_theme_color_override("font_color", COL_INK)
		arow.add_child(vlbl)
		_attr_val_labels[ak_cap] = vlbl

		var plus_b := _make_btn("+")
		plus_b.custom_minimum_size = Vector2(30, 26)
		plus_b.pressed.connect(func() -> void: _adjust_attr(ak_cap, 1))
		arow.add_child(plus_b)

	_attr_preview_lbl = Label.new()
	_attr_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attr_preview_lbl.add_theme_font_size_override("font_size", 11)
	_attr_preview_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(_attr_preview_lbl)

	var lock_note := Label.new()
	lock_note.text = "Archetype is permanently locked to this hero slot"
	lock_note.add_theme_font_size_override("font_size", 11)
	lock_note.add_theme_color_override("font_color", COL_ACCENT)
	cr_inner.add_child(lock_note)
	_refresh_attr_ui()

	var cr_btns := HBoxContainer.new()
	cr_btns.add_theme_constant_override("separation", 8)
	_create_section.add_child(cr_btns)

	var confirm_btn := _make_btn("Confirm hero", true)
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.pressed.connect(_on_confirm_create_hero)
	cr_btns.add_child(confirm_btn)

	var cancel_btn := _make_btn("Cancel")
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.pressed.connect(_show_roster)
	cr_btns.add_child(cancel_btn)

	# Quiet status / error footer
	_status_lbl = Label.new()
	_status_lbl.text = "Ready"
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", COL_MUTED)
	left_col.add_child(_status_lbl)

	_error_lbl = Label.new()
	_error_lbl.text = ""
	_error_lbl.visible = false
	_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_lbl.add_theme_font_size_override("font_size", 12)
	_error_lbl.add_theme_color_override("font_color", COL_ERR)
	left_col.add_child(_error_lbl)

	# Right live 3D drag-to-orbit hero turntable preview
	var preview_panel := PanelContainer.new()
	preview_panel.name = "HeroPreviewFrame"
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.050, 0.048, 0.42), COL_HAIRLINE, 10, 8))
	hsplit.add_child(preview_panel)

	_hero_preview = HeroPreviewViewport.new()
	_hero_preview.name = "MainMenuHeroPreview"
	_hero_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.add_child(_hero_preview)

	# Quiet /unslop modal Settings overlay on Main Menu
	_settings_overlay = ColorRect.new()
	_settings_overlay.name = "MainMenuSettingsOverlay"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.03, 0.03, 0.035, 0.72)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var sc_center := CenterContainer.new()
	sc_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(sc_center)

	_settings_panel = SettingsPanel.new()
	_settings_panel.closed.connect(_close_settings)
	sc_center.add_child(_settings_panel)


func _open_settings() -> void:
	if _settings_overlay == null or _settings_panel == null:
		return
	_settings_panel.sync_from_settings()
	_settings_overlay.visible = true
	_settings_panel.grab_initial_focus()


func _close_settings() -> void:
	if _settings_overlay != null:
		_settings_overlay.visible = false
	if _offline_btn != null:
		_offline_btn.grab_focus()


func _set_error(msg: String) -> void:
	_error_lbl.text = msg
	_error_lbl.visible = (msg != "")


func _on_play_offline() -> void:
	_set_error("")
	_is_online_mode = false
	HolonetNet.is_offline_solo = true
	var store: AccountStore = HolonetNet.get_offline_store()
	var auth: Dictionary = store.authenticate("offline_local", "local_solo_key")
	HolonetNet.active_account = auth
	_heroes = auth.get("heroes", [])
	if _heroes.is_empty():
		var created: Dictionary = store.create_locked_hero("offline_local", "Exile", "Force Exile", "cobalt")
		_heroes = created.get("heroes", [])
	_status_lbl.text = "Offline solo roster"
	_show_roster()


func _on_sign_in_online() -> void:
	var u: String = _user_edit.text.strip_edges()
	var p: String = _pass_edit.text
	if u.length() < 2 or p.length() < 3:
		_set_error("Enter a callsign (2+ chars) and passkey (3+ chars)")
		return
	_set_error("")
	_is_online_mode = true
	_pending_login = true
	_status_lbl.text = "Connecting to %s:%d..." % [ServerConfig.get_host(), ServerConfig.get_port()]
	var err: Error = HolonetNet.connect_to_server()
	if err != OK:
		_pending_login = false
		_set_error("Could not start connection to server")


func _on_conn_status(text: String, is_conn: bool) -> void:
	_status_lbl.text = text
	if is_conn and _pending_login:
		_pending_login = false
		HolonetNet.request_login(_user_edit.text.strip_edges(), _pass_edit.text)


func _on_login_completed(res: Dictionary) -> void:
	if not bool(res.get("ok", false)):
		_set_error(str(res.get("error", "Sign-in failed")))
		return
	_set_error("")
	_heroes = res.get("heroes", [])
	_status_lbl.text = "Signed in as %s" % str(res.get("display_name", ""))
	_show_roster()


func _show_roster() -> void:
	_connect_section.visible = false
	_create_section.visible = false
	_roster_section.visible = true
	_solo_enter_btn.visible = not _is_online_mode
	_coop_create_btn.visible = _is_online_mode
	_coop_join_row.visible = _is_online_mode
	_rebuild_hero_list()
	if _is_online_mode and _coop_create_btn.visible:
		_coop_create_btn.grab_focus()
	elif _solo_enter_btn.visible:
		_solo_enter_btn.grab_focus()


func _rebuild_hero_list() -> void:
	for c in _hero_list_box.get_children():
		c.queue_free()
	if _heroes.is_empty():
		var empty := Label.new()
		empty.text = "No heroes yet — create your first locked hero"
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", COL_MUTED)
		_hero_list_box.add_child(empty)
		_selected_hero_id = ""
		return
	if _selected_hero_id == "":
		_selected_hero_id = str((_heroes[0] as Dictionary).get("hero_id", ""))
	for h_var in _heroes:
		var h: Dictionary = h_var
		var hid: String = str(h.get("hero_id", ""))
		var selected: bool = (hid == _selected_hero_id)
		var btn := _make_btn("%s  ·  Lvl %d %s  ·  %d cr" % [
			str(h.get("name", "Hero")),
			int(h.get("level", 1)),
			str(h.get("archetype", "Force Exile")),
			int(h.get("credits", 0)),
		], false)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if selected:
			btn.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.145, 0.10, 0.96), COL_ACCENT, 6, 10))
		btn.pressed.connect(func() -> void:
			_selected_hero_id = hid
			_sync_roster_preview()
			_rebuild_hero_list())
		_hero_list_box.add_child(btn)
	_sync_roster_preview()


func _draft_has_force() -> bool:
	var arch: String = _arch_opt.get_item_text(_arch_opt.selected) if _arch_opt != null else "Force Exile"
	return HeroStats.dict_has_force_access({"archetype": arch, "attributes": _attr_vals, "force_rank": 0})


func _sync_creator_force_state() -> void:
	var hf: bool = _draft_has_force()
	if _kyber_opt != null:
		_kyber_opt.disabled = not hf
		_kyber_opt.modulate.a = 1.0 if hf else 0.45
		_kyber_opt.tooltip_text = "" if hf else "Lightsaber requires Force access (Force Exile or FOR 4+)"
	if _customizer_panel != null:
		_customizer_panel.set_has_force(hf)
	if _hero_preview != null:
		_hero_preview.set_has_force(hf)


func _sync_roster_preview() -> void:
	if _hero_preview == null:
		return
	var sel: Dictionary = _get_selected_hero()
	if sel.is_empty():
		_hero_preview.set_appearance(HeroAppearance.default_appearance())
		_hero_preview.set_has_force(true)
	else:
		_hero_preview.set_appearance(HeroAppearance.sanitize(sel.get("appearance", null), str(sel.get("kyber_id", "cobalt"))))
		_hero_preview.set_has_force(HeroStats.dict_has_force_access(sel))


func _set_create_tab(show_appearance: bool) -> void:
	if _cr_stats_scroll != null:
		_cr_stats_scroll.visible = not show_appearance
	if _customizer_panel != null:
		_customizer_panel.visible = show_appearance
	if _cr_tab_stats_btn != null:
		_cr_tab_stats_btn.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.145, 0.10, 0.96) if not show_appearance else COL_SURFACE_RAISED, COL_ACCENT if not show_appearance else COL_HAIRLINE, 6, 8))
	if _cr_tab_app_btn != null:
		_cr_tab_app_btn.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.145, 0.10, 0.96) if show_appearance else COL_SURFACE_RAISED, COL_ACCENT if show_appearance else COL_HAIRLINE, 6, 8))


func _on_customizer_changed(new_app: Dictionary) -> void:
	_draft_appearance = HeroAppearance.sanitize(new_app)
	if _hero_preview != null:
		_hero_preview.set_appearance(_draft_appearance)
	if _kyber_opt != null:
		var kid: String = str(_draft_appearance["kyber_id"])
		for i in _kyber_opt.item_count:
			if str(_kyber_opt.get_item_metadata(i)) == kid:
				_kyber_opt.select(i)
				break


func _open_create_hero() -> void:
	_set_error("")
	_roster_section.visible = false
	_create_section.visible = true
	_set_create_tab(false)
	_apply_preset("kaelen_voss")
	_hero_name_edit.grab_focus()


func _apply_preset(preset_id: String) -> void:
	var p: Dictionary = HeroStats.get_preset(preset_id)
	if _hero_name_edit != null:
		_hero_name_edit.text = str(p["name"])
	var arch: String = str(p["archetype"])
	if _arch_opt != null:
		for i in _arch_opt.item_count:
			if _arch_opt.get_item_text(i) == arch:
				_arch_opt.select(i)
				_on_arch_selected(i)
				break
	_draft_appearance = HeroAppearance.default_appearance(preset_id)
	var kid: String = str(_draft_appearance["kyber_id"])
	if _kyber_opt != null:
		for i in _kyber_opt.item_count:
			if str(_kyber_opt.get_item_metadata(i)) == kid:
				_kyber_opt.select(i)
				break
	if _customizer_panel != null:
		_customizer_panel.set_appearance(_draft_appearance, false)
	if _hero_preview != null:
		_hero_preview.set_appearance(_draft_appearance)
	_attr_vals = (p["attributes"] as Dictionary).duplicate(true)
	_refresh_attr_ui()
	_sync_creator_force_state()


func _attr_points_remaining() -> int:
	var used: int = 0
	for k in HeroStats.ATTR_KEYS:
		used += int(_attr_vals.get(k, HeroStats.BASE_ATTR))
	return HeroStats.TOTAL_CREATE_SUM - used


func _adjust_attr(attr_key: String, delta_val: int) -> void:
	var cur: int = int(_attr_vals.get(attr_key, HeroStats.BASE_ATTR))
	if delta_val > 0:
		if _attr_points_remaining() <= 0 or cur >= HeroStats.MAX_CREATE_ATTR:
			return
		_attr_vals[attr_key] = cur + 1
	else:
		if cur <= HeroStats.BASE_ATTR:
			return
		_attr_vals[attr_key] = cur - 1
	_refresh_attr_ui()


func _refresh_attr_ui() -> void:
	if _attr_pool_lbl == null:
		return
	var rem: int = _attr_points_remaining()
	_attr_pool_lbl.text = "Attributes · %d points remaining" % rem
	for k in HeroStats.ATTR_KEYS:
		var lbl := _attr_val_labels.get(k, null) as Label
		if lbl != null:
			lbl.text = str(int(_attr_vals.get(k, HeroStats.BASE_ATTR)))
	var eng_lvl: int = HeroStats.compute_effective_eng_level(1, int(_attr_vals.get("int", 2)))
	var fs_bool: bool = _draft_has_force()
	var fs: String = "Yes (Lightsaber)" if fs_bool else "No (Blaster only)"
	var hp_est: int = 80 + int(_attr_vals.get("vit", 2)) * 15
	_attr_preview_lbl.text = "HP %d · Eng Lvl %d · Force access: %s" % [hp_est, eng_lvl, fs]
	_sync_creator_force_state()


func _on_arch_selected(idx: int) -> void:
	var arch: String = _arch_opt.get_item_text(idx)
	_arch_desc_lbl.text = ARCHETYPE_PERKS.get(arch, "")
	_sync_creator_force_state()


func _on_confirm_create_hero() -> void:
	var hname: String = _hero_name_edit.text.strip_edges()
	var arch: String = _arch_opt.get_item_text(_arch_opt.selected)
	var kyber: String = str(_draft_appearance.get("kyber_id", str(_kyber_opt.get_item_metadata(_kyber_opt.selected))))
	if _attr_points_remaining() != 0:
		_set_error("Spend all %d attribute points before continuing" % HeroStats.CUSTOM_POOL)
		return
	_set_error("")
	HolonetNet.request_create_hero(hname, arch, kyber, _attr_vals.duplicate(true), _draft_appearance.duplicate(true))


func _on_heroes_updated(heroes: Array, err: String) -> void:
	if err != "":
		_set_error(err)
		return
	_heroes = heroes
	if not _heroes.is_empty():
		_selected_hero_id = str((_heroes[-1] as Dictionary).get("hero_id", ""))
	_show_roster()


func _get_selected_hero() -> Dictionary:
	for h_var in _heroes:
		var h: Dictionary = h_var
		if str(h.get("hero_id", "")) == _selected_hero_id:
			return h
	return _heroes[0] if not _heroes.is_empty() else {}


func _on_enter_solo() -> void:
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		_set_error("Create a hero first")
		return
	HolonetNet.start_offline_solo(hero)
	LoadingScreen.load_scene(get_tree(), "res://scenes/worlds/kessara/mos_vespera.tscn")


func _on_create_room() -> void:
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		_set_error("Create a hero first")
		return
	_set_error("")
	HolonetNet.request_create_room(str(hero["hero_id"]))


func _on_join_room() -> void:
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		_set_error("Create a hero first")
		return
	var code: String = _invite_edit.text.strip_edges()
	if code.length() < 4:
		_set_error("Enter a valid invite code")
		return
	_set_error("")
	HolonetNet.request_join_room(code, str(hero["hero_id"]))


func _on_room_entered(_room_info: Dictionary) -> void:
	LoadingScreen.load_scene(get_tree(), "res://scenes/worlds/kessara/mos_vespera.tscn")


func _on_room_error(msg: String) -> void:
	_set_error(msg)


func _on_back_to_connect() -> void:
	_set_error("")
	HolonetNet.disconnect_session()
	_roster_section.visible = false
	_create_section.visible = false
	_connect_section.visible = true
	_offline_btn.grab_focus()
