class_name SabaccTableUI
extends PanelContainer

# /unslop Corellian Spike Sabacc Table modal (solo vs AI with live swap, raise, shift dice!).

signal closed()
signal match_finished(net_credits: int, won: bool)

const COL_BG := Color(0.065, 0.062, 0.058, 0.98)
const COL_CARD := Color(0.14, 0.13, 0.12, 1.0)
const COL_CARD_POS := Color(0.24, 0.56, 0.72, 1.0)
const COL_CARD_NEG := Color(0.76, 0.30, 0.24, 1.0)
const COL_CARD_ZERO := Color(0.88, 0.61, 0.24, 1.0)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)

var rules: CorellianSabaccRules = CorellianSabaccRules.new()
var _selected_swap_idx: int = -1
var _credits_getter: Callable
var _pot_lbl: Label
var _status_lbl: Label
var _opp_row: HBoxContainer
var _player_row: HBoxContainer
var _sum_lbl: Label
var _discard_lbl: Label
var _draw_btn: Button
var _swap_btn: Button
var _stand_btn: Button
var _raise_btn: Button
var _fold_btn: Button
var _again_btn: Button
var _tutorial_panel: PanelContainer
var _tutorial_seen: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(560, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _make_style(bg: Color, border: Color, rad: int = 8, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.75
	sb.content_margin_bottom = pad * 0.75
	return sb


func _build_ui() -> void:
	add_theme_stylebox_override("panel", _make_style(COL_BG, COL_ACCENT, 10, 20))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "Corellian Spike Sabacc"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", COL_ACCENT)
	head.add_child(title)
	var rules_btn := Button.new()
	rules_btn.text = "? Rules"
	rules_btn.pressed.connect(func() -> void:
		if _tutorial_panel != null:
			_tutorial_panel.visible = not _tutorial_panel.visible)
	head.add_child(rules_btn)
	var leave_btn := Button.new()
	leave_btn.text = "Leave [Esc]"
	leave_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	head.add_child(leave_btn)

	# Collapsible quick-learn Corellian Spike Sabacc tutorial (auto-opens on first match!)
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "SabaccTutorialPanel"
	_tutorial_panel.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.092, 0.08, 0.96), Color(0.88, 0.61, 0.24, 0.45), 6, 12))
	_tutorial_panel.visible = false
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	_tutorial_panel.add_child(tv)
	var th := Label.new()
	th.text = "Quick Guide — How to Win Sabacc"
	th.add_theme_font_size_override("font_size", 12)
	th.add_theme_color_override("font_color", COL_ACCENT)
	tv.add_child(th)
	for tip in [
		"• Goal: End 3 rounds closest to 0 (exact 0 = Pure Sabacc!).",
		"• Cards: Blue +1..+10 · Red -1..-10 · Gold Sylop = 0.",
		"• Actions: Draw adds a card · Click card + Swap trades with discard · Stand keeps · Raise +25.",
		"• Spike Dice: Matching dice trigger a Sabacc Shift — all hands are dealt fresh!",
	]:
		var tl := Label.new()
		tl.text = tip
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_size_override("font_size", 11)
		tl.add_theme_color_override("font_color", COL_INK)
		tv.add_child(tl)
	v.add_child(_tutorial_panel)

	_pot_lbl = Label.new()
	_pot_lbl.add_theme_font_size_override("font_size", 12)
	_pot_lbl.add_theme_color_override("font_color", COL_INK)
	v.add_child(_pot_lbl)

	var opp_t := Label.new()
	opp_t.text = "Opponent hand"
	opp_t.add_theme_font_size_override("font_size", 11)
	opp_t.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(opp_t)
	_opp_row = HBoxContainer.new()
	_opp_row.add_theme_constant_override("separation", 8)
	v.add_child(_opp_row)

	_discard_lbl = Label.new()
	_discard_lbl.add_theme_font_size_override("font_size", 12)
	_discard_lbl.add_theme_color_override("font_color", COL_ACCENT)
	v.add_child(_discard_lbl)

	var p_head := HBoxContainer.new()
	v.add_child(p_head)
	var pt := Label.new()
	pt.text = "Your hand (click a card to select for Swap)"
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pt.add_theme_font_size_override("font_size", 11)
	pt.add_theme_color_override("font_color", COL_MUTED)
	p_head.add_child(pt)
	_sum_lbl = Label.new()
	_sum_lbl.add_theme_font_size_override("font_size", 12)
	_sum_lbl.add_theme_color_override("font_color", COL_ACCENT)
	p_head.add_child(_sum_lbl)

	_player_row = HBoxContainer.new()
	_player_row.add_theme_constant_override("separation", 8)
	v.add_child(_player_row)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", COL_INK)
	v.add_child(_status_lbl)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	v.add_child(act_row)
	_draw_btn = Button.new()
	_draw_btn.text = "Draw"
	_draw_btn.pressed.connect(func() -> void: _do_action("draw"))
	act_row.add_child(_draw_btn)
	_swap_btn = Button.new()
	_swap_btn.text = "Swap"
	_swap_btn.pressed.connect(func() -> void: _do_action("swap"))
	act_row.add_child(_swap_btn)
	_stand_btn = Button.new()
	_stand_btn.text = "Stand"
	_stand_btn.pressed.connect(func() -> void: _do_action("stand"))
	act_row.add_child(_stand_btn)
	_raise_btn = Button.new()
	_raise_btn.text = "Raise +25"
	_raise_btn.pressed.connect(func() -> void: _do_action("raise"))
	act_row.add_child(_raise_btn)
	_fold_btn = Button.new()
	_fold_btn.text = "Fold"
	_fold_btn.pressed.connect(func() -> void: _do_action("fold"))
	act_row.add_child(_fold_btn)
	_again_btn = Button.new()
	_again_btn.text = "Play again"
	_again_btn.visible = false
	_again_btn.pressed.connect(func() -> void: start_game(25))
	act_row.add_child(_again_btn)


func start_game(ante: int = 25, opp_name: String = "Corellian Gambler") -> void:
	_selected_swap_idx = -1
	rules.start_match(ante, opp_name)
	if _tutorial_panel != null and not _tutorial_seen:
		_tutorial_seen = true
		_tutorial_panel.visible = true
	visible = true
	_refresh()


func _do_action(act: String) -> void:
	var was_playing: bool = (rules.phase == "player_turn")
	match act:
		"draw": rules.player_draw()
		"swap":
			var idx: int = _selected_swap_idx if _selected_swap_idx >= 0 else 0
			rules.player_swap_discard(idx)
			_selected_swap_idx = -1
		"stand": rules.player_stand()
		"raise": rules.player_raise(25)
		"fold": rules.player_fold()
	_refresh()
	if was_playing and rules.phase == "finished" and not rules.result.is_empty():
		match_finished.emit(int(rules.result["net_credits"]), bool(rules.result["won"]))


func _make_card_btn(label_text: String, sub_text: String, col: Color, selected: bool) -> Button:
	var b := Button.new()
	b.text = "%s\n%s" % [label_text, sub_text]
	b.custom_minimum_size = Vector2(72, 86)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _make_style(COL_CARD, COL_ACCENT if selected else col, 6, 8))
	b.add_theme_color_override("font_color", col)
	return b


func _refresh() -> void:
	var playing: bool = (rules.phase == "player_turn")
	_pot_lbl.text = "Round %d / %d  ·  Pot: %d cr  ·  Your stake: %d cr  ·  Opponent: %s" % [
		rules.round_num, CorellianSabaccRules.MAX_ROUNDS, rules.pot, rules.player_bet, rules.ai_name
	]
	if not rules.discard_pile.is_empty():
		var top: Dictionary = rules.discard_pile.back()
		_discard_lbl.text = "Discard pile top: %s (%s)" % [str(top["label"]), str(top["suit"])]
	else:
		_discard_lbl.text = "Discard pile empty"

	for ch in _opp_row.get_children():
		ch.queue_free()
	for c in rules.ai_hand:
		if playing:
			_opp_row.add_child(_make_card_btn("?", "Hidden", COL_MUTED, false))
		else:
			var v: int = int(c["value"])
			var col: Color = COL_CARD_ZERO if v == 0 else (COL_CARD_POS if v > 0 else COL_CARD_NEG)
			_opp_row.add_child(_make_card_btn(str(c["label"]), str(c["suit"]), col, false))

	for ch in _player_row.get_children():
		ch.queue_free()
	for i in rules.player_hand.size():
		var c: Dictionary = rules.player_hand[i]
		var v: int = int(c["value"])
		var col: Color = COL_CARD_ZERO if v == 0 else (COL_CARD_POS if v > 0 else COL_CARD_NEG)
		var b := _make_card_btn(str(c["label"]), str(c["suit"]), col, i == _selected_swap_idx)
		var idx_cap: int = i
		b.pressed.connect(func() -> void:
			_selected_swap_idx = idx_cap
			_refresh())
		_player_row.add_child(b)

	var psum: int = CorellianSabaccRules.hand_value(rules.player_hand)
	_sum_lbl.text = "Total: %d %s" % [psum, "(PURE SABACC!)" if psum == 0 else ""]
	_status_lbl.text = rules.last_event
	_draw_btn.visible = playing
	_swap_btn.visible = playing
	_stand_btn.visible = playing
	_raise_btn.visible = playing
	_fold_btn.visible = playing
	_again_btn.visible = not playing
