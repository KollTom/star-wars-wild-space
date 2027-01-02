class_name BountyVendorUI
extends PanelContainer

# Market stalls and brokers. The Bounty Guild board is BountyBoardUI.

signal closed()
signal droid_purchased()

const PORTABLE_DROID_PRICE: int = 1800
signal heat_bribe_requested()
signal ship_purchased(ship_id: String)
signal vehicle_purchased(vehicle_id: String)

const COL_BG := FrontierTheme.COL_BG_DEEP
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED

const BUY_PRICES: Dictionary = {
	"durasteel": 60,
	"circuits": 95,
	"tibanna": 130,
}
const SELL_PRICES: Dictionary = {
	"durasteel": 15,
	"circuits": 24,
	"tibanna": 33,
	"beskar": 85,
	"kyber": 120,
}

# What the traders in the camps on Kessara have: id, name, what it is, price. Dearer than town, which is a long way off.
const CAMP_GOODS: Array = [
	["jerky", "Spiced Bantha Jerky", "+15% stamina regen for 3 min", 105],
	["milk", "Blue Milk", "Gradual HP regen (+4 HP/s, 45s)", 125],
	["fodder", "Beast Fodder", "For big animals: tame one with three meals", 70],
	["durasteel", "Durasteel", "a plate the sand gave back", 70],
	["circuits", "Circuits", "dry, and wrapped in hide", 110],
]
const CAMP_PAYS := 0.5  # of SELL_PRICES; the stall in town pays 0.6, the Jawas 0.72

# Curated broker stock so most ships & speeders remain earned via missions
const SHOP_VEHICLES: PackedStringArray = ["landspeeder_x34"]
const SHOP_SHIPS: PackedStringArray = ["tie_ln", "delta7", "uwing"]

var _title_lbl: Label
var _sub_lbl: Label
var _list_scroll: ScrollContainer
var _list_box: VBoxContainer
var _hero_ref: HeroController
var _mode: String = "vendor"


func _ready() -> void:
	custom_minimum_size = Vector2(520, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, true, 22, 18)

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
	FrontierTheme.apply_button(cb, false, 12, 6)
	cb.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	head.add_child(cb)
	v.add_child(FrontierTheme.make_ornate_divider())

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	v.add_child(_sub_lbl)

	_list_scroll = ScrollContainer.new()
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.custom_minimum_size = Vector2(0, 0)
	v.add_child(_list_scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_list_box)


func open_vendor(hero: HeroController) -> void:
	_mode = "vendor"
	_hero_ref = hero
	_title_lbl.text = "Alloy & Parts Stall"
	visible = true
	_refresh()


func open_munitions_stall(hero: HeroController) -> void:
	_mode = "munitions_stall"
	_hero_ref = hero
	_title_lbl.text = "Munitions & Grenade Quartermaster"
	visible = true
	_refresh()


func open_food_stall(hero: HeroController) -> void:
	_mode = "food_stall"
	_hero_ref = hero
	_title_lbl.text = "Cantina & Food Stall"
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


func open_shipyard_broker(hero: HeroController) -> void:
	_mode = "shipyard_broker"
	_hero_ref = hero
	_title_lbl.text = "Shipyard & Speeder Broker"
	visible = true
	_refresh()


func open_jawa_trade(hero: HeroController) -> void:
	_mode = "jawa_trade"
	_hero_ref = hero
	_title_lbl.text = "Jawa Scrap Trade"
	visible = true
	_refresh()


func open_camp_trade(hero: HeroController) -> void:
	_mode = "camp_trade"
	_hero_ref = hero
	_title_lbl.text = "Camp Trader"
	visible = true
	_refresh()


func _buy_droid(price: int) -> void:
	_hero_ref.stats.credits -= price
	_hero_ref.add_item_to_inventory({"name": "Portable Repair Droid", "category": "device", "tool": "repair_droid", "stats_summary": "Helps when you repair a ship"})
	GameEvents.resources_changed.emit(_hero_ref.stats.resources.duplicate(true), _hero_ref.stats.credits)
	GameEvents.toast_message.emit("The repair droid is in your inventory")


static func buy_grenade_pack(hero: HeroController, kind: String, qty: int, cost: int) -> Dictionary:
	if hero == null or hero.stats == null:
		return {"ok": false, "reason": "No hero"}
	var st: HeroStats = hero.stats
	if st.credits < cost:
		return {"ok": false, "reason": "Not enough credits"}
	if hero.grenade_count >= hero.max_grenades:
		return {"ok": false, "reason": "Grenade belt already full"}
	st.credits -= cost
	var new_count: int = hero.refill_grenades(kind, qty)
	GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
	return {"ok": true, "grenade_count": new_count, "credits": st.credits}


static func buy_vehicle(hero: HeroController, vehicle_id: String) -> Dictionary:
	if hero == null or hero.stats == null:
		return {"ok": false, "reason": "No hero"}
	if not VehicleCatalog.VEHICLES.has(vehicle_id):
		return {"ok": false, "reason": "Unknown speeder"}
	var st: HeroStats = hero.stats
	if st.owns_vehicle(vehicle_id):
		return {"ok": false, "reason": "Already owned"}
	var spec: Dictionary = VehicleCatalog.get_spec(vehicle_id)
	var price: int = int(spec.get("price", 650))
	if st.credits < price:
		return {"ok": false, "reason": "Not enough credits"}
	st.credits -= price
	st.unlock_vehicle(vehicle_id)
	if st.selected_speeder == "":
		st.selected_speeder = vehicle_id
	hero.commit_hero_progress()
	GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
	return {"ok": true, "vehicle_id": vehicle_id, "price": price, "credits": st.credits}


static func buy_ship(hero: HeroController, ship_id: String) -> Dictionary:
	if hero == null or hero.stats == null:
		return {"ok": false, "reason": "No hero"}
	if not ShipCatalog.SHIPS.has(ship_id):
		return {"ok": false, "reason": "Unknown starship"}
	var spec: Dictionary = ShipCatalog.get_spec(ship_id)
	if bool(spec.get("capital_class", false)) or bool(spec.get("mission_only", false)):
		return {"ok": false, "reason": "Capital ships are earned strictly via boarding missions"}
	var st: HeroStats = hero.stats
	if st.owns_ship(ship_id):
		return {"ok": false, "reason": "Already owned"}
	var price: int = int(spec.get("price", 2400))
	if st.credits < price:
		return {"ok": false, "reason": "Not enough credits"}
	st.credits -= price
	st.unlock_ship(ship_id)
	if hero.equipped_ship_id == "":
		hero.equipped_ship_id = ship_id
	hero.commit_hero_progress()
	GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
	return {"ok": true, "ship_id": ship_id, "price": price, "credits": st.credits}


func _refresh() -> void:
	for ch in _list_box.get_children():
		ch.queue_free()
	if _list_scroll != null:
		_list_scroll.custom_minimum_size = Vector2(0, 320 if _mode in ["shipyard_broker", "munitions_stall", "jawa_trade", "camp_trade"] else 210)
	if _mode == "vendor" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — common industrial materials only. Rare Beskar & Kyber must be mined, salvaged, or earned." % st.credits
		for mat_key in ["durasteel", "circuits", "tibanna", "beskar", "kyber"]:
			var sell_p: int = int(round(float(int(SELL_PRICES[mat_key])) * 0.6))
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
			if BUY_PRICES.has(mk):
				var price: int = int(BUY_PRICES[mk])
				var b_buy := Button.new()
				b_buy.text = "Buy (%d cr)" % price
				b_buy.disabled = st.credits < price
				b_buy.pressed.connect(func() -> void:
					if st.credits >= price:
						st.credits -= price
						_hero_ref.grant_reward(0, 0, {mk: 1}, "vendor")
						_refresh())
				row.add_child(b_buy)
			else:
				var rare_l := Label.new()
				rare_l.text = "Salvage only"
				rare_l.add_theme_font_size_override("font_size", 11)
				rare_l.add_theme_color_override("font_color", COL_MUTED)
				row.add_child(rare_l)
			var b_sell := Button.new()
			b_sell.text = "Sell (+%d cr)" % sell_p
			b_sell.disabled = have <= 0
			b_sell.pressed.connect(func() -> void:
				if int(st.resources.get(mk, 0)) > 0:
					st.resources[mk] = int(st.resources.get(mk, 0)) - 1
					st.credits += sell_p
					_hero_ref.commit_hero_progress()
					GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
					_refresh())
			row.add_child(b_sell)

	elif _mode == "jawa_trade" and _hero_ref != null and _hero_ref.stats != null:
		_list_jawa_goods()

	elif _mode == "camp_trade" and _hero_ref != null and _hero_ref.stats != null:
		_list_camp_goods()

	elif _mode == "munitions_stall" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr  ·  Grenades: %d/%d — ordnance packs, power cells & starter schematics." % [st.credits, _hero_ref.grenade_count, _hero_ref.max_grenades]
		for g_item in [
			["Thermal Detonator Pack (+2)", "Refills 2 Thermal Detonators", 160, "thermal"],
			["Ion EMP Grenade Pack (+2)", "Refills 2 Ion EMP Grenades", 210, "ion_emp"],
			["Cryo Concussion Pack (+2)", "Refills 2 Cryo Charges", 230, "cryo"],
		]:
			var g_title: String = str(g_item[0])
			var g_kind: String = str(g_item[3])
			var g_cost: int = int(g_item[2])
			_add_action_row(g_title, str(g_item[1]), g_cost, st.credits >= g_cost and _hero_ref.grenade_count < _hero_ref.max_grenades, func() -> void:
				var res: Dictionary = BountyVendorUI.buy_grenade_pack(_hero_ref, g_kind, 2, g_cost)
				if bool(res.get("ok", false)):
					GameEvents.toast_message.emit("Resupplied %s (%d/%d)" % [g_title, int(res["grenade_count"]), _hero_ref.max_grenades])
				_refresh())
		_add_action_row("Weapon Power Cell Bundle", "+2 Tibanna, +1 Circuits", 320, st.credits >= 320, func() -> void:
			st.credits -= 320
			_hero_ref.grant_reward(0, 0, {"tibanna": 2, "circuits": 1}, "munitions")
			GameEvents.toast_message.emit("Acquired Power Cell Bundle (+2 Tibanna, +1 Circuits)")
			_refresh())
		for s_item in [
			["dl44_pistol", "Schematic: DL-44 Heavy Blaster", 600],
			["thermal_detonator", "Schematic: Thermal Detonator", 700],
			["scout_visor", "Schematic: Frontier Scout Helmet", 900],
			["grappling_hook", "Schematic: Grappling Hook", 1100],
			["frontier_rig", "Schematic: Frontier Exile Rig", 1400],
		]:
			var sid: String = str(s_item[0])
			var stitle: String = str(s_item[1])
			var scost: int = int(s_item[2])
			var owned_s: bool = st.owns_schematic(sid)
			_add_action_row(stitle, "Unlocked in Studio" if owned_s else "Unlocks Fabrication Schematic", 0 if owned_s else scost, (not owned_s) and st.credits >= scost, func() -> void:
				if st.owns_schematic(sid) or st.credits < scost:
					return
				st.credits -= scost
				st.unlock_schematic(sid)
				_hero_ref.commit_hero_progress()
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				GameEvents.toast_message.emit("Unlocked %s!" % stitle)
				_refresh(), "Owned" if owned_s else "")

	elif _mode == "food_stall" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — rations go in your inventory; eat them there when you need them." % st.credits
		for item in [
			["Spiced Bantha Jerky", "+15% stamina regen for 3 min", 90, "jerky"],
			["Blue Milk", "Gradual HP regen (+4 HP/s, 45s)", 110, "milk"],
			["Bacta Stimpack", "Instant 100% HP heal", 320, "bacta"],
			["Beast Fodder", "For big animals: tame one with three meals", 60, "fodder"],
		]:
			_add_action_row(str(item[0]), str(item[1]), int(item[2]), st.credits >= int(item[2]), func() -> void:
				st.credits -= int(item[2])
				_hero_ref.add_item_to_inventory({"name": str(item[0]), "category": "food", "food": str(item[3]), "stats_summary": str(item[1])})
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				GameEvents.toast_message.emit("%s packed in your inventory" % str(item[0]))
				_refresh())
	elif _mode == "black_market" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr  ·  Slicer Spikes: %d — Imperial Heat wipes & illicit schematics." % [st.credits, st.slicer_spikes]
		_add_action_row("Imperial Heat Wipe", "Scrubs all active Imperial Heat", 450, st.credits >= 450, func() -> void:
			st.credits -= 450
			heat_bribe_requested.emit()
			_hero_ref.commit_hero_progress()
			GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
			GameEvents.toast_message.emit("Imperial logs wiped — Heat cleared!")
			_refresh())
		_add_action_row("Encrypted Slicer Spike", "Extends Hacking Terminal time windows", 350, st.credits >= 350, func() -> void:
			st.credits -= 350
			st.slicer_spikes += 1
			_hero_ref.commit_hero_progress()
			GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
			GameEvents.toast_message.emit("Purchased Slicer Spike (Owned: %d)" % st.slicer_spikes)
			_refresh())
		for bm_item in [
			["cryo_concussion", "Illicit Schematic: Cryo Concussion", 2500],
			["e11s_carbine", "Illicit Schematic: E-11S Carbine", 4200],
			["dlt19x_sniper", "Illicit Schematic: DLT-19X Sniper", 9000],
			["z6_repeater", "Illicit Schematic: Z-6 Rotary Blaster", 18000],
		]:
			var bmid: String = str(bm_item[0])
			var bmtitle: String = str(bm_item[1])
			var bmcost: int = int(bm_item[2])
			var bm_owned: bool = st.owns_schematic(bmid)
			_add_action_row(bmtitle, "Unlocked in Studio" if bm_owned else "Unlocks rare Fabrication Schematic", 0 if bm_owned else bmcost, (not bm_owned) and st.credits >= bmcost, func() -> void:
				if st.owns_schematic(bmid) or st.credits < bmcost:
					return
				st.credits -= bmcost
				st.unlock_schematic(bmid)
				_hero_ref.commit_hero_progress()
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				GameEvents.toast_message.emit("Acquired %s!" % bmtitle)
				_refresh(), "Owned" if bm_owned else "")
	elif _mode == "curio_stall" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — shrine coordinates, crystal rumors & Force artifact exchanges (manuals unlock automatically)." % st.credits
		var lore_read: bool = st.seen_studio_guides.has("lore_holocron_kessara")
		var has_kyber: bool = int(st.resources.get("kyber", 0)) >= 1
		_add_action_row("Ancient Holocron Fragment", "Force artifact study (1 Kyber) — unlocks Lightsaber schematic" if not lore_read else "Already studied", 0, (not lore_read) and has_kyber, func() -> void:
			if st.seen_studio_guides.has("lore_holocron_kessara") or int(st.resources.get("kyber", 0)) < 1:
				return
			st.resources["kyber"] = int(st.resources.get("kyber", 0)) - 1
			st.seen_studio_guides.append("lore_holocron_kessara")
			if not st.discovered_lore.has("shrine_kessara"):
				st.discovered_lore.append("shrine_kessara")
			if st.has_force_access():
				st.unlock_schematic("exile_saber")
			_hero_ref.grant_reward(120, 0, {}, "curio_lore")
			GameEvents.dialogue_requested.emit("Relic Trader", "Curio Stall", PackedStringArray([
				"The crystal inside flickers faintly as your hand nears it.",
				"An etched star-line points north beyond Mos Vespera — to the Whispering Slot Canyon shrine.",
			]))
			_refresh(), "Studied" if lore_read else "Offer 1 Kyber")
		_add_action_row("Kessara Shrine Coordinates", "Free rumor: Whispering Slot Canyon", 0, true, func() -> void:
			if not st.discovered_lore.has("shrine_kessara"):
				st.discovered_lore.append("shrine_kessara")
			_hero_ref.commit_hero_progress()
			GameEvents.dialogue_requested.emit("Relic Trader", "Curio Stall", PackedStringArray([
				"Follow the northern cairn road straight past the canyon arch.",
				"The ancient Force Shrine stands in the Whispering Slot Canyon.",
			]))
			_refresh())
		_add_action_row("Ignis & Virelia Shrine Rumors", "Free coordinates to off-world shrines", 0, true, func() -> void:
			for lk in ["shrine_ignis", "shrine_virelia"]:
				if not st.discovered_lore.has(lk):
					st.discovered_lore.append(lk)
			_hero_ref.commit_hero_progress()
			GameEvents.dialogue_requested.emit("Relic Trader", "Curio Stall", PackedStringArray([
				"On Ignis Prime, seek the Obsidian Shrine beyond Cinderforge Citadel.",
				"On Virelia, follow the mist path to the Sylvan Spire Sanctuary shrine.",
			]))
			_refresh())
	elif _mode == "shipyard_broker" and _hero_ref != null and _hero_ref.stats != null:
		var st: HeroStats = _hero_ref.stats
		_sub_lbl.text = "Credits: %d cr — speeders & mid-tier starships. Capital Ships & Death Star require boarding missions." % st.credits
		var has_droid: bool = _hero_ref.has_tool("repair_droid")
		_add_action_row("Portable Repair Droid", "Repairs any ship you land next to, and any ship with room to carry it", 0 if has_droid else PORTABLE_DROID_PRICE, (not has_droid) and st.credits >= PORTABLE_DROID_PRICE, func() -> void:
			if st.credits < PORTABLE_DROID_PRICE or _hero_ref.has_tool("repair_droid"):
				return
			_buy_droid(PORTABLE_DROID_PRICE)
			_refresh(), "Owned" if has_droid else "")
		var hdr_v := Label.new()
		hdr_v.text = "Repulsor Speeders"
		hdr_v.add_theme_font_size_override("font_size", 11)
		hdr_v.add_theme_color_override("font_color", COL_ACCENT)
		_list_box.add_child(hdr_v)
		for vid in SHOP_VEHICLES:
			var v_id: String = str(vid)
			if not VehicleCatalog.VEHICLES.has(v_id):
				continue
			var vspec: Dictionary = VehicleCatalog.get_spec(v_id)
			var vprice: int = int(vspec.get("price", 650))
			var vowned: bool = st.owns_vehicle(v_id)
			_add_action_row(str(vspec["name"]), "%s · %.0f m/s" % [str(vspec["class_label"]), float(vspec["max_speed"])], 0 if vowned else vprice, (not vowned) and st.credits >= vprice, func() -> void:
				var vr: Dictionary = BountyVendorUI.buy_vehicle(_hero_ref, v_id)
				if bool(vr.get("ok", false)):
					GameEvents.toast_message.emit("Purchased %s!" % str(vspec["name"]))
					vehicle_purchased.emit(v_id)
				_refresh(), "Owned" if vowned else "")
		var hdr_s := Label.new()
		hdr_s.text = "Starships & Freighters"
		hdr_s.add_theme_font_size_override("font_size", 11)
		hdr_s.add_theme_color_override("font_color", COL_ACCENT)
		_list_box.add_child(hdr_s)
		for sid in SHOP_SHIPS:
			var s_id: String = str(sid)
			if not ShipCatalog.SHIPS.has(s_id):
				continue
			var sspec: Dictionary = ShipCatalog.get_spec(s_id)
			if bool(sspec.get("capital_class", false)) or bool(sspec.get("mission_only", false)):
				continue
			var sprice: int = int(sspec.get("price", 2400))
			var sowned: bool = st.owns_ship(s_id)
			_add_action_row(str(sspec["name"]), "%s · %.0f m/s" % [str(sspec["class_label"]), float(sspec["speed"])], 0 if sowned else sprice, (not sowned) and st.credits >= sprice, func() -> void:
				var sr: Dictionary = BountyVendorUI.buy_ship(_hero_ref, s_id)
				if bool(sr.get("ok", false)):
					GameEvents.toast_message.emit("Purchased %s!" % str(sspec["name"]))
					ship_purchased.emit(s_id)
				_refresh(), "Owned" if sowned else "")


# The Jawas pay a little more than the stall in town and have a few cheap things, but never the same ones for long
func _list_jawa_goods() -> void:
	var st: HeroStats = _hero_ref.stats
	_sub_lbl.text = "Credits: %d cr — no questions about where it is from. New goods every few hours." % st.credits
	var left: int = JawaKeeper.bags_left(st)
	_add_action_row("Bag of scrap", "Tikkit does not know what is in it either (%d left)" % left, 70, left > 0 and st.credits >= 70, func() -> void:
		st.credits -= 70
		var found: Dictionary = JawaKeeper.open_bag(_hero_ref)
		GameEvents.toast_message.emit("In the bag: %s" % ", ".join(found.keys().map(func(k: String) -> String: return "%d %s" % [found[k], k.capitalize()])))
		_refresh())
	for g: Array in JawaKeeper.offers():
		var id: String = g[0]
		var price: int = g[3]
		var can: bool = st.credits >= price
		if id == "ion_emp":
			can = can and _hero_ref.grenade_count < _hero_ref.max_grenades
		var has: bool = id == "droid" and _hero_ref.has_tool("repair_droid")
		_add_action_row(g[1], g[2], price, can and not has, func() -> void:
			match id:
				"ion_emp":
					BountyVendorUI.buy_grenade_pack(_hero_ref, id, 1, price)
				"droid":
					_buy_droid(price)
				"spike":
					st.credits -= price
					st.slicer_spikes += 1
					_hero_ref.grant_reward(0)
				"fodder":
					st.credits -= price
					_hero_ref.add_item_to_inventory({"name": "Beast Fodder", "category": "food", "food": "fodder", "stats_summary": "For big animals: tame one with three meals"})
				_:
					st.credits -= price
					_hero_ref.grant_reward(0, 0, {id: 2 if id == "durasteel" else 1}, "jawas")
			GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
			_refresh(), "Owned" if has else "")
	_list_sales(0.72)


func _list_camp_goods() -> void:
	var st: HeroStats = _hero_ref.stats
	_sub_lbl.text = "Credits: %d cr — the town is cheaper, but the town is not here." % st.credits
	for g: Array in CAMP_GOODS:
		var id: String = g[0]
		var price: int = g[3]
		_add_action_row(g[1], g[2], price, st.credits >= price, func() -> void:
			st.credits -= price
			if SELL_PRICES.has(id):
				_hero_ref.grant_reward(0, 0, {id: 1}, "camp")
			else:
				_hero_ref.add_item_to_inventory({"name": g[1], "category": "food", "food": id, "stats_summary": g[2]})
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				GameEvents.toast_message.emit("%s packed in your inventory" % g[1])
			_refresh())
	_list_sales(CAMP_PAYS)


# A row for each material the hero can sell; share: what this trader pays of SELL_PRICES
func _list_sales(share: float) -> void:
	var st: HeroStats = _hero_ref.stats
	for mat_key: String in SELL_PRICES:
		var have: int = int(st.resources.get(mat_key, 0))
		var pay: int = roundi(int(SELL_PRICES[mat_key]) * share)
		_add_action_row("Your %s" % mat_key.capitalize(), "you have %d" % have, 0, have > 0, func() -> void:
			st.resources[mat_key] = have - 1
			st.credits += pay
			_hero_ref.commit_hero_progress()
			GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
			_refresh(), "Sell (+%d cr)" % pay)


func _add_action_row(title_txt: String, desc_txt: String, cost: int, enabled: bool, on_buy: Callable, custom_btn_text: String = "") -> void:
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
	if custom_btn_text != "":
		btn.text = custom_btn_text
	else:
		btn.text = ("Buy (%d cr)" % cost) if cost > 0 else "Ask"
	btn.disabled = not enabled
	btn.pressed.connect(on_buy)
	row.add_child(btn)
