class_name NpcDialogue
extends RefCounted

# What named people around the planets say when they were not given lines of their own: name -> [title, lines...]
const LINES: Dictionary = {
	# Kessara
	"Moisture Farmer": ["Crimson Mesa Homestead", "Eleven vaporators, and nine of them work on a good day. This is not a good day.", "Take what drips from the ones in town if you must, but give them time to fill up again."],
	"Mesa Mechanic": ["Homestead Repairs", "Speeder pulling to one side? Hold A or D and let the repulsors do the thinking.", "And don't sit on the boost. When that bar runs dry you're just a slow target with a nice paint job."],
	"Oasis Pathfinder": ["Dune Guide", "Three days of dunes behind me, and the water here still looks like a mirage.", "From the oasis go west along the ridge and you reach the Whispering Sanctuary. Walk the last stretch. It deserves that."],
	"Water Trader": ["Oasis Waystation", "Water, shade and gossip. The first two cost extra.", "They say an Imperial skiff only comes when you've really annoyed them. By then you want to be somewhere else."],
	"Sanctuary Hermit": ["Keeper of the Canyon", "The canyon whispers to everyone. Few stay quiet long enough to hear it.", "Meditate at the shrine when you are ready. Nobody masters the Force in a day, and the canyon has no hurry."],
	"Stranded Salvager": ["Gorge Wreck Diver", "My crew left when the raiders moved in. I left my ship in better shape than they left me.", "They don't stand around any more, those raiders. One keeps you busy while the others come round the side.", "If you go down there, there's Beskar among the wrecks."],
	"Dune Smuggler": ["Bone Dunes Hideout", "You didn't see a safehouse, and I didn't see a customer. We're getting along fine.", "Got the Empire after you? The black market in Mos Vespera wipes records. It isn't cheap."],
	"Bone Collector": ["Leviathan Scholar", "Those ribs belonged to something that swam here when all this was sea.", "I measured one tooth. It was longer than my landspeeder."],
	"Windsteppe Ranger": ["Watchtower Lookout", "From up here I can see dust from every speeder on the western plain. You drive too fast.", "Smoke in the south-east is the Imperial ridge. Leave it alone unless you mean it."],
	"Imperial Deserter": ["Formerly TK-4471", "Keep your voice down. I took the helmet off a week ago and I like the air.", "The relay console inside the bunker wipes your heat. Red lights, big Imperial crest, you can't miss it.", "Drop a few of them and they send a patrol. Keep going and they send skiffs full of troopers."],
	"Drydock Foreman": ["Capital Drydock", "Mind the edge. That apron was built for a Venator, not for people looking up at one.", "Use the terminal over there to bring in a capital ship, if you own one."],
	# Ignis Prime
	"Forge Worker": ["Cinderforge", "You get used to the heat. You don't get used to the noise.", "Ask the Armorer about Beskar. Ask me about burn cream."],
	"Foundry Courier": ["Cinderforge", "Can't stop, this ingot is still glowing.", "The road north is guarded. I take the long way round and so should you."],
	"Slag Miner": ["Slag Harbor", "We pull the good ore out before the lava takes it back.", "A vein needs time to cool after you've worked it. Come back later, not sooner."],
	"Harbor Factor": ["Slag Harbor", "Every crate that leaves this harbor has my mark on it. Most of them even arrive.", "The Empire pays late and complains early."],
	"Ingot Trader": ["Slag Harbor", "Prices went up everywhere. Ships, speeders, even lunch.", "Beskar never gets cheaper, so mine it yourself if you can."],
	"Smelter Guard": ["Slag Harbor", "Nothing to see here except molten metal and me.", "If troopers start shooting, get behind something solid. They will do the same."],
	"Refinery Tech": ["Ash Refinery", "If that gauge goes red we run. If it goes white, don't bother.", "Tibanna and open flame. Who designed this place?"],
	"Ore Clerk": ["Ash Refinery", "Four hundred crates in, three hundred ninety-eight out. I will find the other two.", "Sign here. No, don't touch anything, just sign."],
	"Foreman": ["Ash Refinery", "Hard hats on. That includes heroes.", "There's an old obsidian shrine out there. My people won't go near it after dark."],
	"Hauler Pilot": ["Ash Refinery", "My hauler flies like a brick, but it's a brick that pays its bills.", "Saving for a freighter of my own. At these prices, ask me again in ten years."],
	"Ridge Scout": ["Ridge Watch", "From the ridge you see the citadel, the harbor and every patrol in between.", "Imperials call for help once their people start falling. Finish quickly or leave quickly."],
	# Virelia
	"Temple Pilgrim": ["Sylvan Sanctuary", "I walked the mist path for nine days. The lanterns were lit the whole way.", "Sit at the shrine a while. The forest listens back."],
	"Lantern Attendant": ["Sylvan Sanctuary", "One lantern for every traveler who came home. I light them every evening.", "I have a fresh one ready for you. Please come and collect it."],
	"Mistwood Ranger": ["Mistwood Village", "Poachers cut Kyber out of the grove as if it would grow back overnight.", "They hide behind the trees now when you shoot. Walk around them."],
	"Woodwright": ["Mistwood Village", "We only use wood that fell by itself. It makes for slow building and good houses.", "That table took me two winters."],
	"Herbalist": ["Mistwood Village", "This one heals burns, this one helps you sleep, and this one you should not touch.", "Pack something to eat before a long walk. You can have it when you need it."],
	"Canopy Pilgrim": ["Mistwood Village", "Look up. The path above is older than the path below.", "The sunken vault still hums when it rains."],
	"Terrace Trader": ["Emerald Terraces", "Everything here grows on a slope, including my prices.", "Traders from Kessara pay double for shade plants. I don't ask why."],
	"Outpost Guide": ["Emerald Terraces", "Follow the stone lanterns and you can't get lost.", "The observatory ridge is worth the climb on a clear night."],
	"Relic Broker": ["Emerald Terraces", "I broker relics. I do not ask where they were yesterday.", "A real Kyber crystal feels warm in your hand. Glass doesn't."],
	"Sanctuary Scout": ["Emerald Terraces", "Quiet today. That is how I like it.", "If you hear blaster fire from the vault, that's the poachers."],
}


static func apply_to(npc: FrontierNPC) -> void:
	if npc.can_talk or not npc.dialogue_lines.is_empty() or not LINES.has(npc.display_name):
		return
	var entry: Array = LINES[npc.display_name]
	npc.can_talk = true
	npc.npc_role_title = entry[0]
	npc.dialogue_lines = PackedStringArray(entry.slice(1))
