class_name DialogueBoxUI
extends Control

# Hand-drawn Hytale-inspired Star Wars frontier RPG Dialogue Box
# Faithful to dialogue_box_concept_1798570522873.jpg:
#   - Bottom-center chamfered slate-navy & hammered-brass double-border frame
#   - Overlapping circular riveted brass speaker portrait medallion on the left
#   - Raised engraved nameplate ribbon overlapping the top-left border
#   - Warm cream serif dialogue body with smooth typewriter reveal
#   - Golden diamond "[E] Continue" button in the bottom-right corner

signal dialogue_finished()

var _lines: PackedStringArray = PackedStringArray()
var _line_idx: int = 0
var _visible_chars: float = 0.0
var _reveal_done: bool = false
var _speaker_lbl: Label
var _body_lbl: Label
var _continue_btn: Button
var _portrait_medallion: _PortraitMedallion
var _diamond_pip: _ContinueDiamond
var _pulse_t: float = 0.0
var _answers: PackedStringArray = PackedStringArray()
var _picked: Callable = Callable()
var _answer_box: VBoxContainer


class _PortraitMedallion extends Control:
	var initial_char: String = "B"
	var accent_col: Color = Color(0.56, 0.36, 0.20, 1.0)

	func _init() -> void:
		custom_minimum_size = Vector2(108, 108)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_speaker(speaker: String, role: String) -> void:
		initial_char = speaker.strip_edges().left(1).to_upper() if speaker.strip_edges() != "" else "?"
		var low: String = (speaker + " " + role).to_lower()
		if low.contains("droid") or low.contains("r4") or low.contains("gnk"):
			accent_col = Color(0.24, 0.44, 0.58, 1.0)
		elif low.contains("barkeep") or low.contains("cantina"):
			accent_col = Color(0.48, 0.30, 0.16, 1.0)
		elif low.contains("relic") or low.contains("curio") or low.contains("shrine"):
			accent_col = Color(0.22, 0.42, 0.46, 1.0)
		elif low.contains("ranger") or low.contains("scout"):
			accent_col = Color(0.24, 0.38, 0.26, 1.0)
		else:
			accent_col = Color(0.34, 0.28, 0.24, 1.0)
		queue_redraw()

	func _draw() -> void:
		var ctr: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.47
		# Deep inked drop shadow
		draw_circle(ctr + Vector2(0.0, 3.0), r + 3.0, Color(0.0, 0.0, 0.0, 0.55))
		# Outer dark ink stroke + thick hammered brass bezel
		draw_circle(ctr, r + 2.0, Color(0.06, 0.05, 0.04, 1.0))
		draw_circle(ctr, r, FrontierTheme.COL_BRASS_DEEP)
		draw_arc(ctr, r - 3.0, 0.0, TAU, 48, FrontierTheme.COL_BRASS_BRIGHT, 3.0)
		# Inner riveted ring with 8 tiny brass studs
		for i in 8:
			var a: float = TAU * float(i) / 8.0
			var sp: Vector2 = ctr + Vector2(cos(a), sin(a)) * (r - 5.5)
			draw_circle(sp, 2.3, FrontierTheme.COL_BRASS_BRIGHT.lightened(0.15))
			draw_arc(sp, 2.3, 0.0, TAU, 10, Color(0.12, 0.08, 0.04, 0.9), 0.9)
		# Painted inner backdrop disc
		draw_circle(ctr, r - 10.0, accent_col.darkened(0.32))
		draw_arc(ctr, r - 10.0, 0.0, TAU, 40, Color(0.08, 0.06, 0.04, 0.92), 2.0)
		draw_circle(ctr + Vector2(0.0, 6.0), r - 18.0, accent_col)
		# Bold serif speaker initial crest
		var tf: Font = FrontierTheme.make_title_font()
		var tsz: Vector2 = tf.get_string_size(initial_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 42)
		draw_string(tf, ctr + Vector2(-tsz.x * 0.5, tsz.y * 0.30), initial_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, FrontierTheme.COL_INK)


class _ContinueDiamond extends Control:
	var pulse: float = 0.0:
		set(v):
			pulse = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ctr: Vector2 = size * 0.5
		var s: float = 7.5 + sin(pulse * 4.2) * 1.1
		var outer := PackedVector2Array([
			ctr + Vector2(0.0, -s - 2.0), ctr + Vector2(s + 2.0, 0.0),
			ctr + Vector2(0.0, s + 2.0), ctr + Vector2(-s - 2.0, 0.0),
		])
		draw_colored_polygon(outer, FrontierTheme.COL_BRASS_DEEP)
		var inner := PackedVector2Array([
			ctr + Vector2(0.0, -s), ctr + Vector2(s, 0.0),
			ctr + Vector2(0.0, s), ctr + Vector2(-s, 0.0),
		])
		draw_colored_polygon(inner, Color(1.0, 0.88, 0.44, 0.98))
		draw_circle(ctr, 2.2, Color.WHITE)


func _ready() -> void:
	name = "DialogueBoxOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	var title_font: SystemFont = FrontierTheme.make_title_font()
	var book_font: SystemFont = FrontierTheme.make_book_font()

	var bottom_anchor := Control.new()
	bottom_anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_anchor.offset_left = -458.0
	bottom_anchor.offset_right = 458.0
	bottom_anchor.offset_top = -210.0
	bottom_anchor.offset_bottom = -22.0
	bottom_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_anchor)

	# Main slate-navy & hammered-brass chamfered dialogue box body
	var main_box := PanelContainer.new()
	main_box.position = Vector2(54.0, 26.0)
	main_box.size = Vector2(856.0, 156.0)
	main_box.mouse_filter = Control.MOUSE_FILTER_STOP
	main_box.add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 24, 18, Color(0.055, 0.082, 0.122, 0.96)))
	main_box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			advance()
			accept_event())
	bottom_anchor.add_child(main_box)

	var body_v := VBoxContainer.new()
	body_v.add_theme_constant_override("separation", 6)
	body_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_box.add_child(body_v)

	# Indent content slightly right to clear the overlapping portrait medallion
	var text_margin := MarginContainer.new()
	text_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_margin.add_theme_constant_override("margin_left", 52)
	text_margin.add_theme_constant_override("margin_top", 8)
	text_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_v.add_child(text_margin)

	_body_lbl = Label.new()
	_body_lbl.name = "DialogueBodyText"
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", book_font)
	_body_lbl.add_theme_font_size_override("font_size", 22)
	_body_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	_body_lbl.add_theme_constant_override("line_spacing", 3)
	text_margin.add_child(_body_lbl)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 6)
	body_v.add_child(foot)

	_continue_btn = Button.new()
	_continue_btn.name = "DialogueContinueButton"
	_continue_btn.text = ("Continue" if GameSettings.touch else "[Space] Continue")
	_continue_btn.flat = true
	_continue_btn.focus_mode = Control.FOCUS_NONE  # or Space would click it after a mouse click, and the hero would jump
	_continue_btn.add_theme_font_override("font", book_font)
	_continue_btn.add_theme_font_size_override("font_size", 16)
	_continue_btn.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	_continue_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_continue_btn.pressed.connect(advance)
	foot.add_child(_continue_btn)

	_diamond_pip = _ContinueDiamond.new()
	_diamond_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_diamond_pip)

	# Ready-made answers, above the box on the right
	_answer_box = VBoxContainer.new()
	_answer_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_answer_box.offset_left = -80.0
	_answer_box.offset_right = 452.0
	_answer_box.offset_bottom = -194.0
	_answer_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_answer_box.add_theme_constant_override("separation", 6)
	add_child(_answer_box)

	# Raised engraved Nameplate Ribbon overlapping the top-left border!
	var ribbon := PanelContainer.new()
	ribbon.position = Vector2(96.0, 8.0)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 18, 5, Color(0.085, 0.118, 0.172, 0.98)))
	bottom_anchor.add_child(ribbon)

	_speaker_lbl = Label.new()
	_speaker_lbl.name = "DialogueSpeakerLabel"
	_speaker_lbl.text = "Speaker"
	_speaker_lbl.add_theme_font_override("font", title_font)
	_speaker_lbl.add_theme_font_size_override("font_size", 20)
	_speaker_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	ribbon.add_child(_speaker_lbl)

	# Circular brass-rimmed Speaker Portrait Medallion overlapping the left edge!
	_portrait_medallion = _PortraitMedallion.new()
	_portrait_medallion.position = Vector2(8.0, 28.0)
	bottom_anchor.add_child(_portrait_medallion)


func is_open() -> bool:
	return visible


func open_dialogue(speaker: String, role: String, lines: PackedStringArray, answers: PackedStringArray = PackedStringArray(), picked: Callable = Callable()) -> void:
	if lines.is_empty():
		return
	_answers = answers
	_picked = picked
	_clear_answers()
	_lines = lines
	_line_idx = 0
	var header: String = ("%s  ·  %s" % [speaker, role]) if role != "" else speaker
	if _speaker_lbl != null:
		_speaker_lbl.text = header
	if _portrait_medallion != null:
		_portrait_medallion.set_speaker(speaker, role)
	visible = true
	_start_line(0)


func _start_line(idx: int) -> void:
	_line_idx = idx
	_visible_chars = 0.0
	_reveal_done = false
	if _body_lbl != null:
		_body_lbl.text = str(_lines[_line_idx])
		_body_lbl.visible_characters = 0
	_update_prompt_label()


func _update_prompt_label() -> void:
	if _continue_btn == null:
		return
	var is_last: bool = (_line_idx >= _lines.size() - 1)
	_continue_btn.text = ("Close" if GameSettings.touch else "[Space] Close") if is_last else ("Continue" if GameSettings.touch else "[Space] Continue")
	var asks: bool = is_last and not _answers.is_empty()
	_continue_btn.visible = not asks
	_diamond_pip.visible = not asks


func _show_answers() -> void:
	for i in _answers.size():
		var b := Button.new()
		b.text = "%d    %s" % [i + 1, _answers[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		FrontierTheme.apply_button(b, false, 20, 9)
		b.add_theme_font_override("font", FrontierTheme.make_book_font())
		b.pressed.connect(pick.bind(i))
		_answer_box.add_child(b)


func _clear_answers() -> void:
	for b in _answer_box.get_children():
		_answer_box.remove_child(b)
		b.queue_free()


func pick(i: int) -> void:
	if i >= _answer_box.get_child_count():
		return
	var then: Callable = _picked
	close_dialogue()
	if then.is_valid():
		then.call(i)


# Number keys choose an answer, before anything else can use them
func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused or _answer_box.get_child_count() == 0:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	for i in _answers.size():
		if key.physical_keycode == KEY_1 + i or key.physical_keycode == KEY_KP_1 + i:
			pick(i)
			get_viewport().set_input_as_handled()
			return


func advance() -> void:
	if not visible:
		return
	if not _reveal_done:
		_reveal_done = true
		if _body_lbl != null:
			_body_lbl.visible_characters = -1
		return
	if _line_idx + 1 < _lines.size():
		_start_line(_line_idx + 1)
	elif _answers.is_empty():  # an answer needs a choice, so that Space never picks one by accident
		close_dialogue()


func close_dialogue() -> void:
	visible = false
	_lines = PackedStringArray()
	_line_idx = 0
	_reveal_done = true
	_answers = PackedStringArray()
	_clear_answers()
	dialogue_finished.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_t += delta
	if _diamond_pip != null:
		_diamond_pip.pulse = _pulse_t
	if not _reveal_done and _body_lbl != null:
		var total: int = _body_lbl.text.length()
		_visible_chars += delta * 62.0
		if _visible_chars >= float(total):
			_body_lbl.visible_characters = -1
			_reveal_done = true
		else:
			_body_lbl.visible_characters = int(_visible_chars)
	elif _line_idx == _lines.size() - 1 and not _answers.is_empty() and _answer_box.get_child_count() == 0:
		_show_answers()
