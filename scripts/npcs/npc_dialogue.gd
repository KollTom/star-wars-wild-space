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
	"Bone Collector": ["Leviathan Scholar", "Those ribs belonged to something that swam here when all this was sea.", "I measured one tooth. It was longer than my landspeeder.", "The sandcrawler out there? My family. They said bones do not sell. I said: exactly. So I got off."],
	"Windsteppe Ranger": ["Watchtower Lookout", "From up here I can see dust from every speeder on the western plain. You drive too fast.", "Smoke in the south-east is the Imperial ridge. Leave it alone unless you mean it."],
	"Imperial Deserter": ["Formerly TK-4471", "Keep your voice down. I took the helmet off a week ago and I like the air.", "The relay console inside the bunker wipes your heat. Red lights, big Imperial crest, you can't miss it.", "Drop a few of them and they send a patrol. Keep going and they send skiffs full of troopers."],
	"Drydock Foreman": ["Capital Drydock", "Mind the edge. That apron was built for a Venator, not for people looking up at one.", "Use the terminal over there to bring in a capital ship, if you own one."],
	# Ignis Prime
	"Hollis Dray": ["Apprentice of the Meridian Star", "Breathe in. Now out. You have no idea how well that works up here.", "If you go back down, open the posts on the way. And change nothing with a red wheel on it unless you want to hear it hiss."],
	"Tavi Brek": ["Barge Pilot", "You! You are the one with the charges. I would hug you, but I smell like three weeks of mine.", "If you ever need a barge, she is yours. If you ever need a pilot, I am expensive. For you, not."],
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
	"Jun Marrin": ["Survivor of the Meridian Star", "Dov wants a room without a sky. I want one without a roof. So he lives in the tree, and I sit under it.", "You can breathe in the water of that vault. The crystals do it. I would still like to never do it again."],
	"Ana Farren": ["Survivor of the Meridian Star", "Five weeks asleep, and he put out a second cup for me every morning.", "I don't remember the crash. I remember a song, and turning round to hear it better."],
	"Sanctuary Scout": ["Emerald Terraces", "Quiet today. That is how I like it.", "If you hear blaster fire from the vault, that's the poachers."],
}
# The body each named person has: assets/models/characters/town_<body>.glb. Anyone else keeps the trader's or the scout's.
const BODIES: Dictionary = {
	"barkeep": ["Cantina Barkeep", "Old Joss", "Canopy Innkeeper"],
	"grocer": ["Bazaar Grocer", "Rations Quartermaster", "Spice Cook", "Seed Trader", "Mushroom Seller", "Kitchen Hand"],
	"outfitter": ["Rim Outfitter", "Cloth Trader", "Basket Weaver", "Mira Tan"],
	"rodian": ["Bounty Scout"],
	"gambler": ["Corellian Gambler", "Dune Smuggler", "Market Guest"],
	"noble": ["Upper Terrace Trader", "Terrace Trader", "Relic Broker", "Harbor Factor", "Ingot Trader", "Lamp Seller", "Coolant Trader"],
	"farmer": ["Moisture Farmer", "Water Trader", "Water Carrier", "Harvester", "River Fisher"],
	"mechanic": ["Mesa Mechanic", "Refinery Tech", "Stranded Salvager", "Filter Seller", "Scrap Dealer", "Off-shift Smelter"],
	"foreman": ["Drydock Foreman", "Foreman", "Smelter Boss", "Old Caster"],
	"smith": ["Foundry Armorer", "Forge Worker", "Slag Miner", "Woodwright", "Miner", "Tool Grinder", "Haggling Smith"],
	"pilot": ["Survivor", "Hauler Pilot", "Tavi Brek", "Hungry Hauler", "Lio Farren", "Hollis Dray", "Lost Hauler"],
	"courier": ["Starport Courier", "Foundry Courier", "Ore Clerk", "Crane Hand", "Tessa Quill", "Lantern Apprentice"],
	"ranger": ["Canyon Watcher", "Oasis Pathfinder", "Windsteppe Ranger", "Ridge Scout", "Smelter Guard", "Mistwood Ranger", "Sanctuary Scout", "Outpost Guide", "Spire Ranger", "Quartermaster Bren", "Ranger Captain", "Night Ranger"],
	"hermit": ["Sanctuary Hermit", "Sanctuary Keeper", "Kyber Artisan", "Lantern Maker", "Lamp Warden", "Archivist"],
	"ithorian": ["Herbalist"],
	"jawa": ["Bone Collector"],
	"deserter": ["Imperial Deserter"],
	"citizen": ["Jun Marrin", "Ana Farren", "Vault Diver", "Desert Citizen", "Temple Pilgrim", "Lantern Attendant", "Canopy Pilgrim", "Rope Maker", "Temple Acolyte", "Bedtime Reader"],
}


static func body_of(display_name: String) -> String:
	for body: String in BODIES:
		if BODIES[body].has(display_name):
			return body
	var camper: Array = KessaraCamps.person(display_name)
	return camper[1] if not camper.is_empty() else ""


# What people in the missions say depends on how far this hero is: name -> [[mission, "active" | "done" | "open", lines...], ...].
# The first entry that fits wins; without one they say their usual lines. "open" = the hero can take the mission now.
const STORY: Dictionary = {
	"Rim Outfitter": [
		["q_death_star", "done", "Two prison ships got away before that thing blew up. The people on board say they are from the Meridian Star.", "One of them is called Pell. She asked if somebody made good use of her seat."],
		["q_smuggler_freighter", "done", "So Dace hid them all on Virelia. I have not slept this well since the night you came down.", "He counted, though. Some pods are still missing. Keep your eyes open."],
		["q_first_ship", "active", "Your Meridian Star lies on the west flats. Mind the raiders, they do not share a wreck.", "Find her recorder. It should know what happened to your captain."],
		["q_first_ship", "done", "So Captain Venn stayed so that all of you could get out. We will remember her name here.", "The other pods I found were empty. Somebody was faster than the raiders. Ask the Gambler in the cantina, he knows every pilot."],
		["q_first_ship", "open", "I know where your Meridian Star came down: on the west flats, and she is full of raiders.", "The contract is on the Mission Table. Her hyperdrive could get you flying, and we may learn where the others are."],
		["q_first_blaster", "active", "You slept all day. Do you remember? The Empire shot down your ship, the Meridian Star, and I found you in an escape pod.", "About sixty people were on board, and I saw more pods come down. So you are not the only one who made it.", "If you want to find them, you need a blaster first. Search your pod south of town and take its durasteel to the Fabrication Workbench."],
		["q_first_blaster", "done", "Not bad for somebody who fell out of the sky. Now you can defend yourself.", "Look at the Mission Table. The more people you help, the more of them will help you look for your friends."],
	],
	"Moisture Trader": [
		["q_first_blaster", "active", "You are from that ship the Empire shot down, the Meridian Star. Others came down in pods too, so don't give up on them.", "Your own pod still smokes south of town. Whatever durasteel is left in it is yours. Take it to the Fabrication Workbench."],
		["q_grapple_rig", "active", "Build that DL-44 before you go past the canyon rim. The workbench is by the plaza."],
		["q_first_blaster", "done", "Water is water and trade is trade. At least the pods have stopped falling.", "If you pass my vaporators, leave me a drop."],
	],
	"Twi'lek Pathfinder": [
		["q_grapple_rig", "active", "Blaster first, masts second. Both relays went dark in the same hour, so somebody is still up there.", "They hide behind the rocks at the second mast."],
		["q_grapple_rig", "open", "Two lookout relays above the canyon went dark last night. I put it on the Mission Table.", "Whoever brings me the reason gets my old Grappling Hook drawings."],
		["q_kyber_awakening", "active", "You hear it too? The chime in the canyon?", "Three crystals, one after the other, and then the shrine. I never dared to follow it to the end."],
		["q_kyber_awakening", "done", "You came back from the shrine different. Quieter.", "I do not need to know what it showed you. Watch the ledges out there."],
		["q_grapple_rig", "done", "The relays are lit again, and I sleep better. How does the hook hold?", "The upper terraces give the cleanest view out across the Badlands."],
	],
	"Bounty Scout": [
		["q_canyon_speeder", "active", "My coil is in their chop camp in the southern dunes. Clear it and the loaner is yours for one lap.", "Green ring first, blue rings after. Do not brake for the view."],
		["q_canyon_speeder", "done", "You beat my old time and I have stopped mentioning it. Mostly.", "Keep the 74-Z out of the sand and she will outlive us both."],
		["q_canyon_speeder", "open", "A raider crew in the southern dunes took a clean 74-Z apart. My 74-Z.", "The contract is on the Mission Table, if you would rather ride than walk."],
	],
	"Corellian Gambler": [
		["q_smuggler_freighter", "active", "The Lucky Sabine is drifting on the Kessara lane, and Dace is not answering.", "He is the one who picked up your people. If he is gone, nobody knows where they are."],
		["q_smuggler_freighter", "done", "We found Dace, alive. I owe him two hundred credits, and I have never been so glad about a debt.", "Treat the Sabine well. She pulls to the left when she is worried."],
		["q_smuggler_freighter", "open", "You are looking for the people from the pods? My friend Dace picked them up with his YT-1300, and hid them somewhere.", "An hour ago his ship went dark. It is on the Mission Table. You can fly now, so I am asking you."],
	],
	"Upper Terrace Trader": [
		["q_ignis_forge", "done", "So it was you who woke the old forge? Beskar prices dropped for a whole afternoon."],
	],
	"Hollis Dray": [
		["q_canyon_gas", "active:7", "You came up! I counted. I got to ninety, and then I lost count, because I was screaming a little.", "Give me your helmet for a moment. This mesh is my own recipe. Five minutes, not three. That is for the seat.", "I think I'll stay here. The Watcher has a telescope and nobody to talk to. I have five weeks of things to say."],
		["q_death_star", "done", "Pell is free. She called on the radio, and the first thing she said was: 'Did you clean the mesh?'", "I said yes. Then I couldn't say anything for a while."],
		["q_arquitens_board", "done", "DS-1. So that is where they took her. Pell could not even pass a broken lamp without fixing it. I hope she fixes nothing for them.", "Bring her back. I kept her tools."],
		["q_canyon_gas", "done", "Look what the air is doing. Nothing! It is just lying around, everywhere, for free.", "I put a finer mesh into your filter. Five minutes now, not three. Pell would say four and a half, so better not count on the rest."],
	],
	"Canyon Watcher": [
		["q_canyon_gas", "active:6", "I saw the Cork go past my window! My grandfather always said it works. Nobody believed him, he told a lot of stories.", "And then the gas came up behind it, higher than I ever saw it. Get out of there!"],
		["q_canyon_gas", "active", "Look down there, past the bridge. Every night, always at the same hour: three short, three long. Gas does not blink.", "Miners dug for that gas long before my time. My grandfather was one of them. They had air posts along the trail, a shelter at the end, and masks. This is his drawing of the filter.", "I have watched that light for five weeks and told myself it is a loose wire. Please. Go and tell me that it is a loose wire."],
		["q_death_star", "done", "That moon that was no moon is gone. It burned brighter than both suns. I counted the stars twice to be sure.", "All quiet now. I hardly know what to do with it."],
		["q_venator_coup", "done", "There is a shadow behind the moons that was not there last week. It does not move like a moon.", "Talk to someone at the Mission Table. Please."],
		["q_canyon_gas", "open", "Do you have good eyes? There is a light at the bottom of the canyon, every night. Nothing lives in that gas.", "I put it on the Mission Table. I can't climb any more, and I can't sleep either."],
		["q_cr90_heist", "done", "A corvette over my own canyon, and she is on our side. I never thought I would log that."],
		["q_canyon_gas", "done", "It was not a loose wire. It was Hollis, and Hollis talks. All day.", "I have not been this happy in years."],
	],
	"Foundry Armorer": [
		["q_ignis_volcano", "active", "Oru Varr was the last chief of my clan. Oru closed the sluice at the rim, so that nobody could melt beskar for the highest bidder.", "But the mountain needs that way out. The Empire's drill has woken it, and now the pressure looks for another one. Slag Harbor is the lowest point.", "Climb the Anvil and open the sluice. I am too old for the ledges, and I have been too proud to ask."],
		["q_ignis_volcano", "done", "The clan's channel is full of light again. I stood beside it all night like a child.", "You left a tenth in the rock, as it should be. The mountain keeps the bill, and today we are even."],
		["q_ignis_volcano", "open", "The drill is silent, and still my cups rattle on the shelf. The mountain is not finished.", "There is something my family never told anybody. I think it is time. Will you climb for me?"],
		["q_ignis_forge", "active", "Clan Varr poured the last beskar at Cinderforge. Now stormtroopers use it as a camp.", "Take it back, open the vault, wake the crucible. I will bring the ingots."],
		["q_ignis_forge", "done", "The forge has not gone cold since that day. My grandmother would have wept, and then complained about the smoke.", "Beskar remembers the hand that shapes it. Some of it now remembers yours."],
		["q_ignis_forge", "open", "You came a long way for a warm evening. The forge my clan built is an Imperial camp now.", "I put up a contract. The Mission Table has it."],
	],
	"Tavi Brek": [
		["q_ignis_volcano", "done", "They rang the bell twice, once for the mine and once for you. I cried, and if you tell anybody I will deny it.", "The night barge carries ore now. Real ore. I checked every box myself."],
		["q_ignis_volcano", "active", "You are climbing the Anvil? On purpose? Take the west path, and do not stop to look at the view when things start falling."],
	],
	"Harbor Factor": [
		["q_ignis_volcano", "done", "The lake went down by four metres. The whole lower street is still here.", "I kept the old papers, all the ones that say 'ore'. They hang on my wall. Somebody has to remember."],
		["q_ignis_mine", "done", "Tavi is back and does not speak to me. That is fair.", "I ring the shift bell myself now, every evening, until everybody is home."],
		["q_ignis_barge", "done", "I signed those papers every night, and every night I told myself that I could not read my own handwriting.", "Talk to the Smelter Boss in Cinderforge. Tavi Brek is their child. I did not have the courage."],
		["q_ignis_barge", "active", "Not so loud. The night barge goes to the Imperial pier, and the papers say ore.", "If you open what I was too scared to open, come back and tell me. I will not run away this time."],
		["q_ignis_barge", "open", "You have a ship, so you can leave again. That makes you the only person here I can ask.", "There is a barge that sails at night. I need somebody to look at the cargo. I need it not to be me."],
	],
	"Ridge Scout": [
		["q_ignis_mine", "done", "Four hours without a shock. The fleas are lying in the sun like fat old miners.", "But the Anvil is still swollen. I can see it from here. Ask the Armorer, that family knows the mountain."],
		["q_ignis_fleas", "done", "The shocks begin right under the Magma Bastion. That is no volcano. That is a drill.", "They dig where Clan Varr put its boundary stones. The Smelter Boss should hear about this."],
		["q_ignis_fleas", "active", "The fleas feel it minutes before my instruments do. When they run, do not think. Run after them.", "Gauges first, one beside each nest. And if you hear me shout, get under a roof."],
		["q_ignis_fleas", "open", "My great-grandmother wrote down every eruption for sixty years. None of them kept a timetable. These do.", "I need three gauges set out between the flea nests, and somebody with fast legs."],
	],
	"Foreman": [
		["q_ignis_fleas", "done", "Two hundred people under the roofs in one minute. The siren stays on now, and the Empire can send me the bill."],
	],
	"Slag Miner": [
		["q_ignis_mine", "done", "The bell rang last night. Henrik sat at our table and ate for three.", "He does not talk about the Deep Shift yet. We do not ask."],
		["q_ignis_barge", "done", "So you opened the boxes. We all knew. That is the worst part, everybody here knew."],
	],
	"Smelter Boss": [
		["q_ignis_mine", "active", "I sat here for three weeks and shouted at metal, because I could not shout at anybody else.", "My Tavi is in there. The Deep Shift, under the Magma Bastion. Open every cage, not only that one."],
		["q_ignis_mine", "open", "The Factor told me what you found. Tavi did not fall into the lava. Tavi is in the Deep Shift.", "I have two hundred workers who can swing a hammer, and nobody who can shoot. Will you go?"],
		["q_darth_vader", "active", "You are really going up to the Sanctum? Then finish your drink first."],
		["q_darth_vader", "done", "The patrols stopped coming past the Sanctum. Nobody here says your name out loud, but everybody knows it."],
		["q_ignis_mine", "done", "Tavi eats, sleeps and argues with everybody. I have never been so happy to lose an argument.", "Your drinks are free here. Forever. I had it welded onto the wall."],
	],
	"Lio Farren": [
		["q_death_star", "done", "Pell answered. I read the name aloud, and somebody behind me said 'here'. I dropped my list into the fountain."],
		["q_virelia_light", "done", "Ana says I look thin. Ana says I should sit down. Ana says all kinds of things, and I write down every word.", "I still count every evening. But now I count with somebody."],
		["q_virelia_light", "active", "There is a name I never told you about. Pod two, first one out. Ana Farren.", "I'm not asking. I only thought somebody should know, if you are going to light a light for lost people."],
		["q_virelia_vault", "done", "The Star Reader is running through the city and calling for you. The Star Reader never runs."],
		["q_virelia_names", "done", "Jun came by and said 'here' before I even called the name. Then again. We were both quite silly about it.", "Fewer names now. Not none."],
		["q_virelia_names", "active:2", "The Listener saw the pod? Then look at the shore. And whatever you find, tell me the truth. I can add and I can subtract."],
		["q_virelia_names", "active", "Sixty of us went aboard. Forty came here with Dace Ro. Every evening I read out the names, and some don't answer.", "The night we landed, something fell at the Kyber Mirror Lagoon. The Crystal Listener heard it. Would you ask her? Nobody here can go that far."],
		["q_virelia_names", "open", "Every evening I read out the names of the Meridian Star. You weren't here, so I read yours too.", "Now you've answered. Would you help me with another one?"],
	],
	"Crystal Listener": [
		["q_virelia_light", "done", "All the crystals of the lagoon have the same note now. I sat here for thirty years, and I never knew that they were out of tune."],
		["q_virelia_names", "active:2", "There, on the shore behind me. I kept the rain out of it. It seemed polite."],
		["q_virelia_names", "active", "Yes. Something came down, and all the crystals rang at once. It lies on the shore behind me.", "Somebody climbed out and walked round the lagoon, towards people with lamps. I called out. But nobody ever listens to a listener."],
	],
	"Dov Marrin": [
		["q_virelia_names", "active:5", "Row nine? You mean... Jun? Jun is alive?", "I asked for a room without a sky, because I last saw my brother in it. Excuse me. I have to... which way is down? I live in a tree, I always forget which way is down."],
		["q_virelia_names", "done", "Jun eats for three and refuses to sleep under a roof. I bring up breakfast. I mean down. I bring it down."],
	],
	"Relic Broker": [
		["q_virelia_vault", "active:1", "The treasure hall is cut into the rock in the north, on the upper terrace. The pumps stand far below, under water. Just walk in, you can breathe there.", "If you hear singing down there, don't be afraid. Be polite."],
		["q_virelia_vault", "active", "They sold me a stone tablet from the vault. I paid well, and I didn't ask. That is my whole trade, not asking.", "Then I read it. 'Here lies the light that called everybody. We drowned it, so that nobody could use it against you.' And I had bought it for the price of a chair."],
		["q_virelia_vault", "open", "You opened the cages at the vault. So you know who my suppliers are. I didn't. I took care not to.", "I'd like to be somebody else for one afternoon. Would you help me with that?"],
		["q_virelia_vault", "done", "I gave the tablet back. To the river, actually. It seemed to know what to do with it.", "Business is worse, and I sleep better. I should have checked the exchange rate years ago."],
	],
	"Star Reader": [
		["q_virelia_light", "done", "Three ships last night. None of them knew why they changed their course. They just felt like it.", "Lower your voice, please. She is singing."],
		["q_virelia_light", "active:1", "The Elder Monoliths first, in the north. Then the crystal here. I have waited all my life, I can manage one more afternoon."],
		["q_virelia_light", "active", "So it exists. They called this place an observatory, but nobody ever watched the stars from here. The stars were supposed to watch us.", "The nine teachers built a light that sings. Ships in the mist belt heard it and came home. Then their enemies heard it too, and they put it out.", "Read what they wrote at the Elder Monoliths before you light it. It's rude to wake somebody up without knowing their name."],
		["q_virelia_light", "open", "The vault has stopped humming. I noticed it at breakfast. You took something out of there, didn't you?", "Is it about this big, and does it feel as if somebody were holding your hand?"],
	],
	"Stone Reader": [
		["q_virelia_light", "done", "You read three of them and lit a light. I have read all nine for twenty years and lit a pipe.", "The tenth place is still empty. Good. Leave it like that."],
	],
	"Lantern Attendant": [
		["q_virelia_light", "done", "I saw yours from here last night. Small, steady, a little crooked. It suits you.", "Pell's is filled with oil. I only wait for somebody to light it."],
	],
	"Sanctuary Keeper": [
		["q_virelia_light", "done", "People ask me if the Empire will hear the light. The Empire hears noise. You have to miss somebody to hear a song."],
		["q_virelia_sanctuary", "active", "Your people from the Meridian Star are safe in the village, as long as nobody finds them. The poachers are too close.", "The mistwings sit in cages and the drill still turns. Free them, stop it, and then come and rest at the shrine."],
		["q_virelia_sanctuary", "done", "Listen. The groves are singing again. The children from your ship sing with them.", "There is a place at the shrine for you whenever the galaxy gets loud."],
		["q_virelia_sanctuary", "open", "Poachers came with cages and a drill, and a hunter to guard them.", "I asked for help at the Mission Table. I did not expect anyone to come."],
	],
}


# Conversations with ready-made answers: name -> node -> {"say": lines, "do": [what, mission], "answers": [[text, next node or ""], ...]}.
# The first node comes from _first_node(); "usual" without "say" uses the lines the person says anyway.
const TALKS: Dictionary = {
	"Jorru": {
		"later": {"say": ["Sun to you, stranger. Mind the big one, she steps on feet.", "You walk around here without a blaster? Then stay close to the walls. There are massiffs in the north."],
			"answers": [["Nice animals.", "herd"], ["Goodbye.", ""]]},
		"herd": {"say": ["Three grown ones and two calves. My mother walked with their grandmothers.", "They remember everybody who was ever kind to them. And everybody who was not."]},
		"open": {"say": ["You there. Have you seen a bantha calf? This high, too much hair, no sense at all.", "Massiffs came in the night and she ran. Her mother has not eaten since."],
			"answers": [["I will help.", "yes"], ["What happened exactly?", "story"], ["I don't have time for that.", "no"]]},
		"story": {"say": ["Three of them came over the rise. The herd made a circle, as they do, and Nila stood on the wrong side of it.", "She is brave for her size. That is the problem. She thinks she can outrun anything.", "I would go myself, but if I leave the others there will be nobody here to come home to."],
			"answers": [["I will bring her back.", "yes"], ["I can't. I'm sorry.", "no"]]},
		"yes": {"do": ["accept", "q_lost_calf"], "say": ["You will? Then take this comlink, so I can tell you what she likes.", "She ran north, away from the walls. Her name is Nila."],
			"answers": [["I'm on my way.", ""], ["How do I get massiffs to leave?", "advice"]]},
		"advice": {"say": ["You do not have to kill them. Hurt one badly enough and the whole pack loses its courage.", "And do not wave a blaster at my herd while you practise."], "answers": [["Understood.", ""]]},
		"no": {"say": ["No. I suppose everybody is busy.", "If you change your mind, I am not going anywhere."]},
		"active": {"say": ["Nila is still out there, north of here. I keep looking at that rise."],
			"answers": [["I'm working on it.", ""], ["How do I get massiffs to leave?", "advice"], ["Find somebody else.", "give_up"]]},
		"give_up": {"do": ["cancel", "q_lost_calf"], "say": ["Then give me the comlink. Somebody will come. Somebody has to."]},
		"home": {"do": ["reward", "q_lost_calf"], "say": ["Look at her mother. Look at that. She has not made that sound for two days.", "It is not much, but take it. And come by whenever you like. The herd knows you now."],
			"answers": [["She was very brave.", "brave"], ["I got chewed on by massiffs for this.", "chewed"], ["Take care of her.", ""]]},
		"brave": {"say": ["Do not tell her that! She will only do it again."]},
		"chewed": {"say": ["Ha! Then you are a herder now. We all have those scars.", "Mine is on the other side. No, I will not show you."]},
		"after": {"say": ["There you are! Nila has been standing at the edge of the camp all morning. I think she was waiting for you."],
			"answers": [["How is she?", "how"], ["Any more trouble with massiffs?", "peace"], ["Goodbye.", ""]]},
		"how": {"say": ["Fat. Loud. She ate a blanket.", "In other words, she could not be better. Go and say hello, her mother will let you."]},
		"peace": {"say": ["Not one. They tell each other things, I am sure of it. 'Stay away from that camp, a crazy one lives there.'"]},
	},
	"Barkeep Vex": {
		"usual": {"answers": [["Heard anything lately?", "rumour"], ["Who are the regulars?", "regulars"], ["Goodbye.", ""]]},
		"rumour": {"say": ["There is a herder with a camp north-west of the walls. Jorru. Comes in once a week for water and never says a word.", "Yesterday Jorru asked every table for help, twice. Something about a lost calf. Nobody stood up."],
			"answers": [["I'll look into it.", ""], ["Not my problem.", ""]]},
		"quiet": {"say": ["Quiet day. The Gambler is losing, the Scout is lying about lap times, and somebody drank my best blue milk.", "If you want noise, the Mission Table is outside."]},
		"regulars": {"say": ["A gambler from Corellia who has never paid a tab, and a deserter who thinks nobody has noticed the haircut.", "I notice everything. I just do not talk about it. Except now."]},
	},
	"Imperial Deserter": {
		"usual": {"answers": [["Why did you leave?", "why"], ["I never saw you.", "thanks"], ["The Empire pays for people like you.", "threat"]]},
		"why": {"say": ["They told us the village was full of rebels. It was full of goats.", "I aimed high. My sergeant noticed. So I walked, and I have not stopped being glad."], "answers": [["You did the right thing.", "thanks"], ["Goodbye.", ""]]},
		"thanks": {"say": ["Then we never met. If you go into that bunker, the relay console is on the left. You did not hear that from me either."]},
		"threat": {"say": ["And it pays a year late, in vouchers. I used to fill in the forms.", "You are joking. You are joking, yes? ...Please leave."]},
	},
}
# Traders in the camps, see kessara_camps.gd
const CAMP_TRADE: Dictionary = {
	"usual": {"answers": [["Show me what you have.", "trade"], ["Who lives here?", "camp"], ["Goodbye.", ""]]},
	"camp": {"say": ["People who would rather hear the wind than the town. We hunt what we eat and nothing more, and we leave the banthas to Jorru.", "Keep your blaster down by the tents and you are welcome at the fire."],
		"answers": [["Show me what you have.", "trade"], ["Goodbye.", ""]]},
	"trade": {"do": ["trade"]},
}
const HELP_ANSWERS: Array = [["I will help.", "yes"], ["I don't have time for that.", ""]]


static func gives_work(who: String) -> bool:
	return who == "Jorru" or (STORY.get(who, []) as Array).any(func(e: Array) -> bool: return e[1] == "open")


static func has_work(who: String, st: HeroStats) -> bool:
	return _first_node(who, st) in ["open", "home"] if who == "Jorru" else _open_mission(who, st) != ""


static func _open_mission(who: String, st: HeroStats) -> String:
	var said: PackedStringArray = now(who, st)
	for e: Array in STORY.get(who, []):
		if e[1] == "open" and PackedStringArray(e.slice(2)) == said:
			return str(e[0])
	return ""


static func _first_node(who: String, st: HeroStats) -> String:
	if who != "Jorru":
		return "usual"
	var m: Dictionary = MissionManager.find_active(st, "q_lost_calf")
	if not m.is_empty():
		return "active" if MissionManager.current_step(m) in [0, 1, 2] else "home"
	if MissionManager.is_mission_completed(st, "q_lost_calf"):
		return "after"
	return "open" if bool(MissionManager.can_accept_track_a(st, "q_lost_calf")["ok"]) else "later"


# Somebody is spoken to: their lines, and answers where they have some
static func converse(who: String, role: String, usual: PackedStringArray, world: Node) -> void:
	var st: HeroStats = world._hero.stats
	var fitting: PackedStringArray = now(who, st)
	var lines: PackedStringArray = usual if fitting.is_empty() else fitting
	var tree: Dictionary = TALKS.get(who, CAMP_TRADE if KessaraCamps.is_trader(who) else {})
	var offer: String = _open_mission(who, st)
	if offer != "":
		tree = {"usual": {"answers": HELP_ANSWERS}, "yes": {"do": ["accept", offer], "say": ["Good. I will be on the radio. Your journal has the details."]}}
	_say(who, role, tree, "usual" if offer != "" else _first_node(who, st), lines, world)


static func _say(who: String, role: String, tree: Dictionary, key: String, usual: PackedStringArray, world: Node) -> void:
	var st: HeroStats = world._hero.stats
	if key == "rumour" and not bool(MissionManager.can_accept_track_a(st, "q_lost_calf")["ok"]):
		key = "quiet"
	var node: Dictionary = tree.get(key, {})
	if node.has("do"):
		_do(node["do"], world)
		if node["do"][0] == "trade":
			return
	var answers: Array = (node.get("answers", []) as Array).filter(func(a: Array) -> bool:
		return a[1] != "give_up" or MissionManager.can_cancel(MissionManager.find_active(st, "q_lost_calf")))
	var lines: PackedStringArray = PackedStringArray(node.get("say", usual))
	if answers.is_empty():
		GameEvents.dialogue_requested.emit(who, role, lines)
		return
	GameEvents.dialogue_choice_requested.emit(who, role, lines, PackedStringArray(answers.map(func(a: Array) -> String: return a[0])), func(i: int) -> void:
		if str(answers[i][1]) != "" and is_instance_valid(world):
			_say(who, role, tree, answers[i][1], usual, world))


static func _do(what: Array, world: Node) -> void:
	var st: HeroStats = world._hero.stats
	match str(what[0]):
		"accept":
			if bool(world._mission_mgr.accept_mission(st, what[1]).get("ok", false)):
				world._hero.commit_hero_progress()
		"reward":
			world._mission_mgr.complete_mission(st, what[1], world._hero)
		"cancel":
			world._mission_dir.cancel(what[1])
		"trade":
			world.open_camp_trade()


# Lines that fit what this hero has done, empty when nothing special applies
static func now(who: String, st: HeroStats) -> PackedStringArray:
	for e: Array in STORY.get(who, []):
		var fits: bool
		match str(e[1]).get_slice(":", 0):
			"active":  # "active:5" = active and at step 5 or later
				fits = st.active_missions.any(func(m: Dictionary) -> bool:
					return str(m["mission_id"]) == e[0] and MissionManager.current_step(m) >= int(str(e[1]).get_slice(":", 1)))
			"done":
				fits = MissionManager.is_mission_completed(st, e[0])
			"open":
				fits = bool(MissionManager.can_accept_track_a(st, e[0])["ok"])
		if fits:
			return PackedStringArray(e.slice(2))
	return PackedStringArray()


static func apply_to(npc: FrontierNPC) -> void:
	if npc.display_name == "Jorru":
		npc.can_talk = true
		npc.npc_role_title = "Bantha Herder"
		return
	if npc.can_talk or not npc.dialogue_lines.is_empty():
		return
	var entry: Array = LINES.get(npc.display_name, [])
	if entry.is_empty():
		var camper: Array = KessaraCamps.person(npc.display_name)
		if camper.is_empty():
			return
		entry = [camper[2]] + (camper[5] as Array)
	npc.can_talk = true
	npc.npc_role_title = entry[0]
	npc.dialogue_lines = PackedStringArray(entry.slice(1))
