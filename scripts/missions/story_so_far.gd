class_name StorySoFar
extends RefCounted

# The journal's first page: who the player is, what happened and who is who, growing with the finished missions.
# The whole story, also what the player does not know yet, is in docs/lore.md. Change both together.

# [mission that must be finished ("" = known from the start), text]
const CHAPTERS: Array = [
	["", "You were a passenger on the Meridian Star, an old transport full of families running from the Empire. About sixty people were on board."],
	["", "Two Imperial fighters shot her down over the desert planet Kessara. You got out in an escape pod. The Rim Outfitter pulled you out of it and gave you a room in the town of Mos Vespera."],
	["", "Other pods came down too. What you want now: find the other survivors, before the Empire does. For that you need a weapon first, and then a ship."],
	["q_first_blaster", "Your pod's recorder says that somebody sold the ship's route to the Empire. Pell, the engineer, gave you her place in the last pod."],
	["q_grapple_rig", "Raiders cut the town's lookout relays in the night of the crash. They knew that a ship would come down."],
	["q_kyber_awakening", "The crystals in the canyon showed you a memory that is nineteen years old: a few Jedi and children fled from the Empire and hid their crystals under Kessara. They were not your family, but they ran like you did."],
	["q_first_ship", "You found the wreck of the Meridian Star. Captain Orsa Venn stayed at the controls until every pod was away. She did not survive. With the ship's spare part you can fly again."],
	["q_smuggler_freighter", "The other pods were empty because the smuggler Dace Ro had picked the survivors up. He hid them at the Sanctuary on Virelia and never told the Empire."],
	["q_canyon_gas", "One pod had fallen into the gas of the town's canyon. Hollis Dray, Pell's apprentice, lived down there for five weeks on an air scrubber made for two days. You gave Hollis the only seat in the miners' rescue capsule and climbed out ahead of the gas."],
	["q_ignis_barge", "The night barge of Slag Harbor does not carry ore. It carries people who cannot pay the Empire to a mine called the Deep Shift. A tag from the Meridian Star was in a container, so some of your people went the same way."],
	["q_ignis_fleas", "The mountains of Ignis Prime shake every forty minutes, to the second. That is no volcano, that is a drill under the Magma Bastion."],
	["q_ignis_forge", "On Ignis Prime you gave Clan Varr its old forge back. The Empire wanted its beskar for a secret building site."],
	["q_ignis_mine", "You opened the Deep Shift and freed the miners and the barge pilot Tavi Brek. The people of the Meridian Star were gone: two days earlier the cruiser Ironclad had taken them away, Pell too."],
	["q_ignis_volcano", "On the rim of the great volcano you opened the sluice that Oru Varr closed two hundred years ago. The lava runs to the old forge again, and Slag Harbor still stands."],
	["q_virelia_sanctuary", "You saved the groves of Virelia, where the survivors of the Meridian Star are hiding. Your people are safe there."],
	["q_virelia_names", "Lio Farren counts the survivors every evening. You found one who did not answer: Jun Marrin, whom poachers made to dive in the Sunken Vault. Jun is back with Dov, the older brother."],
	["q_virelia_vault", "In the treasure hall of the Sunken Vault you repeated the song of the crystals and got the Homing Stone, the heart of an old light that once led lost ships to Virelia. The Empire wanted it for a machine that hears hidden crystals."],
	["q_virelia_light", "The Homeward Light sings again after eleven hundred years. The first one to answer was a pod of the Meridian Star with Ana Farren in it, Lio's wife. Your own lantern burns at the end of the lantern path. The one beside it is for Pell."],
	["q_cr90_heist", "With the corvette Tantive's Shadow you have a ship that can stand up to the Empire."],
	["q_arquitens_board", "Not everybody reached Virelia. A list on the cruiser Ironclad says that the Empire caught some survivors and sent them to a place called DS-1. Pell is one of them."],
	["q_venator_coup", "You took the Resolute Dawn, a ship of the old Republic, back from the Empire."],
	["q_darth_vader", "You faced Darth Vader, who has hunted people like the ones in your vision for nineteen years, and you lived."],
	["q_death_star", "DS-1 was the Death Star, and it came for Virelia. You opened its cells, and two prison ships got away: Pell and the others from the Meridian Star are free. Then you steered it away from the moon and blew it up, with Darth Vader right behind you."],
	["q_lost_calf", "You brought the bantha calf Nila home. Jorru and the herd will not forget it."],
]

# [mission that must be finished, name, text]
const PEOPLE: Array = [
	["", "Rim Outfitter", "Runs a stall in Mos Vespera. Found you in your pod and helps you."],
	["", "Captain Orsa Venn", "Flew the Meridian Star."],
	["q_first_blaster", "Pell", "Engineer of the Meridian Star. Gave you her place in the last pod."],
	["q_grapple_rig", "The raiders", "Gangs on Kessara. They robbed your ship. Their boss is Mother Kass."],
	["q_smuggler_freighter", "Dace Ro", "Smuggler and friend of the Corellian Gambler. Hid the survivors."],
	["q_canyon_gas", "Hollis Dray", "Pell's apprentice, kept the air of the Meridian Star clean. Now lives beside the Canyon Watcher's telescope in Mos Vespera."],
	["q_virelia_sanctuary", "Sanctuary Keeper", "Looks after the temple on Virelia, and after your people."],
	["q_virelia_sanctuary", "Lio Farren", "Survivor of the Meridian Star. Counts everybody, every evening."],
	["q_virelia_vault", "Sera Om", "Last of the nine teachers of Virelia. Put out the Homeward Light eleven hundred years ago and hid its stone."],
	["q_virelia_vault", "Imperial Bioworks", "Buys mistwings from poachers. Wants to know how they find crystals by their song."],
	["q_ignis_mine", "Tavi Brek", "Barge pilot of Slag Harbor, child of the Smelter Boss. Refused to steer the night barge."],
	["q_ignis_forge", "Foundry Armorer", "Last smith of Clan Varr, the Mandalorians who built the Cinderforge."],
	["q_arquitens_board", "DS-1", "The secret building site where the Empire sends its prisoners."],
]


static func text(st: HeroStats) -> Array:
	var known := func(e: Array) -> bool: return e[0] == "" or st.completed_missions.has(e[0])
	var out: Array = CHAPTERS.filter(known).map(func(e: Array) -> Array: return ["", "", [e[1]]])
	out.append(["Who is who", "", PackedStringArray(PEOPLE.filter(known).map(func(e: Array) -> String: return "%s: %s" % [e[1], e[2]]))])
	return out
