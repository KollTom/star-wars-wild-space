class_name CreatureCatalog
extends RefCounted

# All animals and where they live. A new animal needs a GLB with the shared clips (idle walk run graze rest alert
# attack hit die), an entry in SPECIES and a place in HABITATS; "mind" picks one of the ways to behave. To be tamed and
# ridden it also needs a jump clip, a second mesh "<Name>Saddle", what it "eats" and an entry in RIDES.

const MODELS := "res://assets/models/creatures/"
const SOUNDS := "res://assets/audio/creatures/"

# walk_clip/run_clip: ground speed (m/s) at which the feet of that clip do not slide, for scale 1.
# wake: distance to the camera at which the group starts to live. shadow: it casts one within this
# distance of the camera, because the graphics chip is the limit on Kessera. mass_kg: for the Force and speeder crashes.
const SPECIES: Dictionary = {
	"bantha": {
		"name": "Bantha", "mind": "herd", "model": "bantha.glb", "hp": 320.0, "mass_kg": 3200.0,
		"radius": 0.95, "length": 3.2, "height": 2.2, "walk": 1.0, "run": 7.2, "charge": 8.0, "accel": 5.0, "turn": 1.5,
		"walk_clip": 0.76, "run_clip": 5.47, "damage": 24.0, "reach": 2.9, "wake": 180.0, "shadow": 35.0,
		"eats": ["fodder"], "call": "bantha_call.wav", "alarm": "bantha_bellow.wav", "hurt": "bantha_bellow.wav",
	},
	"scurrier": {
		"name": "Scurrier", "mind": "colony", "model": "scurrier.glb", "hp": 12.0, "mass_kg": 9.0,
		"radius": 0.17, "length": 0.55, "height": 0.40, "walk": 0.8, "run": 7.0, "charge": 7.0, "accel": 28.0, "turn": 9.0,
		"walk_clip": 0.56, "run_clip": 3.8, "damage": 0.0, "reach": 0.5, "wake": 75.0, "shadow": 14.0,
		"call": "scurrier_chatter.wav", "alarm": "scurrier_alarm.wav", "hurt": "scurrier_alarm.wav",
	},
	"massiff": {
		"name": "Massiff", "mind": "pack", "model": "massiff.glb", "hp": 75.0, "mass_kg": 160.0,
		"radius": 0.34, "length": 1.5, "height": 1.0, "walk": 1.7, "run": 8.3, "charge": 9.6, "accel": 16.0, "turn": 5.0,
		"walk_clip": 0.98, "run_clip": 7.67, "damage": 11.0, "reach": 2.1, "wake": 130.0, "shadow": 35.0,
		"call": "massiff_growl.wav", "alarm": "massiff_bark.wav", "hurt": "massiff_yelp.wav",
	},
	"cindermaw": {
		"name": "Cindermaw", "mind": "cindermaw", "model": "cindermaw.glb", "hp": 420.0, "mass_kg": 2600.0,
		"radius": 0.9, "length": 3.3, "height": 2.1, "walk": 1.1, "run": 7.5, "charge": 8.8, "accel": 7.0, "turn": 1.8,
		"walk_clip": 0.965, "run_clip": 7.98, "damage": 24.0, "reach": 3.1, "wake": 170.0, "shadow": 35.0, "spit": 24.0,
		"eats": ["fodder", "jerky"], "call": "cindermaw_call.wav", "alarm": "cindermaw_roar.wav", "hurt": "cindermaw_roar.wav",
	},
	"lava_flea": {
		"name": "Lava Flea", "mind": "herd", "model": "lava_flea.glb", "hp": 140.0, "mass_kg": 420.0,
		"radius": 0.6, "length": 2.2, "height": 1.7, "walk": 1.4, "run": 9.5, "charge": 9.5, "accel": 16.0, "turn": 3.5,
		"walk_clip": 1.2, "run_clip": 8.0, "damage": 9.0, "reach": 2.0, "wake": 150.0, "shadow": 35.0,
		"call": "scurrier_chatter.wav", "alarm": "scurrier_alarm.wav", "hurt": "scurrier_alarm.wav", "pitch": 0.45,
	},
	"ashwing": {
		"name": "Ashwing", "mind": "flock", "model": "ashwing.glb", "hp": 70.0, "mass_kg": 55.0, "flies": true, "near": 200.0,
		"radius": 0.34, "length": 1.7, "height": 0.95, "walk": 0.5, "run": 9.0, "charge": 14.0, "accel": 8.0, "turn": 1.25,
		"walk_clip": 0.48, "run_clip": 8.0, "damage": 10.0, "reach": 2.2, "wake": 260.0, "shadow": 45.0,
		"call": "ashwing_call.wav", "alarm": "ashwing_screech.wav", "hurt": "ashwing_screech.wav",
	},
	"slagback": {
		"name": "Slagback", "mind": "scavenger", "model": "slagback.glb", "hp": 60.0, "mass_kg": 45.0,
		"radius": 0.24, "length": 0.95, "height": 0.48, "walk": 0.6, "run": 4.9, "charge": 4.9, "accel": 9.0, "turn": 5.0,
		"walk_clip": 0.58, "run_clip": 2.95, "damage": 0.0, "reach": 1.0, "wake": 130.0, "shadow": 18.0,
		"call": "slagback_chitter.wav", "alarm": "slagback_squeak.wav", "hurt": "slagback_squeak.wav",
	},
	# --- Virelia. lights: how the shining parts behave, see Creature._shine(). bound: height of a leap. wade: how deep it walks
	# into water. draught: a swimmer, so deep its feet hang. climb: steeper ground than others. low_clip: speed of creeping.
	"lanternhart": {
		"name": "Lanternhart", "mind": "hart", "model": "lanternhart.glb", "hp": 190.0, "mass_kg": 380.0, "lights": "calm", "bound": 1.7, "wade": 0.8,
		"radius": 0.5, "length": 2.4, "height": 1.9, "walk": 1.3, "run": 11.0, "charge": 10.0, "accel": 13.0, "turn": 2.6,
		"walk_clip": 1.26, "run_clip": 11.2, "damage": 15.0, "reach": 2.7, "wake": 170.0, "shadow": 35.0,
		"eats": ["fodder"], "call": "lanternhart_call.wav", "alarm": "lanternhart_alarm.wav", "hurt": "lanternhart_hurt.wav", "clash": "antler_clash.wav",
	},
	"mistwing": {
		"name": "Mistwing", "mind": "glider", "model": "mistwing.glb", "hp": 60.0, "mass_kg": 40.0, "flies": true, "near": 170.0, "lights": "song",
		"radius": 0.36, "length": 1.5, "height": 0.62, "walk": 0.3, "run": 7.0, "charge": 11.0, "accel": 6.0, "turn": 1.2,
		"walk_clip": 0.3, "run_clip": 7.0, "damage": 0.0, "reach": 1.0, "wake": 220.0, "shadow": 40.0,
		"call": "mistwing_song.wav", "alarm": "mistwing_cry.wav", "hurt": "mistwing_cry.wav",
	},
	"hushcat": {
		"name": "Hushcat", "mind": "stalker", "model": "hushcat.glb", "hp": 95.0, "mass_kg": 110.0, "lights": "eyes", "bound": 0.9, "climb": 0.8, "low_clip": 0.97,
		"radius": 0.26, "length": 1.5, "height": 0.95, "walk": 1.3, "run": 9.5, "charge": 12.0, "accel": 20.0, "turn": 5.5,
		"walk_clip": 1.01, "run_clip": 9.9, "damage": 18.0, "reach": 2.0, "wake": 130.0, "shadow": 30.0,
		"call": "hushcat_growl.wav", "alarm": "hushcat_snarl.wav", "hurt": "hushcat_yowl.wav",
	},
	"brookling": {
		"name": "Brookling", "mind": "romp", "model": "brookling.glb", "hp": 24.0, "mass_kg": 14.0, "lights": "wet", "draught": 0.26, "climb": 0.95,
		"radius": 0.13, "length": 0.8, "height": 0.40, "walk": 0.7, "run": 4.2, "charge": 4.2, "accel": 14.0, "turn": 6.0,
		"walk_clip": 0.67, "run_clip": 3.36, "damage": 0.0, "reach": 0.6, "wake": 95.0, "shadow": 16.0,
		"call": "brookling_chatter.wav", "alarm": "brookling_whistle.wav", "hurt": "brookling_squeal.wav",
	},
	# Not an animal, but it moves, hears and is shared with friends like one: see scripts/jawas
	"jawa": {
		"name": "Jawa", "mind": "crawler", "model": "jawa_jawa.glb", "hp": 45.0, "mass_kg": 30.0,
		"radius": 0.27, "length": 0.54, "height": 1.15, "walk": 1.25, "run": 4.2, "charge": 4.2, "accel": 14.0, "turn": 8.0,
		"walk_clip": 1.05, "run_clip": 2.9, "damage": 6.0, "reach": 24.0, "wake": 150.0, "shadow": 26.0,
		"call": "jawa_chatter.wav", "alarm": "jawa_utinni.wav", "hurt": "jawa_yelp.wav", "chat2": "jawa_chatter2.wav", "talk": "jawa_talk.wav", "ya": "jawa_ya.wav",
	},
}

# Ridden animals, in the terms of VehicleCatalog. max_speed trotting and boost_speed galloping in m/s (a hero sprints 9.2, the
# slowest speeder does 22), jump: height in metres, ram: damage when it runs somebody down at a gallop.
const RIDES: Dictionary = {
	"bantha": {
		"max_speed": 7.5, "boost_speed": 11.5, "turn_rate": 1.7, "jump": 1.8, "hull": 600.0, "ram": 60.0,
		"half_w": 1.1, "half_l": 1.6, "chase_dist": 8.2, "chase_height": 3.7, "rider_seat_offset": Vector3(0.0, 2.08, 0.12), "eyes": 1.15,
	},
	"cindermaw": {
		"max_speed": 9.5, "boost_speed": 15.0, "turn_rate": 2.0, "jump": 4.5, "hull": 500.0, "ram": 40.0,
		"spits": true, "spit_damage": 55.0, "spit_pause": 1.6, "lava_proof": true,
		"half_w": 1.1, "half_l": 1.6, "chase_dist": 8.4, "chase_height": 3.6, "rider_seat_offset": Vector3(0.0, 1.98, 0.12), "eyes": 1.15,
	},
	# light on its feet: the highest jump of all, and hardly anybody hears it come
	"lanternhart": {
		"max_speed": 10.0, "boost_speed": 17.0, "turn_rate": 2.4, "jump": 7.0, "hull": 340.0, "ram": 30.0, "loud": 0.55,
		"half_w": 0.8, "half_l": 1.4, "chase_dist": 8.2, "chase_height": 3.9, "rider_seat_offset": Vector3(0.0, 1.88, 0.26), "eyes": 1.15,
	},
}

# home: x, z in metres. stops: places a herd walks between, as offsets from home. Land that a group must not enter
# tag: missions find the group by it.
# (city, regions, landing pads, mission sites) is worked out in CreatureWorld.
const HABITATS: Dictionary = {
	"kessara": [
		{"species": "bantha", "tag": "jorru", "count": 4, "young": 1, "home": Vector2(-190.0, -150.0), "stops": [Vector2.ZERO, Vector2(-20.0, -80.0), Vector2(-80.0, -30.0), Vector2(30.0, -60.0)]},
		{"species": "bantha", "count": 5, "young": 2, "home": Vector2(235.0, -150.0), "stops": [Vector2.ZERO, Vector2(10.0, -100.0), Vector2(60.0, 60.0), Vector2(0.0, 110.0)]},
		{"species": "bantha", "count": 4, "young": 1, "home": Vector2(80.0, 350.0), "stops": [Vector2.ZERO, Vector2(-40.0, 60.0), Vector2(-60.0, 110.0), Vector2(40.0, -50.0)]},
		{"species": "scurrier", "count": 5, "home": Vector2(-125.0, 95.0)},
		{"species": "scurrier", "count": 5, "home": Vector2(-110.0, -165.0)},
		{"species": "scurrier", "count": 6, "home": Vector2(200.0, -95.0)},
		{"species": "scurrier", "count": 5, "home": Vector2(40.0, 270.0)},
		{"species": "scurrier", "count": 5, "home": Vector2(-330.0, -230.0)},
		{"species": "massiff", "count": 3, "home": Vector2(-300.0, -260.0), "territory": 75.0},
		{"species": "massiff", "count": 3, "home": Vector2(370.0, 60.0), "territory": 75.0},
		{"species": "massiff", "count": 4, "home": Vector2(70.0, 710.0), "territory": 80.0},
		{"species": "jawa", "count": 7, "home": CrawlerRoute.PATH[0]},
	],
	# stops: the first one lies beside lava. tests/play_creatures.gd "land" checks all places
	"ignis": [
		{"species": "cindermaw", "count": 2, "home": Vector2(-674.0, -98.0), "stops": [Vector2.ZERO, Vector2(-23.0, -23.0), Vector2(-28.0, 14.0), Vector2(30.0, 10.0)]},
		{"species": "cindermaw", "count": 1, "home": IgnisPlaces.MISSION_SPOTS["grazing_ground"][0], "stops": [Vector2.ZERO, Vector2(20.0, 8.0), Vector2(-20.0, 8.0), Vector2(-6.0, -20.0)]},
		{"species": "cindermaw", "count": 2, "home": Vector2(238.0, 130.0), "stops": [Vector2.ZERO, Vector2(0.0, -30.0), Vector2(-28.0, 14.0), Vector2(30.0, 10.0)]},
		{"species": "cindermaw", "count": 1, "home": Vector2(-26.0, -314.0), "stops": [Vector2.ZERO, Vector2(0.0, -30.0), Vector2(-28.0, 14.0), Vector2(30.0, 10.0)]},
		{"species": "lava_flea", "count": 4, "young": 1, "home": IgnisPlaces.MISSION_SPOTS["gauge_2"][0], "stops": [Vector2(-12.0, -10.0), Vector2(4.0, -22.0), Vector2(-14.0, 6.0)]},
		{"species": "lava_flea", "count": 3, "young": 1, "home": IgnisPlaces.MISSION_SPOTS["flea_nest_1"][0], "stops": [Vector2(9.0, 0.0), Vector2(-9.0, 5.0), Vector2(0.0, -10.0)]},
		{"species": "lava_flea", "count": 4, "young": 1, "home": IgnisPlaces.MISSION_SPOTS["flea_nest_2"][0], "stops": [Vector2(9.0, 0.0), Vector2(-9.0, 5.0), Vector2(0.0, -10.0)]},
		{"species": "lava_flea", "count": 4, "young": 1, "home": IgnisPlaces.MISSION_SPOTS["flea_nest_3"][0], "stops": [Vector2(9.0, 0.0), Vector2(-9.0, 5.0), Vector2(0.0, -10.0)]},
		{"species": "ashwing", "count": 5, "home": Vector2(-280.0, -150.0)},
		{"species": "ashwing", "count": 4, "home": Vector2(380.0, -40.0)},
		{"species": "ashwing", "count": 4, "home": Vector2(650.0, -70.0)},
		{"species": "slagback", "count": 4, "home": Vector2(-276.0, 262.0)},
		{"species": "slagback", "count": 3, "home": Vector2(434.0, 184.0)},
		{"species": "slagback", "count": 4, "home": Vector2(252.0, 290.0)},
		{"species": "slagback", "count": 3, "home": Vector2(366.0, -152.0)},
	],
	# Mistwings: range = how far their lake reaches, crystals = something there answers them
	"virelia": [
		{"species": "lanternhart", "count": 5, "young": 1, "home": Vector2(-250.0, 60.0), "stops": [Vector2.ZERO, Vector2(-40.0, 10.0), Vector2(30.0, 20.0), Vector2(-70.0, -20.0)]},
		{"species": "lanternhart", "count": 4, "young": 1, "home": Vector2(345.0, -130.0), "stops": [Vector2.ZERO, Vector2(-30.0, 15.0), Vector2(25.0, -25.0), Vector2(0.0, 30.0)]},
		{"species": "lanternhart", "count": 5, "young": 2, "home": Vector2(420.0, 250.0), "stops": [Vector2.ZERO, Vector2(0.0, 50.0), Vector2(25.0, 20.0), Vector2(-10.0, -30.0)]},
		{"species": "lanternhart", "count": 4, "young": 1, "home": Vector2(-60.0, 340.0), "stops": [Vector2.ZERO, Vector2(20.0, 60.0), Vector2(-40.0, 20.0), Vector2(30.0, -20.0)]},
		{"species": "mistwing", "count": 6, "home": Vector2(280.0, -260.0), "range": 46.0, "crystals": true},
		{"species": "mistwing", "count": 5, "home": Vector2(520.0, 250.0), "range": 80.0},
		{"species": "mistwing", "count": 4, "home": Vector2(-365.0, -455.0), "range": 75.0},
		{"species": "mistwing", "count": 4, "home": Vector2(150.0, -560.0), "range": 80.0},
		{"species": "mistwing", "count": 4, "home": Vector2(-630.0, 560.0), "range": 80.0},
		{"species": "hushcat", "count": 1, "home": Vector2(-200.0, 190.0), "territory": 75.0},
		{"species": "hushcat", "count": 2, "home": Vector2(390.0, -290.0), "territory": 72.0},
		{"species": "hushcat", "count": 1, "home": Vector2(-316.0, 470.0), "territory": 70.0},
		{"species": "hushcat", "count": 1, "home": Vector2(150.0, 210.0), "territory": 65.0},
		{"species": "brookling", "count": 4, "home": Vector2(-300.0, -36.0)},
		{"species": "brookling", "count": 3, "home": Vector2(200.0, 40.0)},
		{"species": "brookling", "count": 4, "home": Vector2(482.0, 170.0)},
		{"species": "brookling", "count": 4, "home": Vector2(560.0, -70.0)},
		{"species": "brookling", "count": 3, "home": Vector2(-365.0, -500.0)},
	],
}


static func home_of(species: String) -> String:
	for planet: String in HABITATS:
		if (HABITATS[planet] as Array).any(func(h: Dictionary) -> bool: return h["species"] == species):
			return planet
	return ""


## A sound at an animal that is no Creature at the moment, or is about to go away
static func cry(at: Node3D, file: String) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(SOUNDS + file)
	p.bus = &"SFX"
	p.unit_size = 11.0
	p.max_distance = 100.0
	p.finished.connect(p.queue_free)
	at.get_tree().root.add_child(p)
	p.global_position = at.global_position
	p.play()


## Only the body of an animal with one clip that repeats, for scenes that move it themselves. It looks to -Z.
static func puppet(species: String, clip: StringName) -> Node3D:
	var body: Node3D = (load(MODELS + str(SPECIES[species]["model"])) as PackedScene).instantiate()
	for n in body.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).ends_with("Saddle"):
			n.free()
		else:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var anim: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play(clip)
	return body
