class_name HackingTerminalUI
extends PanelContainer

# Interactive Slicing / Hacking Terminal modal styled with FrontierTheme.
# Lists ONLY active mission targets (zero random ship clutter) and scales
# sequence length, frequency lock window, and time limit by INT + Slicer Spikes.
# A hack is always ROUNDS rounds in a row; one mistake goes back to round 1 while the clock keeps running.

signal slice_succeeded(target_id: String, ship_id: String, target_info: Dictionary)
signal closed()

const ROUNDS: int = 3
const SEQ_KEYS: PackedStringArray = ["W", "A", "S", "D"]

const SLICING_TARGETS: Dictionary = {
	"cr90_hangar_relay": {
		"target_id": "cr90_hangar_relay",
		"mission_id": "q_cr90_heist",
		"label": "CR90 Hangar Shield Relay",
		"ship_id": "cr90_corvette",
		"subsystem": "hangar_shields",
		"difficulty": 1,
		"desc": "Disable aft blockade-runner hangar forcefields to clear boarding approach.",
	},
	"arquitens_docking_locks": {
		"target_id": "arquitens_docking_locks",
		"mission_id": "q_arquitens_board",
		"label": "Arquitens Docking Locks",
		"ship_id": "arquitens_cruiser",
		"subsystem": "docking_locks",
		"difficulty": 2,
		"desc": "Override cruiser magnetic clamps and point-defense lockouts.",
	},
	"venator_hangar_grid": {
		"target_id": "venator_hangar_grid",
		"mission_id": "q_venator_coup",
		"label": "Venator Hangar Grid",
		"ship_id": "venator_destroyer",
		"subsystem": "hangar_shields",
		"difficulty": 3,
		"desc": "Crack the star destroyer dorsal bay blast-door encryption lattice.",
	},
	"death_star_bay_327": {
		"target_id": "death_star_bay_327",
		"mission_id": "q_death_star",
		"label": "Docking Bay 327 Hangar Codes",
		"ship_id": "death_star",
		"subsystem": "bay_327_forcefield",
		"difficulty": 4,
		"desc": "Steal the approach codes of Docking Bay 327 off the military net, so that its force field opens for your ship.",
	},
}

const COL_PHOSPHOR := Color(0.32, 0.94, 0.62, 1.0)
const COL_PHOSPHOR_DIM := Color(0.18, 0.56, 0.38, 0.72)
const COL_CRT_BG := Color(0.025, 0.055, 0.048, 0.98)

var _hero_ref: Node
var _available_targets: Array[Dictionary] = []
var _selected_target: Dictionary = {}
var _params: Dictionary = {}
var _rng := RandomNumberGenerator.new()

# Live minigame state
var _phase: String = "idle"  # "idle" | "sequence" | "frequency" | "success" | "failed"
var _stage_idx: int = 0
var _total_stages: int = ROUNDS
var _sequence: PackedStringArray = PackedStringArray()
var _seq_cursor: int = 0
var _cursor_pos: float = 0.0
var _cursor_dir: float = 1.0
var _lock_center: float = 0.5
var _lock_half_w: float = 0.14
var _time_remaining: float = 0.0
var _anim_t: float = 0.0
var _error_t: float = 0.0  # seconds the red "back to round 1" warning still shows
var _boot_lines: PackedStringArray = PackedStringArray()
var _spike_active: bool = false

# UI controls
var _title_lbl: Label
var _sub_lbl: Label
var _target_opt: OptionButton
var _spike_check: CheckBox
var _desc_lbl: Label
var _stats_lbl: Label
var _crt: Control
var _log_lbl: RichTextLabel
var _phase_lbl: Label
var _seq_lbl: Label
var _timer_bar: ProgressBar
var _start_btn: Button
var _lock_btn: Button
var _seq_btn_row: HBoxContainer
var _close_btn: Button


static func get_available_targets(hero_stats: HeroStats, active_missions_override: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	var missions: Array = []
	if active_missions_override is Array:
		missions = active_missions_override
	elif hero_stats != null:
		missions = hero_stats.active_missions

	for m_var in missions:
		if not (m_var is Dictionary):
			continue
		var m: Dictionary = m_var
		var mid: String = str(m.get("mission_id", m.get("id", "")))
		# Match standard campaign slicing targets
		for tid_var in SLICING_TARGETS.keys():
			var tid: String = str(tid_var)
			var spec: Dictionary = SLICING_TARGETS[tid]
			if str(spec["mission_id"]) == mid and not seen.has(tid):
				seen[tid] = true
				out.append(spec.duplicate(true))
		# Support explicit embedded slicing_target dict on custom/dynamic missions
		var emb: Variant = m.get("slicing_target", null)
		if emb is Dictionary and not (emb as Dictionary).is_empty():
			var ed: Dictionary = emb
			var etid: String = str(ed.get("target_id", ""))
			if etid != "" and not seen.has(etid):
				seen[etid] = true
				out.append(ed.duplicate(true))
	return out


static func compute_slicing_params(target: Dictionary, int_attr: int, use_spike: bool) -> Dictionary:
	var diff: int = clampi(int(target.get("difficulty", 1)), 1, 5)
	var intel: int = clampi(int_attr, 1, 20)
	var spike: float = 1.0 if use_spike else 0.0
	var seq_len: int = clampi(3 + diff - int(intel / 4) - int(spike), 3, 7)
	var lock_window: float = clampf(0.17 + float(intel) * 0.015 + 0.10 * spike - float(diff) * 0.012, 0.10, 0.45)
	var cursor_speed: float = clampf(0.80 + float(diff) * 0.10 - float(intel) * 0.02 - 0.15 * spike, 0.45, 1.40)
	var time_limit: float = clampf(20.0 + float(intel) + 8.0 * spike - float(diff), 15.0, 45.0)
	return {
		"stages": ROUNDS,
		"seq_length": seq_len,
		"lock_window": lock_window,
		"cursor_speed": cursor_speed,
		"time_limit": time_limit,
	}


func _ready() -> void:
	name = "HackingTerminalUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(740, 520)
	theme = FrontierTheme.build_global_theme()
	add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 18, 16))
	_rng.randomize()
	_build_ui()


func _build_ui() -> void:
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	hdr.add_child(title_v)

	_title_lbl = Label.new()
	_title_lbl.text = "HOLONET SLICING CONSOLE"
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	title_v.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "3 rounds in a row · one mistake sends you back to round 1"
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	title_v.add_child(_sub_lbl)

	_close_btn = Button.new()
	_close_btn.text = "Close [Esc]"
	FrontierTheme.apply_button(_close_btn, false, 12, 6)
	_close_btn.pressed.connect(func() -> void: closed.emit())
	hdr.add_child(_close_btn)

	# Target dropdown + Slicer Spike toggle
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	root_v.add_child(ctrl_row)

	var t_lbl := Label.new()
	t_lbl.text = "Target Relay:"
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	ctrl_row.add_child(t_lbl)

	_target_opt = OptionButton.new()
	_target_opt.name = "TargetDropdown"
	_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_opt.item_selected.connect(_on_target_selected)
	ctrl_row.add_child(_target_opt)

	_spike_check = CheckBox.new()
	_spike_check.name = "SlicerSpikeToggle"
	_spike_check.text = "Use Slicer Spike (0)"
	_spike_check.add_theme_font_size_override("font_size", 12)
	_spike_check.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	_spike_check.add_theme_color_override("font_disabled_color", FrontierTheme.COL_INK_MUTED)
	_spike_check.toggled.connect(func(_v: bool) -> void: _refresh_target_summary())
	ctrl_row.add_child(_spike_check)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 11)
	_desc_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	root_v.add_child(_desc_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.add_theme_color_override("font_color", COL_PHOSPHOR)
	root_v.add_child(_stats_lbl)

	# Main split: Phosphor CRT waveform & node-routing canvas + terminal boot log
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	root_v.add_child(mid)

	var crt_panel := PanelContainer.new()
	crt_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crt_panel.size_flags_stretch_ratio = 1.65
	crt_panel.custom_minimum_size = Vector2(380, 220)
	crt_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 8, 8, COL_CRT_BG))
	mid.add_child(crt_panel)

	_crt = Control.new()
	_crt.name = "PhosphorCRT"
	_crt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_crt.draw.connect(_draw_crt)
	crt_panel.add_child(_crt)

	var log_panel := PanelContainer.new()
	log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_panel.size_flags_stretch_ratio = 1.0
	log_panel.custom_minimum_size = Vector2(220, 220)
	log_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 10, 8, Color(0.028, 0.044, 0.042, 0.96)))
	mid.add_child(log_panel)

	_log_lbl = RichTextLabel.new()
	_log_lbl.bbcode_enabled = false
	_log_lbl.scroll_following = true
	_log_lbl.add_theme_font_size_override("normal_font_size", 11)
	_log_lbl.add_theme_color_override("default_color", COL_PHOSPHOR)
	_log_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.add_child(_log_lbl)

	# Timer + Phase Readout
	_timer_bar = ProgressBar.new()
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 8)
	FrontierTheme.apply_bar(_timer_bar, COL_PHOSPHOR)
	root_v.add_child(_timer_bar)

	_phase_lbl = Label.new()
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_lbl.add_theme_font_size_override("font_size", 13)
	_phase_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	root_v.add_child(_phase_lbl)

	_seq_lbl = Label.new()
	_seq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seq_lbl.add_theme_font_size_override("font_size", 18)
	_seq_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	root_v.add_child(_seq_lbl)

	# Interactive controls row
	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	root_v.add_child(act_row)

	_start_btn = Button.new()
	_start_btn.name = "StartSliceButton"
	_start_btn.text = "START [Space]"
	_start_btn.custom_minimum_size = Vector2(168, 36)
	FrontierTheme.apply_button(_start_btn, true, 14, 7)
	_start_btn.pressed.connect(_continue)
	act_row.add_child(_start_btn)

	_seq_btn_row = HBoxContainer.new()
	_seq_btn_row.add_theme_constant_override("separation", 6)
	_seq_btn_row.visible = false
	act_row.add_child(_seq_btn_row)
	for k in SEQ_KEYS:
		var kb := Button.new()
		kb.text = k
		kb.custom_minimum_size = Vector2(44, 34)
		FrontierTheme.apply_button(kb, false, 8, 4)
		var kk: String = k
		kb.pressed.connect(func() -> void: submit_sequence_key(kk))
		_seq_btn_row.add_child(kb)

	_lock_btn = Button.new()
	_lock_btn.name = "LockFrequencyButton"
	_lock_btn.text = "LOCK FREQUENCY" if GameSettings.touch else "LOCK FREQUENCY [Space]"
	_lock_btn.custom_minimum_size = Vector2(210, 36)
	_lock_btn.visible = false
	FrontierTheme.apply_button(_lock_btn, true, 14, 7)
	_lock_btn.pressed.connect(attempt_frequency_lock)
	act_row.add_child(_lock_btn)


func _get_hero_stats() -> HeroStats:
	if _hero_ref != null and is_instance_valid(_hero_ref):
		var st: Variant = _hero_ref.get("stats")
		if st is HeroStats:
			return st as HeroStats
	return null


func open_terminal(hero: Node, active_missions_override: Variant = null) -> void:
	_hero_ref = hero
	_phase = "idle"
	_spike_active = false
	var st: HeroStats = _get_hero_stats()
	_available_targets = get_available_targets(st, active_missions_override)
	_boot_lines = PackedStringArray([
		"> HOLONET UPLINK v4.7...",
		"> CIPHER BUS: READY",
		"> ACTIVE MISSION RELAYS: %d" % _available_targets.size(),
	])
	if _target_opt != null:
		_target_opt.clear()
		if _available_targets.is_empty():
			_target_opt.add_item("No active slicing targets")
			_target_opt.disabled = true
			_selected_target = {}
		else:
			_target_opt.disabled = false
			for i in _available_targets.size():
				var t: Dictionary = _available_targets[i]
				var tag: String = " [DISABLED]" if (HolonetNet != null and HolonetNet.is_target_sliced(str(t["target_id"]))) else ""
				_target_opt.add_item(str(t["label"]) + tag, i)
			_target_opt.select(0)
			_selected_target = _available_targets[0]
	_update_spike_checkbox()
	_refresh_target_summary()
	_sync_controls_for_phase()
	_append_log("> Console linked. Select a relay target.")


func _update_spike_checkbox() -> void:
	if _spike_check == null:
		return
	var st: HeroStats = _get_hero_stats()
	var spikes: int = st.slicer_spikes if st != null else 0
	_spike_check.text = "Use Slicer Spike (%d)" % spikes
	_spike_check.disabled = (spikes <= 0 or _phase in ["sequence", "frequency"])
	if spikes <= 0:
		_spike_check.button_pressed = false


func _on_target_selected(idx: int) -> void:
	if idx >= 0 and idx < _available_targets.size():
		_selected_target = _available_targets[idx]
		_phase = "idle"
		_refresh_target_summary()
		_sync_controls_for_phase()


func _refresh_target_summary() -> void:
	if _desc_lbl == null or _stats_lbl == null:
		return
	if _selected_target.is_empty():
		_desc_lbl.text = "Accept a capital ship boarding or Death Star mission at a Mission Table to unlock target relays."
		_stats_lbl.text = ""
		return
	var st: HeroStats = _get_hero_stats()
	var intel: int = st.get_attr("int") if st != null else 3
	var use_sp: bool = _spike_check != null and _spike_check.button_pressed and not _spike_check.disabled
	_params = compute_slicing_params(_selected_target, intel, use_sp)
	var tid: String = str(_selected_target["target_id"])
	var already: bool = HolonetNet != null and HolonetNet.is_target_sliced(tid)
	_desc_lbl.text = str(_selected_target.get("desc", "")) + ("  [ALREADY DISABLED]" if already else "")
	_stats_lbl.text = "INT %d%s  ·  Rounds: %d  ·  Sequence: %d keys  ·  Green band: %.0f%%  ·  Time: %.0fs" % [
		intel,
		" + SPIKE" if use_sp else "",
		int(_params["stages"]),
		int(_params["seq_length"]),
		float(_params["lock_window"]) * 100.0,
		float(_params["time_limit"]),
	]


func start_slice(use_spike_override: int = -1) -> bool:
	_error_t = 0.0
	if _selected_target.is_empty():
		return false
	var st: HeroStats = _get_hero_stats()
	var intel: int = st.get_attr("int") if st != null else 3
	var want_spike: bool = (_spike_check != null and _spike_check.button_pressed) if use_spike_override == -1 else (use_spike_override > 0)
	_spike_active = false
	if want_spike and st != null and st.slicer_spikes > 0:
		st.slicer_spikes -= 1
		_spike_active = true
		if _hero_ref != null and _hero_ref.has_method("commit_hero_progress"):
			_hero_ref.call("commit_hero_progress")
		_append_log("> Injected Encrypted Slicer Spike (%d left)." % st.slicer_spikes)
	_params = compute_slicing_params(_selected_target, intel, _spike_active)
	_total_stages = int(_params["stages"])
	_stage_idx = 0
	_time_remaining = float(_params["time_limit"])
	_lock_half_w = float(_params["lock_window"]) * 0.5
	if _timer_bar != null:
		_timer_bar.max_value = float(_params["time_limit"])
		_timer_bar.value = _time_remaining
	_append_log("> Handshake initiated: %s" % str(_selected_target["label"]))
	_begin_stage()
	_update_spike_checkbox()
	return true


func _begin_stage() -> void:
	_sequence.clear()
	var seq_len: int = int(_params.get("seq_length", 3))
	for _i in seq_len:
		_sequence.append(SEQ_KEYS[_rng.randi_range(0, SEQ_KEYS.size() - 1)])
	_seq_cursor = 0
	_cursor_pos = 0.05
	_cursor_dir = 1.0
	_lock_center = _rng.randf_range(0.24, 0.76)
	_phase = "sequence"
	_append_log("> Round %d/%d: match the key sequence." % [_stage_idx + 1, _total_stages])
	_sync_controls_for_phase()


func submit_sequence_key(key_char: String) -> bool:
	if _phase != "sequence" or _seq_cursor >= _sequence.size():
		return false
	var k: String = key_char.strip_edges().to_upper()
	var expected: String = _sequence[_seq_cursor]
	if k == expected:
		_seq_cursor += 1
		if _seq_cursor >= _sequence.size():
			_phase = "frequency"
			_append_log("> Routing accepted. Lock carrier frequency [Space]!")
		_sync_controls_for_phase()
		return true
	_back_to_first_round("Wrong key '%s', '%s' was next." % [k, expected])
	return false


func _back_to_first_round(why: String) -> void:
	_append_log("> ERROR: %s Back to round 1." % why)
	_stage_idx = 0
	_error_t = 1.6
	_begin_stage()


func attempt_frequency_lock() -> bool:
	if _phase != "frequency":
		return false
	if absf(_cursor_pos - _lock_center) <= _lock_half_w:
		_append_log("> Frequency locked! Round %d done." % (_stage_idx + 1))
		_stage_idx += 1
		if _stage_idx >= _total_stages:
			_complete_slice_success()
		else:
			_begin_stage()
		return true
	_back_to_first_round("Missed the green band.")
	return false


func _complete_slice_success() -> void:
	_phase = "success"
	var tid: String = str(_selected_target.get("target_id", ""))
	var sid: String = str(_selected_target.get("ship_id", ""))
	var sub: String = str(_selected_target.get("subsystem", "hangar_shields"))
	_append_log("> ACCESS GRANTED: %s DISABLED!" % sub.to_upper())
	if HolonetNet != null:
		HolonetNet.broadcast_slice_success(tid, sid, sub)
	GameEvents.toast_message.emit("Slice complete: %s disabled!" % str(_selected_target.get("label", tid)))
	slice_succeeded.emit(tid, sid, _selected_target.duplicate(true))
	_sync_controls_for_phase()
	_refresh_target_summary()


func _fail_slice(reason: String) -> void:
	_phase = "failed"
	_append_log("> FAILURE: %s" % reason)
	_sync_controls_for_phase()
	_update_spike_checkbox()


func _sync_controls_for_phase() -> void:
	if _start_btn == null:
		return
	var has_target: bool = not _selected_target.is_empty()
	_start_btn.visible = (_phase in ["idle", "success", "failed"])
	_start_btn.disabled = not has_target
	_start_btn.text = ("TRY AGAIN" if _phase == "failed" else ("DONE" if _phase == "success" else "START")) + ("" if GameSettings.touch else " [Space]")
	_seq_btn_row.visible = (_phase == "sequence")
	_lock_btn.visible = (_phase == "frequency")
	if _target_opt != null:
		_target_opt.disabled = (not has_target) or (_phase in ["sequence", "frequency"])

	if _phase == "idle":
		_phase_lbl.text = "Ready. Finish 3 rounds in a row, one mistake sends you back to round 1" if has_target else "No active mission relays"
		_seq_lbl.text = ""
	elif _phase == "sequence":
		_phase_lbl.text = _round_text("enter the key sequence (W/A/S/D)")
		var parts: PackedStringArray = PackedStringArray()
		for i in _sequence.size():
			if i < _seq_cursor:
				parts.append("[%s]" % _sequence[i])
			elif i == _seq_cursor:
				parts.append(">%s<" % _sequence[i])
			else:
				parts.append(" %s " % _sequence[i])
		_seq_lbl.text = "   ".join(parts)
	elif _phase == "frequency":
		_phase_lbl.text = _round_text(("tap LOCK" if GameSettings.touch else "press [Space]") + " while the needle is in the green band")
		_seq_lbl.text = "CARRIER LOCK"
	elif _phase == "success":
		_phase_lbl.text = "All 3 rounds done. The hack is complete."
		_seq_lbl.text = "ACCESS GRANTED"
	else:
		_phase_lbl.text = "Out of time. Try again when you are ready."
		_seq_lbl.text = "DISCONNECTED"


func _round_text(todo: String) -> String:
	return ("MISTAKE, BACK TO " if _error_t > 0.0 else "") + "ROUND %d OF %d: %s" % [_stage_idx + 1, _total_stages, todo]


func _append_log(line: String) -> void:
	_boot_lines.append(line)
	if _boot_lines.size() > 14:
		_boot_lines.remove_at(0)
	if _log_lbl != null:
		_log_lbl.text = "\n".join(_boot_lines)


# _input, so a button that was clicked before can't swallow Space or the arrow keys
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or get_tree().paused:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc: int = (event as InputEventKey).physical_keycode
	if kc == KEY_SPACE:
		_continue()
		get_viewport().set_input_as_handled()
	elif _phase == "sequence":
		var map_k: String = ""
		match kc:
			KEY_W, KEY_UP: map_k = "W"
			KEY_A, KEY_LEFT: map_k = "A"
			KEY_S, KEY_DOWN: map_k = "S"
			KEY_D, KEY_RIGHT: map_k = "D"
		if map_k != "":
			submit_sequence_key(map_k)
			get_viewport().set_input_as_handled()


# Space: the next step, whatever that is right now
func _continue() -> void:
	match _phase:
		"frequency": attempt_frequency_lock()
		"success": closed.emit()
		"idle", "failed": start_slice()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or get_tree().paused:
		return
	_anim_t += delta
	if _error_t > 0.0:
		_error_t -= delta
		if _error_t <= 0.0:
			_sync_controls_for_phase()
	_phase_lbl.add_theme_color_override("font_color", FrontierTheme.COL_ERR if _error_t > 0.0 else FrontierTheme.COL_INK)
	if _phase in ["sequence", "frequency"]:
		_time_remaining = maxf(0.0, _time_remaining - delta)
		if _timer_bar != null:
			_timer_bar.value = _time_remaining
		if _time_remaining <= 0.0:
			_fail_slice("Out of time.")
		if _phase == "frequency":
			var spd: float = float(_params.get("cursor_speed", 1.0))
			_cursor_pos += _cursor_dir * spd * delta
			if _cursor_pos >= 1.0:
				_cursor_pos = 1.0
				_cursor_dir = -1.0
			elif _cursor_pos <= 0.0:
				_cursor_pos = 0.0
				_cursor_dir = 1.0
	if _crt != null:
		_crt.queue_redraw()


func _draw_crt() -> void:
	var sz: Vector2 = _crt.size
	if sz.x < 20.0 or sz.y < 20.0:
		return

	# Subtle scanlines & framing grid
	for y in range(0, int(sz.y), 6):
		_crt.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.10, 0.36, 0.24, 0.14), 1.0)
	for x in range(0, int(sz.x), 36):
		_crt.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.14, 0.44, 0.30, 0.12), 1.0)

	# Node routing diagram at top third
	var n_nodes: int = _total_stages
	var ny: float = sz.y * 0.24
	for i in n_nodes:
		var nx: float = lerpf(44.0, sz.x - 44.0, float(i) / float(maxi(1, n_nodes - 1)))
		if i < n_nodes - 1:
			var nx2: float = lerpf(44.0, sz.x - 44.0, float(i + 1) / float(maxi(1, n_nodes - 1)))
			var line_col: Color = COL_PHOSPHOR if (_phase == "success" or i < _stage_idx) else COL_PHOSPHOR_DIM
			_crt.draw_line(Vector2(nx, ny), Vector2(nx2, ny), line_col, 2.2)
		var filled: bool = (_phase == "success" or i < _stage_idx)
		var active: bool = (_phase in ["sequence", "frequency"] and i == _stage_idx)
		var ncol: Color = COL_PHOSPHOR if (filled or active) else COL_PHOSPHOR_DIM
		_crt.draw_circle(Vector2(nx, ny), 10.0 if active else 7.5, ncol if filled else Color(0.03, 0.08, 0.06, 1.0))
		_crt.draw_arc(Vector2(nx, ny), 11.0 if active else 8.0, 0.0, TAU, 16, ncol, 2.0)

	# Live carrier waveform
	var wy: float = sz.y * 0.56
	var amp: float = 28.0 if _phase == "frequency" else (18.0 if _phase == "sequence" else 11.0)
	var freq: float = 0.042 if _phase == "frequency" else 0.028
	var pts := PackedVector2Array()
	var steps: int = 64
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var x: float = lerpf(20.0, sz.x - 20.0, t)
		var y: float = wy + sin(x * freq + _anim_t * 5.2) * amp * (0.65 + 0.35 * cos(t * PI * 3.0 - _anim_t * 2.1))
		pts.append(Vector2(x, y))
	_crt.draw_polyline(pts, COL_PHOSPHOR if _phase != "failed" and _error_t <= 0.0 else FrontierTheme.COL_ERR, 2.2)

	# Frequency lock bar at bottom quarter
	var bar_x0: float = 28.0
	var bar_w: float = sz.x - 56.0
	var bar_y: float = sz.y * 0.80
	var bar_h: float = 22.0
	_crt.draw_rect(Rect2(bar_x0, bar_y, bar_w, bar_h), Color(0.06, 0.14, 0.11, 0.92), true)
	_crt.draw_rect(Rect2(bar_x0, bar_y, bar_w, bar_h), COL_PHOSPHOR_DIM, false, 1.4)

	var zone_x0: float = bar_x0 + clampf(_lock_center - _lock_half_w, 0.0, 1.0) * bar_w
	var zone_w: float = clampf(_lock_half_w * 2.0, 0.04, 1.0) * bar_w
	_crt.draw_rect(Rect2(zone_x0, bar_y + 2.0, zone_w, bar_h - 4.0), Color(0.28, 0.96, 0.56, 0.42), true)

	var cx: float = bar_x0 + clampf(_cursor_pos, 0.0, 1.0) * bar_w
	_crt.draw_line(Vector2(cx, bar_y - 6.0), Vector2(cx, bar_y + bar_h + 6.0), FrontierTheme.COL_BRASS_BRIGHT, 3.0)
