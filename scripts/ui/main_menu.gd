class_name MainMenuUI
extends Control

# Hytale-inspired hand-drawn Main Menu, Account Sign-In, Locked Hero Creator (6 slots),
# Quick Text Field Manual Tutorial, Galaxy Codex, Settings, and Co-op Invite-Code Lobby
# over a full-bleed crossfading painted art slideshow backdrop.

const COL_SURFACE := FrontierTheme.COL_SURFACE
const COL_SURFACE_RAISED := FrontierTheme.COL_SURFACE_RAISED
const COL_HAIRLINE := FrontierTheme.COL_HAIRLINE
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_ERR := FrontierTheme.COL_ERR

const ARCHETYPE_PERKS: Dictionary[String, String] = {
	"Force Exile": "Bonus Force stamina (+15) and stronger Force Push",
	"Slicer / Engineer": "Faster stamina recovery (30/s) for sustained combat",
	"Frontier Hunter": "Extra vitality (+20 HP) and faster blaster cycle",
	"Ace Drifter": "Expanded jetpack fuel tank (+25) for aerial mobility",
}

const TUTORIAL_TABS: Array[Dictionary] = [
	{
		"title": "Movement",
		"body": "Move around towns and canyons with W A S D. Hold Shift to sprint and press Space to jump, double jump (with Force Mastery), or fly with an equipped jetpack.\n\nPress C to slide-evade with brief dodge frames, and hold Ctrl to crouch quietly behind cover. Walk into low steps or boarding ramps to step up automatically. While jumping against a wall, hold W and Space to climb and mantle over ledges.\n\nPress G to launch your grappling hook onto buildings and mesas. Press V anytime to toggle between first-person and third-person cameras."
	},
	{
		"title": "Combat",
		"body": "Press 1 for your Lightsaber (Force-sensitive heroes only), 2 for your Blaster, and 3 to holster your weapon. Hold U or hold Q to open the radial Weapon Wheel; tap Q to cycle quickly.\n\nLeft-click to swing a three-hit lightsaber combo, fire blasters, or throw a Force-lifted object. Right-click blocks and deflects blaster bolts with a lightsaber, or aims down sights with blasters. With a scoped rifle, scroll the mouse wheel while aiming to adjust zoom.\n\nPress R to ignite or retract your saber, 6 to throw grenades, F for Force Push, and hold 4 to lift props and light ships with Force Telekinesis. Press J for Saber Throw and hold Y to toggle installed Helmet abilities."
	},
	{
		"title": "Vehicles & Flight",
		"body": "Walk up to any starship ramp, capital drydock bridge, or town speeder bay and press E to board or deploy a vessel. While seated, press F to exit to foot or onto a ship's walkable interior deck.\n\nIn starships, hold W for gas and S to brake. Move the mouse to steer, A and D for yaw, Shift to boost, and G to toggle landing gear. Press X in an X-Wing to open or close S-foils into attack position. Use F1–F4 to route power across Weapons, Engines, Shields, and Balanced.\n\nFly steeply upward past 980m to enter orbit and travel between Kessara, Ignis Prime, and Virelia. On speeders, you can draw weapons and fire while riding."
	},
	{
		"title": "Crafting Studio",
		"body": "Press B or visit any fabrication workbench to open the Blueprint Studio and Modular Outfitter. Build custom blasters, lightsaber hilts, grenades, helmets with working HUD chips, armor with gadgets, droids, speeders, and starships.\n\nGather durasteel, circuits, tibanna, beskar, and kyber from ore veins, salvage crates, vendors, and bounties. Your blueprints, equipped gear, grenades, levels, Force training, and ship selections are saved per hero.\n\nPress Tab to spend attribute points and press I to inspect equipped gear, swap items, or drop gear for friends."
	},
	{
		"title": "Co-op & Maps",
		"body": "Choose Co-op Holonet from the main menu to sign in, host a private room, and share your invite code (such as WLD-482) with up to 8 friends. Teammates appear on the map, can share dropped gear, crew ship turrets together, and revive downed allies by holding E.\n\nPress M on a planet to open the hand-drawn parchment map and click anywhere to drop a temporary waypoint beacon. Press M in orbit to open the Galaxy Astrogation Map and jump via hyperspace. Press Esc anytime for Settings, key rebinding, and graphics presets."
	},
]

var _slides: Array[TextureRect] = []
var _slide_idx: int = 0
var _slide_timer: float = 0.0
var _status_lbl: Label
var _error_lbl: Label
var _connect_section: VBoxContainer
var _online_section: VBoxContainer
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
var _continue_btn: Button
var _offline_btn: Button
var _coop_create_btn: Button
var _coop_join_row: HBoxContainer
var _solo_enter_btn: Button
var _selected_hero_id: String = ""
var _heroes: Array = []
var _last_hero: Dictionary = {}
var _is_online_mode: bool = false
var _pending_login: bool = false
var _draft_appearance: Dictionary = HeroAppearance.default_appearance()
var _hero_preview: HeroPreviewViewport
var _customizer_panel: CharacterCustomizerPanel
var _preview_panel: PanelContainer
var _cr_tab_stats_btn: Button
var _cr_tab_app_btn: Button
var _cr_stats_scroll: ScrollContainer
var _settings_overlay: ColorRect
var _settings_panel: SettingsPanel
var _tutorial_overlay: ColorRect
var _tutorial_body: Label
var _tutorial_tab_btns: Array[Button] = []
var _codex_overlay: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FrontierTheme.build_global_theme()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_detect_last_offline_hero()
	_build_backdrop()
	_build_ui()

	if HolonetNet != null:
		HolonetNet.connection_status_changed.connect(_on_conn_status)
		HolonetNet.login_completed.connect(_on_login_completed)
		HolonetNet.heroes_updated.connect(_on_heroes_updated)
		HolonetNet.room_entered.connect(_on_room_entered)
		HolonetNet.room_error.connect(_on_room_error)

	if _continue_btn != null and _continue_btn.visible:
		_continue_btn.grab_focus()
	elif _offline_btn != null:
		_offline_btn.grab_focus()


func _detect_last_offline_hero() -> void:
	if HolonetNet == null:
		return
	var store: AccountStore = HolonetNet.get_offline_store()
	if store == null:
		return
	var list: Array = store.get_heroes("offline_local")
	if not list.is_empty():
		_last_hero = (list[0] as Dictionary).duplicate(true)


func _make_style(bg: Color, border: Color = COL_HAIRLINE, _radius: int = 8, pad: int = 16) -> StyleBox:
	return FrontierTheme.panel_style(border == COL_ACCENT, pad, int(maxf(6.0, float(pad) * 0.75)), bg)


func _make_btn(label: String, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 36)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	FrontierTheme.apply_button(btn, primary, 14, 7)
	return btn


func _make_input(placeholder: String, secret: bool = false) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.secret = secret
	le.custom_minimum_size = Vector2(0, 36)
	le.add_theme_font_size_override("font_size", 13)
	FrontierTheme.apply_input(le)
	return le


func _build_backdrop() -> void:
	var base := ColorRect.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.color = FrontierTheme.COL_BG_DEEP
	add_child(base)

	var art_clip := Control.new()
	art_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_clip.clip_contents = true
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_clip)

	for i in LoadingScreen.SLIDE_PATHS.size():
		var tr := TextureRect.new()
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate.a = 1.0 if i == 0 else 0.0
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(LoadingScreen.SLIDE_PATHS[i]):
			tr.texture = load(LoadingScreen.SLIDE_PATHS[i]) as Texture2D
		art_clip.add_child(tr)
		_slides.append(tr)

	# Soft directional slate-navy scrim keeping left menu ultra-legible while painted vistas glow right
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.038, 0.052, 0.080, 0.88),
		Color(0.038, 0.052, 0.080, 0.56),
		Color(0.038, 0.052, 0.080, 0.24),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.35)
	gtex.fill_to = Vector2(1.0, 0.55)
	var scrim := TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.texture = gtex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)


func _build_ui() -> void:
	# Top-right Hytale Callsign Crest Badge
	var badge_name: String = str(_last_hero.get("name", "Wanderer")) if not _last_hero.is_empty() else "Wanderer"
	var badge_sub: String = "Lvl %d · %s" % [int(_last_hero.get("level", 1)), str(_last_hero.get("archetype", "Frontier"))] if not _last_hero.is_empty() else "Holonet ready"
	var badge := FrontierTheme.make_callsign_badge(badge_name, badge_sub)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -236.0
	badge.offset_right = -24.0
	badge.offset_top = 20.0
	badge.offset_bottom = 68.0
	add_child(badge)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var hsplit := HBoxContainer.new()
	hsplit.add_theme_constant_override("separation", 32)
	margin.add_child(hsplit)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(404, 0)
	left_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_col.add_theme_constant_override("separation", 12)
	hsplit.add_child(left_col)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 4)
	left_col.add_child(title_box)

	var title := Label.new()
	title.text = "Star Wars: Wild Space"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", COL_INK)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "Kessara frontier  ·  Holonet %s:%d" % [ServerConfig.get_host(), ServerConfig.get_port()]
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", COL_ACCENT)
	title_box.add_child(sub)

	left_col.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS_DIM, true))

	var card := PanelContainer.new()
	FrontierTheme.apply_panel(card, false, 20, 16)
	left_col.add_child(card)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 10)
	card.add_child(card_v)

	# ---- SECTION 1: Main Menu Hub (Rich pre-game options!) ----
	_connect_section = VBoxContainer.new()
	_connect_section.add_theme_constant_override("separation", 8)
	card_v.add_child(_connect_section)

	_continue_btn = _make_btn("Continue as %s" % str(_last_hero.get("name", "Hero")), true)
	_continue_btn.visible = not _last_hero.is_empty()
	_continue_btn.pressed.connect(_on_continue_last_hero)
	_connect_section.add_child(_continue_btn)

	_offline_btn = _make_btn("Play solo (offline)", _last_hero.is_empty())
	_offline_btn.pressed.connect(_on_play_offline)
	_connect_section.add_child(_offline_btn)

	var coop_btn := _make_btn("Co-op Holonet")
	coop_btn.pressed.connect(_open_online_section)
	_connect_section.add_child(coop_btn)

	_connect_section.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS_DIM, true))

	var aux_row := HBoxContainer.new()
	aux_row.add_theme_constant_override("separation", 8)
	_connect_section.add_child(aux_row)

	var tut_btn := _make_btn("Field manual")
	tut_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tut_btn.pressed.connect(_open_tutorial)
	aux_row.add_child(tut_btn)

	var codex_btn := _make_btn("Galaxy codex")
	codex_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_btn.pressed.connect(_open_codex)
	aux_row.add_child(codex_btn)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 8)
	_connect_section.add_child(util_row)

	var settings_btn := _make_btn("Settings")
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.pressed.connect(_open_settings)
	util_row.add_child(settings_btn)

	var quit_btn := _make_btn("Quit")
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	util_row.add_child(quit_btn)

	# ---- SECTION 1B: Online Co-op Sign-In ----
	_online_section = VBoxContainer.new()
	_online_section.visible = false
	_online_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_online_section)

	var online_lbl := Label.new()
	online_lbl.text = "Sign in to central co-op server"
	online_lbl.add_theme_font_size_override("font_size", 14)
	online_lbl.add_theme_color_override("font_color", COL_INK)
	_online_section.add_child(online_lbl)

	_user_edit = _make_input("Callsign (2–24 chars)")
	_online_section.add_child(_user_edit)
	_pass_edit = _make_input("Passkey (auto-registers new callsign)", true)
	_online_section.add_child(_pass_edit)

	var login_btn := _make_btn("Sign in to Holonet", true)
	login_btn.pressed.connect(_on_sign_in_online)
	_online_section.add_child(login_btn)

	var online_back := _make_btn("Back")
	online_back.pressed.connect(_on_back_to_connect)
	_online_section.add_child(online_back)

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
	r_title.add_theme_font_size_override("font_size", 15)
	r_title.add_theme_color_override("font_color", COL_INK)
	r_head.add_child(r_title)

	var new_hero_btn := _make_btn("New hero")
	new_hero_btn.custom_minimum_size = Vector2(96, 32)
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

	# ---- SECTION 3: Create Locked Hero (5 Presets + 13-pt Buy + Appearance) ----
	_create_section = VBoxContainer.new()
	_create_section.visible = false
	_create_section.add_theme_constant_override("separation", 8)
	card_v.add_child(_create_section)

	var cr_title := Label.new()
	cr_title.text = "Create locked hero"
	cr_title.add_theme_font_size_override("font_size", 15)
	cr_title.add_theme_color_override("font_color", COL_INK)
	_create_section.add_child(cr_title)

	var cr_tabs := HBoxContainer.new()
	cr_tabs.add_theme_constant_override("separation", 8)
	_create_section.add_child(cr_tabs)
	_cr_tab_stats_btn = _make_btn("Identity & stats", true)
	_cr_tab_stats_btn.custom_minimum_size = Vector2(0, 32)
	_cr_tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_stats_btn.pressed.connect(func() -> void: _set_create_tab(false))
	cr_tabs.add_child(_cr_tab_stats_btn)
	_cr_tab_app_btn = _make_btn("Appearance", false)
	_cr_tab_app_btn.custom_minimum_size = Vector2(0, 32)
	_cr_tab_app_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_app_btn.pressed.connect(func() -> void: _set_create_tab(true))
	cr_tabs.add_child(_cr_tab_app_btn)

	_cr_stats_scroll = ScrollContainer.new()
	_cr_stats_scroll.custom_minimum_size = Vector2(0, 292)
	_cr_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_create_section.add_child(_cr_stats_scroll)

	var cr_inner := VBoxContainer.new()
	cr_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr_inner.add_theme_constant_override("separation", 6)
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

	# Right live 3D hero preview framed cleanly (hidden on top-level hub so painted vista breathes!)
	_preview_panel = PanelContainer.new()
	_preview_panel.name = "HeroPreviewFrame"
	_preview_panel.visible = false
	_preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 8, 8, Color(0.05, 0.07, 0.11, 0.56)))
	hsplit.add_child(_preview_panel)

	_hero_preview = HeroPreviewViewport.new()
	_hero_preview.name = "MainMenuHeroPreview"
	_hero_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.add_child(_hero_preview)

	# Build Settings, Field Manual Tutorial, and Galaxy Codex modals
	_build_tutorial_modal()
	_build_codex_modal()

	_settings_overlay = ColorRect.new()
	_settings_overlay.name = "MainMenuSettingsOverlay"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.025, 0.035, 0.055, 0.78)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var sc_center := CenterContainer.new()
	sc_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(sc_center)

	_settings_panel = SettingsPanel.new()
	_settings_panel.closed.connect(_close_settings)
	sc_center.add_child(_settings_panel)


func _build_tutorial_modal() -> void:
	_tutorial_overlay = ColorRect.new()
	_tutorial_overlay.name = "FieldManualOverlay"
	_tutorial_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_overlay.color = Color(0.025, 0.035, 0.055, 0.80)
	_tutorial_overlay.visible = false
	add_child(_tutorial_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 440)
	FrontierTheme.apply_panel(panel, true, 24, 20)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "Field manual  ·  Quick tutorial"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", COL_INK)
	vb.add_child(hdr)

	vb.add_child(FrontierTheme.make_ornate_divider())

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	vb.add_child(tab_row)
	_tutorial_tab_btns.clear()
	for i in TUTORIAL_TABS.size():
		var tb := _make_btn(str(TUTORIAL_TABS[i]["title"]), i == 0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx_cap: int = i
		tb.pressed.connect(func() -> void: _select_tutorial_tab(idx_cap))
		tab_row.add_child(tb)
		_tutorial_tab_btns.append(tb)

	var body_card := PanelContainer.new()
	body_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_card.add_theme_stylebox_override("panel", FrontierTheme.card_style(18, 16, false))
	vb.add_child(body_card)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_card.add_child(scroll)

	_tutorial_body = Label.new()
	_tutorial_body.text = str(TUTORIAL_TABS[0]["body"])
	_tutorial_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_body.add_theme_font_size_override("font_size", 14)
	_tutorial_body.add_theme_color_override("font_color", COL_INK)
	scroll.add_child(_tutorial_body)

	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(close_row)
	var close_b := _make_btn("Close", true)
	close_b.custom_minimum_size = Vector2(128, 36)
	close_b.pressed.connect(func() -> void: _tutorial_overlay.visible = false)
	close_row.add_child(close_b)


func _select_tutorial_tab(idx: int) -> void:
	if _tutorial_body != null:
		_tutorial_body.text = str(TUTORIAL_TABS[clampi(idx, 0, TUTORIAL_TABS.size() - 1)]["body"])
	for i in _tutorial_tab_btns.size():
		FrontierTheme.apply_button(_tutorial_tab_btns[i], i == idx, 12, 6)


func _build_codex_modal() -> void:
	_codex_overlay = ColorRect.new()
	_codex_overlay.name = "GalaxyCodexOverlay"
	_codex_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.color = Color(0.025, 0.035, 0.055, 0.80)
	_codex_overlay.visible = false
	add_child(_codex_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 400)
	FrontierTheme.apply_panel(panel, true, 24, 20)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "Galaxy codex  ·  Wild Space sector"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", COL_INK)
	vb.add_child(hdr)

	vb.add_child(FrontierTheme.make_ornate_divider())

	var planets := [
		["Kessara — Mos Vespera", "Sunlit sandstone canyon rim, terraced bazaar, capital ship drydock, cantina Sabacc tables, and 7 outer desert regions."],
		["Ignis Prime — Cinderforge", "Volcanic basalt foundry crowned by the arched Blast Spire, magma canals, Slag Harbor, and Ashfall Refinery."],
		["Virelia — Sylvan Sanctuary", "Misty emerald forest moon with twin Kyber spires, luminous ritual pool, Mistwood Canopy Village, and Emerald Terraces."],
	]
	for pinfo in planets:
		var pcard := PanelContainer.new()
		pcard.add_theme_stylebox_override("panel", FrontierTheme.card_style(16, 12, false))
		vb.add_child(pcard)
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 4)
		pcard.add_child(pv)
		var pt := Label.new()
		pt.text = str(pinfo[0])
		pt.add_theme_font_size_override("font_size", 14)
		pt.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
		pv.add_child(pt)
		var pd := Label.new()
		pd.text = str(pinfo[1])
		pd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pd.add_theme_font_size_override("font_size", 12)
		pd.add_theme_color_override("font_color", COL_MUTED)
		pv.add_child(pd)

	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(close_row)
	var close_b := _make_btn("Close", true)
	close_b.custom_minimum_size = Vector2(128, 36)
	close_b.pressed.connect(func() -> void: _codex_overlay.visible = false)
	close_row.add_child(close_b)


func _open_tutorial() -> void:
	if _tutorial_overlay != null:
		_tutorial_overlay.visible = true
		_select_tutorial_tab(0)


func _open_codex() -> void:
	if _codex_overlay != null:
		_codex_overlay.visible = true


func _open_online_section() -> void:
	_set_error("")
	_connect_section.visible = false
	_online_section.visible = true
	if _user_edit != null:
		_user_edit.grab_focus()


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


func _process(delta: float) -> void:
	if _slides.size() <= 1:
		return
	_slide_timer += delta
	if _slide_timer >= 6.5:
		_slide_timer = 0.0
		_slide_idx = (_slide_idx + 1) % _slides.size()
	for i in _slides.size():
		var tr: TextureRect = _slides[i]
		var tgt_a: float = 1.0 if i == _slide_idx else 0.0
		tr.modulate.a = move_toward(tr.modulate.a, tgt_a, delta * 0.75)
		var zoom: float = 1.0 + clampf(_slide_timer / 6.5, 0.0, 1.0) * 0.045 if i == _slide_idx else tr.scale.x
		tr.scale = Vector2(zoom, zoom)
		tr.pivot_offset = tr.size * 0.5


func _set_error(msg: String) -> void:
	_error_lbl.text = msg
	_error_lbl.visible = (msg != "")


func _on_continue_last_hero() -> void:
	if _last_hero.is_empty():
		_on_play_offline()
		return
	_is_online_mode = false
	HolonetNet.is_offline_solo = true
	var store: AccountStore = HolonetNet.get_offline_store()
	HolonetNet.active_account = store.authenticate("offline_local", "local_solo_key")
	HolonetNet.start_offline_solo(_last_hero)
	LoadingScreen.load_scene(get_tree(), "res://scenes/worlds/kessara/mos_vespera.tscn")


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
	_online_section.visible = false
	_create_section.visible = false
	_roster_section.visible = true
	if _preview_panel != null:
		_preview_panel.visible = true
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
		], selected)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
		FrontierTheme.apply_button(_cr_tab_stats_btn, not show_appearance, 10, 6)
	if _cr_tab_app_btn != null:
		FrontierTheme.apply_button(_cr_tab_app_btn, show_appearance, 10, 6)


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
	if _preview_panel != null:
		_preview_panel.visible = true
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
	_online_section.visible = false
	_create_section.visible = false
	_connect_section.visible = true
	if _preview_panel != null:
		_preview_panel.visible = false
	if _continue_btn != null and _continue_btn.visible:
		_continue_btn.grab_focus()
	else:
		_offline_btn.grab_focus()
