class_name JournalUI
extends PanelContainer

# Escape menu > Journal: every story dialogue the hero has heard, mission by mission, and the buttons to start a
# mission over or cancel it. The mission texts come from MissionScenarios.transcript, so nothing extra is saved for them.

signal closed()

var _stats: HeroStats
var _director: MissionDirector
var _list: VBoxContainer
var _title: Label
var _text: RichTextLabel
var _scroll: ScrollContainer
var _step_btn: Button
var _mission_btn: Button
var _cancel_btn: Button
var _note: Label
var _close_btn: Button
var _shown: String = ""  # "m:<mission id>" or "p:<who>"
var _sure: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(980, 600)
	FrontierTheme.apply_panel(self, true, 24, 20)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var name_lbl := _label(head, "Journal", 24, FrontierTheme.COL_BRASS_BRIGHT, FrontierTheme.make_title_font())
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_btn = _button(head, "Back [Esc]", func() -> void: closed.emit())
	root.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)
	var left := ScrollContainer.new()
	left.custom_minimum_size = Vector2(280, 0)
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(left)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	left.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	_title = _label(right, "", 20, FrontierTheme.COL_INK, FrontierTheme.make_title_font())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", FrontierTheme.make_book_font())
	_text.add_theme_font_size_override("normal_font_size", 16)
	_text.add_theme_color_override("default_color", FrontierTheme.COL_INK)
	_text.add_theme_constant_override("line_separation", 3)
	_scroll.add_child(_text)
	_note = _label(right, "", 12, FrontierTheme.COL_INK_MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	_step_btn = _button(row, "Restart step", func() -> void: _restart(false))
	_mission_btn = _button(row, "Restart mission", func() -> void: _restart(true))
	_cancel_btn = _button(row, "Cancel mission", func() -> void:
		_director.cancel(_shown.substr(2))
		open(_stats, _director))


func _label(parent: Node, text: String, size: int, col: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font != null:
		l.add_theme_font_override("font", font)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	FrontierTheme.apply_button(b, false, 14, 7)
	b.pressed.connect(pressed)
	parent.add_child(b)
	return b


func open(stats: HeroStats, director: MissionDirector) -> void:
	_stats = stats
	_director = director
	for c in _list.get_children():
		c.queue_free()
	var first: String = _entry("story", "Your story so far")
	var active: Array[Dictionary] = stats.active_missions
	if not active.is_empty():
		_label(_list, "NOW", 12, FrontierTheme.COL_BRASS)
		for m in active:
			var id: String = _entry("m:" + str(m["mission_id"]), str(m["title"]))
			first = first if first != "" else id
	if not stats.completed_missions.is_empty():
		_label(_list, "FINISHED", 12, FrontierTheme.COL_BRASS)
		for i in range(stats.completed_missions.size() - 1, -1, -1):
			var mid: String = stats.completed_missions[i]
			var spec: Dictionary = MissionCatalog.get_track_a_spec(mid)
			if not spec.is_empty():
				var id: String = _entry("m:" + mid, str(spec["title"]))
				first = first if first != "" else id
	var people: Array = []
	for t in stats.heard_talks:
		if not people.has(str(t["who"])):
			people.append(str(t["who"]))
	if not people.is_empty():
		people.sort()
		_label(_list, "PEOPLE AND RADIO", 12, FrontierTheme.COL_BRASS)
		for who: String in people:
			var id: String = _entry("p:" + who, who)
			first = first if first != "" else id
	_show(first)
	_close_btn.grab_focus()


func _entry(id: String, text: String) -> String:
	var b: Button = _button(_list, text, _show.bind(id))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.set_meta("id", id)
	return id


func _show(id: String) -> void:
	_shown = id
	_sure = false
	_scroll.scroll_vertical = 0
	for b in _list.get_children():
		if b is Button and not b.is_queued_for_deletion():
			FrontierTheme.apply_button(b, str(b.get_meta("id")) == id, 14, 7)
	var lines: Array = []
	var active: Dictionary = {}
	if id == "":
		_title.text = "Nothing written yet"
	elif id == "story":
		_title.text = "Your story so far"
		lines = StorySoFar.text(_stats)
	elif id.begins_with("m:"):
		active = MissionManager.find_active(_stats, id.substr(2))
		var m: Dictionary = active if not active.is_empty() else MissionCatalog.get_track_a_spec(id.substr(2))
		_title.text = str(m["title"])
		var step: int = MissionManager.current_step(m)
		lines = MissionScenarios.transcript(m, 999 if active.is_empty() or step < 0 else step, _stats.has_force_access())
		lines.push_front(["", "", [str(m["briefing"])]])
	else:
		_title.text = id.substr(2)
		for t in _stats.heard_talks:
			if str(t["who"]) == id.substr(2):
				lines.append([t["who"], t["role"], t["lines"]])
	var out: String = ""
	for l: Array in lines:
		if str(l[0]) == "":
			out += "[color=#%s][i]%s[/i][/color]\n\n" % [FrontierTheme.COL_INK_MUTED.to_html(false), str(l[2][0])]
			continue
		out += "[color=#%s]%s[/color]" % [FrontierTheme.COL_BRASS_BRIGHT.to_html(false), str(l[0])]
		if str(l[1]) != "":
			out += "[color=#%s]  ·  %s[/color]" % [FrontierTheme.COL_INK_MUTED.to_html(false), str(l[1])]
		out += "\n" + "\n".join(PackedStringArray(l[2])) + "\n\n"
	_text.text = out
	_refresh_buttons(active)


func _refresh_buttons(active: Dictionary) -> void:
	var on: bool = not active.is_empty() and _director != null
	_step_btn.visible = on and MissionManager.current_step(active) >= 0
	_mission_btn.visible = on
	_cancel_btn.visible = on
	_note.visible = on
	_mission_btn.text = "Really restart?" if _sure else "Restart mission"
	if on:
		_cancel_btn.disabled = not MissionManager.can_cancel(active)
		_note.text = "Restart step brings back this step's enemies and keeps everything before it."
		if _cancel_btn.disabled:
			_note.text += " Something is already done here, so restart the mission first if you want to cancel it."


func _restart(whole: bool) -> void:
	if whole and not _sure:
		_sure = true
		_mission_btn.text = "Really restart?"
		return
	_director.restart(_shown.substr(2), whole)
	_show(_shown)
