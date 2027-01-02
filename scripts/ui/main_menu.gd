class_name MainMenuUI
extends Control

# Centered Hytale-inspired hand-drawn Main Menu over a full-bleed painted art slideshow:
#   - Clean centered title & menu hub (no IP, no "Kessera frontier", no "Ready" text)
#   - Single "Play solo" button using the currently selected Character (shared by solo & co-op)
#   - Full-width "Character" selector + "Edit name & appearance" + "New hero" creator
#   - Full-screen illustrated open-book FieldManualBook
#   - Full-screen GalaxyCodexOverlay with vistas & real hand-drawn planet maps
#   - Full-screen SettingsPanel with reset confirmation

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

const CODEX_WORLDS: Array[Dictionary] = [
	{
		"id": "kessara",
		"name": "Kessara",
		"subtitle": "Mos Vespera · Frontier Canyon Hub",
		"threat": "Moderate",
		"biome": "Sunlit sandstone canyon rim, dunes & oasis",
		"summary": "Twin-sun frontier trading hub built along a sheer canyon drop-off. Features a terraced cobblestone bazaar, cantina Sabacc tables, capital ship drydock, and 7 outer desert regions linked by cairn roads.",
		"vista": "res://assets/textures/ui/loading/slide_kessara_vista.jpg",
		"map": "res://assets/textures/maps/kessara_surface_map.png",
	},
	{
		"id": "ignis",
		"name": "Ignis Prime",
		"subtitle": "Cinderforge Citadel · Volcanic Foundry",
		"threat": "High",
		"biome": "Basalt ridges, molten canals & ash plains",
		"summary": "Industrial volcanic world crowned by the arched Blast Spire and towering foundry halls. Guarded by Imperial patrols across Slag Harbor, Ashfall Refinery, and molten Beskar veins.",
		"vista": "res://assets/textures/ui/loading/slide_ignis_citadel.jpg",
		"map": "res://assets/textures/maps/ignis_surface_map.png",
	},
	{
		"id": "virelia",
		"name": "Virelia",
		"subtitle": "Sylvan Sanctuary · Emerald Forest Moon",
		"threat": "Low",
		"biome": "Misty canopy groves, ritual pools & kyber spires",
		"summary": "Quiet sanctuary moon draped in emerald mist. Home to ancient Force shrines, Mistwood Canopy Village, Emerald Terraces, and natural kyber outcrops beneath twin luminous spires.",
		"vista": "res://assets/textures/ui/loading/slide_virelia_vista.jpg",
		"map": "res://assets/textures/maps/virelia_surface_map.png",
	},
]

var _slides: Array[TextureRect] = []
var _slide_idx: int = 0
var _slide_timer: float = 0.0
var _badge_name_lbl: Label
var _badge_sub_lbl: Label
var _top_char_btn: Button
var _delete_overlay: ColorRect
var _delete_desc_lbl: Label
var _delete_name_edit: LineEdit
var _delete_confirm_btn: Button
var _delete_target_id: String = ""
var _delete_target_name: String = ""

var _center_hub: CenterContainer
var _workspace_margin: MarginContainer
var _error_lbl: Label
var _status_lbl: Label

var _connect_section: VBoxContainer
var _online_section: VBoxContainer
var _roster_section: VBoxContainer
var _create_section: VBoxContainer
var _edit_section: VBoxContainer

var _solo_btn: Button
var _coop_btn: Button
var _user_edit: LineEdit
var _pass_edit: LineEdit
var _address_edit: LineEdit  # TEMPORARY, see ServerConfig
var _invite_edit: LineEdit
var _hero_list_box: VBoxContainer
var _roster_title_lbl: Label
var _roster_edit_btn: Button
var _roster_finish_btn: Button
var _force_attr_row: VBoxContainer
var _attr_rows: Dictionary = {}
var _coop_create_btn: Button
var _coop_join_row: HBoxContainer

var _hero_name_edit: LineEdit
var _arch_opt: OptionButton
var _arch_desc_lbl: Label
var _kyber_opt: OptionButton
var _attr_vals: Dictionary = {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}
var _attr_val_labels: Dictionary = {}
var _attr_pool_lbl: Label
var _attr_preview_lbl: Label
var _cr_tab_stats_btn: Button
var _cr_tab_app_btn: Button
var _cr_stats_scroll: ScrollContainer
var _customizer_panel: CharacterCustomizerPanel

var _edit_name_edit: LineEdit
var _edit_customizer: CharacterCustomizerPanel
var _edit_appearance: Dictionary = HeroAppearance.default_appearance()

var _hero_preview: HeroPreviewViewport
var _preview_panel: PanelContainer
var _draft_appearance: Dictionary = HeroAppearance.default_appearance()
var _draft_preset_id: String = "luke_skywalker"

var _heroes: Array = []
var _selected_hero_id: String = ""
var _is_online_mode: bool = false
var _pending_login: bool = false

var _tutorial_overlay: FieldManualBook
var _codex_overlay: ColorRect
var _codex_tab_btns: Array[Button] = []
var _codex_title_lbl: Label
var _codex_meta_lbl: Label
var _codex_desc_lbl: Label
var _codex_vista_tex: TextureRect
var _codex_map_tex: TextureRect
var _settings_overlay: ColorRect
var _settings_panel: SettingsPanel
var _lock_warn_overlay: ColorRect
var _lock_warn_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FrontierTheme.build_global_theme()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if HolonetNet != null:
		HolonetNet.release_hero_lock()
	if AudioDirector != null:
		AudioDirector.play_music("music_main_menu", 1.1, -6.5)
	_load_offline_heroes()
	_build_backdrop()
	_build_ui()
	if _heroes.is_empty():
		_load_offline_heroes()
	_refresh_callsign_badge()

	if HolonetNet != null:
		HolonetNet.connection_status_changed.connect(_on_conn_status)
		HolonetNet.login_completed.connect(_on_login_completed)
		HolonetNet.heroes_updated.connect(_on_heroes_updated)
		HolonetNet.room_entered.connect(_on_room_entered)
		HolonetNet.room_error.connect(_on_room_error)

	if _solo_btn != null:
		_solo_btn.grab_focus()


func _load_offline_heroes() -> void:
	if HolonetNet == null:
		return
	var store: AccountStore = HolonetNet.get_offline_store()
	if store == null:
		return
	var auth: Dictionary = store.authenticate("offline_local", "local_solo_key")
	_heroes = auth.get("heroes", [])
	if _heroes.is_empty():
		if _center_hub == null:
			return  # First launch: _ready calls again once the UI exists
		_center_hub.visible = false
		_workspace_margin.visible = true
		if _top_char_btn != null:
			_top_char_btn.visible = false
		_open_create_hero()
		return
	if not _heroes.is_empty():
		var active_id: String = str(HolonetNet.active_hero.get("hero_id", ""))
		var found: bool = false
		for h_var in _heroes:
			if str((h_var as Dictionary).get("hero_id", "")) == active_id:
				found = true
				break
		_selected_hero_id = active_id if found else str((_heroes[0] as Dictionary).get("hero_id", ""))


func _make_btn(label: String, primary: bool = false, h: float = 40.0) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, h)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 14)
	FrontierTheme.apply_button(btn, primary, 16, 8)
	return btn


func _make_input(placeholder: String, secret: bool = false) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.secret = secret
	le.custom_minimum_size = Vector2(0, 38)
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

	_slide_idx = randi() % LoadingScreen.SLIDE_PATHS.size()
	for i in LoadingScreen.SLIDE_PATHS.size():
		var tr := TextureRect.new()
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate.a = 1.0 if i == _slide_idx else 0.0
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_clip.add_child(tr)
		_slides.append(tr)
	LoadingScreen.load_slide(_slides, _slide_idx)

	# Cinematic radial scrim framing the centered title & menu cleanly over glowing vistas
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.030, 0.044, 0.072, 0.62),
		Color(0.025, 0.036, 0.062, 0.80),
	])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.45)
	gtex.fill_to = Vector2(1.0, 1.0)
	var scrim := TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.texture = gtex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)


func _build_ui() -> void:
	var title_font: SystemFont = FrontierTheme.make_title_font()

	# Bigger clickable Top-Right Character Button (replaces old center Character button!)
	_top_char_btn = Button.new()
	_top_char_btn.name = "TopRightCharacterButton"
	_top_char_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_top_char_btn.offset_left = -316.0
	_top_char_btn.offset_right = -24.0
	_top_char_btn.offset_top = 20.0
	_top_char_btn.offset_bottom = 92.0
	FrontierTheme.apply_button(_top_char_btn, false, 16, 10)
	_top_char_btn.pressed.connect(_open_character_screen)
	add_child(_top_char_btn)

	var tb_h := HBoxContainer.new()
	tb_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tb_h.offset_left = 14.0
	tb_h.offset_right = -14.0
	tb_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_h.add_theme_constant_override("separation", 12)
	_top_char_btn.add_child(tb_h)

	var tb_crest := FrontierTheme.CrestAvatar.new("E")
	tb_crest.custom_minimum_size = Vector2(46, 46)
	tb_crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb_h.add_child(tb_crest)

	var tb_v := VBoxContainer.new()
	tb_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb_v.alignment = BoxContainer.ALIGNMENT_CENTER
	tb_v.add_theme_constant_override("separation", 1)
	tb_h.add_child(tb_v)

	_badge_name_lbl = Label.new()
	_badge_name_lbl.name = "CallsignName"
	_badge_name_lbl.text = "Exile"
	_badge_name_lbl.add_theme_font_override("font", title_font)
	_badge_name_lbl.add_theme_font_size_override("font_size", 16)
	_badge_name_lbl.add_theme_color_override("font_color", COL_INK)
	tb_v.add_child(_badge_name_lbl)

	_badge_sub_lbl = Label.new()
	_badge_sub_lbl.name = "CallsignSub"
	_badge_sub_lbl.text = "Lvl 1 · Force Exile"
	_badge_sub_lbl.add_theme_font_size_override("font_size", 11)
	_badge_sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	tb_v.add_child(_badge_sub_lbl)

	var tb_tag := Label.new()
	tb_tag.text = "Change ▸"
	tb_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb_tag.add_theme_font_size_override("font_size", 12)
	tb_tag.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	tb_h.add_child(tb_tag)

	# ---- CENTERED MAIN MENU HUB (clean, uncluttered, zero IP/Ready/Kessera frontier text!) ----
	_center_hub = CenterContainer.new()
	_center_hub.name = "CenteredMainMenuHub"
	_center_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_hub)

	var hub_vb := VBoxContainer.new()
	hub_vb.custom_minimum_size = Vector2(416, 0)
	hub_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hub_vb.add_theme_constant_override("separation", 14)
	_center_hub.add_child(hub_vb)

	var title := Label.new()
	title.text = "STAR WARS: WILD SPACE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", title_font)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", COL_INK)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	title.add_theme_constant_override("shadow_offset_y", 3)
	hub_vb.add_child(title)

	hub_vb.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	var hub_card := PanelContainer.new()
	FrontierTheme.apply_panel(hub_card, true, 24, 22)
	hub_vb.add_child(hub_card)

	_connect_section = VBoxContainer.new()
	_connect_section.add_theme_constant_override("separation", 10)
	hub_card.add_child(_connect_section)

	_solo_btn = _make_btn("Play solo", true, 46.0)
	_solo_btn.name = "PlaySoloButton"
	_solo_btn.add_theme_font_size_override("font_size", 16)
	_solo_btn.pressed.connect(_on_play_solo_now)
	_connect_section.add_child(_solo_btn)

	_coop_btn = _make_btn("Co-op Holonet", false, 42.0)
	_coop_btn.pressed.connect(_open_online_section)
	_connect_section.add_child(_coop_btn)

	_connect_section.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS_DIM, true))

	var row_a := HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 10)
	_connect_section.add_child(row_a)

	var tut_btn := _make_btn("Field manual", false, 38.0)
	tut_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tut_btn.pressed.connect(_open_tutorial)
	row_a.add_child(tut_btn)

	var codex_btn := _make_btn("Galaxy codex", false, 38.0)
	codex_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_btn.pressed.connect(_open_codex)
	row_a.add_child(codex_btn)

	var row_b := HBoxContainer.new()
	row_b.add_theme_constant_override("separation", 10)
	_connect_section.add_child(row_b)

	var settings_btn := _make_btn("Settings", false, 38.0)
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.pressed.connect(_open_settings)
	row_b.add_child(settings_btn)

	var quit_btn := _make_btn("Quit", false, 38.0)
	quit_btn.name = "MainMenuQuitButton"
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	row_b.add_child(quit_btn)

	# ---- FULL-WIDTH WORKSPACE (Character Select / Edit / Create / Online Sign-In) ----
	_workspace_margin = MarginContainer.new()
	_workspace_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_workspace_margin.add_theme_constant_override("margin_left", 40)
	_workspace_margin.add_theme_constant_override("margin_right", 40)
	_workspace_margin.add_theme_constant_override("margin_top", 36)
	_workspace_margin.add_theme_constant_override("margin_bottom", 32)
	_workspace_margin.visible = false
	add_child(_workspace_margin)

	var wsplit := HBoxContainer.new()
	wsplit.add_theme_constant_override("separation", 28)
	_workspace_margin.add_child(wsplit)

	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(440, 0)
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	FrontierTheme.apply_panel(left_card, true, 22, 18)
	wsplit.add_child(left_card)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 10)
	left_card.add_child(card_v)

	# Online Sign-In
	_online_section = VBoxContainer.new()
	_online_section.visible = false
	_online_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_online_section)

	var on_title := Label.new()
	on_title.text = "Co-op Holonet"
	on_title.add_theme_font_override("font", title_font)
	on_title.add_theme_font_size_override("font_size", 22)
	on_title.add_theme_color_override("font_color", COL_INK)
	_online_section.add_child(on_title)
	_online_section.add_child(FrontierTheme.make_ornate_divider())

	_user_edit = _make_input("Callsign (2–24 chars)")
	_online_section.add_child(_user_edit)
	_pass_edit = _make_input("Passkey (auto-registers new callsign)", true)
	_online_section.add_child(_pass_edit)
	var address_lbl := Label.new()
	address_lbl.text = "Server address (empty: this PC)"
	address_lbl.add_theme_font_size_override("font_size", 13)
	address_lbl.add_theme_color_override("font_color", COL_INK)
	_online_section.add_child(address_lbl)
	_address_edit = _make_input(ServerConfig.SERVER_HOST)
	_address_edit.text = ServerConfig.get_address()
	_online_section.add_child(_address_edit)

	var login_btn := _make_btn("Sign in", true)
	login_btn.pressed.connect(_on_sign_in_online)
	_online_section.add_child(login_btn)

	var on_back := _make_btn("Back")
	on_back.pressed.connect(_on_back_to_hub)
	_online_section.add_child(on_back)

	# Character Roster (shared for Solo & Co-op!)
	_roster_section = VBoxContainer.new()
	_roster_section.visible = false
	_roster_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_roster_section)

	var r_head := HBoxContainer.new()
	_roster_section.add_child(r_head)
	_roster_title_lbl = Label.new()
	_roster_title_lbl.text = "Character selection"
	_roster_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_title_lbl.add_theme_font_override("font", title_font)
	_roster_title_lbl.add_theme_font_size_override("font_size", 20)
	_roster_title_lbl.add_theme_color_override("font_color", COL_INK)
	r_head.add_child(_roster_title_lbl)

	var new_hero_btn := _make_btn("New hero", false, 34.0)
	new_hero_btn.custom_minimum_size = Vector2(104, 34)
	new_hero_btn.pressed.connect(_open_create_hero)
	r_head.add_child(new_hero_btn)

	_roster_section.add_child(FrontierTheme.make_ornate_divider())

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_roster_section.add_child(r_scroll)
	_hero_list_box = VBoxContainer.new()
	_hero_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_list_box.add_theme_constant_override("separation", 8)
	r_scroll.add_child(_hero_list_box)

	var r_action_row := HBoxContainer.new()
	r_action_row.add_theme_constant_override("separation", 10)
	_roster_section.add_child(r_action_row)

	_roster_edit_btn = _make_btn("Edit", false, 40.0)
	_roster_edit_btn.name = "EditHeroButton"
	_roster_edit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_edit_btn.pressed.connect(_open_edit_hero)
	r_action_row.add_child(_roster_edit_btn)

	var del_btn := _make_btn("Delete", false, 40.0)
	del_btn.name = "DeleteHeroButton"
	del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del_btn.add_theme_color_override("font_color", Color(0.95, 0.45, 0.40))
	del_btn.pressed.connect(_open_delete_hero_confirm)
	r_action_row.add_child(del_btn)

	_coop_create_btn = _make_btn("Open co-op galaxy room", true, 40.0)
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
	var join_btn := _make_btn("Join", false, 38.0)
	join_btn.custom_minimum_size = Vector2(92, 38)
	join_btn.pressed.connect(_on_join_room)
	_coop_join_row.add_child(join_btn)

	_roster_finish_btn = _make_btn("Finish", true, 40.0)
	_roster_finish_btn.name = "FinishHeroButton"
	_roster_finish_btn.pressed.connect(_on_select_hero_and_return)
	_roster_section.add_child(_roster_finish_btn)

	# Edit Existing Hero Name & Appearance
	_edit_section = VBoxContainer.new()
	_edit_section.visible = false
	_edit_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_edit_section.add_theme_constant_override("separation", 10)
	card_v.add_child(_edit_section)

	var ed_title := Label.new()
	ed_title.text = "Edit character"
	ed_title.add_theme_font_override("font", title_font)
	ed_title.add_theme_font_size_override("font_size", 20)
	ed_title.add_theme_color_override("font_color", COL_INK)
	_edit_section.add_child(ed_title)
	_edit_section.add_child(FrontierTheme.make_ornate_divider())

	_edit_name_edit = _make_input("Hero name (2–24 chars)")
	_edit_section.add_child(_edit_name_edit)

	_edit_customizer = CharacterCustomizerPanel.new(false)
	_edit_customizer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_edit_customizer.appearance_changed.connect(func(new_app: Dictionary) -> void:
		_edit_appearance = HeroAppearance.sanitize(new_app)
		if _hero_preview != null:
			_hero_preview.set_appearance(_edit_appearance))
	_edit_section.add_child(_edit_customizer)

	var ed_btns := HBoxContainer.new()
	ed_btns.add_theme_constant_override("separation", 10)
	_edit_section.add_child(ed_btns)
	var ed_save := _make_btn("Save changes", true, 38.0)
	ed_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_save.pressed.connect(_on_save_edit_hero)
	ed_btns.add_child(ed_save)
	var ed_cancel := _make_btn("Cancel", false, 38.0)
	ed_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_cancel.pressed.connect(_show_roster)
	ed_btns.add_child(ed_cancel)

	# Create New Locked Hero
	_create_section = VBoxContainer.new()
	_create_section.visible = false
	_create_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_create_section.add_theme_constant_override("separation", 8)
	card_v.add_child(_create_section)

	var cr_title := Label.new()
	cr_title.text = "Create new hero"
	cr_title.add_theme_font_override("font", title_font)
	cr_title.add_theme_font_size_override("font_size", 20)
	cr_title.add_theme_color_override("font_color", COL_INK)
	_create_section.add_child(cr_title)

	var cr_tabs := HBoxContainer.new()
	cr_tabs.add_theme_constant_override("separation", 8)
	_create_section.add_child(cr_tabs)
	_cr_tab_stats_btn = _make_btn("Identity & stats", true, 32.0)
	_cr_tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_stats_btn.pressed.connect(func() -> void: _set_create_tab(false))
	cr_tabs.add_child(_cr_tab_stats_btn)
	_cr_tab_app_btn = _make_btn("Appearance", false, 32.0)
	_cr_tab_app_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cr_tab_app_btn.pressed.connect(func() -> void: _set_create_tab(true))
	cr_tabs.add_child(_cr_tab_app_btn)

	_cr_stats_scroll = ScrollContainer.new()
	_cr_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cr_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_create_section.add_child(_cr_stats_scroll)

	var cr_inner := VBoxContainer.new()
	cr_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr_inner.add_theme_constant_override("separation", 6)
	_cr_stats_scroll.add_child(cr_inner)

	_customizer_panel = CharacterCustomizerPanel.new(false)
	_customizer_panel.name = "MainMenuCustomizer"
	_customizer_panel.visible = false
	_customizer_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_customizer_panel.appearance_changed.connect(_on_customizer_changed)
	_create_section.add_child(_customizer_panel)

	var starter_hdr := Label.new()
	starter_hdr.text = "Choose a starter character"
	starter_hdr.add_theme_font_override("font", title_font)
	starter_hdr.add_theme_font_size_override("font_size", 15)
	starter_hdr.add_theme_color_override("font_color", COL_ACCENT)
	cr_inner.add_child(starter_hdr)

	var starter_sub := Label.new()
	starter_sub.text = "Pick a ready-made explorer to pre-fill stats, or customize every detail below."
	starter_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	starter_sub.add_theme_font_size_override("font_size", 11)
	starter_sub.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(starter_sub)

	var preset_grid := GridContainer.new()
	preset_grid.columns = 2
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 5)
	cr_inner.add_child(preset_grid)
	for p_dict in HeroStats.PRESETS:
		var pb := _make_btn("%s\n%s" % [str(p_dict["name"]), str(p_dict["archetype"])], false, 44.0)
		pb.add_theme_font_size_override("font_size", 11)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pid: String = str(p_dict["id"])
		pb.pressed.connect(func() -> void: _apply_preset(pid))
		preset_grid.add_child(pb)

	var name_lbl := Label.new()
	name_lbl.text = "Character name"
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(name_lbl)
	_hero_name_edit = _make_input("Hero name (2–24 characters)")
	cr_inner.add_child(_hero_name_edit)

	var role_lbl := Label.new()
	role_lbl.text = "Origin role (defines starting perk & Force access)"
	role_lbl.add_theme_font_size_override("font_size", 11)
	role_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(role_lbl)
	_arch_opt = OptionButton.new()
	_arch_opt.custom_minimum_size = Vector2(0, 34)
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
	_kyber_opt.custom_minimum_size = Vector2(0, 34)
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
	_attr_pool_lbl.add_theme_font_size_override("font_size", 12)
	_attr_pool_lbl.add_theme_color_override("font_color", COL_ACCENT)
	cr_inner.add_child(_attr_pool_lbl)

	var attr_descs := {
		"str": "Hits harder in a fight",
		"agi": "Moves faster and lands more critical shots",
		"int": "Unlocks better gear earlier, easier hacking",
		"vit": "More health (+18 per point) and stamina",
		"for": "Lifts heavier things, blocks with less stamina",
	}
	for ak in HeroStats.ATTR_KEYS:
		var av := VBoxContainer.new()
		av.add_theme_constant_override("separation", 1)
		cr_inner.add_child(av)
		_attr_rows[str(ak)] = av
		if str(ak) == "for":
			_force_attr_row = av
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 6)
		av.add_child(arow)
		var albl := Label.new()
		albl.text = str(HeroStats.ATTR_LABELS[ak])
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		albl.add_theme_font_size_override("font_size", 12)
		arow.add_child(albl)
		var ak_cap: String = str(ak)
		var minus_b := _make_btn("-", false, 26.0)
		minus_b.custom_minimum_size = Vector2(36, 26)
		minus_b.pressed.connect(func() -> void: _adjust_attr(ak_cap, -1))
		arow.add_child(minus_b)
		var vlbl := Label.new()
		vlbl.custom_minimum_size = Vector2(26, 0)
		vlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arow.add_child(vlbl)
		_attr_val_labels[ak_cap] = vlbl
		var plus_b := _make_btn("+", false, 26.0)
		plus_b.custom_minimum_size = Vector2(36, 26)
		plus_b.pressed.connect(func() -> void: _adjust_attr(ak_cap, 1))
		arow.add_child(plus_b)
		var d_lbl := Label.new()
		d_lbl.text = str(attr_descs.get(ak_cap, ""))
		d_lbl.add_theme_font_size_override("font_size", 10)
		d_lbl.add_theme_color_override("font_color", COL_MUTED)
		av.add_child(d_lbl)

	_attr_preview_lbl = Label.new()
	_attr_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attr_preview_lbl.add_theme_font_size_override("font_size", 11)
	_attr_preview_lbl.add_theme_color_override("font_color", COL_MUTED)
	cr_inner.add_child(_attr_preview_lbl)
	_refresh_attr_ui()

	var cr_btns := HBoxContainer.new()
	cr_btns.add_theme_constant_override("separation", 8)
	_create_section.add_child(cr_btns)
	var confirm_btn := _make_btn("Confirm hero", true, 38.0)
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.pressed.connect(_on_confirm_create_hero)
	cr_btns.add_child(confirm_btn)
	var cancel_btn := _make_btn("Cancel", false, 38.0)
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.pressed.connect(_show_roster)
	cr_btns.add_child(cancel_btn)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.visible = false
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", COL_MUTED)
	card_v.add_child(_status_lbl)

	_error_lbl = Label.new()
	_error_lbl.text = ""
	_error_lbl.visible = false
	_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_lbl.add_theme_font_size_override("font_size", 12)
	_error_lbl.add_theme_color_override("font_color", COL_ERR)
	card_v.add_child(_error_lbl)

	# Right Live 3D Hero Preview Frame
	_preview_panel = PanelContainer.new()
	_preview_panel.name = "HeroPreviewFrame"
	_preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 10, 10, Color(0.05, 0.07, 0.11, 0.62)))
	wsplit.add_child(_preview_panel)

	_hero_preview = HeroPreviewViewport.new()
	_hero_preview.name = "MainMenuHeroPreview"
	_hero_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.add_child(_hero_preview)

	# ---- FULL-SCREEN OPEN-BOOK FIELD MANUAL ----
	_tutorial_overlay = FieldManualBook.new()
	_tutorial_overlay.visible = false
	_tutorial_overlay.closed.connect(func() -> void:
		if _solo_btn != null:
			_solo_btn.grab_focus())
	add_child(_tutorial_overlay)

	# ---- FULL-SCREEN GALAXY CODEX ----
	_build_codex_fullscreen()

	# ---- FULL-SCREEN SETTINGS ----
	_settings_overlay = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.86), 3.4)
	_settings_overlay.name = "MainMenuSettingsOverlay"
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var sm := MarginContainer.new()
	sm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sm.add_theme_constant_override("margin_left", 36)
	sm.add_theme_constant_override("margin_right", 36)
	sm.add_theme_constant_override("margin_top", 28)
	sm.add_theme_constant_override("margin_bottom", 28)
	_settings_overlay.add_child(sm)

	_settings_panel = SettingsPanel.new()
	_settings_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panel.closed.connect(_close_settings)
	sm.add_child(_settings_panel)

	# ---- STRICT SOFT-DELETE HERO CONFIRMATION MODAL ----
	_delete_overlay = FrontierTheme.make_blur_backdrop(Color(0.02, 0.02, 0.03, 0.86), 3.2)
	_delete_overlay.name = "DeleteHeroConfirmOverlay"
	_delete_overlay.visible = false
	add_child(_delete_overlay)
	var d_cc := CenterContainer.new()
	d_cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_delete_overlay.add_child(d_cc)
	var d_card := PanelContainer.new()
	d_card.custom_minimum_size = Vector2(460, 0)
	FrontierTheme.apply_panel(d_card, true, 28, 24)
	d_cc.add_child(d_card)
	var d_v := VBoxContainer.new()
	d_v.add_theme_constant_override("separation", 12)
	d_card.add_child(d_v)
	var d_title := Label.new()
	d_title.text = "Delete character?"
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_font_override("font", title_font)
	d_title.add_theme_font_size_override("font_size", 22)
	d_title.add_theme_color_override("font_color", FrontierTheme.COL_ERR)
	d_v.add_child(d_title)
	d_v.add_child(FrontierTheme.make_ornate_divider())
	_delete_desc_lbl = Label.new()
	_delete_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delete_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_delete_desc_lbl.add_theme_font_size_override("font_size", 13)
	_delete_desc_lbl.add_theme_color_override("font_color", COL_INK)
	d_v.add_child(_delete_desc_lbl)
	_delete_name_edit = _make_input("Type character name to confirm")
	_delete_name_edit.name = "DeleteHeroNameInput"
	_delete_name_edit.text_changed.connect(func(txt: String) -> void:
		if _delete_confirm_btn != null:
			_delete_confirm_btn.disabled = (txt.strip_edges() != _delete_target_name))
	d_v.add_child(_delete_name_edit)
	var d_btns := HBoxContainer.new()
	d_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	d_btns.add_theme_constant_override("separation", 12)
	d_v.add_child(d_btns)
	var d_cancel := _make_btn("Cancel", false, 38.0)
	d_cancel.custom_minimum_size = Vector2(140, 38)
	d_cancel.pressed.connect(func() -> void: _delete_overlay.visible = false)
	d_btns.add_child(d_cancel)
	_delete_confirm_btn = _make_btn("Confirm delete", true, 38.0)
	_delete_confirm_btn.name = "ConfirmDeleteHeroButton"
	_delete_confirm_btn.custom_minimum_size = Vector2(168, 38)
	_delete_confirm_btn.disabled = true
	_delete_confirm_btn.pressed.connect(_execute_soft_delete_hero)
	d_btns.add_child(_delete_confirm_btn)


func _build_codex_fullscreen() -> void:
	var title_font: SystemFont = FrontierTheme.make_title_font()
	var book_font: SystemFont = FrontierTheme.make_book_font()

	_codex_overlay = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.90), 3.4)
	_codex_overlay.name = "GalaxyCodexOverlay"
	_codex_overlay.visible = false
	add_child(_codex_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_codex_overlay.add_child(margin)

	var panel := PanelContainer.new()
	FrontierTheme.apply_panel(panel, true, 28, 22)
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)

	var hdr := Label.new()
	hdr.text = "Galaxy codex"
	hdr.add_theme_font_override("font", title_font)
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", COL_ACCENT)
	head.add_child(hdr)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	_codex_tab_btns.clear()
	for i in CODEX_WORLDS.size():
		var tb := _make_btn(str(CODEX_WORLDS[i]["name"]), i == 0, 34.0)
		tb.custom_minimum_size = Vector2(126, 34)
		var idx_cap: int = i
		tb.pressed.connect(func() -> void: _select_codex_world(idx_cap))
		head.add_child(tb)
		_codex_tab_btns.append(tb)

	var close_b := _make_btn("Close [Esc]", true, 34.0)
	close_b.custom_minimum_size = Vector2(124, 34)
	close_b.pressed.connect(func() -> void:
		_codex_overlay.visible = false
		if _solo_btn != null:
			_solo_btn.grab_focus())
	head.add_child(close_b)

	vb.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	_codex_title_lbl = Label.new()
	_codex_title_lbl.add_theme_font_override("font", title_font)
	_codex_title_lbl.add_theme_font_size_override("font_size", 22)
	_codex_title_lbl.add_theme_color_override("font_color", COL_INK)
	vb.add_child(_codex_title_lbl)

	_codex_meta_lbl = Label.new()
	_codex_meta_lbl.add_theme_font_size_override("font_size", 13)
	_codex_meta_lbl.add_theme_color_override("font_color", COL_ACCENT)
	vb.add_child(_codex_meta_lbl)

	var media_row := HBoxContainer.new()
	media_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	media_row.add_theme_constant_override("separation", 18)
	vb.add_child(media_row)

	var vf := PanelContainer.new()
	vf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vf.add_theme_stylebox_override("panel", FrontierTheme.card_style(6, 6, true))
	media_row.add_child(vf)
	_codex_vista_tex = TextureRect.new()
	_codex_vista_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_codex_vista_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vf.add_child(_codex_vista_tex)

	var mf := PanelContainer.new()
	mf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mf.add_theme_stylebox_override("panel", FrontierTheme.card_style(6, 6, true))
	media_row.add_child(mf)
	_codex_map_tex = TextureRect.new()
	_codex_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_codex_map_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mf.add_child(_codex_map_tex)

	_codex_desc_lbl = Label.new()
	_codex_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_codex_desc_lbl.add_theme_font_override("font", book_font)
	_codex_desc_lbl.add_theme_font_size_override("font_size", 15)
	_codex_desc_lbl.add_theme_color_override("font_color", COL_INK)
	vb.add_child(_codex_desc_lbl)

	_select_codex_world(0)


func _select_codex_world(idx: int) -> void:
	var w: Dictionary = CODEX_WORLDS[clampi(idx, 0, CODEX_WORLDS.size() - 1)]
	_codex_title_lbl.text = "%s — %s" % [str(w["name"]), str(w["subtitle"])]
	_codex_meta_lbl.text = "Threat: %s  ·  Biome: %s" % [str(w["threat"]), str(w["biome"])]
	_codex_desc_lbl.text = str(w["summary"])
	var vp: String = str(w["vista"])
	var mp: String = str(w["map"])
	_codex_vista_tex.texture = load(vp) as Texture2D if ResourceLoader.exists(vp) else null
	_codex_map_tex.texture = load(mp) as Texture2D if ResourceLoader.exists(mp) else null
	for i in _codex_tab_btns.size():
		FrontierTheme.apply_button(_codex_tab_btns[i], i == idx, 14, 6)


func _refresh_callsign_badge() -> void:
	var sel: Dictionary = _get_selected_hero()
	if _badge_name_lbl != null:
		_badge_name_lbl.text = str(sel.get("name", "Exile")) if not sel.is_empty() else "Exile"
	if _badge_sub_lbl != null:
		_badge_sub_lbl.text = "Lvl %d · %s" % [int(sel.get("level", 1)), str(sel.get("archetype", "Force Exile"))] if not sel.is_empty() else "Lvl 1"


func _open_tutorial() -> void:
	if _tutorial_overlay != null:
		var sel: Dictionary = _get_selected_hero()
		var st: HeroStats = null
		if not sel.is_empty():
			st = HeroStats.new()
			st.load_from_hero_dict(sel)
		_tutorial_overlay.refresh_for_hero(st)
		_tutorial_overlay.visible = true
		_tutorial_overlay.set_spread(0, true)


func _open_codex() -> void:
	if _codex_overlay != null:
		_codex_overlay.visible = true


func _open_settings() -> void:
	if _settings_overlay == null or _settings_panel == null:
		return
	_settings_panel.sync_from_settings()
	_settings_overlay.visible = true
	_settings_panel.grab_initial_focus()


func _close_settings() -> void:
	if _settings_overlay != null:
		_settings_overlay.visible = false
	if _solo_btn != null:
		_solo_btn.grab_focus()


func _open_online_section() -> void:
	_set_error("")
	_center_hub.visible = false
	_workspace_margin.visible = true
	if _top_char_btn != null:
		_top_char_btn.visible = false
	_roster_section.visible = false
	_create_section.visible = false
	_edit_section.visible = false
	_online_section.visible = true
	_preview_panel.visible = false
	if _user_edit != null:
		_user_edit.grab_focus()


func _open_character_screen() -> void:
	_set_error("")
	_is_online_mode = false
	_load_offline_heroes()
	_center_hub.visible = false
	_workspace_margin.visible = true
	if _top_char_btn != null:
		_top_char_btn.visible = false
	_show_roster()


func _on_select_hero_and_return() -> void:
	var sel: Dictionary = _get_selected_hero()
	if not sel.is_empty() and HolonetNet != null:
		HolonetNet.active_hero = sel.duplicate(true)
	_on_back_to_hub()


func _open_delete_hero_confirm() -> void:
	var sel: Dictionary = _get_selected_hero()
	if sel.is_empty():
		return
	_delete_target_id = str(sel.get("hero_id", ""))
	_delete_target_name = str(sel.get("name", ""))
	if _delete_desc_lbl != null:
		_delete_desc_lbl.text = "%s will be gone for good, with all levels, gear and missions. You can't undo this.\nType the name '%s' below to delete this hero." % [_delete_target_name, _delete_target_name]
	if _delete_name_edit != null:
		_delete_name_edit.text = ""
	if _delete_confirm_btn != null:
		_delete_confirm_btn.disabled = true
	if _delete_overlay != null:
		_delete_overlay.visible = true


func _execute_soft_delete_hero() -> void:
	if _delete_name_edit == null or _delete_name_edit.text.strip_edges() != _delete_target_name:
		return
	var store: AccountStore = HolonetNet.get_offline_store()
	var res: Dictionary = store.soft_delete_hero("offline_local", _delete_target_id)
	_delete_overlay.visible = false
	if not bool(res.get("ok", false)):
		_set_error(str(res.get("error", "Could not delete hero")))
		return
	_heroes = res.get("heroes", [])
	_selected_hero_id = str((_heroes[0] as Dictionary).get("hero_id", "")) if not _heroes.is_empty() else ""
	if not _heroes.is_empty() and HolonetNet != null:
		HolonetNet.active_hero = (_heroes[0] as Dictionary).duplicate(true)
	_rebuild_hero_list()
	_refresh_callsign_badge()


func _on_play_solo_now() -> void:
	_set_error("")
	_is_online_mode = false
	HolonetNet.is_offline_solo = true
	var store: AccountStore = HolonetNet.get_offline_store()
	var auth: Dictionary = store.authenticate("offline_local", "local_solo_key")
	HolonetNet.active_account = auth
	_heroes = auth.get("heroes", [])
	if _heroes.is_empty():
		_center_hub.visible = false
		_workspace_margin.visible = true
		if _top_char_btn != null:
			_top_char_btn.visible = false
		_open_create_hero()
		return
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		return
	var lock_res: Dictionary = HolonetNet.acquire_hero_lock(str(hero.get("hero_id", "")))
	if not bool(lock_res.get("ok", false)):
		_show_lock_warning(str(lock_res.get("error", "This hero is already active in another window.")))
		return
	HolonetNet.start_offline_solo(hero)
	LoadingScreen.load_scene(get_tree(), "res://scenes/worlds/kessara/mos_vespera.tscn")


func _on_sign_in_online() -> void:
	var u: String = _user_edit.text.strip_edges()
	var p: String = _pass_edit.text
	if u.length() < 2 or p.length() < 3:
		_set_error("Enter a callsign (2+ chars) and passkey (3+ chars)")
		return
	_set_error("")
	ServerConfig.set_address(_address_edit.text)
	_is_online_mode = true
	_pending_login = true
	_status_lbl.text = "Connecting..."
	_status_lbl.visible = true
	var err: Error = HolonetNet.connect_to_server()
	if err != OK:
		_pending_login = false
		_set_error("Could not connect to server")


func _on_conn_status(text: String, is_conn: bool) -> void:
	_status_lbl.text = text
	_status_lbl.visible = (text != "" and _online_section.visible)
	if is_conn and _pending_login:
		_pending_login = false
		HolonetNet.request_login(_user_edit.text.strip_edges(), _pass_edit.text)


func _on_login_completed(res: Dictionary) -> void:
	if not bool(res.get("ok", false)):
		_set_error(str(res.get("error", "Sign-in failed")))
		return
	_set_error("")
	_heroes = res.get("heroes", [])
	_status_lbl.visible = false
	if _heroes.is_empty():
		_open_create_hero()
	else:
		_show_roster()


func _show_roster() -> void:
	_online_section.visible = false
	_create_section.visible = false
	_edit_section.visible = false
	_roster_section.visible = true
	_preview_panel.visible = true
	_roster_title_lbl.text = "Co-op character" if _is_online_mode else "Character selection"
	_roster_finish_btn.text = "Back to menu" if _is_online_mode else "Finish"
	_roster_edit_btn.visible = not _is_online_mode
	_coop_create_btn.visible = _is_online_mode
	_coop_join_row.visible = _is_online_mode
	_rebuild_hero_list()


func _rebuild_hero_list() -> void:
	for c in _hero_list_box.get_children():
		c.queue_free()
	if _heroes.is_empty():
		_selected_hero_id = ""
		_refresh_callsign_badge()
		_sync_roster_preview()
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
		], selected, 40.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func() -> void:
			_selected_hero_id = hid
			if HolonetNet != null:
				HolonetNet.active_hero = h.duplicate(true)
			_refresh_callsign_badge()
			_sync_roster_preview()
			_rebuild_hero_list())
		_hero_list_box.add_child(btn)
	_refresh_callsign_badge()
	_sync_roster_preview()


func _open_edit_hero() -> void:
	var sel: Dictionary = _get_selected_hero()
	if sel.is_empty():
		return
	_set_error("")
	_roster_section.visible = false
	_edit_section.visible = true
	_edit_name_edit.text = str(sel.get("name", "Exile"))
	_edit_appearance = HeroAppearance.sanitize(sel.get("appearance", null), str(sel.get("kyber_id", "cobalt")))
	_edit_customizer.set_has_force(HeroStats.dict_has_force_access(sel))
	_edit_customizer.set_appearance(_edit_appearance, false)
	if _hero_preview != null:
		_hero_preview.set_model_path(HeroStats.resolve_model_path(sel))
		_hero_preview.set_has_force(HeroStats.dict_has_force_access(sel))
		_hero_preview.set_appearance(_edit_appearance)
		_hero_preview.set_equipped_gear(sel.get("equipped_gear", {}) if sel.get("equipped_gear", {}) is Dictionary else {})


func _on_save_edit_hero() -> void:
	var sel: Dictionary = _get_selected_hero()
	if sel.is_empty():
		return
	var store: AccountStore = HolonetNet.get_offline_store()
	var res: Dictionary = store.update_hero_profile("offline_local", str(sel.get("hero_id", "")), _edit_name_edit.text, _edit_appearance)
	if not bool(res.get("ok", false)):
		_set_error(str(res.get("error", "Could not save character")))
		return
	_set_error("")
	_heroes = res.get("heroes", _heroes)
	HolonetNet.active_hero = (res.get("hero", sel) as Dictionary).duplicate(true)
	_show_roster()


func _draft_has_force() -> bool:
	var arch: String = _arch_opt.get_item_text(_arch_opt.selected) if _arch_opt != null else "Force Exile"
	return HeroStats.is_force_archetype(arch)


func _sync_creator_force_state() -> void:
	var hf: bool = _draft_has_force()
	if _force_attr_row != null:
		_force_attr_row.visible = hf
	if _kyber_opt != null:
		_kyber_opt.disabled = not hf
		_kyber_opt.visible = hf
	if _customizer_panel != null:
		_customizer_panel.set_has_force(hf)
	if _hero_preview != null:
		_hero_preview.set_has_force(hf)


func _sync_roster_preview() -> void:
	if _hero_preview == null:
		return
	var sel: Dictionary = _get_selected_hero()
	if sel.is_empty():
		_hero_preview.set_empty(true)
	else:
		_hero_preview.set_empty(false)
		_hero_preview.set_model_path(HeroStats.resolve_model_path(sel))
		_hero_preview.set_appearance(HeroAppearance.sanitize(sel.get("appearance", null), str(sel.get("kyber_id", "cobalt"))))
		_hero_preview.set_has_force(HeroStats.dict_has_force_access(sel))
		_hero_preview.set_equipped_gear(sel.get("equipped_gear", {}) if sel.get("equipped_gear", {}) is Dictionary else {})


func _set_create_tab(show_appearance: bool) -> void:
	_cr_stats_scroll.visible = not show_appearance
	_customizer_panel.visible = show_appearance
	FrontierTheme.apply_button(_cr_tab_stats_btn, not show_appearance, 10, 6)
	FrontierTheme.apply_button(_cr_tab_app_btn, show_appearance, 10, 6)


func _on_customizer_changed(new_app: Dictionary) -> void:
	_draft_appearance = HeroAppearance.sanitize(new_app)
	if _hero_preview != null:
		_hero_preview.set_appearance(_draft_appearance)


func _open_create_hero() -> void:
	_set_error("")
	_roster_section.visible = false
	_edit_section.visible = false
	_create_section.visible = true
	_preview_panel.visible = true
	if _hero_preview != null:
		_hero_preview.set_empty(false)
	_set_create_tab(false)
	_apply_preset("luke_skywalker")
	_hero_name_edit.grab_focus()


func _apply_preset(preset_id: String) -> void:
	var p: Dictionary = HeroStats.get_preset(preset_id)
	_draft_preset_id = str(p["id"])
	_hero_name_edit.text = str(p["name"])
	var arch: String = str(p["archetype"])
	for i in _arch_opt.item_count:
		if _arch_opt.get_item_text(i) == arch:
			_arch_opt.select(i)
			_on_arch_selected(i)
			break
	_draft_appearance = HeroAppearance.default_appearance(_draft_preset_id)
	_customizer_panel.set_appearance(_draft_appearance, false)
	if _hero_preview != null:
		_hero_preview.set_model_path(HeroStats.resolve_model_path(p))
		_hero_preview.set_equipped_gear({})
		_hero_preview.set_appearance(_draft_appearance)
	_attr_vals = (p["attributes"] as Dictionary).duplicate(true)
	_refresh_attr_ui()


func _attr_points_remaining() -> int:
	var is_force: bool = _draft_has_force()
	var keys: PackedStringArray = HeroStats.ATTR_KEYS if is_force else HeroStats.NON_FORCE_ATTR_KEYS
	var target_sum: int = HeroStats.TOTAL_CREATE_SUM if is_force else HeroStats.TOTAL_CREATE_SUM_NON_FORCE
	var used: int = 0
	for k in keys:
		used += int(_attr_vals.get(k, HeroStats.MIN_FORCE_ATTR if (k == "for" and is_force) else HeroStats.BASE_ATTR))
	return target_sum - used


func _adjust_attr(attr_key: String, delta_val: int) -> void:
	if attr_key == "for" and not _draft_has_force():
		return
	var min_v: int = HeroStats.MIN_FORCE_ATTR if attr_key == "for" else HeroStats.BASE_ATTR
	var cur: int = int(_attr_vals.get(attr_key, min_v))
	if delta_val > 0 and _attr_points_remaining() > 0 and cur < HeroStats.MAX_CREATE_ATTR:
		_attr_vals[attr_key] = cur + 1
	elif delta_val < 0 and cur > min_v:
		_attr_vals[attr_key] = cur - 1
	_refresh_attr_ui()


func _refresh_attr_ui() -> void:
	if _attr_pool_lbl == null:
		return
	_attr_pool_lbl.text = "Attributes · %d points remaining" % _attr_points_remaining()
	for k in HeroStats.ATTR_KEYS:
		var lbl := _attr_val_labels.get(k, null) as Label
		if lbl != null:
			lbl.text = str(int(_attr_vals.get(k, 0 if (k == "for" and not _draft_has_force()) else HeroStats.BASE_ATTR)))
		(_attr_rows[k] as Control).tooltip_text = HeroStats.attr_help(k, _draft_has_force())
	var eng_lvl: int = HeroStats.compute_effective_eng_level(1, int(_attr_vals.get("int", 2)))
	_attr_preview_lbl.text = "HP %d · Eng Lvl %d · Force: %s" % [110 + int(_attr_vals.get("vit", 2)) * 18, eng_lvl, "Yes" if _draft_has_force() else "No"]
	_sync_creator_force_state()


func _on_arch_selected(idx: int) -> void:
	var arch_name: String = _arch_opt.get_item_text(idx)
	_arch_desc_lbl.text = ARCHETYPE_PERKS.get(arch_name, "")
	if HeroStats.is_force_archetype(arch_name):
		if int(_attr_vals.get("for", 0)) < HeroStats.MIN_FORCE_ATTR:
			_attr_vals["for"] = HeroStats.MIN_FORCE_ATTR
	else:
		_attr_vals["for"] = 0
	_refresh_attr_ui()


func _on_confirm_create_hero() -> void:
	if _attr_points_remaining() != 0:
		_set_error("Spend all %d attribute points before continuing" % HeroStats.CUSTOM_POOL)
		return
	_set_error("")
	var arch: String = _arch_opt.get_item_text(_arch_opt.selected)
	var kyber: String = str(_draft_appearance.get("kyber_id", "cobalt"))
	HolonetNet.request_create_hero(_hero_name_edit.text.strip_edges(), arch, kyber, _attr_vals.duplicate(true), _draft_appearance.duplicate(true), _draft_preset_id, HeroStats.resolve_model_path(_draft_preset_id))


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
	_on_play_solo_now()


func _on_create_room() -> void:
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		return
	_set_error("")
	var lock_res: Dictionary = HolonetNet.acquire_hero_lock(str(hero.get("hero_id", "")))
	if not bool(lock_res.get("ok", false)):
		_show_lock_warning(str(lock_res.get("error", "This hero is already active in another window.")))
		return
	HolonetNet.request_create_room(str(hero["hero_id"]))


func _on_join_room() -> void:
	var hero: Dictionary = _get_selected_hero()
	if hero.is_empty():
		return
	var code: String = _invite_edit.text.strip_edges()
	if code.length() < 4:
		_set_error("Enter a valid invite code")
		return
	_set_error("")
	var lock_res: Dictionary = HolonetNet.acquire_hero_lock(str(hero.get("hero_id", "")))
	if not bool(lock_res.get("ok", false)):
		_show_lock_warning(str(lock_res.get("error", "This hero is already active in another window.")))
		return
	HolonetNet.request_join_room(code, str(hero["hero_id"]))


func _on_room_entered(_room_info: Dictionary) -> void:
	LoadingScreen.load_scene(get_tree(), "res://scenes/worlds/kessara/mos_vespera.tscn")


func _on_room_error(msg: String) -> void:
	if HolonetNet != null:
		HolonetNet.release_hero_lock()
	_set_error(msg)
	if msg.to_lower().contains("already active"):
		_show_lock_warning(msg)


func _show_lock_warning(msg: String) -> void:
	if _lock_warn_overlay == null:
		_lock_warn_overlay = ColorRect.new()
		_lock_warn_overlay.name = "SessionLockWarningOverlay"
		_lock_warn_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lock_warn_overlay.color = Color(0.02, 0.03, 0.05, 0.72)
		_lock_warn_overlay.z_index = 40
		add_child(_lock_warn_overlay)
		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lock_warn_overlay.add_child(cc)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(420, 0)
		FrontierTheme.apply_panel(panel, true, 24, 20)
		cc.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		panel.add_child(v)
		var hdr := Label.new()
		hdr.text = "Hero Already In World"
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.add_theme_font_override("font", FrontierTheme.make_title_font())
		hdr.add_theme_font_size_override("font_size", 18)
		hdr.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
		v.add_child(hdr)
		_lock_warn_lbl = Label.new()
		_lock_warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lock_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lock_warn_lbl.add_theme_font_size_override("font_size", 13)
		_lock_warn_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
		v.add_child(_lock_warn_lbl)
		var ok_btn := Button.new()
		ok_btn.text = "OK"
		ok_btn.custom_minimum_size = Vector2(120, 34)
		ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		FrontierTheme.apply_button(ok_btn, true, 14, 6)
		ok_btn.pressed.connect(func() -> void: _lock_warn_overlay.visible = false)
		v.add_child(ok_btn)
	_lock_warn_lbl.text = msg
	_lock_warn_overlay.visible = true


func _on_back_to_hub() -> void:
	_set_error("")
	_status_lbl.visible = false
	if _is_online_mode:
		HolonetNet.disconnect_session()
		_is_online_mode = false
		_load_offline_heroes()
	_workspace_margin.visible = false
	_center_hub.visible = true
	if _top_char_btn != null:
		_top_char_btn.visible = true
	_refresh_callsign_badge()
	if _solo_btn != null:
		_solo_btn.grab_focus()


func _set_error(msg: String) -> void:
	if _error_lbl == null:
		return
	_error_lbl.text = msg
	_error_lbl.visible = (msg != "")


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE)):
		return
	if _lock_warn_overlay != null and _lock_warn_overlay.visible:
		_lock_warn_overlay.visible = false
		get_viewport().set_input_as_handled()
	elif _delete_overlay != null and _delete_overlay.visible:
		_delete_overlay.visible = false
		get_viewport().set_input_as_handled()
	elif _settings_overlay != null and _settings_overlay.visible:
		_close_settings()
		get_viewport().set_input_as_handled()
	elif _codex_overlay != null and _codex_overlay.visible:
		_codex_overlay.visible = false
		if _solo_btn != null:
			_solo_btn.grab_focus()
		get_viewport().set_input_as_handled()
	elif _tutorial_overlay != null and _tutorial_overlay.visible:
		_tutorial_overlay.visible = false
		if _solo_btn != null:
			_solo_btn.grab_focus()
		get_viewport().set_input_as_handled()
	elif (_edit_section != null and _edit_section.visible) or (_create_section != null and _create_section.visible):
		if _create_section != null and _create_section.visible and _heroes.is_empty():
			_on_back_to_hub()
		else:
			_show_roster()
		get_viewport().set_input_as_handled()
	elif (_roster_section != null and _roster_section.visible) or (_online_section != null and _online_section.visible):
		_on_back_to_hub()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _slides.size() <= 1:
		return
	_slide_timer += delta
	var slide_dur: float = 7.5
	if _slide_timer >= slide_dur:
		_slide_timer = 0.0
		_slide_idx = (_slide_idx + 1) % _slides.size()
		LoadingScreen.load_slide(_slides, _slide_idx)
		var incoming: TextureRect = _slides[_slide_idx]
		incoming.scale = Vector2.ONE
		incoming.position = Vector2.ZERO
	var t_norm: float = clampf(_slide_timer / slide_dur, 0.0, 1.0)
	for i in _slides.size():
		var tr: TextureRect = _slides[i]
		var tgt_a: float = 1.0 if i == _slide_idx else 0.0
		tr.modulate.a = move_toward(tr.modulate.a, tgt_a, delta * 0.70)
		tr.pivot_offset = tr.size * 0.5
		if i == _slide_idx:
			var zoom: float = 1.0 + t_norm * 0.12
			tr.scale = Vector2(zoom, zoom)
			tr.position = Vector2(sin(_slide_timer * 0.45) * 6.0, cos(_slide_timer * 0.35) * 4.0)
		elif tr.modulate.a <= 0.01:
			tr.scale = Vector2.ONE
			tr.position = Vector2.ZERO
