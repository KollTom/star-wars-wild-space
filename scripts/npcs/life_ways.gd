class_name LifeWays
extends Resource
# The ways between the spots of LifePlaces, worked out by tools/npcs/plan_paths.gd: place -> {"a>b" (a < b): points}

const FILE := "res://scripts/npcs/life_ways.res"

@export var ways: Dictionary = {}

static var _all: LifeWays


static func of(place: String) -> Dictionary:
	if _all == null:
		_all = load(FILE) if ResourceLoader.exists(FILE) else LifeWays.new()
	return _all.ways.get(place, {})
