class_name ForceShrineUI
extends PanelContainer

# /unslop Force Meditation Shrine UI showing the continuous Force Mastery Bar (0..1000),
# Hero Level mastery cap, live TK/Jump/Deflect stats, milestone unlocks, and Meditate / Train buttons.

signal closed()

const COL_BG := Color(0.06, 0.068, 0.082, 0.98)
const COL_CYAN := Color(0.28, 0.84, 1.0, 1.0)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)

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


func _ready() -> void:
	custom_minimum_size = Vector2(540, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _make_style(bg: Color, border: Color, rad: int = 10, pad: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.85
	sb.content_margin_bottom = pad * 0.85
	return sb


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _make_style(COL_BG, COL_CYAN))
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
	close_b.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	head.add_child(close_b)

	_rank_lbl = Label.new()
	_rank_lbl.add_theme_font_size_override("font_size", 14)
	_rank_lbl.add_theme_color_override("font_color", COL_ACCENT)
	v.add_child(_rank_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 12)
	_xp_bar.max_value = ForceTraining.MAX_MASTERY
	_xp_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	bar_bg.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COL_CYAN
	bar_fill.set_corner_radius_all(6)
	_xp_bar.add_theme_stylebox_override("background", bar_bg)
	_xp_bar.add_theme_stylebox_override("fill", bar_fill)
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

	_msg_lbl = Label.new()
	_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_lbl.add_theme_font_size_override("font_size", 11)
	_msg_lbl.add_theme_color_override("font_color", COL_ACCENT)
	v.add_child(_msg_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	_meditate_btn = Button.new()
	_meditate_btn.text = "Meditate Trial (+75 Force XP)"
	_meditate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meditate_btn.pressed.connect(_on_meditate)
	btns.add_child(_meditate_btn)
	_attune_btn = Button.new()
	_attune_btn.text = "Train Mastery (Spend Force XP)"
	_attune_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attune_btn.pressed.connect(_on_attune)
	btns.add_child(_attune_btn)


func open_shrine(hero: HeroController, shrine: ForceShrine) -> void:
	_hero_ref = hero
	_shrine_ref = shrine
	_msg_lbl.text = ""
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

	var can_med: bool = (_shrine_ref != null and _shrine_ref.can_meditate())
	_meditate_btn.disabled = not can_med
	_meditate_btn.text = "Meditate Trial (+75 Force XP)" if can_med else "Shrine recharging (%.0fs)" % (_shrine_ref.get_cooldown_left() if _shrine_ref != null else 0.0)
	var chk: Dictionary = ForceTraining.can_train_next(st)
	_attune_btn.disabled = not bool(chk["ok"])
	if not bool(chk["ok"]) and m < ForceTraining.MAX_MASTERY:
		_msg_lbl.text = str(chk["reason"])


func _fmt_mass(kg: float) -> String:
	if kg >= 1000.0:
		return "%.1f t" % (kg / 1000.0)
	return "%d kg" % int(round(kg))


func _on_meditate() -> void:
	if _hero_ref == null or _shrine_ref == null or not _shrine_ref.trigger_meditate():
		return
	_hero_ref.grant_force_xp(75)
	AudioDirector.play_sfx("force_push", -4.0, 0.04, 0.72)
	_msg_lbl.text = "The Force resonates within you (+75 Force XP)."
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
