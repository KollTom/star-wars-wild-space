class_name FieldManualBook
extends Control

# Full-screen illustrated open-book Field Manual with page flipping (M7.3):
#   - New heroes start with core starter spreads ONLY (Movement, Basic Combat).
#   - Additional spreads & lore dossiers unlock automatically via level, quests,
#     materials, crafting, Force shrines, slicing, and planet discoveries.
#   - Never sold for credits. Every spread displays a unique illustration.

signal closed()

const BOOK_TEX_PATH := "res://assets/textures/ui/field_manual_book.jpg"

const INK_DARK := Color(0.15, 0.10, 0.06, 0.96)
const INK_MUTED := Color(0.32, 0.23, 0.15, 0.90)
const INK_ACCENT := Color(0.56, 0.34, 0.09, 1.0)
const INK_RULE := Color(0.45, 0.31, 0.17, 0.42)

const SPREADS: Array[Dictionary] = [
	{
		"id": "basics_movement",
		"starter": true,
		"tab": "I. Move",
		"title": "Chapter I · Movement & Traversal",
		"body": "Move across settlements and frontier canyons with {move_forward} {move_left} {move_back} {move_right}. Hold {sprint} to sprint, and press {jump} to jump[f], double jump (with Force Mastery)[/f], or fly with an equipped jetpack. Sprinting[f] and air jumps[/f] cost stamina, in the air too.\n\nPress {slide} to slide-evade with brief dodge frames, and hold {crouch} to crouch quietly behind cover. Walk into low steps or boarding ramps to step up automatically.\n\nWhile jumping against a wall, hold {move_forward} and {jump} to climb and mantle over ledges. Anything too steep to walk on can be climbed, and {jump} lets go again. Press {grapple} to launch your grappling hook onto roofs and mesas, and press {camera_toggle} anytime to switch between first-person and third-person view.",
		"tips": "{move_forward}{move_left}{move_back}{move_right} Move  ·  {sprint} Sprint  ·  {jump} Jump/Jetpack\n{slide} Slide  ·  {crouch} Crouch  ·  {grapple} Grapple  ·  {camera_toggle} Camera",
		"image": "res://assets/textures/ui/manual/manual_movement.png",
		"caption": "Climb canyon masonry and ride grappling lines over Mos Vespera.",
	},
	{
		"id": "basics_combat",
		"starter": true,
		"tab": "II. Combat",
		"title": "Chapter II · Combat, Dual Blasters & Grenades",
		"body": "Press [f]{weapon_saber} for your Lightsaber, {weapon_blaster} for your Primary Blaster, {weapon_unarmed}[/f][n]{weapon_saber} for your Primary Blaster, {weapon_blaster}[/n] for your Secondary Blaster, and {throw_grenade} to equip Grenades. Hold {weapon_wheel} or {weapon_swap} to open the radial Weapon Wheel.\n\n{attack_primary} [f]swings a three-hit saber combo, [/f]fires blasters[f],[/f][n] or[/n] throws equipped grenades[f], or hurls Force-lifted objects[/f]. {block_deflect} [f]blocks with a blade (timed blocks deflect bolts), [/f]aims down sights with blasters, or shows the parabolic landing arc for grenades.\n\nWhile you aim a blaster, {lean_left} and {lean_right} lean around a corner.\n\nScoped rifles zoom in and out with the mouse wheel. [f]Press {saber_ignite} to ignite or stow your blade, and hold[/f][n]Hold[/n] {helmet_wheel} to open the Helmet Ability Wheel for X-Ray tracking and rangefinder chips.",
		"tips": "{weapon_saber}/{weapon_blaster}/{weapon_unarmed}/{throw_grenade} Weapons  ·  Hold {weapon_wheel}/{weapon_swap} Wheel\n{attack_primary} Attack/Throw  ·  {block_deflect} [f]Block/[/f]ADS/Arc  ·  Hold {helmet_wheel} Helmet Wheel",
		"image": "res://assets/textures/ui/manual/manual_combat.png",
		"caption": "Keep both a heavy sidearm and a scoped rifle ready for the frontier.",
	},
	{
		"id": "materials_loot",
		"starter": false,
		"tab": "III. Loot",
		"title": "Chapter III · Materials & Credits",
		"body": "There are 5 crafting materials used in the Outfitter Studio:\n• Durasteel — Scrap piles, ore veins, supply crates, and bandit salvage.\n• Circuits — Salvage crates, relay stations, and defeated tech enemies.\n• Tibanna — Fuel canisters, desert/refinery nodes, and starport trade.\n• Beskar — Rare armored veins, especially on Ignis Prime, and high-tier bounties.\n• Kyber — Rare crystal formations near Force Shrines and Virelia's sanctuary.\n\nHOW TO EARN CREDITS: Take missions at a Mission Table, defeat raiders in the wilds, loot crates (which respawn slowly over time), or try your luck at the Cantina Sabacc table.\n\nBOUNTIES: Pick a wanted target at a Bounty Board, follow the blue marker and defeat them. You are paid on the spot.",
		"tips": "{interact} Harvest Nodes / Open Crates  ·  Mission Tables for Story Rewards\nKessara: Common Scrap  ·  Ignis: Beskar/Ore  ·  Virelia: Kyber",
		"image": "res://assets/textures/ui/manual/manual_materials.png",
		"caption": "Refined frontier alloys, gas cells, beskar ingots, and kyber shards.",
	},
	{
		"id": "outfitter_studio",
		"starter": false,
		"tab": "IV. Studio",
		"title": "Chapter IV · Outfitter Studio & Schematics",
		"body": "Visit any physical Fabrication Workbench (in town plazas or onboard walkable starships) and press {interact} to open the 3D Outfitter Studio. Only unlocked gear schematics and owned ships or vehicles can be modified here.\n\nHover any modifier on the right to read its exact stats and effects. Clicking Build & Equip crafts gear and moves your previous equipped item safely into your backpack (you can carry two blasters in slots #1 and #2!).\n\nShip and vehicle upgrades are PAY-ONCE: click Save and that ship or vehicle keeps those upgrades for free, forever. Press {character_sheet} to spend attribute points, swap equipped gear, or loan items to co-op friends.",
		"tips": "{interact} at Fabrication Workbench: Outfitter Studio  ·  {character_sheet} Hero & Gear\nBuild & Equip (Gear)  ·  Save (Ships/Vehicles, Pay-Once)",
		"image": "res://assets/textures/ui/manual/manual_studio.png",
		"caption": "Craft and tune every unlocked schematic, armor rig, and owned hull.",
	},
	{
		"id": "force_training",
		"starter": false,
		"tab": "V. Force",
		"title": "Chapter V · Force Trials & Shrines",
		"body": "Only heroes with Force sensitivity (Force Exile or Force 4+ / Force Rank 1+) can wield a Lightsaber and channel the Force. Each Force Rank requires real Force Trials — deflected bolts, Force Push hits, shrine pilgrimages, fighters destroyed, and bosses defeated — followed by meditating at a Force Shrine.\n\nWHERE TO TRAIN: Kessara Canyon Shrine outside Mos Vespera, Cinderforge Shrine on Ignis Prime, and Sylvan Sanctuary Shrine on Virelia.\n\nPress {force_push} for Force Push, {saber_throw} for Saber Throw, and hold {force_telekinesis} to lift and hurl props or enemies with Telekinesis.",
		"tips": "{interact} at Force Shrine: Meditate  ·  {force_push} Force Push\n{saber_throw} Saber Throw  ·  Hold {force_telekinesis} Telekinesis",
		"image": "res://assets/textures/ui/manual/manual_force.png",
		"caption": "Complete Force Trials before meditating at a shrine to advance your rank.",
	},
	{
		"id": "flight_ships",
		"starter": false,
		"tab": "VI. Flight",
		"title": "Chapter VI · Vehicles, Starships & Space",
		"body": "Walk near any owned starfighter, speeder, or terminal and press {interact} to board or deploy. Press {force_push} to exit back to foot (or onto a capital ship's interior deck).\n\nOn a speeder, {jump} hops over small cliffs and gaps. The faster you ride, the further you get. The repulsors need a few seconds before the next jump.\n\nIn starships, hold {move_forward} for gas and {move_back} to brake. The ship flies where you look: move the mouse and it turns there by itself, leans into the turn and levels out again. The blue crosshair shows where your guns point. Tap {move_left} or {move_right} twice for a barrel roll. The mouse wheel moves the outside camera closer or further away. Without gas the ship slows down and hovers where it is. {jump} lifts it, {crouch} lowers it, and {ship_land} lands it for you. Broken engines can't hold it up, then it sinks. Use {sprint} to boost, and {grapple} for landing gear. Press {gadget_pulse} in an X-Wing to open or close S-foils. Use {power_wep}–{power_bal} to route power to Weapons, Engines, Shields, or Balanced.\n\n{ship_lights} switches the ship lights, {ship_ramp} the rear ramp or the hangar door of a big ship (a small ship in or near the hangar can open it by radio too, and there are switches beside the door inside), {ship_scan} marks ships around you, {ship_repair} sends your ship's droid out for repairs (they take a while and a heavy hit stops them; without a droid it only puts out fires, and a shipyard terminal repairs the hull; talk to a ship's droid to hear what is broken and what to repair first), and {ship_land} lands for you.\n\nHits break engines, weapons and steering one by one. Without engines you glide: dive for speed and pull up just before the ground, a hard crash explodes. Press {interact} at a broken ship to patch it up, faster with a Portable Repair Droid. The ship you shot down last is marked where it crashed. Its crew defends it while one of them repairs, and after four minutes they fly away. Beat them and the cargo is yours, and patched up the ship flies for a few minutes.\n\nClimb steeply past 980m to reach space. HYPERDRIVE: right-click any place on the map ({galaxy_map}), fly clear of planets and enemy fighters, turn the ship towards the goal, press {ship_hyperdrive} and wait for the power-up. TIE fighters have no hyperdrive, but every ship can fly from world to world.\n\nOnce you own all three big ships, you can hack the ones you meet in space: fly close in a small ship, press {interact}, land in the open hangar, defeat the crew and take the helm. She is yours until you leave her, and the Empire wants her back.",
		"tips": "{interact} Board/Interact  ·  {force_push} Exit  ·  {move_forward}/{move_back} Gas/Brake  ·  {sprint} Boost\n{grapple} Gear  ·  {gadget_pulse} X-Wing S-Foils  ·  {power_wep}–{power_bal} Power Routing  ·  {ship_hyperdrive} Hyperdrive",
		"image": "res://assets/textures/ui/manual/manual_flight.png",
		"caption": "Cockpit instruments, aiming marker, and free flight between the worlds.",
	},
	{
		"id": "slicing_hacking",
		"starter": false,
		"tab": "VII. Slice",
		"title": "Chapter VII · Slicing Consoles & Boarding",
		"body": "Capital ship heists and megastructure raids require disabling hangar shield relays before your squad can fly inside. Visit any physical Slicing Console in town plazas or onboard walkable starships and press {interact}.\n\nThe target dropdown lists ONLY relays tied to your active missions. Every hack takes three rounds in a row, and one mistake sends you back to round 1. Match the node routing sequence ({move_forward}/{move_left}/{move_back}/{move_right}), then lock the oscillating carrier wave inside the green band with {jump}.\n\nHigher Intelligence (INT) and Black-Market Slicer Spikes widen the green band, slow the carrier down, shorten the key sequence and give you more time. Success syncs immediately to every teammate in your Co-op room.",
		"tips": "3 Rounds: W/A/S/D Sequence, then Lock [Space]\nINT & Slicer Spikes make capital relays easier to crack",
		"image": "res://assets/textures/ui/manual/manual_slicing.png",
		"caption": "Override docking clamps and magnetic shields from any Slicing Console.",
	},
	{
		"id": "worlds_atlas",
		"starter": false,
		"tab": "VIII. Atlas",
		"title": "Chapter VIII · Wild Space Worlds & Atlas",
		"body": "KESSARA (Mos Vespera) — Sunlit canyon desert settlement with cantina, Sabacc hall, 6 market stalls, shipyard pad, Badlands drydock, Mission Table, and your Exile Quarters.\n\nIGNIS PRIME (Cinderforge Citadel) — Volcanic forge world of basalt spires, lava rivers, slag harbors, and ashfall refineries. Rich in Durasteel, Tibanna, and Beskar ore.\n\nVIRELIA (Sylvan Sanctuary) — Misty emerald moon of terraced villages, ancient temples, and strong Force Shrines. Best hunting ground for rare Kyber crystals.\n\nPress {galaxy_map} on a planet for the hand-drawn map (double-click to set or remove a marker), or in space to open the Astrogation Map and plot hyperspace jumps.",
		"tips": "{galaxy_map} Planet / Galaxy Map  ·  Double-Click sets a Marker\nSelect a world on the right page to inspect its cartographer's chart",
		"image": "res://assets/textures/ui/manual/manual_worlds.png",
		"caption": "Three distinct worlds linked in one continuous Wild Space sector.",
		"is_map_spread": true,
	},
	{
		"id": "darth_vader_dossier",
		"starter": false,
		"tab": "IX. Vader",
		"title": "Dossier · Lord Vader & Obsidian Sanctum",
		"body": "Intercepted Holonet transmissions place Darth Vader inside the fortified Obsidian Sanctum on Ignis Prime. Standard stormtrooper tactics fail utterly against him.\n\nCOMBAT BRIEFING: Vader deflects incoming blaster bolts straight back at reckless shooters. Wait for openings between his telegraphed heavy crimson combos, stay mobile with dodge slides[f] and Force dashes[/f], and prepare to break his second-phase Force choke hold before he closes the gap.\n\nCoordinate squad flanks carefully: bringing Beskar armor, Ion EMP charges, and[f] fully tuned Force powers[/f][n] a good team[/n] greatly improves survival odds.",
		"tips": "Obsidian Sanctum · Ignis Prime  ·  Watch crimson combo telegraphs\nBreak Phase 2 holds with Dash[f] or Force Push[/f]",
		"image": "res://assets/textures/ui/manual/manual_vader.png",
		"caption": "Classified Holonet field sketch — Obsidian Sanctum threat assessment.",
	},
	{
		"id": "death_star_dossier",
		"starter": false,
		"tab": "X. DS-1",
		"title": "Dossier · DS-1 Orbital Battle Station",
		"body": "A battle station the size of a moon. It is not on any chart: it only comes out of hyperspace while the mission The Death Star Approaches runs, and only then can you jump to it.\n\nTHE PLAN:\n• Slice the codes of Docking Bay 327 before it arrives, break the TIE screen and land.\n• Two ways lead to the overbridge: a charge on the blast door, which everybody hears, or the air pipe in the left wall, which nobody does.\n• At the helm, keep the needle in the green ring and push the station away from Virelia before it is ready to fire again. Troopers will storm the ramp, so look behind you.\n• Pull the three regulators of the reactor. Then run, and do not stop for Vader.",
		"tips": "Crouch to crawl through the air pipe  ·  In co-op one steers, the others hold the ramp\nBe 1500 m away when the reactor blows",
		"image": "res://assets/textures/ui/manual/manual_death_star.png",
		"caption": "Tactical schematic — Docking Bay 327 & Main Reactor Core.",
	},
]

const PLANET_MAPS: Array[Dictionary] = [
	{"id": "kessara", "label": "Kessara", "path": "res://assets/textures/maps/kessara_surface_map.png", "note": "Mos Vespera · Oasis · Great Gorge · 7 regions"},
	{"id": "ignis",   "label": "Ignis Prime", "path": "res://assets/textures/maps/ignis_surface_map.png", "note": "Cinderforge Citadel · Slag Harbor · Ashfall Refinery"},
	{"id": "virelia", "label": "Virelia", "path": "res://assets/textures/maps/virelia_surface_map.png", "note": "Sylvan Sanctuary · Mistwood Village · Emerald Terraces"},
]

var _visible_spreads: Array[Dictionary] = []
var _spread_idx: int = 0
var _has_force: bool = true
var _map_idx: int = 0
var _book_spread: Control
var _tab_row: HBoxContainer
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


static func get_spread_by_id(spread_id: String) -> Dictionary:
	for sp in SPREADS:
		if str(sp.get("id", "")) == spread_id:
			return sp
	return {}


static func is_spread_unlocked(hero_stats: HeroStats, spread_id: String) -> bool:
	var sp: Dictionary = get_spread_by_id(spread_id)
	if sp.is_empty():
		return false
	if bool(sp.get("starter", false)):
		return true
	if hero_stats == null:
		return false
	return hero_stats.discovered_lore.has("manual:" + spread_id)


static func get_unlocked_spreads(hero_stats: HeroStats) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sp in SPREADS:
		if str(sp["id"]) == "force_training" and hero_stats != null and not hero_stats.has_force_access():
			continue
		if is_spread_unlocked(hero_stats, str(sp["id"])):
			out.append(sp)
	if out.is_empty():
		out.append(SPREADS[0])
	return out


static func unlock_page_for_hero(hero_stats: HeroStats, spread_id: String, emit_toast: bool = true) -> bool:
	if hero_stats == null:
		return false
	var sp: Dictionary = get_spread_by_id(spread_id)
	if sp.is_empty() or bool(sp.get("starter", false)):
		return false
	var key: String = "manual:" + spread_id
	if hero_stats.discovered_lore.has(key):
		return false
	hero_stats.discovered_lore.append(key)
	var title: String = str(sp.get("title", spread_id))
	GameEvents.manual_page_unlocked.emit(spread_id, title)
	if emit_toast:
		GameEvents.toast_message.emit("New Field Manual page unlocked: %s" % title)
	return true


static func sync_progression_unlocks(hero_stats: HeroStats, emit_toast: bool = true) -> PackedStringArray:
	var unlocked := PackedStringArray()
	if hero_stats == null:
		return unlocked
	var try_u := func(sid: String) -> void:
		if unlock_page_for_hero(hero_stats, sid, emit_toast):
			unlocked.append(str(get_spread_by_id(sid).get("title", sid)))

	if hero_stats.level >= 2 or hero_stats.discovered_materials.size() >= 3:
		try_u.call("materials_loot")
	if hero_stats.level >= 2 or not hero_stats.unlocked_schematics.is_empty():
		try_u.call("outfitter_studio")
	if hero_stats.force_rank >= 1 or (hero_stats.has_force_access() and (hero_stats.has_visited_shrine("kessara") or hero_stats.has_visited_shrine("virelia"))):
		try_u.call("force_training")
	if hero_stats.level >= 3 or not hero_stats.owned_ships.is_empty() or not hero_stats.owned_vehicles.is_empty():
		try_u.call("flight_ships")
	if hero_stats.level >= 4 or hero_stats.completed_missions.has("q_first_ship") or hero_stats.discovered_lore.has("planet:ignis") or hero_stats.discovered_lore.has("planet:virelia"):
		try_u.call("worlds_atlas")
	if hero_stats.completed_missions.has("q_cr90_heist") or hero_stats.level >= 6:
		try_u.call("slicing_hacking")
	if hero_stats.completed_missions.has("q_venator_coup") or hero_stats.discovered_lore.has("vader_codex"):
		try_u.call("darth_vader_dossier")
	if hero_stats.completed_missions.has("q_venator_coup") or hero_stats.discovered_lore.has("death_star_hero_medal"):
		try_u.call("death_star_dossier")
	return unlocked


func _ready() -> void:
	name = "FieldManualOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FrontierTheme.build_global_theme()
	_visible_spreads = get_unlocked_spreads(null)
	_build_ui()
	_rebuild_tabs()
	set_spread(0, false)
	if GameSettings != null and not GameSettings.keybindings_changed.is_connected(_on_keybindings_changed):
		GameSettings.keybindings_changed.connect(_on_keybindings_changed)


func _on_keybindings_changed() -> void:
	set_spread(_spread_idx, false)


# [f]..[/f] is only for Force heroes, [n]..[/n] only for the others, who never read about powers they can't have
static func for_hero(text: String, has_force: bool) -> String:
	var hide := RegEx.create_from_string("(?s)\\[n\\].*?\\[/n\\]" if has_force else "(?s)\\[f\\].*?\\[/f\\]")
	return RegEx.create_from_string("\\[/?[fn]\\]").sub(hide.sub(text, "", true), "", true)


func refresh_for_hero(hero_stats: HeroStats = null) -> void:
	_has_force = hero_stats == null or hero_stats.has_force_access()
	_visible_spreads = get_unlocked_spreads(hero_stats)
	_rebuild_tabs()
	set_spread(clampi(_spread_idx, 0, _visible_spreads.size() - 1), false)


func get_visible_spread_count() -> int:
	return _visible_spreads.size()


func get_spread_index() -> int:
	return _spread_idx


func _rebuild_tabs() -> void:
	if _tab_row == null:
		return
	for ch in _tab_row.get_children():
		ch.queue_free()
	_tab_btns.clear()
	var title_font: SystemFont = FrontierTheme.make_title_font()
	for i in _visible_spreads.size():
		var tb := Button.new()
		tb.text = str(_visible_spreads[i]["tab"])
		tb.custom_minimum_size = Vector2(0, 32)
		tb.add_theme_font_override("font", title_font)
		tb.add_theme_font_size_override("font_size", 11)
		var idx_cap: int = i
		tb.pressed.connect(func() -> void: set_spread(idx_cap, true))
		_tab_row.add_child(tb)
		_tab_btns.append(tb)


func set_spread(idx: int, animate: bool = true) -> void:
	if _visible_spreads.is_empty():
		_visible_spreads = get_unlocked_spreads(null)
	_spread_idx = clampi(idx, 0, _visible_spreads.size() - 1)
	var sp: Dictionary = _visible_spreads[_spread_idx]
	_left_title.text = str(sp["title"])
	_left_body.text = InputPromptHelper.format_tokens(for_hero(str(sp["body"]), _has_force))
	_left_tips.text = InputPromptHelper.format_tokens(for_hero(str(sp["tips"]), _has_force))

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

	_page_lbl.text = "Spread %d / %d  ·  %d / %d Chapters Unlocked" % [_spread_idx + 1, _visible_spreads.size(), _visible_spreads.size(), SPREADS.size()]
	_prev_btn.disabled = (_spread_idx <= 0)
	_next_btn.disabled = (_spread_idx >= _visible_spreads.size() - 1)
	for i in _tab_btns.size():
		FrontierTheme.apply_button(_tab_btns[i], i == _spread_idx, 10, 5)

	if animate and _book_spread != null and is_inside_tree():
		if _turn_tw != null and _turn_tw.is_valid():
			_turn_tw.kill()
		_book_spread.modulate.a = 0.45
		_book_spread.scale = Vector2(0.985, 0.992)
		_turn_tw = create_tween().set_parallel(true)
		_turn_tw.tween_property(_book_spread, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_turn_tw.tween_property(_book_spread, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func next_page() -> void:
	if _spread_idx < _visible_spreads.size() - 1:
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

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 36.0
	top_bar.offset_right = -36.0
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

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 5)
	top_bar.add_child(_tab_row)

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

	_book_spread = Control.new()
	_book_spread.name = "BookSpreadContent"
	_book_spread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book_spread.pivot_offset = Vector2(640, 360)
	_book_spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_book_spread)

	var spread_margin := MarginContainer.new()
	spread_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_page_lbl.custom_minimum_size = Vector2(280, 0)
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
