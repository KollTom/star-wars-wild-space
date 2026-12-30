class_name LevelUpBannerUI
extends Control

# Full-screen translucent Level-Up celebration overlay using FrontierTheme.
# Never blocks mouse input or freezes gameplay controls; auto-dismisses after 3.5s
# or on click / Space without consuming the event.

const AUTO_DISMISS_SEC: float = 3.5

var _scrim: ColorRect
var _card: PanelContainer
var _title_lbl: Label
var _level_lbl: Label
var _xp_bar: ProgressBar
var _bullets_box: VBoxContainer
var _footer_lbl: Label
var _tw: Tween
var _active: bool = false


func _ready() -> void:
	name = "LevelUpBannerUI"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	visible = false
	_build_ui()


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.04, 0.06, 0.62)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(540, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FrontierTheme.apply_panel(_card, true, 30, 26)
	center.add_child(_card)

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 12)
	_card.add_child(v)

	_title_lbl = Label.new()
	_title_lbl.text = "LEVEL UP"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_override("font", FrontierTheme.make_title_font())
	_title_lbl.add_theme_font_size_override("font_size", 28)
	_title_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	v.add_child(_title_lbl)

	v.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	_level_lbl = Label.new()
	_level_lbl.text = "LEVEL 1  →  LEVEL 2"
	_level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_lbl.add_theme_font_override("font", FrontierTheme.make_title_font())
	_level_lbl.add_theme_font_size_override("font_size", 32)
	_level_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	_level_lbl.pivot_offset = Vector2(240, 20)
	v.add_child(_level_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.max_value = 100.0
	_xp_bar.value = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(440, 14)
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FrontierTheme.apply_bar(_xp_bar, FrontierTheme.COL_BRASS_BRIGHT)
	v.add_child(_xp_bar)

	var unlock_hdr := Label.new()
	unlock_hdr.text = "NEWLY UNLOCKED"
	unlock_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unlock_hdr.add_theme_font_size_override("font_size", 11)
	unlock_hdr.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	v.add_child(unlock_hdr)

	_bullets_box = VBoxContainer.new()
	_bullets_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bullets_box.add_theme_constant_override("separation", 6)
	v.add_child(_bullets_box)

	_footer_lbl = Label.new()
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.add_theme_font_size_override("font_size", 11)
	_footer_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	_footer_lbl.text = "Press Space or click to dismiss"
	v.add_child(_footer_lbl)


static func build_unlock_bullets(new_level: int, unspent_points: int, has_force: bool, eng_level: int, new_manual_pages: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	var sheet_key: String = InputPromptHelper.bracket(&"character_sheet", "Tab")
	var pts_lbl: String = "+%d Attribute Points available (%s Character Sheet)" % [maxi(2, unspent_points), sheet_key]
	if unspent_points > 0:
		pts_lbl = "+2 Attribute Points (%d unspent · %s Character Sheet)" % [unspent_points, sheet_key]
	out.append(pts_lbl)
	if eng_level in [3, 5, 8, 12]:
		out.append("New Workbench Tier %d modifiers unlocked in the Outfitter Studio" % eng_level)
	else:
		out.append("Engineering Tier %d — keep leveling to unlock higher Studio mods" % maxi(1, eng_level))
	if has_force:
		out.append("Force Mastery capacity raised for Level %d" % new_level)
	if not new_manual_pages.is_empty():
		for mp in new_manual_pages:
			out.append("Field Manual unlocked: %s" % str(mp))
	elif new_level in [2, 4, 6, 8]:
		out.append("Check your Frontier Field Manual for newly recorded guidance")
	return out


func show_level_up(old_level: int, new_level: int, unspent_points: int, has_force: bool, eng_level: int, new_manual_pages: PackedStringArray = PackedStringArray()) -> void:
	if _card == null:
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()

	_level_lbl.text = "LEVEL %d  →  LEVEL %d" % [old_level, new_level]
	_footer_lbl.text = "Press %s or click to dismiss" % InputPromptHelper.key_label(&"jump", "Space")
	for ch in _bullets_box.get_children():
		ch.queue_free()
	for line in build_unlock_bullets(new_level, unspent_points, has_force, eng_level, new_manual_pages):
		var lbl := Label.new()
		lbl.text = "◆  " + line
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
		_bullets_box.add_child(lbl)

	visible = true
	_active = true
	modulate.a = 0.0
	_xp_bar.value = 0.0
	_level_lbl.pivot_offset = Vector2(maxf(120.0, _level_lbl.size.x * 0.5), 20.0)
	_level_lbl.scale = Vector2(0.72, 0.72)

	if is_inside_tree():
		_tw = create_tween()
		_tw.set_parallel(true)
		_tw.tween_property(self, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tw.tween_property(_xp_bar, "value", 100.0, 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_property(_level_lbl, "scale", Vector2(1.12, 1.12), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw.chain().tween_property(_level_lbl, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tw.chain().tween_interval(AUTO_DISMISS_SEC - 1.1)
		_tw.chain().tween_property(self, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tw.chain().tween_callback(func() -> void:
			_active = false
			visible = false)


func dismiss() -> void:
	if not _active:
		return
	_active = false
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if is_inside_tree():
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 0.0, 0.20)
		_tw.tween_callback(func() -> void: visible = false)
	else:
		visible = false


func _input(event: InputEvent) -> void:
	if not _active or not visible:
		return
	# Do NOT consume the event so player controls (jump, attack, etc.) never freeze!
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		dismiss()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE:
			dismiss()
