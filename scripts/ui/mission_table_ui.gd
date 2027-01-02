class_name MissionTableUI
extends PanelContainer

# Hand-drawn parchment Mission Table dossier UI (M7.3).
# Left pane: Story Campaign / Frontier Ops / Active tabs + selectable mission cards.
# Right pane: Weathered parchment dossier with illustrated art, briefing, step checklist & rewards.

signal mission_accepted(mission_dict: Dictionary)
signal mission_abandoned(mission_id: String)
signal closed()

const PARCHMENT_BG_PATH := "res://assets/textures/ui/missions/parchment_dossier_bg.png"

const INK_DARK := Color(0.15, 0.10, 0.06, 0.96)
const INK_MUTED := Color(0.32, 0.23, 0.15, 0.90)
const INK_ACCENT := Color(0.58, 0.32, 0.08, 1.0)
const INK_DONE := Color(0.14, 0.44, 0.24, 1.0)
const INK_RULE := Color(0.45, 0.31, 0.17, 0.42)

var _hero_ref: Node
var _mission_mgr: MissionManager
var _squad_size: int = 1
var _tab_mode: String = "story"  # "story" | "ops" | "active"
var _displayed_items: Array[Dictionary] = []
var _selected_item: Dictionary = {}

# Controls
var _tab_story_btn: Button
var _tab_ops_btn: Button
var _tab_active_btn: Button
var _list_box: VBoxContainer
var _dossier_img: TextureRect
var _dossier_title: Label
var _dossier_meta: Label
var _dossier_brief: Label
var _dossier_steps_box: VBoxContainer
var _dossier_rewards_lbl: Label
var _dossier_lock_lbl: Label
var _action_btn: Button
var _abandon_btn: Button
var _close_btn: Button
var _empty_lbl: Label
var _restart_step_btn: Button
var _restart_btn: Button
var _sure: bool = false
var _team_row: HBoxContainer  # co-op only
var _team_lbl: Label
var _team_btn: Button


func _ready() -> void:
	name = "MissionTableUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(960, 560)
	theme = FrontierTheme.build_global_theme()
	add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 16, 14))
	_build_ui()


func _build_ui() -> void:
	var title_font: SystemFont = FrontierTheme.make_title_font()
	var book_font: SystemFont = FrontierTheme.make_book_font()

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 1)
	hdr.add_child(title_v)

	var ttl := Label.new()
	ttl.text = "FRONTIER MISSION TABLE"
	ttl.add_theme_font_override("font", title_font)
	ttl.add_theme_font_size_override("font_size", 20)
	ttl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	title_v.add_child(ttl)

	var sub := Label.new()
	sub.text = "Story missions and changing side jobs, alone or with friends"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	title_v.add_child(sub)

	_close_btn = Button.new()
	_close_btn.text = "Close [Esc]"
	FrontierTheme.apply_button(_close_btn, false, 14, 6)
	_close_btn.pressed.connect(func() -> void: closed.emit())
	hdr.add_child(_close_btn)

	# Split main body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_v.add_child(body)

	# ---- LEFT COLUMN: Tabs + Mission Roster ----
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(318, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	left_col.add_child(tabs)

	_tab_story_btn = Button.new()
	_tab_story_btn.name = "TabStoryButton"
	_tab_story_btn.text = "Story"
	_tab_story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_story_btn.pressed.connect(func() -> void: set_tab("story"))
	tabs.add_child(_tab_story_btn)

	_tab_ops_btn = Button.new()
	_tab_ops_btn.name = "TabOpsButton"
	_tab_ops_btn.text = "Frontier Ops"
	_tab_ops_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_ops_btn.pressed.connect(func() -> void: set_tab("ops"))
	tabs.add_child(_tab_ops_btn)

	_tab_active_btn = Button.new()
	_tab_active_btn.name = "TabActiveButton"
	_tab_active_btn.text = "Active"
	_tab_active_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_active_btn.pressed.connect(func() -> void: set_tab("active"))
	tabs.add_child(_tab_active_btn)

	var list_panel := PanelContainer.new()
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 8, 8, Color(0.06, 0.08, 0.12, 0.92)))
	left_col.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_box)

	# ---- RIGHT COLUMN: Weathered Parchment Dossier ----
	var dossier_wrap := PanelContainer.new()
	dossier_wrap.name = "ParchmentDossierPanel"
	dossier_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dossier_wrap.clip_contents = true
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color(0.91, 0.85, 0.72, 1.0)
	d_sb.border_color = FrontierTheme.COL_BRASS
	d_sb.set_border_width_all(2)
	d_sb.set_corner_radius_all(4)
	d_sb.content_margin_left = 0
	d_sb.content_margin_right = 0
	d_sb.content_margin_top = 0
	d_sb.content_margin_bottom = 0
	dossier_wrap.add_theme_stylebox_override("panel", d_sb)
	body.add_child(dossier_wrap)

	if ResourceLoader.exists(PARCHMENT_BG_PATH):
		var bg_tex := TextureRect.new()
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.texture = load(PARCHMENT_BG_PATH) as Texture2D
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dossier_wrap.add_child(bg_tex)

	var d_margin := MarginContainer.new()
	d_margin.add_theme_constant_override("margin_left", 22)
	d_margin.add_theme_constant_override("margin_right", 22)
	d_margin.add_theme_constant_override("margin_top", 16)
	d_margin.add_theme_constant_override("margin_bottom", 14)
	dossier_wrap.add_child(d_margin)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	d_margin.add_child(dv)

	var d_scroll := ScrollContainer.new()
	d_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(d_scroll)

	var d_inner := VBoxContainer.new()
	d_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_inner.add_theme_constant_override("separation", 8)
	d_scroll.add_child(d_inner)

	_empty_lbl = Label.new()
	_empty_lbl.text = "Select a mission contract on the left to inspect its dossier."
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_lbl.add_theme_font_override("font", book_font)
	_empty_lbl.add_theme_font_size_override("font_size", 14)
	_empty_lbl.add_theme_color_override("font_color", INK_MUTED)
	d_inner.add_child(_empty_lbl)

	var img_frame := PanelContainer.new()
	img_frame.custom_minimum_size = Vector2(0, 152)
	img_frame.clip_contents = true
	var f_sb := StyleBoxFlat.new()
	f_sb.bg_color = Color(0.14, 0.11, 0.08, 0.92)
	f_sb.border_color = Color(0.46, 0.30, 0.14, 0.92)
	f_sb.set_border_width_all(2)
	f_sb.content_margin_left = 3
	f_sb.content_margin_right = 3
	f_sb.content_margin_top = 3
	f_sb.content_margin_bottom = 3
	img_frame.add_theme_stylebox_override("panel", f_sb)
	d_inner.add_child(img_frame)

	_dossier_img = TextureRect.new()
	_dossier_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dossier_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dossier_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_frame.add_child(_dossier_img)

	_dossier_title = Label.new()
	_dossier_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_title.add_theme_font_override("font", title_font)
	_dossier_title.add_theme_font_size_override("font_size", 20)
	_dossier_title.add_theme_color_override("font_color", INK_DARK)
	d_inner.add_child(_dossier_title)

	_dossier_meta = Label.new()
	_dossier_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_meta.add_theme_font_override("font", book_font)
	_dossier_meta.add_theme_font_size_override("font_size", 11)
	_dossier_meta.add_theme_color_override("font_color", INK_ACCENT)
	d_inner.add_child(_dossier_meta)

	d_inner.add_child(FrontierTheme.make_ornate_divider(INK_RULE, true))

	_dossier_brief = Label.new()
	_dossier_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_brief.add_theme_font_override("font", book_font)
	_dossier_brief.add_theme_font_size_override("font_size", 13)
	_dossier_brief.add_theme_color_override("font_color", INK_DARK)
	_dossier_brief.add_theme_constant_override("line_spacing", 3)
	d_inner.add_child(_dossier_brief)

	var obj_hdr := Label.new()
	obj_hdr.text = "OBJECTIVES"
	obj_hdr.add_theme_font_override("font", title_font)
	obj_hdr.add_theme_font_size_override("font_size", 12)
	obj_hdr.add_theme_color_override("font_color", INK_ACCENT)
	d_inner.add_child(obj_hdr)

	_dossier_steps_box = VBoxContainer.new()
	_dossier_steps_box.add_theme_constant_override("separation", 4)
	d_inner.add_child(_dossier_steps_box)

	var rew_box := PanelContainer.new()
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color(0.55, 0.40, 0.22, 0.14)
	r_sb.border_color = INK_RULE
	r_sb.set_border_width_all(1)
	r_sb.set_corner_radius_all(3)
	r_sb.content_margin_left = 10
	r_sb.content_margin_right = 10
	r_sb.content_margin_top = 6
	r_sb.content_margin_bottom = 6
	rew_box.add_theme_stylebox_override("panel", r_sb)
	d_inner.add_child(rew_box)

	_dossier_rewards_lbl = Label.new()
	_dossier_rewards_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_rewards_lbl.add_theme_font_override("font", book_font)
	_dossier_rewards_lbl.add_theme_font_size_override("font_size", 12)
	_dossier_rewards_lbl.add_theme_color_override("font_color", INK_DARK)
	rew_box.add_child(_dossier_rewards_lbl)

	_dossier_lock_lbl = Label.new()
	_dossier_lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_lock_lbl.add_theme_font_override("font", book_font)
	_dossier_lock_lbl.add_theme_font_size_override("font_size", 11)
	_dossier_lock_lbl.add_theme_color_override("font_color", Color(0.58, 0.16, 0.12, 1.0))
	d_inner.add_child(_dossier_lock_lbl)

	_team_row = HBoxContainer.new()
	_team_row.add_theme_constant_override("separation", 10)
	dv.add_child(_team_row)
	_team_lbl = Label.new()
	_team_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_team_lbl.add_theme_font_override("font", book_font)
	_team_lbl.add_theme_font_size_override("font_size", 12)
	_team_lbl.add_theme_color_override("font_color", INK_ACCENT)
	_team_row.add_child(_team_lbl)
	_team_btn = Button.new()
	_team_btn.text = "Set as team mission"
	FrontierTheme.apply_button(_team_btn, false, 12, 6)
	_team_btn.pressed.connect(func() -> void:
		if _mission_mgr.team.choose(_selected_item):
			_refresh_list())
	_team_row.add_child(_team_btn)

	# Bottom action bar inside dossier
	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.add_theme_constant_override("separation", 10)
	dv.add_child(act_row)

	_restart_step_btn = Button.new()
	_restart_step_btn.text = "Restart step"
	FrontierTheme.apply_button(_restart_step_btn, false, 12, 6)
	_restart_step_btn.pressed.connect(_on_restart_pressed.bind(false))
	act_row.add_child(_restart_step_btn)
	_restart_btn = Button.new()
	_restart_btn.text = "Restart mission"
	FrontierTheme.apply_button(_restart_btn, false, 12, 6)
	_restart_btn.pressed.connect(_on_restart_pressed.bind(true))
	act_row.add_child(_restart_btn)
	_abandon_btn = Button.new()
	_abandon_btn.name = "AbandonMissionButton"
	_abandon_btn.text = "Cancel mission"
	_abandon_btn.custom_minimum_size = Vector2(126, 34)
	_abandon_btn.visible = false
	FrontierTheme.apply_button(_abandon_btn, false, 12, 6)
	_abandon_btn.pressed.connect(_on_abandon_pressed)
	act_row.add_child(_abandon_btn)

	_action_btn = Button.new()
	_action_btn.name = "AcceptMissionButton"
	_action_btn.text = "Accept Mission"
	_action_btn.custom_minimum_size = Vector2(174, 34)
	FrontierTheme.apply_button(_action_btn, true, 14, 6)
	_action_btn.pressed.connect(_on_action_pressed)
	act_row.add_child(_action_btn)


func _get_hero_stats() -> HeroStats:
	if _hero_ref != null and is_instance_valid(_hero_ref):
		var st: Variant = _hero_ref.get("stats")
		if st is HeroStats:
			return st as HeroStats
	return null


func open_table(hero: Node, mgr: MissionManager, squad_size: int = 1) -> void:
	_hero_ref = hero
	_mission_mgr = mgr if mgr != null else MissionManager.new()
	_squad_size = maxi(1, squad_size)
	_selected_item = {}
	if _mission_mgr.team != null and not _mission_mgr.team.changed.is_connected(_render_team):
		_mission_mgr.team.changed.connect(_render_team)
	var initial_tab: String = "story"
	var st: HeroStats = _get_hero_stats()
	if st != null:
		var found_ready: bool = false
		var found_active_track_b: bool = false
		var found_active_track_a: bool = false
		for am_var in st.active_missions:
			var am: Dictionary = am_var
			var tr: String = str(am.get("track", "A"))
			if bool(am.get("ready_to_claim", false)):
				initial_tab = "active" if tr != "A" else "story"
				found_ready = true
				break
			elif tr != "A":
				found_active_track_b = true
			else:
				found_active_track_a = true
		if not found_ready:
			if found_active_track_a:
				initial_tab = "story"
			elif found_active_track_b:
				initial_tab = "active"
	set_tab(initial_tab)


func set_tab(mode: String) -> void:
	_tab_mode = mode
	FrontierTheme.apply_button(_tab_story_btn, mode == "story", 10, 6)
	FrontierTheme.apply_button(_tab_ops_btn, mode == "ops", 10, 6)
	FrontierTheme.apply_button(_tab_active_btn, mode == "active", 10, 6)
	_refresh_list()


func _on_row_pressed(idx: int) -> void:
	select_index(idx)
	if str(_selected_item.get("status", "")) in ["active", "ready"] and MissionManager.track(_get_hero_stats(), str(_selected_item["mission_id"])):
		_hero_ref.call("commit_hero_progress")
		_refresh_list()


func _refresh_list() -> void:
	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	var st: HeroStats = _get_hero_stats()
	if _mission_mgr == null:
		_mission_mgr = MissionManager.new()
	_displayed_items.clear()
	match _tab_mode:
		"story":
			_displayed_items = MissionManager.get_track_a_roster(st)
		"ops":
			_displayed_items = _mission_mgr.get_dynamic_ops(st, _squad_size)
		"active":
			if st != null:
				for am in st.active_missions:
					var d: Dictionary = am.duplicate(true)
					d["status"] = "ready" if bool(am.get("ready_to_claim", false)) else "active"
					d["lock_reason"] = ""
					_displayed_items.append(d)

	if _displayed_items.is_empty():
		var empty_b := Label.new()
		empty_b.text = "No missions in this tab right now."
		empty_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_b.add_theme_font_size_override("font_size", 12)
		empty_b.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
		_list_box.add_child(empty_b)
		_selected_item = {}
		_render_dossier()
		return

	var prev_id: String = str(_selected_item.get("mission_id", ""))
	var found_idx: int = -1
	if prev_id != "":
		for i in _displayed_items.size():
			if str(_displayed_items[i].get("mission_id", "")) == prev_id:
				found_idx = i
				break
	if found_idx == -1:
		var first_ready: int = -1
		var first_active: int = -1
		var last_completed: int = -1
		var first_avail_after_done: int = -1
		var first_avail: int = -1
		for i in _displayed_items.size():
			var st_i: String = str(_displayed_items[i].get("status", "available"))
			if st_i == "ready" and first_ready == -1:
				first_ready = i
			elif st_i == "active" and (first_active == -1 or str(_displayed_items[i]["mission_id"]) == MissionManager.tracked_id(st)):
				first_active = i
			elif st_i == "completed":
				last_completed = i
			elif st_i == "available":
				if first_avail == -1:
					first_avail = i
		if last_completed >= 0:
			for i in range(last_completed + 1, _displayed_items.size()):
				if str(_displayed_items[i].get("status", "")) == "available":
					first_avail_after_done = i
					break
		if first_ready >= 0:
			found_idx = first_ready
		elif first_active >= 0:
			found_idx = first_active
		elif first_avail_after_done >= 0:
			found_idx = first_avail_after_done
		elif first_avail >= 0:
			found_idx = first_avail
		else:
			found_idx = 0
	for i in _displayed_items.size():
		var item: Dictionary = _displayed_items[i]
		var status: String = str(item.get("status", "available"))
		var badge: String = ""
		match status:
			"ready": badge = "COLLECT"
			"active": badge = "ACTIVE"
			"completed": badge = "DONE"
			"locked": badge = "LOCKED"
			_: badge = "OPEN"
		if status == "active" and str(item["mission_id"]) == MissionManager.tracked_id(st):
			badge = "◆ TRACKED"
		if status == "active" and _mission_mgr.team != null and str(item["mission_id"]) == _mission_mgr.team.id():
			badge = "◆ TEAM" if badge.begins_with("◆") else "TEAM"
		var tier_txt: String = "T%d" % int(item.get("tier", 0)) if str(item.get("track", "A")) == "A" else "OP"
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.custom_minimum_size = Vector2(0, 44)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "[%s · %s] %s" % [tier_txt, badge, str(item.get("title", "Mission"))]
		if item.has("bounty"):
			btn.text = "[%s] %s" % [badge, item["title"]]
		var idx_cap: int = i
		btn.pressed.connect(func() -> void: _on_row_pressed(idx_cap))
		if status == "active":
			btn.tooltip_text = "Click to track this mission"
		FrontierTheme.apply_button(btn, i == found_idx, 10, 6)
		var is_sel_btn: bool = (i == found_idx)
		if status != "locked":
			var bg_col := Color(0.28, 0.22, 0.07, 0.94)
			var brd_col := Color(0.90, 0.72, 0.22)
			var fnt_col := Color(0.98, 0.84, 0.30)
			if status == "ready":
				bg_col = Color(0.08, 0.26, 0.14, 0.94)
				brd_col = Color(0.24, 0.82, 0.46)
				fnt_col = Color(0.46, 0.98, 0.64)
			elif status == "active":
				bg_col = Color(0.08, 0.16, 0.32, 0.94)
				brd_col = Color(0.24, 0.54, 0.96)
				fnt_col = Color(0.56, 0.78, 1.0)
			elif status == "available":  # gold is for finished missions, the selected one gets a bright frame
				bg_col = Color(0.10, 0.13, 0.19, 0.94)
				brd_col = FrontierTheme.COL_INK if is_sel_btn else Color(0.34, 0.40, 0.50)
				fnt_col = FrontierTheme.COL_INK
			btn.add_theme_color_override("font_color", fnt_col)
			btn.add_theme_color_override("font_hover_color", fnt_col.lightened(0.15))
			btn.add_theme_color_override("font_pressed_color", fnt_col.lightened(0.20))
			btn.add_theme_color_override("font_focus_color", fnt_col)
			var sb_n := StyleBoxFlat.new()
			sb_n.bg_color = bg_col
			sb_n.border_color = brd_col
			sb_n.set_border_width_all(2 if is_sel_btn else 1)
			sb_n.set_corner_radius_all(4)
			sb_n.content_margin_left = 10
			sb_n.content_margin_right = 10
			sb_n.content_margin_top = 6
			sb_n.content_margin_bottom = 6
			var sb_h := sb_n.duplicate() as StyleBoxFlat
			sb_h.bg_color = bg_col.lightened(0.10)
			sb_h.set_border_width_all(2)
			var sb_p := sb_n.duplicate() as StyleBoxFlat
			sb_p.bg_color = bg_col.lightened(0.18)
			sb_p.set_border_width_all(2)
			btn.add_theme_stylebox_override("normal", sb_n)
			btn.add_theme_stylebox_override("hover", sb_h)
			btn.add_theme_stylebox_override("pressed", sb_p)
		_list_box.add_child(btn)

	select_index(found_idx)


func select_index(idx: int) -> void:
	_sure = false
	if idx < 0 or idx >= _displayed_items.size():
		_selected_item = {}
	else:
		_selected_item = _displayed_items[idx]
	_render_dossier()


func _render_dossier() -> void:
	var has_sel: bool = not _selected_item.is_empty()
	_empty_lbl.visible = not has_sel
	_dossier_img.get_parent().visible = has_sel
	_dossier_title.visible = has_sel
	_render_team()
	_dossier_meta.visible = has_sel
	_dossier_brief.visible = has_sel
	_dossier_steps_box.visible = has_sel
	_dossier_rewards_lbl.get_parent().visible = has_sel
	_dossier_lock_lbl.visible = false
	_action_btn.disabled = not has_sel
	_abandon_btn.visible = false
	_restart_step_btn.visible = false
	_restart_btn.visible = false
	if not has_sel:
		_action_btn.text = "Accept Mission"
		return

	var img_p: String = str(_selected_item.get("card_image", ""))
	if img_p != "" and ResourceLoader.exists(img_p):
		_dossier_img.texture = load(img_p) as Texture2D
	else:
		_dossier_img.texture = null

	_dossier_title.text = str(_selected_item.get("title", "Mission"))
	var tr_lbl: String = "Story Campaign · Tier %d" % int(_selected_item.get("tier", 0)) if str(_selected_item.get("track", "A")) == "A" else ("Bounty Guild" if _selected_item.has("bounty") else "Frontier Operation")
	var sq_txt: String = ""
	if str(_selected_item.get("track", "A")) == "B":
		sq_txt = "  ·  Squad Scale x%.2f" % float(_selected_item.get("squad_mult", 1.0))
	_dossier_meta.text = "%s  ·  %s  ·  Sector: %s%s" % [
		tr_lbl,
		str(_selected_item.get("difficulty", "Standard")),
		str(_selected_item.get("planet", "kessara")).capitalize(),
		sq_txt,
	]
	_dossier_brief.text = str(_selected_item.get("briefing", ""))

	for ch in _dossier_steps_box.get_children():
		ch.queue_free()
	var book_font: SystemFont = FrontierTheme.make_book_font()
	var sel_status_chk: String = str(_selected_item.get("status", "available"))
	for s_var in (_selected_item.get("steps", []) as Array):
		var s: Dictionary = s_var
		var tgt: int = maxi(1, int(s.get("target", 1)))
		var prog: int = tgt if sel_status_chk == "completed" else int(s.get("progress", 0))
		var done: bool = sel_status_chk == "completed" or prog >= tgt
		var sl := Label.new()
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_override("font", book_font)
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", INK_DONE if done else INK_DARK)
		var mark: String = "[x]" if done else "[ ]"
		sl.text = "%s %s (%d/%d)" % [mark, str(s.get("label", "Objective")), mini(prog, tgt), tgt]
		_dossier_steps_box.add_child(sl)

	var st_rew: HeroStats = _get_hero_stats()
	var eff_rew: Dictionary = _selected_item.get("rewards", {})
	if st_rew != null and not st_rew.has_force_access() and _selected_item.has("non_force_rewards"):
		eff_rew = _selected_item.get("non_force_rewards", {})
	_dossier_rewards_lbl.text = "REWARDS:  " + format_rewards(eff_rew)

	var status: String = str(_selected_item.get("status", "available"))
	match status:
		"available":
			_action_btn.text = "Accept Mission"
			_action_btn.disabled = false
		"ready":
			_action_btn.text = "Collect Reward"
			_action_btn.disabled = false
		"active":
			_action_btn.text = "Tracked" if str(_selected_item["mission_id"]) == MissionManager.tracked_id(_get_hero_stats()) else "In Progress"
			_action_btn.disabled = true
			_abandon_btn.visible = true
			_abandon_btn.disabled = not MissionManager.can_cancel(_selected_item)
			_abandon_btn.tooltip_text = "Something is already done in this mission. Restart it first, then you can cancel it." if _abandon_btn.disabled else ""
			_restart_step_btn.visible = true
			_restart_btn.visible = true
			_restart_btn.text = "Really restart?" if _sure else "Restart mission"
		"completed":
			_action_btn.text = "Completed"
			_action_btn.disabled = true
		_:
			_action_btn.text = "Locked"
			_action_btn.disabled = true
			_dossier_lock_lbl.text = "Locked: %s" % str(_selected_item.get("lock_reason", "Complete prerequisite missions."))
			_dossier_lock_lbl.visible = true


func _render_team() -> void:
	var team: TeamMission = _mission_mgr.team
	_team_row.visible = team != null and HolonetNet.current_room_peers.size() > 0 and not _selected_item.is_empty()
	if not _team_row.visible:
		return
	var mine: bool = str(_selected_item["mission_id"]) == team.id()
	var why: String = team.why_not(_selected_item)
	_team_btn.visible = why == ""
	_team_lbl.text = why
	if mine:
		_team_lbl.text = "Team mission. Still to do for: %s" % ", ".join(team.waiting_for())
	elif why == "":
		_team_lbl.text = "Everyone can do this one." if team.id() == "" else "Now: %s. Everyone keeps their progress in it when you change." % team.mission["title"]


static func format_rewards(rew: Dictionary) -> String:
	var parts := PackedStringArray()
	var cr: int = int(rew.get("credits", 0))
	var xp: int = int(rew.get("xp", 0))
	if cr > 0:
		parts.append("%d cr" % cr)
	if xp > 0:
		parts.append("%d XP" % xp)
	var res: Variant = rew.get("resources", {})
	if res is Dictionary:
		for k in (res as Dictionary).keys():
			parts.append("%d %s" % [int(res[k]), str(k).capitalize()])
	for sch in (rew.get("schematics", []) as Array):
		parts.append("Schematic: %s" % str(sch).capitalize())
	for veh in (rew.get("vehicles", []) as Array):
		parts.append("Speeder: %s" % str(VehicleCatalog.get_spec(str(veh))["name"]))
	for sh in (rew.get("ships", []) as Array):
		parts.append("Starship: %s" % str(ShipCatalog.get_spec(str(sh))["name"]))
	return "  ·  ".join(parts) if not parts.is_empty() else "Field XP & standing"


func _on_action_pressed() -> void:
	var st: HeroStats = _get_hero_stats()
	if st == null or _selected_item.is_empty() or _mission_mgr == null:
		return
	var mid: String = str(_selected_item.get("mission_id", ""))
	if str(_selected_item.get("status", "")) == "ready":
		if bool(_mission_mgr.claim_mission_reward(st, mid, _hero_ref).get("ok", false)):
			_refresh_list()
		return
	var arg: Variant = mid if str(_selected_item.get("track", "A")) == "A" else _selected_item
	var res: Dictionary = _mission_mgr.accept_mission(st, arg, _squad_size, true)
	if bool(res.get("ok", false)):
		if _hero_ref != null and _hero_ref.has_method("commit_hero_progress"):
			_hero_ref.call("commit_hero_progress")
		mission_accepted.emit(res["mission"])
		_refresh_list()
	else:
		GameEvents.toast_message.emit(str(res.get("error", "Cannot accept mission.")))


func _on_abandon_pressed() -> void:
	var mid: String = str(_selected_item.get("mission_id", ""))
	if (get_tree().get_first_node_in_group("mission_director") as MissionDirector).cancel(mid):
		mission_abandoned.emit(mid)
		_refresh_list()


func _on_restart_pressed(whole: bool) -> void:
	if whole and not _sure:
		_sure = true
		_restart_btn.text = "Really restart?"
		return
	(get_tree().get_first_node_in_group("mission_director") as MissionDirector).restart(str(_selected_item.get("mission_id", "")), whole)
	_refresh_list()
