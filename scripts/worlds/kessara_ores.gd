class_name KessaraOres
extends Node3D

# Ores on Kessara, and on Ignis Prime with its own lists: every period each one turns up at another of these spots. The spot follows from the
# clock alone, so in co-op everybody finds them at the same places.
# shortcut: a PC whose clock is wrong by hours sees other spots; send the period from the host if that ever matters.

const SPOTS: Dictionary = {
	# Every spot was walked or climbed to with a real hero. Each list needs a length that its ores don't
	# divide evenly (13, 31), or some spots are never used.
	"town": [
		Vector3(-87.75, -0.16, 27.75), Vector3(-117.75, -0.78, -47.25), Vector3(-9.75, -0.36, 63.75), Vector3(-99.75, 2.10, -74.25),
		Vector3(0.75, 2.73, -125.25), Vector3(-113.25, -1.88, 6.75), Vector3(-126.75, -2.40, -23.25), Vector3(-74.25, 0.69, 92.25),
		Vector3(-30.75, 2.35, -116.25), Vector3(-62.25, -0.35, 18.75), Vector3(-18.75, 4.13, -92.25), Vector3(-45.75, 2.72, 113.25),
		Vector3(-72.75, -0.25, 72.75),
	],
	"land": [
		Vector3(164.25, -4.26, 684.75), Vector3(137.25, 1.07, 392.25), Vector3(-591.75, 2.91, -641.25), Vector3(639.75, 1.26, 501.75),
		Vector3(-359.25, 4.77, -632.25), Vector3(587.25, 0.45, 89.25), Vector3(534.75, 3.60, -41.25), Vector3(-200.25, 0.85, 704.25),
		Vector3(674.25, -1.35, -609.75), Vector3(-156.75, -0.78, 605.25), Vector3(-491.25, 17.00, 80.25), Vector3(195.75, 3.23, 129.75),
		Vector3(59.25, 6.04, 170.25), Vector3(305.25, -2.45, -131.25), Vector3(-432.75, 9.00, 141.75), Vector3(590.25, 1.28, 612.75),
		Vector3(438.75, -2.48, 416.25), Vector3(-267.75, 6.24, -668.25), Vector3(-80.25, 0.95, -290.25), Vector3(510.75, 1.33, -150.75),
		Vector3(401.25, -0.94, -716.25), Vector3(-29.25, 1.15, 225.75), Vector3(-705.75, 3.19, -258.75), Vector3(-2.25, -1.26, 716.25),
		Vector3(-542.25, -4.50, -71.25), Vector3(-161.25, 3.58, -264.75), Vector3(12.75, -5.15, 512.25), Vector3(-279.75, 2.29, 425.25),
		Vector3(-407.25, -5.38, -272.25), Vector3(-365.25, -3.08, -107.25), Vector3(-416.25, 23.95, -360.75),
	],
	# On top of the mountains
	"high": [
		Vector3(668.25, 58.98, -89.25), Vector3(125.25, 53.35, 609.75), Vector3(-602.25, 46.33, -546.75), Vector3(-140.25, 42.15, -426.75),
		Vector3(-626.25, 23.17, 345.75), Vector3(486.75, 29.05, 516.75), Vector3(203.25, 36.76, -446.25), Vector3(185.25, 42.83, 329.25),
		Vector3(-567.75, 24.99, 95.25), Vector3(-578.25, 46.73, -297.75), Vector3(15.75, 26.44, -600.75), Vector3(212.25, 28.81, -653.25),
		Vector3(-270.75, 18.27, -561.75),
	],
}
const ORES: Dictionary = {
	"town": ["durasteel", "circuits", "tibanna", "durasteel"],
	"land": ["durasteel", "circuits", "tibanna", "durasteel"],
	"high": ["beskar", "kyber", "circuits", "tibanna"],
}
const KEEP_NEAR: float = 60.0  # an ore doesn't vanish in front of a hero this close

var spots: Dictionary = SPOTS
var kinds: Dictionary = ORES
var _ores: Array[Dictionary] = []  # node, entry, area, index, period


func spot(area: String, index: int, period: int) -> Vector3:
	return spots[area][posmod(period * (kinds[area] as Array).size() + index, (spots[area] as Array).size())]


func setup(wrap_entries: Array[Dictionary]) -> void:
	for area: String in kinds:
		for i in (kinds[area] as Array).size():
			var holder := Node3D.new()
			holder.name = "Ore_%s_%d" % [area, i]
			add_child(holder)
			var ore := ResourceNode.new()
			ore.resource_type = kinds[area][i]
			holder.add_child(ore)
			var entry := {"node": holder, "base_xz": Vector2.ZERO}
			wrap_entries.append(entry)
			_ores.append({"node": ore, "entry": entry, "area": area, "index": i, "period": -1})
	move_ores(WorldLoot.ore_period())


func _ready() -> void:
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	t.timeout.connect(func() -> void: move_ores(WorldLoot.ore_period()))
	add_child(t)


func move_ores(period: int) -> void:
	var hero := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	for o in _ores:
		var ore: ResourceNode = o["node"]
		if o["period"] == period or (hero != null and o["period"] >= 0 and hero.global_position.distance_to(ore.global_position) < KEEP_NEAR):
			continue
		o["period"] = period
		var to: Vector3 = spot(o["area"], o["index"], period)
		o["entry"]["base_xz"] = Vector2(to.x, to.z)
		var ws: float = KessaraTerrainBuilder.WORLD_SIZE
		var near: Vector3 = hero.global_position if hero != null else Vector3.ZERO
		(ore.get_parent() as Node3D).position = Vector3(to.x + round((near.x - to.x) / ws) * ws, 0.0, to.z + round((near.z - to.z) / ws) * ws)
		ore.position.y = to.y
