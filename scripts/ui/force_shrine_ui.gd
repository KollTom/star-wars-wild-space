class_name ForceShrineUI
extends PanelContainer

# /unslop Force Meditation Shrine UI showing the continuous Force Mastery Bar (0..1000),
# Hero Level mastery cap, live TK/Jump/Deflect stats, milestone unlocks, and Meditate / Train buttons.

signal closed()

const COL_BG := FrontierTheme.COL_BG_DEEP
const COL_CYAN := Color(0.32, 0.78, 0.96, 1.0)
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED

var _hero_ref: HeroController
var _shrine_ref: ForceShrine
var _rank_lbl: Label
var _xp_bar: ProgressBar
var _xp_lbl: Label
var _stats_lbl: Label
var _ladder_box: VBoxContainer
var _meditate_btn: Button
var _attune_btn: Button
var _msg_lbl: Label
var _trial_box: VBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(540, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _make_style(bg: Color, border: Color, rad: int = 10, pad: int = 18) -> StyleBoxTexture:
	var _unused_r: int = rad
	var _unused_b: Color = border
	return FrontierTheme.panel_style(true, pad, int(pad * 0.85), bg)


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, true, 22, 18)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "Ancient Force Shrine"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", COL_CYAN)
	head.add_child(title)
	var close_b := Button.new()
	close_b.text = "Close [Esc]"
	FrontierTheme.apply_button(close_b, false, 12, 6)
	close_b.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	head.add_child(close_b)
	v.add_child(FrontierTheme.make_ornate_divider())

	_rank_lbl = Label.new()
	_rank_lbl.add_theme_font_size_override("font_size", 14)
	_rank_lbl.add_theme_color_override("font_color", COL_ACCENT)
	v.add_child(_rank_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 12)
	_xp_bar.max_value = ForceTraining.MAX_MASTERY
	_xp_bar.show_percentage = false
	FrontierTheme.apply_bar(_xp_bar, COL_CYAN)
	v.add_child(_xp_bar)

	_xp_lbl = Label.new()
	_xp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_xp_lbl.add_theme_font_size_override("font_size", 11)
	_xp_lbl.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_xp_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", COL_INK)
	v.add_child(_stats_lbl)

	_ladder_box = VBoxContainer.new()
	_ladder_box.add_theme_constant_override("separation", 5)
	v.add_child(_ladder_box)

	var tr_h := Label.new()
	tr_h.text = "Next Force Trial"
	tr_h.add_theme_font_size_override("font_size", 12)
	tr_h.add_theme_color_override("font_color", COL_CYAN)
	v.add_child(tr_h)

	_trial_box = VBoxContainer.new()
	_trial_box.add_theme_constant_override("separation", 3)
	v.add_child(_trial_box)

	_msg_lbl = Label.new()
	_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_lbl.add_theme_font_size_override("font_size", 11)
	_msg_lbl.add_theme_color_override("font_color", COL_ACCENT)
	v.add_child(_msg_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	_meditate_btn = Button.new()
	_meditate_btn.text = "Meditate & Complete Trial"
	_meditate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meditate_btn.pressed.connect(_on_meditate)
	btns.add_child(_meditate_btn)
	_attune_btn = Button.new()
	_attune_btn.visible = false
	btns.add_child(_attune_btn)


func open_shrine(hero: HeroController, shrine: ForceShrine) -> void:
	_hero_ref = hero
	_shrine_ref = shrine
	_msg_lbl.text = ""
	if _hero_ref != null and _hero_ref.stats != null and _shrine_ref != null:
		_hero_ref.stats.record_force_trial("shrines_visited", _shrine_ref.planet_id)
		_hero_ref.commit_hero_progress()
	visible = true
	refresh()


func refresh() -> void:
	if _hero_ref == null or _hero_ref.stats == null:
		return
	var st: HeroStats = _hero_ref.stats
	var prof: Dictionary = ForceTraining.get_mastery_profile(st)
	var m: float = float(prof["mastery"])
	var cap: float = float(prof["cap"])
	_rank_lbl.text = "Force Mastery %.0f / %.0f  ·  %s" % [m, ForceTraining.MAX_MASTERY, str(prof["title"])]
	_xp_bar.max_value = ForceTraining.MAX_MASTERY
	_xp_bar.value = m
	_xp_lbl.text = "Level %d Cap: %.0f / 1000  ·  Force XP Bank: %d  (gain mastery via Deflects, Push, Air Jumps & Shrines)" % [st.level, cap, st.force_xp]
	var jump_txt: String = "Triple Jump" if bool(prof["triple_jump"]) else ("Double Jump" if bool(prof["double_jump"]) else "Single Jump")
	_stats_lbl.text = "TK Lift: %s  ·  Air Jump: %s (%.1f m/s)  ·  Push Range: %.1fm" % [
		_fmt_mass(float(prof["tk_capacity_kg"])),
		jump_txt,
		float(prof["air_jump_vel"]),
		float(prof["push_range"]),
	]

	for ch in _ladder_box.get_children():
		ch.queue_free()
	for minfo in ForceTraining.MILESTONES:
		var mm: float = float(minfo["mastery"])
		var rlv: int = int(minfo["req_level"])
		var unlocked: bool = m >= mm and st.level >= rlv
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "%s %.0f [Lvl %d] %s: %s" % ["[OK]" if unlocked else "[--]", mm, rlv, str(minfo["title"]), str(minfo["perks"])]
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", COL_INK if unlocked else COL_MUTED)
		_ladder_box.add_child(l)

	var shrine_pid: String = _shrine_ref.planet_id if _shrine_ref != null else "kessara"
	var ev: Dictionary = ForceTraining.evaluate_next_trial(st, shrine_pid)
	if _trial_box != null:
		for ch in _trial_box.get_children():
			ch.queue_free()
		for req in (ev.get("requirements", []) as Array):
			var r_ok: bool = bool(req.get("done", false))
			var rl := Label.new()
			rl.text = "%s %s" % ["[OK]" if r_ok else "[--]", str(req.get("label", ""))]
			rl.add_theme_font_size_override("font_size", 11)
			rl.add_theme_color_override("font_color", Color(0.44, 0.88, 0.56) if r_ok else COL_MUTED)
			_trial_box.add_child(rl)

	if st.force_rank >= ForceTraining.MAX_RANK:
		_meditate_btn.disabled = true
		_meditate_btn.text = "Grand Master Achieved"
	elif not st.has_force_access() and int(st.resources.get("kyber", 0)) <= 0:
		_meditate_btn.disabled = false
		_meditate_btn.text = "Attune & Inspect Shrine"
		_msg_lbl.text = "Non-Force hero: inspect the shrine to complete your mission step."
	else:
		_meditate_btn.disabled = not bool(ev["ok"])
		_meditate_btn.text = ("Meditate & Promote to %s" % str(ev["title"])) if bool(ev["ok"]) else "Complete Trial Requirements"
		if not bool(ev["ok"]):
			_msg_lbl.text = str(ev["reason"])


func _fmt_mass(kg: float) -> String:
	if kg >= 1000.0:
		return "%.1f t" % (kg / 1000.0)
	return "%d kg" % int(round(kg))


signal shrine_meditated(planet_id: String, promoted: bool)

func _on_meditate() -> void:
	if _hero_ref == null or _hero_ref.stats == null:
		return
	var shrine_pid: String = _shrine_ref.planet_id if _shrine_ref != null else "kessara"
	if not _hero_ref.stats.has_force_access() and int(_hero_ref.stats.resources.get("kyber", 0)) <= 0:
		_msg_lbl.text = "You attune your scanner to the ancient shrine's resonance."
		GameEvents.toast_message.emit("Shrine inspected — objective updated!")
		shrine_meditated.emit(shrine_pid, false)
		refresh()
		return
	var res: Dictionary = ForceTraining.meditate_promote(_hero_ref.stats, shrine_pid)
	var promoted: bool = bool(res["ok"])
	if promoted:
		_hero_ref.commit_hero_progress()
		GameEvents.force_rank_changed.emit(int(res["new_rank"]), str(res["title"]))
		AudioDirector.play_sfx("force_double_jump", -1.0, 0.02, 0.95)
		GameEvents.toast_message.emit("Force Rank Promoted: %s!" % str(res["title"]))
		_msg_lbl.text = str(res["perks"])
	else:
		_msg_lbl.text = str(res["reason"])
	shrine_meditated.emit(shrine_pid, promoted)
	refresh()


func _on_attune() -> void:
	if _hero_ref == null:
		return
	var res: Dictionary = ForceTraining.train_next_rank(_hero_ref.stats)
	if bool(res["ok"]):
		_hero_ref.commit_hero_progress()
		GameEvents.force_rank_changed.emit(int(res["new_rank"]), str(res["title"]))
		var unlocked: Array = res.get("newly_unlocked", [])
		if not unlocked.is_empty():
			GameEvents.toast_message.emit("Force Unlocked: %s!" % ", ".join(unlocked))
		else:
			GameEvents.toast_message.emit("Force Mastery raised to %.0f / 1000" % float(_hero_ref.stats.force_mastery))
		_msg_lbl.text = str(res["perks"])
		AudioDirector.play_sfx("force_double_jump", -1.0, 0.02, 0.95)
	else:
		_msg_lbl.text = str(res["reason"])
	refresh()
