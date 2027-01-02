class_name DayPlan
extends RefCounted
# What everybody at a place does in one "day" of 20 minutes, worked out ahead from the place and the number of the day alone.
# So all friends see the same people do the same things, and nothing has to be sent.
# Everybody starts and ends the day at home. A piece of somebody's day:
#   {"from", "to" (seconds), "act" ("walk" or what LifePlaces lists), "load" (in the arms), and
#    "way" (points) when walking, or "at", "yaw", "step" (where to stand up to), "who" (which one at the spot), "of" (how many)}

const LENGTH := 1200.0
const PACE := 1.12
const HOME_BY := 70.0  # before the end; whoever was held up still gets home
const LASTS := {  # seconds, from and to
	"idle": [18, 45], "talk": [22, 50], "look": [14, 30], "sweep": [25, 60], "work": [20, 50], "fix": [30, 70], "hammer": [25, 60], "stir": [25, 60], "drink": [25, 60],
	"sit": [35, 90], "sit_talk": [35, 90], "sit_eat": [40, 80], "sit_warm": [40, 100], "sit_drink": [40, 90], "sleep": [90, 200], "hoe": [25, 60], "plant": [25, 50], "water": [18, 40], "pick": [25, 50], "wave": [3, 5],
}

const EAT := [60.0, 90.0]
const AHEAD := 2.9  # metres between two who carry a pole

var days: Array = []  # one list of pieces for each person
var hunt: Dictionary = {}  # {"spot", "shot", "lift", "back", "meal", "over" (seconds), "two" (who)}, empty when nobody hunts here

var _spots: Dictionary
var _people: Array
var _ways: Dictionary
var _from_ground: bool
var _rng := RandomNumberGenerator.new()
var _taken: Dictionary = {}  # spot -> [[from, to, seat], ...]
var _at: Array[String] = []
var _stand: Array[Vector3] = []
var _free: Array[float] = []
var _brings: Array[String] = []
var _sits: Array[int] = []  # on which seat of _at
var _ate: Dictionary = {}


func _init(place: String, data: Dictionary, ways: Dictionary, day: int) -> void:
	_spots = data["spots"]
	_people = data["people"]
	_ways = ways
	_from_ground = data.get("ground", false)
	_rng.seed = hash("%s %d" % [place, day])
	for i in _people.size():
		days.append([])
		_at.append(_people[i][3])
		_free.append(0.0)
		_brings.append("")
		_sits.append(_home_seat(i))
		_stand.append(Vector3.ZERO)
		_do(i, _people[i][3], 0.0, _rng.randf_range(4.0, 80.0), _home_seat(i), 1)
	if data.has("hunt"):
		_hunt(data["hunters"], data["hunt"])
	var open: Array = range(_people.size())
	while not open.is_empty():
		var i: int = open[0]
		for k: int in open:
			if _free[k] < _free[i]:
				i = k
		if not _next(i, open):
			open.erase(i)
	_taken.clear()


func _home_seat(i: int) -> int:
	var n := 0
	for k in i:
		if _people[k][3] == _people[i][3]:
			n += 1
	return n


## False when the day is over for them
func _next(i: int, open: Array) -> bool:
	var home: String = _people[i][3]
	if not hunt.is_empty() and _free[i] > hunt["meal"] and _free[i] < hunt["over"] - EAT[1] and not _ate.has(i) and _brings[i] == "":
		_ate[i] = true
		if _eat(i):
			return true
	var choice: Array = (_people[i][4] as Array).filter(func(s: String) -> bool: return s != _at[i] and _route(_at[i], s) != null and (_spots[s][2] == "carry") == (_brings[i] != ""))
	if _at[i] != home and _brings[i] == "" and _spots[home][2] != "sleep":
		choice.append(home)
		choice.append(home)
	while not choice.is_empty():
		var s: String = choice[_rng.randi() % choice.size()]
		choice = choice.filter(func(o: String) -> bool: return o != s)
		if s == home:
			if _go_home(i, _rng.randf_range(25.0, 70.0)):
				return true
			continue
		var there: float = _free[i] + _to(i, s) / PACE + 2.0
		if there + 60.0 + _far(s, home) / PACE > LENGTH - HOME_BY:
			continue
		if _spots[s][2] == "talk":
			if _meet(i, s, there, open):
				return true
			continue
		var stay: float = 12.0 if _spots[s][2] == "carry" or String(_spots[s][2]).begins_with("load") else _rng.randf_range(LASTS[_spots[s][2]][0], LASTS[_spots[s][2]][1])
		var seat: int = _seat(s, there, there + stay)
		if seat >= 0:
			_do(i, s, there, there + stay, seat, 1)
			return true
	if _brings[i] != "":  # nowhere to put it: leave it here
		_brings[i] = ""
		return true
	if _free[i] + 40.0 + _to(i, home) / PACE < LENGTH - HOME_BY:
		if _at[i] != home:
			return _go_home(i, 20.0)
		_wait(i, _free[i] + 20.0)
		return true
	_go_home(i, LENGTH)
	_wait(i, LENGTH)
	return false


func _go_home(i: int, stay: float) -> bool:
	var home: String = _people[i][3]
	if _at[i] == home or _route(_at[i], home) == null:
		return false
	var there: float = _free[i] + _to(i, home) / PACE + 2.0
	_do(i, home, there, minf(there + stay, LENGTH), _home_seat(i), 1)
	return true


# The two hunters leave first thing in the morning. They walk out, sneak the last stretch, kneel and shoot, and carry home
# what they got. Afterwards one of them cooks it. "does" marks the moments that CampHunt makes happen.
func _hunt(two: Array, grounds: Dictionary) -> void:
	var spot: String = grounds.keys()[_rng.randi() % grounds.size()]
	var back: Variant = _route(spot, "spit")
	if back == null or two.any(func(i: int) -> bool: return _route(_people[i][3], spot) == null):
		return
	var big: bool = grounds[spot] == "massiff"
	var go: float = _rng.randf_range(25.0, 50.0)
	var aimed: float = 0.0
	for n in 2:
		var i: int = two[n]
		var way: PackedVector3Array = _route(_people[i][3], spot)
		var far: float = length_of(way)
		_wait(i, go + n * 2.5)
		_pass(i, way, 0.0, far - 36.0 - n, 1.45, "rifle_walk", 0.0, 0.0)
		_pass(i, way, far - 36.0 - n, far - 16.0 - n, 0.7, "sneak", 0.0, 1.3 * n)
		aimed = maxf(aimed, _free[i])
	var shot: float = aimed + _rng.randf_range(7.0, 13.0)
	var lift: float = 0.0
	for n in 2:
		var i: int = two[n]
		var way: PackedVector3Array = _route(_people[i][3], spot)
		var far: float = length_of(way)
		_stay(i, shot, "kneel_aim", way[-1])
		if n == 0:
			_stay(i, shot + 1.0, "kneel_shoot", way[-1], "shot")
		_stay(i, shot + 3.0 + n, "kneel_aim", way[-1])
		_pass(i, way, far - 16.0 - n, far - 0.9, 1.1, "rifle_walk", 1.3 * n, 1.3 * n)
		lift = maxf(lift, _free[i])
	var lifted: float = lift + 6.0
	_stay(two[0], lifted, "work", back[0], "lift")
	_stay(two[1], lifted, "work" if big else "look", back[0])
	var pace: float = 0.95 if big else PACE
	var full: float = length_of(back)
	for n in 2:
		var i: int = two[n]
		if n == 1:
			_wait(i, lifted + AHEAD / pace)
		_pass(i, back, 0.0, full - AHEAD * n, pace, "pole_walk" if big else ("carry_walk" if n == 0 else "rifle_walk"), 0.0, 0.0)
		days[i][-1].merge({"prey": grounds[spot], "with": two[1 - n]})
		if n == 0 and not big:
			days[i][-1]["load"] = grounds[spot]
		_at[i] = "spit"
	var there: float = _free[two[0]]
	hunt = {"spot": spot, "kind": grounds[spot], "shot": shot, "lift": lift, "lifted": lifted, "back": there, "meal": there + 75.0, "over": there + 300.0, "two": two}
	_stay(two[0], there + 6.0, "work", _spots["spit"][0])
	days[two[0]][-1]["yaw"] = deg_to_rad(_spots["spit"][1])
	var cook: Dictionary = days[two[0]][-1].duplicate()
	cook.merge({"from": there + 6.0, "to": there + 85.0, "act": "stir"}, true)
	days[two[0]].append(cook)
	_free[two[0]] = there + 85.0
	_taken["spit"] = [[there - 10.0, there + 85.0, 0]]


# Walks a part of a way, side metres beside it
func _pass(i: int, way: PackedVector3Array, from: float, to: float, pace: float, clip: String, side: float, side_to: float) -> void:
	var some: PackedVector3Array = part(way, from, to)
	var end: float = _free[i] + length_of(some) / pace
	days[i].append({"from": _free[i], "to": end, "act": "walk", "way": some, "load": "", "pace": pace, "clip": clip, "side": [side, side_to]})
	_free[i] = end
	var on: Vector3 = (some[-1] - some[-2]) * Vector3(1, 0, 1)
	_stand[i] = some[-1] + on.normalized().cross(Vector3.UP) * side_to


# Stays where it is and looks at something
func _stay(i: int, until: float, act: String, at: Vector3, does: String = "") -> void:
	var to: Vector3 = at - _stand[i]
	days[i].append({"from": _free[i], "to": until, "act": act, "load": "", "at": _stand[i], "yaw": atan2(-to.x, -to.z), "step": _stand[i], "who": 0, "of": 1, "does": does})
	_free[i] = until


# When the meat is done everybody who has time comes to the fire
func _eat(i: int) -> bool:
	if _at[i] == "fire" or _route(_at[i], "fire") == null:
		return false
	var there: float = _free[i] + _to(i, "fire") / PACE + 2.0
	var stay: float = _rng.randf_range(EAT[0], EAT[1])
	var seat: int = _seat("fire", there, there + stay)
	if seat >= 0:
		_do(i, "fire", there, there + stay, seat, 1)
		days[i][-1]["act"] = "sit_eat"
	return seat >= 0


# Two or three people who are free at about the same time meet there. Nobody starts to talk alone.
func _meet(i: int, s: String, there: float, open: Array) -> bool:
	var all: Array[int] = [i]
	var when: Array[float] = [there]
	for k: int in open:
		if all.size() < LifePlaces.room(_spots[s]) and k != i and _brings[k] == "" and _free[k] < _free[i] + 30.0 and s in _people[k][4] and _at[k] != s and _route(_at[k], s) != null:
			var t: float = _free[k] + _to(k, s) / PACE + 2.0
			if absf(t - there) < 25.0:
				all.append(k)
				when.append(t)
	if all.size() < 2:
		return false
	var until: float = when.max() + _rng.randf_range(LASTS["talk"][0], LASTS["talk"][1])
	if _seat(s, when.min() - 5.0, until) != 0:
		return false
	for n in all.size():
		if until + _far(s, _people[all[n]][3]) / PACE > LENGTH - HOME_BY:
			return false
	for n in all.size():
		_do(all[n], s, when[n], until, n, all.size())
	return true


func _seat(s: String, from: float, to: float) -> int:
	var homes: int = _people.filter(func(p: Array) -> bool: return p[3] == s).size()
	var places: int = 1 if _spots[s][2] == "talk" else LifePlaces.room(_spots[s])
	for seat in range(homes, places):
		if _taken.get(s, []).all(func(b: Array) -> bool: return b[2] != seat or to + 9.0 < b[0] or from - 9.0 > b[1]):
			return seat
	return -1


func _wait(i: int, until: float) -> void:
	days[i][-1]["to"] = until
	_free[i] = until


# Walks there and does what is done there
func _do(i: int, s: String, from: float, to: float, seat: int, of: int) -> void:
	var act: String = _spots[s][2]
	var place: Array = LifePlaces.seat(_spots[s], seat, of)
	var stand: Vector3 = place[0]
	if s == _at[i] and not days[i].is_empty():
		_wait(i, to)
		return
	if not days[i].is_empty():
		var way: PackedVector3Array = any_way(_ways, _name(_at[i], _sits[i]), _name(s, seat)).duplicate()
		stand = _stand_at(way[-1], stand, act)
		if stand != way[-1]:
			way.append(stand)
		if way[0].distance_to(_stand[i]) > 0.05:
			way.insert(0, _stand[i])
		days[i].append({"from": _free[i], "to": from, "act": "walk", "way": way, "load": _brings[i]})
	else:
		stand = _front(_name(s, seat), stand, act)
	_taken.get_or_add(s, []).append([from, to, seat])
	var at: Vector3 = stand
	if _is_seat(act):  # the height of a spot counts from the floor where that is given, else it only corrects it a little
		at = Vector3(place[0].x, stand.y + place[0].y if _from_ground else (place[0].y if absf(place[0].y - stand.y) < 0.6 else stand.y), place[0].z)
	var piece := {"from": from, "to": to, "act": act, "load": "", "at": at, "yaw": place[1], "step": stand, "who": seat, "of": of}
	if act == "carry":
		days[i].append(piece.merged({"to": from + 2.0, "load": _brings[i]}, true))
		piece.merge({"from": from + 2.0, "act": "work"}, true)
		_brings[i] = ""
	elif act.begins_with("load"):
		piece["act"] = "work"
		_brings[i] = act.get_slice(" ", 1)
	elif act == "pick" and (_people[i][4] as Array).any(func(o: String) -> bool: return _spots[o][2] == "carry"):
		_brings[i] = "harvest"
	days[i].append(piece)
	_at[i] = s
	_sits[i] = seat
	_stand[i] = stand
	_free[i] = to


static func _is_seat(act: String) -> bool:
	return act.begins_with("sit") or act == "sleep"


# Where the ways to a spot end, and its height there
func _front(s: String, stand: Vector3, act: String) -> Vector3:
	for key: String in _ways:
		for side in 2:
			if key.get_slice(">", side) == s:
				var end: Vector3 = _ways[key][0 if side == 0 else -1]
				return _stand_at(end, stand, act)
	return stand


# Ways end close to a spot; the last step leads to the spot itself, but nobody steps on a seat
func _stand_at(end: Vector3, spot: Vector3, act: String) -> Vector3:
	return end if _is_seat(act) or Vector2(end.x - spot.x, end.z - spot.z).length() > 1.1 else Vector3(spot.x, end.y, spot.z)


# Of the ways between two spots the longest: with a ring of seats each has its own
func _route(a: String, b: String) -> Variant:
	var best: Variant = null
	for x: String in names(_spots, a):
		for y: String in names(_spots, b):
			var way: Variant = any_way(_ways, x, y)
			if way == null:
				return null
			if best == null or length_of(way) > length_of(best):
				best = way
	return best


func _name(s: String, seat: int) -> String:
	return names(_spots, s)[maxi(seat, 0)] if names(_spots, s).size() > 1 else names(_spots, s)[0]


## What the ways to a spot are called: "fire#0", "fire#1" ... for a ring of seats, just its name for everything else
static func names(spots: Dictionary, s: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if spots[s].size() > 3 and spots[s][3] is Array:
		for k in (spots[s][3] as Array).size():
			out.append("%s#%d" % [s, k])
	else:
		out.append(s)
	return out


## The way from a to b, which may be written down the other way round; null when there is none
static func any_way(ways: Dictionary, a: String, b: String) -> Variant:
	if ways.has(a + ">" + b):
		return ways[a + ">" + b]
	if ways.has(b + ">" + a):
		var back: PackedVector3Array = (ways[b + ">" + a] as PackedVector3Array).duplicate()
		back.reverse()
		return back
	return null


# From where somebody stands, which is not always the start of the way
func _to(i: int, s: String) -> float:
	var way: Variant = null if _at[i] == s else _route(_at[i], s)
	return 0.0 if way == null else length_of(way) + _stand[i].distance_to(way[0])


func _far(a: String, b: String) -> float:
	return 0.0 if a == b else length_of(_route(a, b))


static func length_of(way: Variant) -> float:
	var sum := 0.0
	if way != null:
		for i in range(1, (way as PackedVector3Array).size()):
			sum += way[i].distance_to(way[i - 1])
	return sum


## A piece of a way
static func part(way: PackedVector3Array, from: float, to: float) -> PackedVector3Array:
	var out := PackedVector3Array([along(way, from)])
	var gone := 0.0
	for i in range(1, way.size()):
		gone += way[i].distance_to(way[i - 1])
		if gone > from + 0.01 and gone < to - 0.01:
			out.append(way[i])
	out.append(along(way, to))
	return out


## The point that far along a way
static func along(way: PackedVector3Array, far: float) -> Vector3:
	for i in range(1, way.size()):
		var step: float = way[i].distance_to(way[i - 1])
		if far <= step:
			return way[i - 1].lerp(way[i], maxf(far, 0.0) / maxf(step, 0.001))
		far -= step
	return way[-1]
