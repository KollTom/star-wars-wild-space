class_name BountyBoardUI
extends PanelContainer

# Bounty Guild board: the wanted list on the left, the chosen target's poster on the right.

signal closed()

const PARCHMENT := "res://assets/textures/ui/missions/parchment_dossier_bg.png"
const TIE_MODEL := "res://assets/models/ships/ship_tie_ln.glb"
const INK := Color(0.15, 0.10, 0.06, 0.96)
const INK_MUTED := Color(0.32, 0.23, 0.15, 0.92)
const INK_RED := Color(0.58, 0.14, 0.09, 1.0)
const STATE_COLORS: Dictionary = {
	"active": Color(1.0, 0.50, 0.40),
	"open": FrontierTheme.COL_INK,
	"captured": FrontierTheme.COL_OK,
	"locked": FrontierTheme.COL_INK_SUBTLE,
}

var _hero: HeroController
var _mission_mgr: MissionManager
var _planet: String = "kessara"  # where the hero is standing
var _selected: String = ""

var _rank_lbl: Label
var _list: VBoxContainer
var _portrait_vp: SubViewport
var _portrait_cam: Camera3D
var _portrait_model: Node3D
var _name_lbl: Label
var _alias_lbl: Label
var _crime_lbl: Label
var _facts: Dictionary = {}
var _note_lbl: Label
var _take_btn: Button
var _drop_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(980, 620)
	theme = FrontierTheme.build_global_theme()
	add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 16, 14))
	_build_ui()


func open_board(hero: HeroController, current_planet: String, mgr: MissionManager = null) -> void:
	_hero = hero
	_mission_mgr = mgr if mgr != null else MissionManager.new()
	_planet = current_planet
	_selected = _best_first_pick()
	_refresh()


# The bounty in progress, otherwise the first open target on this planet, otherwise any open target
func _best_first_pick() -> String:
	var st: HeroStats = _hero.stats
	var active: Array[Dictionary] = BountySystem.active_missions(st)
	if not active.is_empty():
		return str(active[0]["bounty"])
	var open: Array = BountySystem.TARGETS.filter(func(t: Dictionary) -> bool: return BountySystem.status_of(st, t)["state"] == "open")
	var near: Array = open.filter(func(t: Dictionary) -> bool: return str(t["planet"]) == _planet)
	if not near.is_empty():
		return str(near[0]["id"])
	return str((open[0] if not open.is_empty() else BountySystem.TARGETS[0])["id"])


func _refresh() -> void:
	var st: HeroStats = _hero.stats
	var rank: int = BountySystem.hunter_rank(st)
	var done: int = BountySystem.total_captures(st)
	var progress: String = "%d captures" % done
	if rank < BountySystem.RANK_CAPTURES.size():
		progress = "%d of %d captures to next rank" % [done, BountySystem.RANK_CAPTURES[rank]]
	_rank_lbl.text = "%s  ·  %s" % [BountySystem.RANK_TITLES[rank - 1], progress]
	_fill_list(st, rank)
	_show_target(st, BountySystem.get_target(_selected))


func _fill_list(st: HeroStats, rank: int) -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var danger: int = 0
	for t in BountySystem.TARGETS:
		if int(t["danger"]) != danger:
			danger = int(t["danger"])
			var head: String = "DANGER %s" % _danger_text(danger)
			if danger > rank and not (GameSettings != null and GameSettings.are_missions_unlocked()):
				head += "  ·  unlocks at %d captures" % BountySystem.RANK_CAPTURES[danger - 1]
			_label(_list, 11, FrontierTheme.COL_BRASS).text = head
		_list.add_child(_make_row(st, t))


func _make_row(st: HeroStats, t: Dictionary) -> Button:
	var id: String = str(t["id"])
	var state: String = str(BountySystem.status_of(st, t)["state"])
	var col: Color = STATE_COLORS[state]
	var btn := Button.new()
	btn.name = "Target_" + id
	btn.custom_minimum_size = Vector2(0, 37)
	FrontierTheme.apply_button(btn, false, 12, 5)
	if id == _selected:
		for style in ["normal", "hover", "focus"]:
			btn.add_theme_stylebox_override(style, FrontierTheme.panel_style(true, 12, 5, Color(0.30, 0.22, 0.10, 0.98)))
	btn.pressed.connect(func() -> void:
		_selected = id
		_refresh()
		var again := _list.get_node_or_null("Target_" + id) as Button
		if again != null:
			again.grab_focus())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	row.offset_left = 12.0
	row.offset_right = -12.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", -2)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	_label(left, 14, col).text = str(t["name"])
	_label(left, 11, FrontierTheme.COL_INK_MUTED).text = BountySystem.planet_label(str(t["planet"]))
	var right := _label(row, 12, col)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right.text = {"active": "HUNTING", "captured": "CAPTURED", "locked": "LOCKED"}.get(state, "%d cr" % int(BountySystem.reward_for(st, t)["credits"]))
	return btn


func _show_target(st: HeroStats, t: Dictionary) -> void:
	var status: Dictionary = BountySystem.status_of(st, t)
	var state: String = str(status["state"])
	var planet: String = str(t["planet"])
	_name_lbl.text = str(t["name"])
	_alias_lbl.text = str(t["alias"])
	_crime_lbl.text = str(t["crime"])
	_facts["Where"].text = "Space, above any planet" if t.has("ties") else "%s, %s" % [BountySystem.place_label(t), BountySystem.planet_label(planet)]
	if t.has("ties"):
		_facts["Task"].text = "Destroy %d TIE fighters in space." % int(t["ties"])
	else:
		var guards: int = int(t["guards"])
		_facts["Task"].text = "Defeat %s. %s" % [str(t["name"]), "No guards." if guards == 0 else ("1 guard." if guards == 1 else "%d guards." % guards)]
	_facts["Danger"].text = _danger_text(int(t["danger"]))
	_facts["Beware"].text = str(t["advice"])
	_facts["Reward"].text = MissionTableUI.format_rewards(BountySystem.reward_for(st, t))
	if st.bounty_log.has(str(t["id"])):
		_facts["Reward"].text += "  (half pay, caught before)"

	_note_lbl.text = str(status["note"])
	if state == "active":
		_note_lbl.text = "You are hunting this target."
	elif state == "open" and planet != _planet:
		_note_lbl.text = "You need to fly there." if not st.owned_ships.is_empty() else "You need a ship for this one. See the Shipyard Broker or the Mission Table."
	_take_btn.visible = state == "open"
	_drop_btn.visible = state == "active"
	_drop_btn.disabled = not MissionManager.can_cancel(MissionManager.find_active(st, BountySystem.mission_id(_selected)))
	_drop_btn.tooltip_text = "Something is already done for this bounty. Restart it at a Mission Table first, then you can give it up." if _drop_btn.disabled else ""
	_show_portrait(t)


func _danger_text(danger: int) -> String:
	return "■".repeat(danger) + "□".repeat(3 - danger)


func _on_take() -> void:
	if not bool(_mission_mgr.accept_mission(_hero.stats, BountySystem.mission_for(_hero.stats, BountySystem.get_target(_selected)))["ok"]):
		return
	_hero.commit_hero_progress()
	closed.emit()


func _on_drop() -> void:
	(get_tree().get_first_node_in_group("mission_director") as MissionDirector).cancel(BountySystem.mission_id(_selected))
	_refresh()


# The same character that waits in the world, so the player knows who to look for
func _show_portrait(t: Dictionary) -> void:
	if _portrait_model != null:
		_portrait_model.queue_free()
	if t.has("ties"):
		_portrait_model = (load(TIE_MODEL) as PackedScene).instantiate() as Node3D
		_portrait_vp.add_child(_portrait_model)
		_portrait_cam.look_at_from_position(Vector3(-7.0, 5.0, -13.0), Vector3(0.0, 2.2, 0.0))
		return
	var npc: FrontierNPC = BountyHunt.make_npc(t, str(t["name"]), 1.0, str(t["gun"]))
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	_portrait_model = npc
	_portrait_vp.add_child(npc)
	for g in npc.get_groups():
		npc.remove_from_group(g)
	npc.model_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_portrait_cam.look_at_from_position(Vector3(-0.42, 1.68, -1.35), Vector3(0.0, 1.5, 0.0))


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	root.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 1)
	head.add_child(titles)
	var title := _label(titles, 20, FrontierTheme.COL_BRASS_BRIGHT)
	title.text = "BOUNTY BOARD"
	title.add_theme_font_override("font", FrontierTheme.make_title_font())
	_label(titles, 13, FrontierTheme.COL_INK).text = "1. Pick a target     2. Follow the blue marker     3. Defeat them and you are paid on the spot"
	_rank_lbl = _label(head, 12, FrontierTheme.COL_BRASS_BRIGHT)
	_rank_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var close := Button.new()
	close.text = "Close [Esc]"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	FrontierTheme.apply_button(close, false, 14, 6)
	close.pressed.connect(func() -> void: closed.emit())
	head.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)

	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(330, 0)
	list_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 8, 8, Color(0.06, 0.08, 0.12, 0.92)))
	body.add_child(list_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	_build_poster(body)


func _build_poster(body: Control) -> void:
	var poster := PanelContainer.new()
	poster.name = "WantedPoster"
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.91, 0.85, 0.72, 1.0)
	sb.border_color = FrontierTheme.COL_BRASS
	sb.set_border_width_all(2)
	poster.add_theme_stylebox_override("panel", sb)
	body.add_child(poster)
	var paper := TextureRect.new()
	paper.texture = load(PARCHMENT) as Texture2D
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	poster.add_child(paper)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 38)
	poster.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)

	var title_font: SystemFont = FrontierTheme.make_title_font()
	var wanted := _label(v, 44, INK_RED)
	wanted.text = "W A N T E D"
	wanted.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wanted.add_theme_font_override("font", title_font)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	v.add_child(top)
	top.add_child(_build_portrait())
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 4)
	top.add_child(who)
	_name_lbl = _paper_label(who, 26, INK, title_font)
	_alias_lbl = _paper_label(who, 15, INK_MUTED, FrontierTheme.make_book_font())
	who.add_child(FrontierTheme.make_ornate_divider(Color(0.45, 0.31, 0.17, 0.5), true))
	_crime_lbl = _paper_label(who, 15, INK, FrontierTheme.make_book_font())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 5)
	v.add_child(grid)
	for key: String in ["Where", "Task", "Danger", "Beware", "Reward"]:
		var k := _label(grid, 15, INK_RED)
		k.text = key
		k.add_theme_font_override("font", title_font)
		var val := _paper_label(grid, 15, INK, FrontierTheme.make_book_font())
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_facts[key] = val

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var actions := HBoxContainer.new()
	actions.custom_minimum_size = Vector2(0, 42)
	actions.add_theme_constant_override("separation", 12)
	v.add_child(actions)
	_note_lbl = _paper_label(actions, 14, INK_RED, FrontierTheme.make_book_font())
	_note_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drop_btn = _action_button(actions, "DropBountyButton", "Give up this bounty", false, _on_drop)
	_take_btn = _action_button(actions, "TakeBountyButton", "Take this bounty", true, _on_take)


func _build_portrait() -> Control:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.30, 0.21, 0.13)
	sb.border_color = Color(0.36, 0.24, 0.12)
	sb.set_border_width_all(3)
	sb.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", sb)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(200, 200)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	_portrait_vp = SubViewport.new()
	_portrait_vp.own_world_3d = true
	_portrait_vp.msaa_3d = Viewport.MSAA_4X
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(_portrait_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.50, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.80)
	env.ambient_light_energy = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	_portrait_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34.0, -150.0, 0.0)
	key.light_color = Color(1.0, 0.90, 0.74)
	key.light_energy = 3.2
	_portrait_vp.add_child(key)
	_portrait_cam = Camera3D.new()
	_portrait_cam.fov = 38.0
	_portrait_vp.add_child(_portrait_cam)
	return frame


func _action_button(parent: Control, node_name: String, text: String, primary: bool, on_press: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(190, 38)
	FrontierTheme.apply_button(b, primary, 14, 6)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _label(parent: Control, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _paper_label(parent: Control, font_size: int, col: Color, font: Font) -> Label:
	var l := _label(parent, font_size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	return l
