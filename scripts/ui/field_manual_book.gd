class_name FieldManualBook
extends Control

# Full-screen illustrated open-book Field Manual with page flipping,
# serif book typography, painted frontier vistas, and all 3 real planet surface maps.

signal closed()

const BOOK_TEX_PATH := "res://assets/textures/ui/field_manual_book.jpg"

const INK_DARK := Color(0.15, 0.10, 0.06, 0.96)
const INK_MUTED := Color(0.32, 0.23, 0.15, 0.90)
const INK_ACCENT := Color(0.56, 0.34, 0.09, 1.0)
const INK_RULE := Color(0.45, 0.31, 0.17, 0.42)

const SPREADS: Array[Dictionary] = [
	{
		"tab": "I. Move",
		"title": "Chapter I · Movement & Traversal",
		"body": "Move across settlements and frontier canyons with {move_forward} {move_left} {move_back} {move_right}. Hold {sprint} to sprint, and press {jump} to jump, double jump (with Force Mastery), or fly with an equipped jetpack.\n\nPress {slide} to slide-evade with brief dodge frames, and hold {crouch} to crouch quietly behind cover. Walk into low steps or boarding ramps to step up automatically.\n\nWhile jumping against a wall, hold {move_forward} and {jump} to climb and mantle over ledges. Press {grapple} to launch your grappling hook onto roofs and mesas, and press {camera_toggle} anytime to switch between first-person and third-person view.",
		"tips": "{move_forward}{move_left}{move_back}{move_right} Move  ·  {sprint} Sprint  ·  {jump} Jump/Jetpack\n{slide} Slide  ·  {crouch} Crouch  ·  {grapple} Grapple  ·  {camera_toggle} Camera",
		"image": "res://assets/textures/ui/loading/slide_kessara_vista.jpg",
		"caption": "Mos Vespera overlooking the Kessara canyon rim at twilight.",
	},
	{
		"tab": "II. Combat",
		"title": "Chapter II · Combat, Dual Blasters & Grenades",
		"body": "Press {weapon_saber} for your Lightsaber (Force-sensitive heroes only), {weapon_blaster} for your Primary Blaster, {weapon_unarmed} for your Secondary Blaster, and {throw_grenade} to equip Grenades. Hold {weapon_wheel} or {weapon_swap} to open the radial Weapon Wheel.\n\n{attack_primary} swings a three-hit saber combo, fires blasters, throws equipped grenades, or hurls Force-lifted objects. {block_deflect} blocks with a blade (timed blocks deflect bolts), aims down sights with blasters, or shows the parabolic landing arc for grenades.\n\nScoped rifles zoom in and out with the mouse wheel. Press {saber_ignite} to ignite or stow your blade, and hold {helmet_wheel} to open the Helmet Ability Wheel for X-Ray tracking and rangefinder chips.",
		"tips": "{weapon_saber}/{weapon_blaster}/{weapon_unarmed}/{throw_grenade} Weapons  ·  Hold {weapon_wheel}/{weapon_swap} Wheel\n{attack_primary} Attack/Throw  ·  {block_deflect} Block/ADS/Arc  ·  Hold {helmet_wheel} Helmet Wheel",
		"image": "res://assets/textures/ui/loading/slide_kessara_vista.jpg",
		"caption": "Keep both a heavy sidearm and a scoped rifle ready for the frontier.",
	},
	{
		"tab": "III. Force",
		"title": "Chapter III · Training The Force",
		"body": "Only heroes with Force sensitivity (such as Force Exile or characters with Force 4+ / Force Rank 1+) can wield a Lightsaber and channel the Force. Force mastery grows continuously as you practice.\n\nWHERE TO TRAIN: Visit glowing Force Shrines to meditate and accelerate training. You can find Force Shrines on Kessara outside Mos Vespera, near Cinderforge Citadel on Ignis Prime, and inside the ancient Sylvan Sanctuary on Virelia (the strongest shrine).\n\nHOW TO TRAIN: Press {force_push} for Force Push, {saber_throw} for Saber Throw, and hold {force_telekinesis} to lift and hurl props or enemies with Telekinesis. Using Force powers, meditating at shrines, and landing deflections raises your Force Mastery bar, unlocking higher Force Ranks, stronger pushes, and double/triple jumps.",
		"tips": "{interact} at Force Shrine: Meditate  ·  {force_push} Force Push\n{saber_throw} Saber Throw  ·  Hold {force_telekinesis} Telekinesis  ·  Virelia has the richest shrine",
		"image": "res://assets/textures/ui/loading/slide_virelia_vista.jpg",
		"caption": "Virelia's emerald sanctuary shelters ancient Force shrines.",
	},
	{
		"tab": "IV. Loot",
		"title": "Chapter IV · Materials & Credits",
		"body": "There are 5 crafting materials used in the Outfitter Studio:\n• Durasteel — Scrap piles, ore veins, supply crates, and bandit salvage.\n• Circuits — Salvage crates, relay stations, and defeated tech enemies.\n• Tibanna — Fuel canisters, desert/refinery nodes, and starport trade.\n• Beskar — Rare armored veins, especially on Ignis Prime, and high-tier bounties.\n• Kyber — Rare crystal formations near Force Shrines and Virelia's sanctuary.\n\nHOW TO EARN CREDITS: Take contracts from Bounty Boards in town, defeat raiders in the wilds, loot crates (which respawn slowly over time), sell spare gear at vendors, or try your luck at the Cantina Sabacc table.",
		"tips": "{interact} Harvest Nodes / Open Crates  ·  Bounty Boards for Big Payouts\nKessara: Common Scrap  ·  Ignis: Beskar/Ore  ·  Virelia: Kyber",
		"image": "res://assets/textures/ui/loading/slide_ignis_volcanic.png",
		"caption": "Volcanic ore veins feed Ignis Prime's master smiths.",
	},
	{
		"tab": "V. Studio",
		"title": "Chapter V · Outfitter Studio & Gear",
		"body": "Visit any physical Fabrication Workbench (in town plazas or onboard walkable starships) and press {interact} to open the 3D Outfitter Studio. Customize blasters, lightsaber hilts, grenades, helmets with active HUD chips, armor gadgets (including Jetpacks — your hero only has a jetpack when your armor has the Jetpack modifier!), speeders, and starships.\n\nHover any modifier on the right to read its exact stats and effects. Clicking Build & Equip crafts gear and moves your previous equipped item safely into your backpack (you can carry two blasters in slots #1 and #2!).\n\nShip and vehicle upgrades are PAY-ONCE: click Save and every future spawn keeps those upgrades for free. Press {character_sheet} to spend attribute points, swap equipped gear, or drop items for co-op friends.",
		"tips": "{interact} at Fabrication Workbench: Outfitter Studio  ·  {character_sheet} Hero & Gear\nBuild & Equip (Gear)  ·  Save (Ships/Vehicles, Pay-Once)",
		"image": "res://assets/textures/ui/loading/slide_ignis_volcanic.png",
		"caption": "Craft and tune every weapon, armor rig, and starship in 3D.",
	},
	{
		"tab": "VI. Flight",
		"title": "Chapter VI · Vehicles & Starships",
		"body": "Walk near any small starfighter, speeder, or terminal and press {interact} to board or deploy. Small ships like X-Wings and TIE Fighters highlight completely when interactable; press {force_push} to exit back to foot (or onto a big ship's interior deck).\n\nIn starships, hold {move_forward} for gas and {move_back} to brake. Steer with the mouse, use {move_left}/{move_right} for yaw, {sprint} to boost, and {grapple} for landing gear. Press {gadget_pulse} in an X-Wing to open or close S-foils. Use {power_wep}–{power_bal} to route power to Weapons, Engines, Shields, or Balanced.\n\nClimb steeply past 980m to enter orbit and travel between Kessara, Ignis Prime, and Virelia. You can draw weapons, aim up and down, and fire while riding speeders.",
		"tips": "{interact} Board/Interact  ·  {force_push} Exit  ·  {move_forward}/{move_back} Gas/Brake  ·  {sprint} Boost\n{grapple} Gear  ·  {gadget_pulse} X-Wing S-Foils  ·  {power_wep}–{power_bal} Power Routing",
		"image": "res://assets/textures/ui/loading/slide_ignis_citadel.jpg",
		"caption": "Cinderforge Citadel on Ignis Prime and its orbital drydock.",
	},
	{
		"tab": "VII. Worlds",
		"title": "Chapter VII · Wild Space Worlds",
		"body": "KESSARA (Mos Vespera) — A sunlit canyon desert settlement with a cantina, Sabacc hall, bounty board, market stalls, shipyard pad, Badlands drydock, and your Exile Quarters. A safe starting town with no hostiles inside the walls.\n\nIGNIS PRIME (Cinderforge Citadel) — A volcanic forge world of basalt spires, lava rivers, slag harbors, and ashfall refineries. Rich in Durasteel, Tibanna, and Beskar ore.\n\nVIRELIA (Sylvan Sanctuary) — A misty emerald world of terraced villages, ancient temples, and strong Force Shrines. Best place to meditate for Force Mastery and hunt rare Kyber crystals.",
		"tips": "Climb past 980m to reach Orbit  ·  Press {galaxy_map} in Orbit to Jump\nUse Mouse Wheel or Left/Right Arrows to flip pages",
		"image": "res://assets/textures/ui/loading/slide_kessara_vista.jpg",
		"caption": "Three distinct worlds orbiting the Kessara frontier sector.",
	},
	{
		"tab": "VIII. Atlas",
		"title": "Chapter VIII · Maps & Co-op Holonet",
		"body": "Press {galaxy_map} on any planet to open the hand-drawn parchment map and right-click anywhere to place a temporary waypoint beacon. Press {galaxy_map} in orbit to open the Galaxy Astrogation Map and jump via hyperspace.\n\nChoose Co-op Holonet on the title screen to sign in, host a private room, and share your invite code (such as WLD-482) with friends. Teammates appear on the map, share loot, see Force-moved objects in sync, crew capital ship turrets together, and revive downed allies by holding {interact}.\n\nSelect a world on the right page to inspect its cartographer's chart.",
		"tips": "{galaxy_map} Planet / Galaxy Map  ·  Right-Click Waypoint Pin\nCo-op: Host room & share invite code (up to 8 players)",
		"is_map_spread": true,
	},
]

const PLANET_MAPS: Array[Dictionary] = [
	{"id": "kessara", "label": "Kessara", "path": "res://assets/textures/maps/kessara_surface_map.png", "note": "Mos Vespera · Oasis · Great Gorge · 7 regions"},
	{"id": "ignis",   "label": "Ignis Prime", "path": "res://assets/textures/maps/ignis_surface_map.png", "note": "Cinderforge Citadel · Slag Harbor · Ashfall Refinery"},
	{"id": "virelia", "label": "Virelia", "path": "res://assets/textures/maps/virelia_surface_map.png", "note": "Sylvan Sanctuary · Mistwood Village · Emerald Terraces"},
]

var _spread_idx: int = 0
var _map_idx: int = 0
var _book_spread: Control
var _tab_btns: Array[Button] = []
var _left_title: Label
var _left_body: Label
var _left_tips: Label
var _right_title: Label
var _right_pic: TextureRect
var _right_caption: Label
var _map_switch_row: HBoxContainer
var _map_btns: Array[Button] = []
var _page_lbl: Label
var _prev_btn: Button
var _next_btn: Button
var _turn_tw: Tween


func _ready() -> void:
	name = "FieldManualOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FrontierTheme.build_global_theme()
	_build_ui()
	set_spread(0, false)
	if GameSettings != null and not GameSettings.keybindings_changed.is_connected(_on_keybindings_changed):
		GameSettings.keybindings_changed.connect(_on_keybindings_changed)


func _on_keybindings_changed() -> void:
	set_spread(_spread_idx, false)


func get_spread_index() -> int:
	return _spread_idx


func set_spread(idx: int, animate: bool = true) -> void:
	_spread_idx = clampi(idx, 0, SPREADS.size() - 1)
	var sp: Dictionary = SPREADS[_spread_idx]
	_left_title.text = str(sp["title"])
	_left_body.text = InputPromptHelper.format_tokens(str(sp["body"]))
	_left_tips.text = InputPromptHelper.format_tokens(str(sp["tips"]))

	var is_map: bool = bool(sp.get("is_map_spread", false))
	_map_switch_row.visible = is_map
	if is_map:
		_right_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_apply_map_index(_map_idx)
	else:
		_right_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_right_title.text = "Field Sketch"
		var img_p: String = str(sp.get("image", ""))
		_right_pic.texture = load(img_p) as Texture2D if ResourceLoader.exists(img_p) else null
		_right_caption.text = str(sp.get("caption", ""))

	_page_lbl.text = "Spread %d / %d  ·  Pages %d–%d" % [_spread_idx + 1, SPREADS.size(), _spread_idx * 2 + 1, _spread_idx * 2 + 2]
	_prev_btn.disabled = (_spread_idx <= 0)
	_next_btn.disabled = (_spread_idx >= SPREADS.size() - 1)
	for i in _tab_btns.size():
		FrontierTheme.apply_button(_tab_btns[i], i == _spread_idx, 12, 5)

	if animate and _book_spread != null and is_inside_tree():
		if _turn_tw != null and _turn_tw.is_valid():
			_turn_tw.kill()
		_book_spread.modulate.a = 0.45
		_book_spread.scale = Vector2(0.985, 0.992)
		_turn_tw = create_tween().set_parallel(true)
		_turn_tw.tween_property(_book_spread, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_turn_tw.tween_property(_book_spread, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func next_page() -> void:
	if _spread_idx < SPREADS.size() - 1:
		set_spread(_spread_idx + 1, true)


func prev_page() -> void:
	if _spread_idx > 0:
		set_spread(_spread_idx - 1, true)


func _apply_map_index(idx: int) -> void:
	_map_idx = clampi(idx, 0, PLANET_MAPS.size() - 1)
	var m: Dictionary = PLANET_MAPS[_map_idx]
	_right_title.text = "Cartographer's Chart · %s" % str(m["label"])
	var p: String = str(m["path"])
	_right_pic.texture = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_right_caption.text = str(m["note"])
	for i in _map_btns.size():
		FrontierTheme.apply_button(_map_btns[i], i == _map_idx, 10, 4)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_RIGHT or kc == KEY_D:
			next_page()
			get_viewport().set_input_as_handled()
		elif kc == KEY_LEFT or kc == KEY_A:
			prev_page()
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			visible = false
			closed.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var bi: int = (event as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_WHEEL_DOWN:
			next_page()
			get_viewport().set_input_as_handled()
		elif bi == MOUSE_BUTTON_WHEEL_UP:
			prev_page()
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var book_font: SystemFont = FrontierTheme.make_book_font()
	var title_font: SystemFont = FrontierTheme.make_title_font()

	# Full-screen illustrated book desk backdrop
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(BOOK_TEX_PATH):
		bg_tex.texture = load(BOOK_TEX_PATH) as Texture2D
	add_child(bg_tex)

	var edge_scrim := ColorRect.new()
	edge_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge_scrim.color = Color(0.03, 0.04, 0.06, 0.14)
	edge_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge_scrim)

	# Top chapter bookmark tabs + Close button
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 40.0
	top_bar.offset_right = -40.0
	top_bar.offset_top = 14.0
	top_bar.offset_bottom = 52.0
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 8)
	add_child(top_bar)

	var title_pill := Label.new()
	title_pill.text = "Frontier Field Manual"
	title_pill.add_theme_font_override("font", title_font)
	title_pill.add_theme_font_size_override("font_size", 18)
	title_pill.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	title_pill.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title_pill.add_theme_constant_override("shadow_offset_y", 1)
	top_bar.add_child(title_pill)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_l)

	_tab_btns.clear()
	for i in SPREADS.size():
		var tb := Button.new()
		tb.text = str(SPREADS[i]["tab"])
		tb.custom_minimum_size = Vector2(0, 32)
		tb.add_theme_font_override("font", title_font)
		tb.add_theme_font_size_override("font_size", 12)
		var idx_cap: int = i
		tb.pressed.connect(func() -> void: set_spread(idx_cap, true))
		top_bar.add_child(tb)
		_tab_btns.append(tb)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_r)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(116, 32)
	FrontierTheme.apply_button(close_btn, true, 14, 5)
	close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	top_bar.add_child(close_btn)

	# Open Book Spread aligned right onto the painted blank cream parchment pages!
	_book_spread = Control.new()
	_book_spread.name = "BookSpreadContent"
	_book_spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book_spread.pivot_offset = Vector2(640, 360)
	_book_spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_book_spread)

	var spread_margin := MarginContainer.new()
	spread_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Tuned to sit comfortably inside the generated double-border frame of field_manual_book.jpg
	spread_margin.add_theme_constant_override("margin_left", 242)
	spread_margin.add_theme_constant_override("margin_right", 242)
	spread_margin.add_theme_constant_override("margin_top", 124)
	spread_margin.add_theme_constant_override("margin_bottom", 126)
	spread_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_spread.add_child(spread_margin)

	var pages_row := HBoxContainer.new()
	pages_row.add_theme_constant_override("separation", 72)
	pages_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread_margin.add_child(pages_row)

	# LEFT PAGE — Serif journal chapter text + sepia keycap footer
	var left_page := VBoxContainer.new()
	left_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_page.add_theme_constant_override("separation", 10)
	pages_row.add_child(left_page)

	_left_title = Label.new()
	_left_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_title.add_theme_font_override("font", title_font)
	_left_title.add_theme_font_size_override("font_size", 19)
	_left_title.add_theme_color_override("font_color", INK_DARK)
	left_page.add_child(_left_title)

	left_page.add_child(FrontierTheme.make_ornate_divider(INK_RULE, true))

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_page.add_child(body_scroll)

	_left_body = Label.new()
	_left_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_body.add_theme_font_override("font", book_font)
	_left_body.add_theme_font_size_override("font_size", 14)
	_left_body.add_theme_color_override("font_color", INK_DARK)
	_left_body.add_theme_constant_override("line_spacing", 4)
	body_scroll.add_child(_left_body)

	var tips_card := PanelContainer.new()
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = Color(0.55, 0.40, 0.22, 0.12)
	t_sb.border_color = INK_RULE
	t_sb.set_border_width_all(1)
	t_sb.set_corner_radius_all(3)
	t_sb.content_margin_left = 10
	t_sb.content_margin_right = 10
	t_sb.content_margin_top = 7
	t_sb.content_margin_bottom = 7
	tips_card.add_theme_stylebox_override("panel", t_sb)
	left_page.add_child(tips_card)

	_left_tips = Label.new()
	_left_tips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_left_tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_tips.add_theme_font_override("font", book_font)
	_left_tips.add_theme_font_size_override("font_size", 11)
	_left_tips.add_theme_color_override("font_color", INK_ACCENT)
	tips_card.add_child(_left_tips)

	# RIGHT PAGE — Framed illustration or interactive planet maps!
	var right_page := VBoxContainer.new()
	right_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_page.add_theme_constant_override("separation", 10)
	pages_row.add_child(right_page)

	_right_title = Label.new()
	_right_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_right_title.add_theme_font_override("font", title_font)
	_right_title.add_theme_font_size_override("font_size", 17)
	_right_title.add_theme_color_override("font_color", INK_DARK)
	right_page.add_child(_right_title)

	right_page.add_child(FrontierTheme.make_ornate_divider(INK_RULE, false))

	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	var f_sb := StyleBoxFlat.new()
	f_sb.bg_color = Color(0.16, 0.12, 0.08, 0.90)
	f_sb.border_color = Color(0.54, 0.36, 0.16, 0.85)
	f_sb.set_border_width_all(2)
	f_sb.set_corner_radius_all(2)
	f_sb.content_margin_left = 4
	f_sb.content_margin_right = 4
	f_sb.content_margin_top = 4
	f_sb.content_margin_bottom = 4
	frame.add_theme_stylebox_override("panel", f_sb)
	right_page.add_child(frame)

	_right_pic = TextureRect.new()
	_right_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_right_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_right_pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_right_pic)

	_map_switch_row = HBoxContainer.new()
	_map_switch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_map_switch_row.add_theme_constant_override("separation", 6)
	_map_switch_row.visible = false
	right_page.add_child(_map_switch_row)
	_map_btns.clear()
	for i in PLANET_MAPS.size():
		var mb := Button.new()
		mb.text = str(PLANET_MAPS[i]["label"])
		mb.custom_minimum_size = Vector2(0, 28)
		mb.add_theme_font_size_override("font_size", 11)
		var mcap: int = i
		mb.pressed.connect(func() -> void: _apply_map_index(mcap))
		_map_switch_row.add_child(mb)
		_map_btns.append(mb)

	_right_caption = Label.new()
	_right_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_right_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right_caption.add_theme_font_override("font", book_font)
	_right_caption.add_theme_font_size_override("font_size", 12)
	_right_caption.add_theme_color_override("font_color", INK_MUTED)
	right_page.add_child(_right_caption)

	# Bottom page-turn navigation bar
	var bot_bar := HBoxContainer.new()
	bot_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_left = 120.0
	bot_bar.offset_right = -120.0
	bot_bar.offset_top = -54.0
	bot_bar.offset_bottom = -14.0
	bot_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_bar.add_theme_constant_override("separation", 24)
	add_child(bot_bar)

	_prev_btn = Button.new()
	_prev_btn.text = "← Previous page"
	_prev_btn.custom_minimum_size = Vector2(168, 36)
	FrontierTheme.apply_button(_prev_btn, false, 16, 6)
	_prev_btn.pressed.connect(prev_page)
	bot_bar.add_child(_prev_btn)

	_page_lbl = Label.new()
	_page_lbl.custom_minimum_size = Vector2(210, 0)
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_lbl.add_theme_font_override("font", book_font)
	_page_lbl.add_theme_font_size_override("font_size", 14)
	_page_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	_page_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_page_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_bar.add_child(_page_lbl)

	_next_btn = Button.new()
	_next_btn.text = "Next page →"
	_next_btn.custom_minimum_size = Vector2(168, 36)
	FrontierTheme.apply_button(_next_btn, true, 16, 6)
	_next_btn.pressed.connect(next_page)
	bot_bar.add_child(_next_btn)
