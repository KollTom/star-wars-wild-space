class_name BountyVendorUI
extends PanelContainer

# Dual-mode /unslop modal: Bounty Guild Board AND Frontier Supply Vendor.

signal closed()
signal droid_purchased()
signal heat_bribe_requested()

const COL_BG := Color(0.075, 0.070, 0.064, 0.98)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)

const PRICES: Dictionary = {
	"durasteel": 15,
	"circuits": 25,
	"tibanna": 35,
	"beskar": 85,
	"kyber": 120,
}

var _title_lbl: Label
var _sub_lbl: Label
var _list_box: VBoxContainer
var _hero_ref: HeroController
var _bounty_ref: BountySystem
var _mode: String = "bounties"


func _ready() -> void:
	custom_minimum_size = Vector2(520, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG
	sb.border_color = COL_ACCENT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", COL_ACCENT)
	head.add_child(_title_lbl)
	var cb := Button.new()
	cb.text = "Close [Esc]"
	cb.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	head.add_child(cb)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_sub_lbl)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	v.add_child(_list_box)


func open_bounties(hero: HeroController, bsys: BountySystem) -> void:
	_mode = "bounties"
	_hero_ref = hero
	_bounty_ref = bsys
	_title_lbl.text = "Bounty Guild Board"
	visible = true
	_refresh()


func open_vendor(hero: HeroController) -> void:
	_mode = "vendor"
	_hero_ref = hero
	_title_lbl.text = "Frontier Alloy & Parts Stall"
	visible = true
	_refresh()


func open_food_stall(hero: HeroController) -> void:
	_mode = "food_stall"
	_hero_ref = hero
	_title_lbl.text = "Spice & Rations Food Stall"
	visible = true
	_refresh()


func open_black_market(hero: HeroController) -> void:
	_mode = "black_market"
	_hero_ref = hero
	_title_lbl.text = "Black-Market Slicer Booth"
	visible = true
	_refresh()


func open_curio_stall(hero: HeroController) -> void:
	_mode = "curio_stall"
	_hero_ref = hero
	_title_lbl.text = "Relic & Curio Trader"
	visible = true
	_refresh()


func _refresh() -> void:
	for ch in _list_box.get_children():
		ch.queue_free()
	if _mode == "bounties" and _bounty_ref != null:
		var act: Dictionary = _bounty_ref.get_active_bounty()
		if not act.is_empty():
			_sub_lbl.text = "Active: %s (%d/%d on %s)" % [str(act["title"]), int(act["progress"]), int(act["target_count"]), str(act["planet_label"])]
			var ab := Button.new()
			ab.text = "Abandon active bounty"
			ab.pressed.connect(func() -> void:
				_bounty_ref.abandon_bounty()
				if _hero_ref != null:
					_hero_ref.stats.active_bounty = {}
					_hero_ref.commit_hero_progress()
				_refresh())
			_list_box.add_child(ab)
		else:
			_sub_lbl.text = "Select a contract across Kessara, Ignis Prime, Virelia, or Orbit:"
		for c in _bounty_ref.get_available_contracts():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			_list_box.add_child(row)
			var info := Label.new()
			info.text = "%s [%s] — %d cr · %d XP\n%s" % [str(c["title"]), str(c["planet_label"]), int(c["credits"]), int(c["xp"]), str(c["desc"])]
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_font_size_override("font_size", 11)
			info.add_theme_color_override("font_color", COL_INK)
			row.add_child(info)
			var cid: String = str(c["id"])
			var btn := Button.new()
			btn.text = "Accept"
			btn.custom_minimum_size = Vector2(74, 30)
			btn.pressed.connect(func() -> void:
				var accepted: Dictionary = _bounty_ref.accept_contract(cid)
				if _hero_ref != null:
					_hero_ref.stats.active_bounty = accepted
					_hero_ref.commit_hero_progress()
				GameEvents.toast_message.emit("Accepted bounty: %s" % str(accepted.get("title", "")))
				_refresh())
			row.add_child(btn)
	elif _mode == "vendor" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — buy alloys/crystals or sell spare salvage (60%% value)." % st.credits
		for mat_key in ["durasteel", "circuits", "tibanna", "beskar", "kyber"]:
			var price: int = int(PRICES[mat_key])
			var sell_p: int = int(round(float(price) * 0.6))
			var have: int = int(st.resources.get(mat_key, 0))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_list_box.add_child(row)
			var lbl := Label.new()
			lbl.text = "%s (Owned: %d)" % [mat_key.capitalize(), have]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", COL_INK)
			row.add_child(lbl)
			var mk: String = mat_key
			var b_buy := Button.new()
			b_buy.text = "Buy (%d cr)" % price
			b_buy.disabled = st.credits < price
			b_buy.pressed.connect(func() -> void:
				if st.credits >= price:
					st.credits -= price
					_hero_ref.grant_reward(0, 0, {mk: 1}, "vendor")
					_refresh())
			row.add_child(b_buy)
			var b_sell := Button.new()
			b_sell.text = "Sell (+%d cr)" % sell_p
			b_sell.disabled = have <= 0
			b_sell.pressed.connect(func() -> void:
				if int(st.resources.get(mk, 0)) > 0:
					st.resources[mk] = int(st.resources[mk]) - 1
					st.credits += sell_p
					_hero_ref.commit_hero_progress()
					GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
					_refresh())
			row.add_child(b_sell)

		var d_row := HBoxContainer.new()
		_list_box.add_child(d_row)
		var dlbl := Label.new()
		dlbl.text = "BD-7 Companion Droid (scans ore + stuns raiders)"
		dlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dlbl.add_theme_font_size_override("font_size", 12)
		dlbl.add_theme_color_override("font_color", COL_ACCENT)
		d_row.add_child(dlbl)
		var dbtn := Button.new()
		dbtn.text = "Owned" if st.has_companion_droid else "Buy (180 cr)"
		dbtn.disabled = st.has_companion_droid or st.credits < 180
		dbtn.pressed.connect(func() -> void:
			if st.credits >= 180 and not st.has_companion_droid:
				st.credits -= 180
				st.has_companion_droid = true
				_hero_ref.commit_hero_progress()
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				droid_purchased.emit()
				GameEvents.toast_message.emit("BD-7 Companion Droid deployed!")
				_refresh())
		d_row.add_child(dbtn)
	elif _mode == "food_stall" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — hot frontier rations & healing drinks." % st.credits
		for item in [
			["Blue Milk Cup", "+40 HP refresh", 20, "milk"],
			["Spiced Bantha Jerky", "Refills stamina & energy", 18, "jerky"],
			["Bacta Stimpack", "Restores 100% HP immediately", 45, "bacta"],
		]:
			_add_action_row(str(item[0]), str(item[1]), int(item[2]), st.credits >= int(item[2]), func() -> void:
				st.credits -= int(item[2])
				match str(item[3]):
					"milk": _hero_ref.health.heal(40.0)
					"jerky": _hero_ref.stamina = _hero_ref.max_stamina
					"bacta": _hero_ref.health.reset()
				_hero_ref.commit_hero_progress()
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				GameEvents.toast_message.emit("Enjoyed %s!" % str(item[0]))
				_refresh())
	elif _mode == "black_market" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — discreet off-ledger goods & Imperial patrol bribes." % st.credits
		_add_action_row("Bribe Imperial Patrol", "Scrubs all active Imperial Heat", 65, st.credits >= 65, func() -> void:
			st.credits -= 65
			heat_bribe_requested.emit()
			_hero_ref.commit_hero_progress()
			GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
			GameEvents.toast_message.emit("Imperial logs wiped — Heat cleared!")
			_refresh())
		_add_action_row("Smuggled Kyber Shard", "+1 Kyber crystal (unlocks Studio recipes)", 110, st.credits >= 110, func() -> void:
			st.credits -= 110
			_hero_ref.grant_reward(0, 0, {"kyber": 1}, "black_market")
			_refresh())
		_add_action_row("Bounty Beskar Ingot", "+2 Beskar ingots", 140, st.credits >= 140, func() -> void:
			st.credits -= 140
			_hero_ref.grant_reward(0, 0, {"beskar": 2}, "black_market")
			_refresh())
	elif _mode == "curio_stall" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — ancient Outer Rim charts & Force lore." % st.credits
		_add_action_row("Ancient Holocron Fragment", "+220 XP study insight", 55, st.credits >= 55, func() -> void:
			st.credits -= 55
			_hero_ref.grant_reward(220, 0, {}, "curio")
			GameEvents.toast_message.emit("Studied Holocron fragment (+220 XP)")
			_refresh())
		_add_action_row("Kessara Shrine Chart", "Marks the Whispering Sanctuary (far North)", 0, true, func() -> void:
			GameEvents.toast_message.emit("Force Shrine lies far north in Whispering Slot Canyon (Z -480)!")
			_refresh())


func _add_action_row(title_txt: String, desc_txt: String, cost: int, enabled: bool, on_buy: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list_box.add_child(row)
	var lbl := Label.new()
	lbl.text = "%s — %s" % [title_txt, desc_txt]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COL_INK)
	row.add_child(lbl)
	var btn := Button.new()
	btn.text = ("Buy (%d cr)" % cost) if cost > 0 else "Ask"
	btn.disabled = not enabled
	btn.pressed.connect(on_buy)
	row.add_child(btn)
