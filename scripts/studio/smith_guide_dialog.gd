class_name SmithGuideDialog
extends PanelContainer

# /unslop Master Forge-Smith Vek Marr interactive guide dialog for the Blueprint Studio.
# Auto-opens on first Studio visit and whenever new engineering stages unlock!

signal closed(seen_stage_ids: PackedStringArray)

const COL_BG := Color(0.075, 0.070, 0.064, 0.98)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.22)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.72, 0.67, 0.60, 0.95)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)

const STAGES: Array[Dictionary] = [
	{
		"id": "intro",
		"min_eng": 1,
		"title": "The Forge Basics",
		"lines": [
			"Welcome to my bench, exile. Every blade and blaster is built slice by slice across Z-layers — use [ and ] or Z+/Z- to step through depth.",
			"A weapon isn't just a block of metal. Every firearm needs a Grip & Trigger, a Power Cell, and a powered Emitter wired together with the Wire tool.",
			"Start from the Frontier Pistol template if you want a proven frame, then check the Design Checklist on the right before fabricating.",
		],
	},
	{
		"id": "helmets_tools",
		"min_eng": 3,
		"title": "Helmets, Optics & Symmetry",
		"lines": [
			"Your engineering eye has sharpened! Helmets are open now, along with Mirror X, Box Fill, Wedge 45° and Glasteel shaping tools.",
			"Every helmet requires Visor Glass. Slot an optical Threat Tracker to mark enemies in your line of sight, or a Rangefinder to gauge distances cleanly.",
			"Higher-level templates unlock automatically as your Engineering Level climbs — Intelligence accelerates every schematic.",
		],
	},
	{
		"id": "armor_gadgets",
		"min_eng": 5,
		"title": "Armor Rigs & Masterwork Quality",
		"lines": [
			"Ready for Mandalorian plating? Armor demands a Plate Matrix inside your cuirass. Wire a Power Pack to run gadgets like Energy Bucklers, Bacta Injectors, or Sensor Pulses.",
			"Leave extra power headroom and add Cooling Fins. Combined with sharp Intelligence (INT 6+), your designs forge as Refined or Masterwork gear with boosted stats!",
		],
	},
	{
		"id": "advanced_tech",
		"min_eng": 8,
		"title": "Thermal X-Ray & Rare Alloys",
		"lines": [
			"The Thermal X-Ray Visor chip lets your helmet lock onto hostile heat signatures RIGHT THROUGH WALLS — invaluable in ambush canyons.",
			"Remember: some schematics demand field discovery. Loot salvage crates and raiders across Kessara to discover Beskar, Kyber, and Tibanna before forging with them.",
		],
	},
	{
		"id": "kyber_ships",
		"min_eng": 12,
		"title": "Kyber Blades & Starships",
		"lines": [
			"You're crafting at guild-master level now. Wire a Kyber Chamber into a hilt to forge custom lightsabers with crossguards and plasma coils.",
			"When you hit Engineering Level 16, design starships with a Pilot Seat, Sublight Thrusters, and a Turret Ring for co-op gunners. Fabricated ships deploy straight onto the Mos Vespera Shipyard Pad!",
		],
	},
]

var _queue_stages: Array[Dictionary] = []
var _stage_idx: int = 0
var _line_idx: int = 0
var _seen_out := PackedStringArray()

var _crest: Control
var _stage_title_lbl: Label
var _body_lbl: Label
var _page_lbl: Label
var _prev_btn: Button
var _next_btn: Button
var _close_btn: Button
var _stage_bar: HBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(560, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 10, pad: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.85
	sb.content_margin_bottom = pad * 0.85
	return sb


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _make_style(COL_BG, COL_ACCENT, 10, 20))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)

	_crest = Control.new()
	_crest.custom_minimum_size = Vector2(54, 54)
	_crest.draw.connect(_draw_smith_crest)
	head.add_child(_crest)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	head.add_child(title_v)

	var name_l := Label.new()
	name_l.text = "Vek Marr · Master Forge-Smith"
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", COL_ACCENT)
	title_v.add_child(name_l)

	_stage_title_lbl = Label.new()
	_stage_title_lbl.text = "The Forge Basics"
	_stage_title_lbl.add_theme_font_size_override("font_size", 13)
	_stage_title_lbl.add_theme_color_override("font_color", COL_INK)
	title_v.add_child(_stage_title_lbl)

	_stage_bar = HBoxContainer.new()
	_stage_bar.add_theme_constant_override("separation", 4)
	v.add_child(_stage_bar)

	_body_lbl = Label.new()
	_body_lbl.custom_minimum_size = Vector2(0, 74)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 13)
	_body_lbl.add_theme_color_override("font_color", COL_INK)
	v.add_child(_body_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)

	_page_lbl = Label.new()
	_page_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_lbl.add_theme_font_size_override("font_size", 11)
	_page_lbl.add_theme_color_override("font_color", COL_MUTED)
	foot.add_child(_page_lbl)

	_prev_btn = Button.new()
	_prev_btn.text = "Back"
	_prev_btn.custom_minimum_size = Vector2(76, 30)
	_prev_btn.pressed.connect(_on_prev)
	foot.add_child(_prev_btn)

	_next_btn = Button.new()
	_next_btn.text = "Next"
	_next_btn.custom_minimum_size = Vector2(88, 30)
	_next_btn.pressed.connect(_on_next)
	foot.add_child(_next_btn)

	_close_btn = Button.new()
	_close_btn.text = "Got it"
	_close_btn.custom_minimum_size = Vector2(84, 30)
	_close_btn.pressed.connect(_on_close)
	foot.add_child(_close_btn)


func _draw_smith_crest() -> void:
	var c := _crest.size * 0.5
	var r: float = 24.0
	_crest.draw_circle(c, r, Color(0.14, 0.12, 0.10))
	_crest.draw_arc(c, r, 0.0, TAU, 32, COL_ACCENT, 2.0)
	# Stylized Beskar forge anvil silhouette
	_crest.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-14, -4), c + Vector2(14, -4),
		c + Vector2(10, 2), c + Vector2(6, 2),
		c + Vector2(9, 12), c + Vector2(-9, 12),
		c + Vector2(-6, 2), c + Vector2(-11, 2),
	]), COL_ACCENT)
	_crest.draw_line(c + Vector2(-8, -11), c + Vector2(8, -11), Color(0.95, 0.85, 0.65), 2.5)


static func get_unseen_stage_ids(eng_level: int, seen_ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for st in STAGES:
		var sid: String = str(st["id"])
		if eng_level >= int(st["min_eng"]) and not seen_ids.has(sid):
			out.append(sid)
	return out


func show_stages(stages: Array[Dictionary], show_picker: bool = false) -> void:
	_queue_stages = stages
	_stage_idx = 0
	_line_idx = 0
	_seen_out = PackedStringArray()
	for st in stages:
		var sid: String = str(st["id"])
		if not _seen_out.has(sid):
			_seen_out.append(sid)

	for ch in _stage_bar.get_children():
		ch.queue_free()
	_stage_bar.visible = show_picker
	if show_picker:
		for i in stages.size():
			var b := Button.new()
			b.text = "L%d" % int(stages[i]["min_eng"])
			b.tooltip_text = str(stages[i]["title"])
			b.custom_minimum_size = Vector2(44, 24)
			var idx_cap: int = i
			b.pressed.connect(func() -> void:
				_stage_idx = idx_cap
				_line_idx = 0
				_refresh_view())
			_stage_bar.add_child(b)

	visible = not stages.is_empty()
	if visible:
		_refresh_view()
		if _next_btn != null:
			_next_btn.grab_focus()


func open_full_manual(eng_level: int) -> void:
	var avail: Array[Dictionary] = []
	for st in STAGES:
		if eng_level >= int(st["min_eng"]) or avail.is_empty():
			avail.append(st)
	show_stages(avail, true)


func open_unseen(eng_level: int, seen_ids: PackedStringArray) -> bool:
	var list: Array[Dictionary] = []
	for st in STAGES:
		var sid: String = str(st["id"])
		if eng_level >= int(st["min_eng"]) and not seen_ids.has(sid):
			list.append(st)
	if list.is_empty():
		return false
	show_stages(list, false)
	return true


func advance_dialog() -> bool:
	if _queue_stages.is_empty():
		return false
	var st: Dictionary = _queue_stages[_stage_idx]
	var lines: Array = st["lines"]
	if _line_idx + 1 < lines.size():
		_line_idx += 1
		_refresh_view()
		return true
	if _stage_idx + 1 < _queue_stages.size():
		_stage_idx += 1
		_line_idx = 0
		_refresh_view()
		return true
	_on_close()
	return false


func get_current_stage_id() -> String:
	if _queue_stages.is_empty():
		return ""
	return str(_queue_stages[_stage_idx]["id"])


func _refresh_view() -> void:
	if _queue_stages.is_empty():
		return
	var st: Dictionary = _queue_stages[_stage_idx]
	var lines: Array = st["lines"]
	_stage_title_lbl.text = "%s (Eng Lvl %d+)" % [str(st["title"]), int(st["min_eng"])]
	_body_lbl.text = str(lines[_line_idx])
	_page_lbl.text = "Guide %d/%d · Line %d/%d" % [_stage_idx + 1, _queue_stages.size(), _line_idx + 1, lines.size()]
	_prev_btn.disabled = (_stage_idx == 0 and _line_idx == 0)
	var is_last: bool = (_stage_idx == _queue_stages.size() - 1 and _line_idx == lines.size() - 1)
	_next_btn.text = "Finish" if is_last else "Next"


func _on_prev() -> void:
	if _queue_stages.is_empty():
		return
	if _line_idx > 0:
		_line_idx -= 1
	elif _stage_idx > 0:
		_stage_idx -= 1
		var lines: Array = _queue_stages[_stage_idx]["lines"]
		_line_idx = maxi(0, lines.size() - 1)
	_refresh_view()


func _on_next() -> void:
	advance_dialog()


func _on_close() -> void:
	visible = false
	closed.emit(_seen_out)
