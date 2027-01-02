extends SceneTree
# Surveys Kessera for the way of the sandcrawler, see route_planner.gd (a script that is started directly cannot know the
# autoloads yet). Started by plan_route.py.


func _init() -> void:
	(func() -> void: root.add_child(load("res://tools/jawas/route_planner.gd").new())).call_deferred()
