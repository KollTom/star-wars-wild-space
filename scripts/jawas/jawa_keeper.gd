class_name JawaKeeper
extends Node

# What a hero can do with the Jawas: search their containers, talk and trade with the chief, use the lever at the ramp
# and the horn. The crawler itself and the crew live in CrawlerMind, thefts in HeistMind.

const SEARCH_TIME := 2.6
const PEACE := 150  # credits that make them forget a theft
const OFFERS_CHANGE := 6.0 * 3600.0
const BAGS := 3     # scrap bags per OFFERS_CHANGE

# What the containers hold: name, credits, materials, chances of something rare [material, chance].
# All five together are worth about one short mission, and they are full again after WorldLoot.CRAWLER_SECONDS.
const CONTAINERS: Array = [
	["the scrap bin", 20, {"durasteel": 2}, ["tibanna", 0.20]],
	["the cart of droid parts", 15, {"durasteel": 1, "circuits": 1}, []],
	["the power cell locker", 15, {"tibanna": 1}, ["tibanna", 0.35]],
	["the tray of circuits", 20, {"circuits": 2}, []],
	["the chief's strongbox", 70, {}, ["beskar", 0.25]],
]
# What the chief may have: id, name, what it is, price. Some of it, another choice every OFFERS_CHANGE
const GOODS: Array = [
	["durasteel", "Two plates of Durasteel", "only a little bent", 95],
	["circuits", "Box of Circuits", "most of them work", 80],
	["tibanna", "Tibanna cell", "do not shake it", 110],
	["ion_emp", "Ion EMP Grenade", "from our own workshop", 90],
	["spike", "Slicer Spike", "found in an Imperial probe. Ask nobody", 300],
	["fodder", "Beast Fodder", "the bantha did not want it", 45],
	["droid", "Used Repair Droid", "Repairs any ship you land next to. Smells of smoke", 1500],
]

var _world: Node3D  # MosVespera
var _what := ""
var _node: Node3D
var _search := -1   # container being searched
var _search_t := 0.0
var _search_at := Vector3.ZERO
var _seen_t := 0.0
var _noticed := false
var _look_t := 0.0


func _init(world: Node3D) -> void:
	_world = world
	name = "JawaKeeper"


func _stats() -> HeroStats:
	return _world._hero.stats


func mind() -> CrawlerMind:
	var zoo: Variant = CreatureWorld.of.get("kessara")
	if not is_instance_valid(zoo) or _world._current_system_planet != "kessara" or _world._in_orbit_view:
		return null
	for g: CreatureGroup in zoo.groups:
		if g is CrawlerMind:
			return g
	return null


## Called while the hero looks for things to use, like AnimalKeeper.offer()
func offer(try_cand: Callable, at: Vector3) -> void:
	var m := mind()
	if m == null:
		return
	_offer_theft(try_cand, at)
	_offer_loot(m, try_cand, at)
	if not m.awake:
		return
	var c: Sandcrawler = m.crawler
	var l: Vector3 = c.to_local(at)
	if c.holds(at):
		if try_cand.call("jawa", "Raise the ramp" if m.ramp_down() else ("Lower the ramp" if m.is_stopped() else "Stop the crawler and lower the ramp"), _reach(l, Sandcrawler.LEVER), 1.9):
			_take("lever", null)
		if try_cand.call("jawa", "Sound the horn", _reach(l, Sandcrawler.WHEEL), 1.9):
			_take("horn", null)
	var chief: Creature = m.members[CrawlerMind.CHIEF]
	if not chief.is_dead and m.angry <= 0.0 and absf(chief.global_position.y - at.y) < 2.0 and try_cand.call("jawa", "Talk to Tikkit, chief of the Jawas", chief.dist_to(at), 3.0):
		_take("chief", chief)


func _offer_loot(m: CrawlerMind, try_cand: Callable, at: Vector3) -> void:
	if not m.crawler.is_inside(at):
		return
	for i in CONTAINERS.size():
		var box: Node3D = m.crawler.loot_spot(i)
		if not is_full(m, i):
			continue
		var text: String = "Search %s" % CONTAINERS[i][0]
		if _search == i:
			var k: int = clampi(int(_search_t / SEARCH_TIME * 8.0), 0, 8)
			text = "Searching  " + "■".repeat(k) + "□".repeat(8 - k)
		if try_cand.call("jawa", text, _reach(m.crawler.to_local(at), box.position), 1.75):
			_take("loot%d" % i, box)


func _reach(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() if absf(a.y + 0.9 - b.y) < 1.9 else INF


func _take(what: String, node: Node3D) -> void:
	_what = what
	_node = node


func near_node() -> Node3D:
	return _node if is_instance_valid(_node) else null


func use() -> void:
	var m := mind()
	if m == null:
		return
	match _what:
		"lever":
			m.pull_lever()
		"horn":
			m.crawler.honk()
			HolonetNet.send_world(&"jawa_horn", [], true)
		"chief":
			talk()
		"take":
			_take_goods()
		"give":
			_give_goods()
		_:
			if _what.begins_with("loot") and _search < 0:
				_search = int(_what)
				_search_t = 0.0
				_seen_t = 0.0
				_noticed = false
				_search_at = m.crawler.to_local(_world._hero.global_position)
				CreatureCatalog.cry(m.crawler.loot_spot(_search), "sandcrawler_rummage.wav")


static func is_full(m: CrawlerMind, i: int) -> bool:
	return WorldLoot.is_ready(m.crawler.loot_spot(i), "crawler%d" % i)


func _ready() -> void:
	HolonetNet.world_received.connect(func(_peer: int, kind: StringName, _data: Variant) -> void:
		if kind == &"jawa_horn" and mind() != null:
			mind().crawler.honk())


func _physics_process(delta: float) -> void:
	var m := mind()
	if m == null or _world._hero == null:
		_search = -1
		return
	if _search >= 0:
		_go_on_searching(m, delta)
	for g: CreatureGroup in m.world.groups:
		if g is HeistMind:
			g.update(delta)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 1.0
		if m.awake:
			for i in CONTAINERS.size():
				m.crawler.show_loot(i, is_full(m, i))
			_first_sight(m)
		_watch_theft(m.world)


func _go_on_searching(m: CrawlerMind, delta: float) -> void:
	var hero: HeroController = _world._hero
	if m.crawler.to_local(hero.global_position).distance_to(_search_at) > 1.0 or hero.is_downed or hero.studio_open:
		_search = -1
		return
	_search_t += delta
	_seen_t = _seen_t + delta if m.spot_hero() != null else 0.0
	if _seen_t > 0.35 and not _noticed:
		_noticed = true
		m.robbed(true)
	if _search_t < SEARCH_TIME:
		return
	var i: int = _search
	_search = -1
	_empty(m, i)
	if not _noticed:
		m.robbed(false)


func _empty(m: CrawlerMind, i: int) -> void:
	WorldLoot.take(m.crawler.loot_spot(i), "crawler%d" % i, Time.get_unix_time_from_system() + WorldLoot.CRAWLER_SECONDS)
	m.crawler.show_loot(i, false)
	var found: Dictionary = (CONTAINERS[i][2] as Dictionary).duplicate()
	var rare: Array = CONTAINERS[i][3]
	if not rare.is_empty() and randf() < float(rare[1]):
		found[rare[0]] = int(found.get(rare[0], 0)) + 1
	var parts := PackedStringArray(["+12 XP", "+%d cr" % CONTAINERS[i][1]])
	for k: String in found:
		parts.append("+%d %s" % [found[k], k.capitalize()])
	GameEvents.toast_message.emit("Found in %s: %s" % [CONTAINERS[i][0], ", ".join(parts)])
	_world._hero.grant_reward(12, CONTAINERS[i][1], found, "salvage")


# ---------------------------------------------------------------- getting to know them

func has_met() -> bool:
	return _stats().taken_loot.has("jawa_met")


func _first_sight(m: CrawlerMind) -> void:
	if has_met() or not _world._player_mode in ["foot", "vehicle"] or Creature._flat(m.crawler.global_position - _world._hero.global_position).length() > 85.0:
		return
	_stats().taken_loot["jawa_met"] = 1.0
	_world._hero.commit_hero_progress()
	GameEvents.toast_message.emit("A sandcrawler! Jawas live in it and trade with scrap. It is on your map from now on.")


func map_markers() -> Array:
	var out: Array = []
	var m := mind()
	if m != null and has_met():
		out.append({
			"planet": "kessara", "pos": _on_map(m.crawler.global_position), "label": "Sandcrawler",
			"desc": ("Stands at %s." if m.is_stopped() else "On its way to %s.") % m.place_name() + (" The Jawas do not trade with you at the moment." if CrawlerMind.grudge() else " The Jawas buy and sell scrap."),
			"kind": "bounty"})
	var h := theft()
	if h != null and h.phase != HeistMind.OVER:
		if h.carried_by(_me()) > 0:
			out.append({"planet": "kessara", "pos": _on_map(h.store), "label": "Return the goods", "desc": "They belong to %s." % h.place, "kind": "bounty"})
		else:
			out.append({"planet": "kessara", "pos": _on_map(h.centre()), "label": "Jawa thieves", "desc": "They steal from %s. Stop them, or let them go." % h.place, "kind": "bounty"})
	return out


func _on_map(p: Vector3) -> Vector2:
	return Vector2(wrapf(p.x, -720.0, 720.0), wrapf(p.z, -720.0, 720.0))


const TALK_USUAL: Array = [
	["Utinni! The tall one is back!", "Look, look. Everything works. Nearly everything works."],
	["You need a part? We have the part. You do not know the part? We have it also.", "Good price for you. Same price for all, but for you it is good."],
	["Sand in the engine, sand in the soup. A fine day!", "You want to trade?"],
]


func talk(part: String = "") -> void:
	var m := mind()
	if m == null:
		return
	var chief := m.members[CrawlerMind.CHIEF] as Jawa
	chief.act = &"talk"
	chief.say("talk")
	var st: HeroStats = _stats()
	var lines: Array = []
	var answers: Array = []  # [what the hero says, next part]
	match part:
		"":
			if CrawlerMind.grudge():
				lines = ["No trade! No, no, no. You took our parts. We counted them.", "Tikkit can forget. Tikkit forgets better with credits in the hand. Or wait a few hours."]
				answers = [["Take %d credits, and sorry." % PEACE, "peace"], ["Then I wait.", "end"]]
			else:
				lines = TALK_USUAL.pick_random() if st.taken_loot.has("jawa_talked") else ["Utinni! A tall one, and it does not shoot!", "I am Tikkit, the chief. What falls from the sky, we find. What is broken, we fix. What is fixed, we sell.", "You fell from the sky too, yes? We found one of your pods. Very good pod. Already sold."]
				st.taken_loot["jawa_talked"] = 1.0
				answers = [["Show me what you have.", "trade"], ["May I look around in there?", "inside"], ["Where are you going next?", "where"], ["Goodbye.", "end"]]
		"inside":
			lines = ["Look, yes! Ride with us, yes! It costs nothing. Our crawler drives around all of Kessara.", "The boxes are ours. Eyes on them, no hands in them. We count them. We always count them."]
			answers = [["Show me what you have.", "trade"], ["Goodbye.", "end"]]
		"where":
			var next: String = m.next_place()
			lines = ["To %s. The old engine knows the way better than Tikkit." % next, "We are there in %d minutes, if no tall one stands in front." % maxi(1, ceili(m.seconds_to_next() / 60.0))]
			answers = [["Show me what you have.", "trade"], ["Goodbye.", "end"]]
		"peace":
			if st.credits < PEACE:
				lines = ["Tikkit counts... and counts... That is not %d. Come back with more." % PEACE]
			else:
				st.credits -= PEACE
				CrawlerMind.forgive()
				_world._hero.commit_hero_progress()
				GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
				chief.say("ya")
				lines = ["Took what? Tikkit remembers nothing. Good friend! Good trade!"]
				answers = [["Show me what you have.", "trade"], ["Goodbye.", "end"]]
		"trade":
			_world.open_jawa_trade()
			return
		_:
			return
	var texts := PackedStringArray(answers.map(func(a: Array) -> String: return a[0]))
	if answers.is_empty():
		GameEvents.dialogue_requested.emit("Tikkit", "Chief of the Jawas", PackedStringArray(lines))
		return
	GameEvents.dialogue_choice_requested.emit("Tikkit", "Chief of the Jawas", PackedStringArray(lines), texts, func(i: int) -> void: talk(answers[i][1]))


# ---------------------------------------------------------------- thefts

const THEFT_FIRST := 25.0 * 60.0
const THEFT_PAUSE := [60.0 * 60.0, 110.0 * 60.0]
const PIECE_CREDITS := 45
const PIECE_XP := 40
# Region, whose goods they are, and how far from its middle they can be taken
const VICTIMS: Array = [
	["crimson_mesa", "the farmers of Crimson Mesa", 55.0], ["dune_oasis", "the traders at the Dune Oasis", 55.0], ["watchtower", "the rangers of the watchtower", 50.0],
	["great_gorge", "the salvagers at the old wrecks", 60.0], ["capital_drydock", "the drydock workers", 100.0], ["mos_vespera", "the people of Mos Vespera", 150.0]]
const THANKS: Array = ["\"My power cells! I thought the desert had eaten them.\"", "\"You chased Jawas? On foot? Here, you have earned this.\"", "\"Next time I nail it all to the floor. Thank you, stranger.\""]

var _theft_t := 0.0
var _told := false


func _me() -> int:
	return multiplayer.get_unique_id() if HolonetNet.is_online_coop() else 1


## The one going on now, ours or a friend's
func theft() -> HeistMind:
	var m := mind()
	if m == null:
		return null
	for g: CreatureGroup in m.world.groups:
		if g is HeistMind:
			return g
	return null


# Once a second. Real time, saved with the hero: about one theft in an hour and a half of play, if the hero is near a place
func _watch_theft(zoo: CreatureWorld) -> void:
	var h := theft()
	if h != null:
		if h.awake and not _told and Creature._flat(h.centre() - _world._hero.global_position).length() < 140.0:
			_told = true
			GameEvents.toast_message.emit("Jawas are stealing from %s! Stop them, or let them go." % h.place)
			h.members[0].say("call")
		if h.phase == HeistMind.OVER and h.guest_of == 0 and h.time > 12.0:
			zoo.remove(h)
		elif h.guest_of == 0 and not h.awake and h.asleep_for > (20.0 if h.carried_by(_me()) == 0 else 600.0):
			zoo.remove(h)  # the hero went away
		elif h.phase == HeistMind.OVER and h.owner_id != 0:
			h.time += 1.0
		return
	_told = false
	var now: float = Time.get_unix_time_from_system()
	var noted: Dictionary = _stats().taken_loot
	var at: float = float(noted.get("jawa_theft", 0.0))
	if at == 0.0 or at - now > THEFT_PAUSE[1]:
		noted["jawa_theft"] = now + THEFT_FIRST
		return
	_theft_t -= 1.0
	if now < at or _theft_t > 0.0 or not zoo.hero_reachable or _world._hero.studio_open or not MissionManager.is_mission_completed(_stats(), "q_first_blaster"):
		return
	_theft_t = 8.0
	if randf() < 0.3:
		for v: Array in VICTIMS:
			if start_theft(zoo, v):
				return


## False when the hero is not near that place, or there is no room for it
func start_theft(zoo: CreatureWorld, victim: Array) -> bool:
	var hero: Vector3 = _world._hero.global_position
	var r: Vector2 = KessaraTerrainBuilder.REGIONS[victim[0]]["pos"]
	var mid := Vector3(hero.x + wrapf(r.x - hero.x, -720.0, 720.0), 0.0, hero.z + wrapf(r.y - hero.z, -720.0, 720.0))
	if Creature._flat(mid - hero).length() > float(victim[2]) + 110.0:
		return false
	for i in 24:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var at: Vector3 = mid + out * float(victim[2]) * randf_range(0.85, 1.15)
		var d: float = Creature._flat(at - hero).length()
		if d < 38.0 or d > 105.0 or zoo._under_rock(at.x, zoo.height(at.x, at.z), at.z):
			continue
		var sled: Vector3 = zoo.open_spot(at, out, 14.0, true)
		var free: Vector3 = zoo.open_spot(sled, out, 40.0, true)
		if Creature._flat(sled - at).length() < 12.0 or Creature._flat(free - sled).length() < 32.0:
			continue
		var h := HeistMind.new()
		zoo.add(h, {"species": "jawa", "count": 3, "home": Vector2(at.x, at.z)}, "heist")
		h.begin(victim[1], h._ground(at), sled)
		_stats().taken_loot["jawa_theft"] = Time.get_unix_time_from_system() + randf_range(THEFT_PAUSE[0], THEFT_PAUSE[1])
		return true
	return false


func _offer_theft(try_cand: Callable, at: Vector3) -> void:
	var h := theft()
	if h == null or not h.awake:
		return
	var it: Array = h.to_take(at)
	if not it.is_empty() and try_cand.call("jawa", it[2], float(it[1]) * 0.6, 3.0):
		_take("take", h._crates[it[0]])
	var mine: int = h.carried_by(_me())
	if mine > 0 and try_cand.call("jawa", "Give the goods back (%d)" % mine, Creature._flat(h.store - at).length(), 4.5):
		_take("give", null)


func _take_goods() -> void:
	var h := theft()
	var it: Array = h.to_take(_world._hero.global_position) if h != null else []
	if it.is_empty():
		return
	h.take(it[0], _me())
	AudioDirector.play_sfx("pickup", -4.0)
	GameEvents.toast_message.emit("You have the goods of %s. Bring them back to where they were stolen." % h.place if h.carried_by(_me()) == 1 else "%d of %d pieces are safe." % [h.carried_by(_me()), HeistMind.PIECES])


func _give_goods() -> void:
	var h := theft()
	if h == null:
		return
	var n: int = h.give_back(_me())
	if n > 0:
		GameEvents.toast_message.emit("%s +%d cr, +%d XP" % [THANKS.pick_random(), n * PIECE_CREDITS, n * PIECE_XP])
		_world._hero.grant_reward(n * PIECE_XP, n * PIECE_CREDITS, {}, "jawas")


# ---------------------------------------------------------------- trade, shown by BountyVendorUI

static func period() -> int:
	return int(Time.get_unix_time_from_system() / OFFERS_CHANGE)


## Four of the goods, the same for everybody until they change
static func offers(when: int = period()) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["jawas", when])
	var pool: Array = GOODS.filter(func(g: Array) -> bool: return g[0] != "droid" or rng.randf() < 0.3)
	while pool.size() > 4:
		pool.remove_at(rng.randi_range(0, pool.size() - 1))
	return pool


static func bags_left(st: HeroStats) -> int:
	var noted: Variant = st.taken_loot.get("jawa_bags")  # period * 10 + bags bought in it
	return BAGS - int(noted) % 10 if noted != null and int(noted) / 10 == period() else BAGS


## Nobody knows what is in it, not even the Jawas
static func open_bag(hero: HeroController) -> Dictionary:
	var st: HeroStats = hero.stats
	st.taken_loot["jawa_bags"] = float(period() * 10 + BAGS - bags_left(st) + 1)
	var found: Dictionary = {"durasteel": 1}
	var r: float = randf()
	if r < 0.45:
		found["circuits"] = 1
	elif r < 0.60:
		found["tibanna"] = 1
	elif r < 0.64:
		found["beskar"] = 1
	elif r < 0.65:
		found["kyber"] = 1
	hero.grant_reward(0, 0, found, "jawas")
	return found
