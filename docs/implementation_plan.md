# Star Wars: Wild Space — Master Game Design & Implementation Plan

> **Repository:** `KollTom/star-wars-wild-space` (Brand-new clean codebase)  
> **Engine:** Godot 4.7.2 Stable (GDScript 2.0 + Jolt 3D Physics + Vulkan Forward+/Mobile)  
> **Visual Direction:** *Stylized Clone Wars / Hand-Painted Magic* + *1977–1983 Original Trilogy "Used Future"* (Anti-Slop)  
> **Target Platforms:** Windows 10/11 Client (Portable + Installer), Windows Dedicated Server, Linux x86_64 VPS Dedicated Server  
> **Hardware Baseline:** Locked to smooth **60 FPS on AMD Ryzen 5 5625U (Radeon iGPU, 15.4 GB RAM)** with scalable High/Cinematic presets for dedicated GPUs.

---

## 1. Visual Target & Anti-Slop Art Direction

We intentionally reject generic dark-mode glassmorphism, glossy plastic shaders, and neon-cyan-on-black "AI-slop" sci-fi. Instead, **Star Wars: Wild Space** fuses the **hand-painted angular brushwork of *Star Wars: The Clone Wars* (Season 7)** with the **warm, lived-in practical magic of the 1977–1983 Original Trilogy & Ralph McQuarrie concept paintings**.

Why this visual direction is a strategic superpower:
1. **Seamless Player Creations:** Because worlds, ships, and characters use sculpted angular planes and hand-painted weathered textures, **custom player-sculpted voxel/beveled-plate weapons, armor, droids, machines, and starships look 100% native to the universe** rather than clashing with photoreal terrain.
2. **Timeless Magic at 60 FPS on iGPU:** Atmosphere comes from **silhouette, hand-painted albedo brushwork, stylized bevel normals, warm AgX filmic tonemapping, painted twilight skies, volumetric distance haze, and 4-cascade sun shadows** — not heavy ray tracing.
3. **Tactile Diegetic UI:** Riveted durasteel-graphite and oxidized brass frames, warm Beskar amber phosphor readouts, and vintage Star Wars technical drafting lines.

````carousel
![Stylized Hand-Painted Frontier Spaceport — visual target for planets, brushwork architecture, volumetric twin-moon twilight, and beveled modular ships](C:/Users/Tom/.gemini/antigravity/brain/6065b565-e2fe-41e9-a772-0fda55931856/concept_05_stylized_frontier_1798416078902.jpg)
<!-- slide -->
![2D Layer-by-Layer Voxel & Beveled-Plate Custom Designer — slice scrubber, symmetry, shape stamps, functional core wiring, live 3D rotating viewport, and analog stat gauges](C:/Users/Tom/.gemini/antigravity/brain/6065b565-e2fe-41e9-a772-0fda55931856/concept_06_2d_layer_sculptor_ui_1798416020580.jpg)
<!-- slide -->
![Walkable Starship Interior Hub — engineering workbench, leather lounge, holo-Sabacc table, bacta pod, grated cyan hyperdrive core, and panoramic cockpit view](C:/Users/Tom/.gemini/antigravity/brain/6065b565-e2fe-41e9-a772-0fda55931856/concept_02_starship_interior_1798415507993.jpg)
<!-- slide -->
![6-DOF Starfighter Cockpit & Volcanic Orbit Dogfight — worn canopy struts, 3D spherical holographic radar orb with elevation stalks, and vintage vector targeting HUD](C:/Users/Tom/.gemini/antigravity/brain/6065b565-e2fe-41e9-a772-0fda55931856/concept_04_cockpit_flight_v2_1798415512373.jpg)
````

---

## 2. Core Game Pillars & Sandbox Life-Sim Systems

### 2.1 Multiple Locked Heroes & Progression
- **Account Roster:** Each player account stores multiple independent heroes (up to 6 slots).
- **Locked Identity at Creation:** When creating a hero, you select your **Origin Archetype**, species/stylized body customization, and starter trait — once confirmed, that hero's core archetype is permanently locked:
  - **Force Exile:** Unlocks the **Force Attunement** system (meditate at shrines, align kyber crystals, complete trials to train **Force Double Jump**, **Force Push/Pull**, **Lightsaber Deflect/Throw**, **Force Sense**, **Force Dash**).
  - **Wild Space Slicer / Engineer:** Unlocks deep **Tech & Fabrication Mastery** (hack Imperial relays to scrub Heat, slice locked vaults/turrets, higher 2D Blueprint Grid precision & lower material waste when crafting weapons, armor, droids, machines, and starships).
  - **Frontier Hunter:** Starts with tactical visor & gauntlet rig, bonus bounty intel payouts, weapon stability, and expanded armor gadget power budget.
  - **Ace Drifter / Smuggler:** Starts with a beat-up light shuttle, boosted 6-DOF thruster tuning, black-market fence access, and Sabacc bluff perks.
- **Short Playable Lore Intro:** Every new hero begins with a 60–90 second atmospheric arrival sequence (landing in a sandstorm / waking in a frontier safehouse / drifting out of hyperspace) + tailored starting gear, then drops straight into total sandbox freedom.

### 2.2 Fluid Movement, Camera & Combat Feel
- **Dual Camera (`V` to toggle):**
  - Crisp **First-Person** view (with visible custom weapon/saber/commlink rigs and helmet visor frame).
  - **Third-Person Spring-Arm Camera** (`SpringArm3D` with collision sphere so it never clips through walls, dynamic over-the-shoulder aim offset, and smooth sprint/boost FOV kick).
- **Movement Kit:**
  - Walk / Sprint / **Crouch & Slide**
  - **Dodge Roll** with invincibility frames (`0.28s` i-frames, stamina cost, directional blend animation)
  - **Force Double Jump** (trained Force users)
  - **Jetpack Flight** (whenever an armor/backpack with a Jetpack Functional Core is equipped; fuel + thruster audio + exhaust particles)
  - **Grapple Hook** (raycast swing/zip pull when a Grapple Core is slotted)
- **Punchy Combat Feel:**
  - Lightsaber melee combos, directional block/deflect (returns blaster bolts toward aim reticle!), Force powers, and custom projectile/plasma blasters.
  - **Juice:** `35–55ms` hitstop freeze on melee/crit impacts, trauma-based camera shake, sparks/scorch decals, and **stylized floating damage popups** (`78!` critical hits in glowing Beskar amber, normal hits in bone-white).
- **Custom Helmet / Visor HUD & 8 Tactical Armor Gadgets:**
  - Your HUD is **earned and diegetic**: slotting Functional HUD Chips into a custom-designed helmet, visor, or tactical glasses enables live **Enemy Threat Markers**, **Weakspot Highlights**, **3D Minimap Projection**, **Tactical AI Copilot Barks**, **Thermal/Night Mode**, and **Bounty Rangefinder**.
  - **8 Slottable Armor Gadgets:** (1) Jetpack Thruster, (2) Wrist Grapple, (3) Energy Buckler Shield, (4) Wrist Flamethrower/Micro-Dart, (5) Bacta Auto-Injector, (6) Optical Thermal Cloak, (7) Mag-Boots (walk on ship exteriors/steep steel), (8) Sensor Pulse Ping.

### 2.3 Anti-Stuck, Revive & Zero-Punishment Death
- **Downed & Revive:** Reaching `0 HP` puts you in a **Downed** state; squadmates can revive you with a **Medkit** (`3s` channel).
- **No Permanent Loss:** If the whole squad falls (or you bleed out solo), you respawn safely at your **Frontier Safehouse or nearest Docked Ship**. Credits, blueprints, gear, and Force/Tech progress are **never lost** — only active sub-encounter enemies reset health.
- **Anti-Stuck (No Cheap Teleportation):**
  - *Multiplayer:* Stranded on a planet without a ship? Call a friend on your **Commlink** so they can fly down, lower their boarding ramp, and pick you up!
  - *Singleplayer:* Escape Menu **"Return to Home / Ship"** (or rejoining) extracts you safely to home/ship while only resetting minor active combat/sub-mission state.

---

## 3. Flagship Feature: 2D Layer-by-Layer Custom Sculptor & Fabrication

> [!IMPORTANT]
> **Design Anywhere vs. Build Physically:** Players can open the **2D Schematic Sculptor** anytime on their Datapad/Drafting Terminal to invent and save blueprints for free (and share blueprints with friends). Actually **materializing** that blueprint into a 3D object in the galaxy requires feeding real alloys/components into a **Fabricator / Workbench / Shipyard Drydock** that you either buy or **custom-design and build yourself**!

### 3.1 How the 2D Layer-by-Layer Sculptor Works
1. **Orthographic Slice Canvas (`Z` Stack Scrubber):**
   - Sculpt arbitrary 3D shapes slice-by-slice in 2D (vertical layer stack e.g. `Z = -6` to `+6` for ships, `-3` to `+3` for gear) with translucent **onion-skin ghost outlines** of `Z-1` and `Z+1` so 3D form is always intuitive.
   - Toggle **X/Y Mirror Symmetry**, pan/zoom, paint-drag, box-fill, eyedropper, and unlimited Undo/Redo.
2. **6 Stylized Geometric Stamps + Hand-Painted Material Swatches:**
   - **Shapes:** `Cube`, `Bevel-Edge`, `45° Wedge`, `Corner-Slope`, `Cylinder/Strut`, `Glass/Viewport` (each rotatable in `90°` increments).
   - **Materials:** Weathered Beskar, Brushed Durasteel, Painted Hull (Ochre, Rebel Crimson, Cobalt, Olive, Ivory), Sandstone, Worn Leather, Wood Grip, Glowing Plasma/Lamp Trim, Transparent Glasteel.
3. **Functional Cores & Power/Signal Wiring:**
   - Drop real functional modules directly into any 2D slice and optionally drag clean conduit wires between them (Power Source → Core, or Trigger → Emitter):
     - **Weapons (`16×32×12` micro-grid):** Blaster Emitter, Plasma Coil, Power Cell, Optic Scope, Cooling Fin, Kyber Chamber, Grip/Trigger.
     - **Helmets / Visors / Glasses (`14×14×14`):** Visor Glass, Enemy Tracker Chip, Weakspot Scanner Chip, Minimap Holo-Chip, AI Copilot Core, Commlink Mic.
     - **Armor (`18×22×12`):** Armor Plate Matrix, Power Pack, and up to **8 Gadget Hardpoints**.
     - **Handheld Devices / Commlinks / Datapads (`10×16×4`):** Holo-Screen, Voice Transceiver, Slicer Processor, Galaxy Nav Chip, Ship Remote Beacon.
     - **Mini-Robots / Droids (`16×16×20`):** Droid Brain Core, Repulsor/Wheel/Leg Drive, Tool Arm, Scanner Eye, Mini-Turret, Cargo Hopper.
     - **Custom Workbenches & Machines (`24×24×20`):** *Total freedom to engineer better machines!* Combine **Fabricator Nozzles** (determines craft speed & precision tier), **Frame Gantry Struts** (defines max printable blueprint volume!), **Alloy Smelter Core** (unlocks Beskar/High-Tier alloys), **Cooling Units**, and **Reactor Cores**.
     - **Small Fighters (`24×28×12`) & Big Walkable Ships (`40×64×20`):** Pilot Seat Core, Hyperdrive Core, Sublight Thrusters, S-Foil Hinge Actuator, Shield Generator, Laser/Torpedo Hardpoints, Boarding Ramp Core, Walkable Deck Tiles, Bacta Pod, Sabacc Table, Onboard Workbench Pad, Cargo Bay.
4. **Real-Time 3D Compiler (`VoxelPlateMesher`) & Stat Simulator:**
   - Runs live on every stroke into the right-hand **3D Preview SubViewport**:
     - Culls hidden interior faces + merges coplanar flats (**Greedy Meshing**) so even complex player-built ships render in **1–3 draw calls**!
     - Auto-generates crisp **Jolt Compound Box/Convex Colliders** (and walkable interior floor/wall navmesh volumes for large ships!).
     - Live physics & stat derivation: **Mass**, **Center of Mass vs. Thrust**, **Power Output vs. Draw**, **Heat Dissipation**, **Armor Integrity**, **DPS / Recoil / Fire Rate**, and **Raw Material Recipe**.

### 3.2 Physical Fabrication & Planetary/Ship Grid Building
- **Fabricating Blueprints:** Load a blueprint into a compatible machine (Hand-Bench for gear/devices, Droid Bay for droids, Planetary/Orbital Drydock Gantry for ships), insert the computed materials (Durasteel, Beskar, Kyber, Circuits, Tibanna), and watch the item assemble live with sparks and holo-scan beams.
- **Snapped Block-Grid Building (Fortnite-Style):**
  - Build outposts, landing pads, hangars, and safehouses on any planet's buildable frontier zones — AND furnish/partition the walkable interior of your big starships — using a responsive `2.0m` snapped structural grid (Foundations, Walls, Doorways, Ramps, Floors, Roofs, Turrets, Landing Beacons, Custom Workbenches).

---

## 4. Living Galaxy, Walkable Ships & 6-DOF Spaceflight

### 4.1 Three Launch Planets (Expandable Data-Driven World Packs)
1. **Kessara (Twin-Sun Canyon Frontier — Tatooine Inspiration):**
   - **Mos Vespera Spaceport Plaza:** Sun-baked sandstone domes, bazaar stalls, walking citizens & droids, patrolling sky ships.
   - **Enterable Detailed Interiors:**
     - *Cantina & Bounty Guild Hall:* Bar, stools, glowing bottles, curved booths, seated patrons, Bounty Board holo-pyramid, and a **playable Corellian Sabacc Holo-Table** (supports solo vs. AI *and* live multiplayer PvP with friends!).
     - *Armorer & Weapon Forge* (buy ready-made gear, alloys, or rent a high-tier forge).
     - *Frontier Safehouse* (storage locker, bunk, personal crafting terminal).
     - *Shipyard Dealership Pad* (walk around physical parked ships on display and test/purchase them!).
   - **Wild Frontier Beyond the Walls:** Canyon ruins, bandit camps, Force meditation cliff, and dynamically spawned **wild landed ships & salvage caches**.
2. **Ignis Prime (Obsidian Volcanic Foundry — Mustafar Inspiration):**
   - Basalt ridges over glowing magma rivers, elevated mining platforms, specialist Beskar/weapon dealers, Imperial Garrison outpost, and an orbital asteroid field ripe for dogfights.
3. **Virelia (Mist-Shrouded Kyber Moon — Endor/Dathomir Magic):**
   - Stylized towering cliffs and glowing twilight canopy, ancient Force Temple trials, hidden smuggler landing clearing, rare kyber crystal caverns.

### 4.2 Living World & Imperial Heat (0–5 Pips)
- **World Moves Without You:** Navmesh civilian routines, ambient overhead ship routes, dynamic salvage spawns, and optional Bounty Guild rumor NPCs handing out live tracking contracts.
- **Imperial Heat (GTA-Style `0–5` Escalation):**
  - `Pip 1`: Local security droids / troopers investigate.
  - `Pip 2`: Stormtrooper strike squad arrives on foot/speeder.
  - `Pip 3`: Imperial gunship drops heavy troopers & officer.
  - `Pip 4`: **TIE Interceptor** flight scrambles into atmosphere/orbit.
  - `Pip 5`: Elite Inquisitor / Imperial Corvette orbital lockdown!
  - *Clear Heat:* Break line-of-sight & lay low, slice an Imperial Security Terminal, bribe a cantina slicer, or jump to hyperspace.

### 4.3 Walkable Starships & 6-DOF Flight Simulator
- **8 Iconic Dealership Classes** (modeled in Blender MCP in Stylized Clone Wars look) **+ Unlimited Custom 2D-Sculpted Ships**:
  - Small Fighters: **TIE/ln**, **TIE/IN**, **T-65 X-Wing** (animated opening/closing S-foils!), **Delta-7**.
  - Multi-Crew / Walkable Freighters & Gunships: **Firespray**, **YT-1300**, **U-Wing**, **Wild Space Custom Frame**.
- **Walkable Interior Cabin:** Panoramic cockpit, lounge booth & rug, playable Sabacc table, glowing cyan hyperdrive core, onboard custom workbench space, bacta healing pod, and animated hydraulic boarding ramp. Friends can stand up, craft, play Sabacc, or man turrets while you fly!
- **6-DOF Flight Model & Vintage Vector HUD:**
  - Throttle, Afterburner Boost, Roll Banking, Barrel Roll (`Q`/`E` double-tap), VTOL Hover for pinpoint landings.
  - **Power Routing (`WEP` / `ENG` / `SHD` / `BAL`)** with instant audio/visual console feedback.
  - Alternating twin/quad laser cannons + lock-on **Homing Proton Torpedoes**.
  - **Flight HUD:** Artificial horizon & pitch ladder, top heading compass tape, `SPD`/`THR`/`BST` & `ALT AGL`, Hull/Shield/Torpedo bars, **3D Spherical Holographic Radar** (dedicated SubViewport wireframe orb with elevation stalks!), and **Target Lock Diamond + Crimson Lead-Prediction Pip**.
  - **Hyperspace Jump:** Select any discovered planet on the Galaxy Holo-Map → charge hyperdrive → seamless stylized hyperspace star-streak shader tunnel while the next planet streams in!

---

## 5. AAA-Style Central Server Architecture & Hardcoded Server Config

Per your decision, we use a **true AAA unified backend model** instead of fragmented player-hosted Minecraft worlds:

```mermaid
flowchart LR
    subgraph Clients["Windows Game Clients (1-Click Download)"]
        C1["Player A Client\n(config/server_config.gd)"]
        C2["Player B Client\n(config/server_config.gd)"]
        C3["Offline Solo Client\n(Local Loopback Session)"]
    end

    subgraph VPS["Single Linux VPS (wildspace-server-linux-x86_64)"]
        GW["Central Auth & Lobby Gateway\n(ENet Port 7777)"]
        DB[("Authoritative SQLite DB\nAccounts, Locked Heroes,\nCredits, Blueprints, Ships")]
        S1["Co-op Galaxy Session #1\n(Invite Code: WLD-482\n2-8 Friends)"]
        S2["Co-op Galaxy Session #2\n(Invite Code: KSR-910\n2-8 Friends)"]
    end

    C1 -->|"Auto-Connects to Hardcoded IP"| GW
    C2 -->|"Auto-Connects to Hardcoded IP"| GW
    GW <--> DB
    GW --> S1
    GW --> S2
    S1 <-->|"Commits Progress & Blueprints"| DB
    S2 <-->|"Commits Progress & Blueprints"| DB
    C3 <-->|"Local user://offline_save.db"| C3
```

### 5.1 One-Line Hardcoded Server Config
Every client reads its target server from **one tiny, crystal-clear file** (`res://config/server_config.gd`) — zero complex setup for friends, trivial for you to flip from `127.0.0.1` to your live VPS IP later:

```gdscript
# res://config/server_config.gd
class_name ServerConfig
extends RefCounted

# =========================================================================
# CENTRAL WILD SPACE SERVER ENDPOINT
# Change SERVER_HOST to your Linux VPS IP or domain before shipping releases.
# During local development, keep "127.0.0.1" (localhost).
# =========================================================================
const SERVER_HOST: String = "127.0.0.1"
const SERVER_PORT: int = 7777
const PROTOCOL_VERSION: int = 1

static func get_host() -> String:
	# Optional CLI override for automated testing: -- --server-host 1.2.3.4
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--server-host")
	if idx != -1 and idx + 1 < args.size():
		return args[idx + 1]
	return SERVER_HOST
```

### 5.2 Session Isolation, Persistence & In-Game Comms VC
- **Server-Authoritative Persistence (SQLite WAL):** Accounts (salted password hash + session token), Locked Heroes, Credits, Inventory, Force/Tech skills, 2D Blueprints, Owned Ships, and Placed Structures live on the central server — preventing client-side tampering and guaranteeing friends always keep their progress across sessions.
- **Co-op Galaxy Sessions (2–8 Friends):** Any signed-in player clicks **"Open Co-op Galaxy"** to spin up an isolated world room inside the central VPS server with a 6-character Invite Code (`WLD-482`) or Friends-List quick-join.
- **Offline Singleplayer Parity:** Runs the exact same `SessionSimulation` node locally using `OfflineMultiplayerPeer` and a dedicated `user://offline_save.db`, cleanly separated from online central accounts.
- **In-Game Voice Comms (VC / Commlink Phones):**
  - Godot `AudioStreamMicrophone` + `AudioEffectCapture` → lightweight Opus/ADPCM frames sent over an unreliable ENet channel routed by the session server.
  - Supports **3D Spatial Proximity Voice** (in Cantinas & ships) AND **Global Squad Commlink Channel** (with optional subtle Star Wars radio bandpass filter + automatic music ducking!).

---

## 6. Project Structure (Godot 4.7 Clean Architecture)

```text
star-wars-wild-space/
├── project.godot                     # Godot 4.7.2, Jolt 3D, Forward+/Mobile, InputMap
├── export_presets.cfg                # Win Client, Win Server, Linux VPS Server presets
├── config/
│   └── server_config.gd              # Single hardcoded SERVER_HOST ("127.0.0.1") & port
├── assets/
│   ├── art_manifest.json             # Provenance, licenses, QA checks for every asset
│   ├── shaders/
│   │   ├── stylized_pbr.gdshader     # Hand-painted Clone Wars brushwork + soft rim light
│   │   ├── lightsaber_blade.gdshader # Core white + colored plasma glow + motion trail
│   │   ├── hologram_crt.gdshader     # Vintage amber/cyan scanlines + flicker
│   │   └── hyperspace_tunnel.gdshader
│   ├── models/                       # Blender MCP exported .glb (ships, props, rigs, worlds)
│   ├── textures/                     # Hand-painted stylized textures & swatch atlases
│   └── audio/                        # Normalized Ogg/WAV SFX, adaptive music, ambience
├── scenes/
│   ├── boot/                         # Main entry (auto-branches Client UI vs --server)
│   ├── ui/                           # Title, Hero Creator, Galaxy Map, HUD, Sabacc, Comms
│   ├── studio/                       # 2D Layer-by-Layer Blueprint Sculptor + 3D SubViewport
│   ├── player/                       # Hero CharacterBody3D, SpringArm, Combat, Force/Tech
│   ├── ships/                        # 8 Iconic ships + Walkable Interior + 6-DOF Flight Rig
│   ├── building/                     # Snapped 2m Grid Builder + Custom Fabricator Machine
│   ├── worlds/                       # Kessara (Mos Vespera), Ignis Prime, Virelia Moon
│   └── npcs/                         # Citizens, Vendors, Bounty Guild, Imperial Heat AI
├── scripts/
│   ├── autoload/                     # NetClient, SessionBus, AudioDirector, SaveStore
│   ├── server/                       # HolonetServer, AuthDB (SQLite), RoomManager, VoiceRelay
│   ├── sculptor/                     # VoxelBlueprintData, VoxelPlateMesher, CoreGraphSolver
│   ├── combat/                       # Hitbox, DamagePopup, ForcePowers, SlicingSystem
│   ├── flight/                       # SixDofController, PowerRouter, Radar3D, LeadComputer
│   └── minigames/                    # CorellianSabaccRules (synced MP + AI opponents)
├── tests/
│   ├── test_runner.gd                # Headless SceneTree runner (exits non-zero on fail)
│   ├── unit/                         # Mesher, CoreGraph, Sabacc, Economy, AuthDB tests
│   └── integration/                  # 2-instance ENet server+client smoke test
├── tools/
│   ├── blender_scripts/              # Reusable Blender MCP asset kitbash & validation ops
│   └── installer/                    # Inno Setup .iss script + Linux VPS install.sh
└── .github/workflows/
    ├── ci.yml                        # Headless import + unit tests + MP smoke test
    └── release.yml                   # 1-Click Release: Win Client/Installer + Win/Linux Server
```

---

## 7. Execution Strategy: Sub-Agents, Blender MCP & Recommended Plugins

To build a project of this ambition cleanly without spaghetti code or visual drift, we will run a disciplined **Orchestrator + Specialist Sub-Agent** workflow:

### 7.1 Sub-Agent Division of Labor
We will define and invoke dedicated sub-agents (and `run_workflow` parallel fan-outs for bulk asset/module tasks) with strict file-ownership boundaries so parallel work never collides:

| Sub-Agent Role | Owns | Verification Responsibility |
| :--- | :--- | :--- |
| **Core Netcode & Server Engineer** | `config/server_config.gd`, `scripts/server/`, SQLite AuthDB, ENet rooms, VoIP relay | Runs 2-instance headless `--server` + `--join 127.0.0.1` smoke test; zero RPC/ERROR logs |
| **2D Sculptor & Mesh Compiler Engineer** | `scenes/studio/`, `scripts/sculptor/` (`VoxelPlateMesher`, `CoreGraphSolver`, Fabricator) | Unit tests verifying watertight greedy meshes, collider generation, power/mass math |
| **Character, Combat & Flight Engineer** | `scenes/player/`, `scripts/combat/`, `scenes/ships/`, `scripts/flight/` | Headless physics/controller state tests + 6-DOF/lead-pip math unit tests |
| **World, Living AI & Minigame Builder** | `scenes/worlds/`, `scenes/npcs/`, `scenes/building/`, Corellian Sabacc, Imperial Heat | Runs `check_3d_scene.gd` (camera, lighting, sky, navmesh, zero broken UIDs) |
| **3D Asset & Blender Technical Artist** | Drives **Blender Lab MCP** (`blender_blender`) + `assets/models/` + `assets/art_manifest.json` | Renders Blender verification thumbnails, checks scale/pivots/normals/LODs/poly budgets |
| **UI, Audio & Stylized Shader Artist** | `scenes/ui/`, `assets/shaders/`, `assets/audio/`, `AudioDirector` | Shader compile check + Movie Maker screenshot visual inspection (enforcing Anti-Slop!) |
| **CI, QA & Release Engineer** | `tests/`, `.github/workflows/`, `export_presets.cfg`, Inno Setup & VPS scripts | Validates green CI, `--export-pack` smoke run, and all 3 Release binaries |

### 7.2 3D Asset & Art Pipeline (Blender MCP + Free Packs + AI)
1. **Blender Lab MCP (Already Connected — Blender 5.3):** Primary 3D workshop. Used to model/kitbash stylized ships (all 8 iconic hulls + walkable interiors), Mos Vespera sandstone architecture modules, cantina props, and clean/re-texture base humanoid rigs into the **Stylized Clone Wars** angular hand-painted look, then export clean `.glb` with embedded LODs and collision meshes directly into `assets/models/`.
2. **Licensed Open Packs (Zero Cost, High Quality):**
   - **Quaternius Modular Characters & Sci-Fi Props (CC0)** — re-textured in Blender MCP with our hand-painted stylized shader & proper `AnimationTree` skeletal animations.
   - **Poly Haven (CC0)** — base normal/roughness detail maps and sky lighting references (painted-over/stylized via shader so they match our Clone Wars look cleanly).
   - **Freesound / Sonniss CC0 SFX** — batch-processed via your locally installed **FFmpeg** into punchy Star Wars blasters, lightsaber hums/clashes, ship engines, and ambient loops.
3. **Built-in AI Generation:**
   - **Nano Banana (`image-generator`)** for hand-painted mural decals, Sabacc card faces, stylized skybox panoramas, UI badges, and 2D texture swatches.
   - **Gemini API CLI** (optional) for ambient space/cantina music sketches and stylized alien NPC chatter barks.
   - **Aseprite** (already installed locally) for crisp 2D drafting icons and voxel material tiles.

### 7.3 Recommended MCPs & Plugins to Connect
- **Already Installed & Connected:** **Blender (`blender_blender`)** — drives Blender 5.3 directly for 3D modeling, texturing, rigging, and visual renders.
- **Strongly Recommended #1 — GitHub Plugin (`antigravity-plugins-official/plugin/github`):** Installs and authenticates `gh` CLI + GitHub API tools so we can create `KollTom/star-wars-wild-space`, monitor GitHub Actions CI runs, and publish automated 1-click Releases.
- **Optional Accelerator #2 — Tripo 3D (`antigravity-plugins-partners/plugin/tripo-3d`)** *(or **Meshy**)*: Lets us generate complex organic/hard-surface base 3D meshes (alien species, droids, bespoke cantina props) from concept art before cleaning, decimating, and applying our hand-painted shader in Blender MCP. *(Not required — we can build everything with Blender MCP + CC0 packs, but huge time-saver for NPC/prop variety!)*

---

## 8. Phased Milestone Roadmap (Playable Every Step)

Instead of building everything in the dark, every milestone ships a **runnable, tested build** you can actually launch and playtest on your PC:

| Milestone | Deliverable & Playable Experience | Core Verification Gate |
| :--- | :--- | :--- |
| **M0 — Bootstrap & Pipeline** | Install portable **Godot 4.7.2** + export templates; initialize `KollTom/star-wars-wild-space`; set up `server_config.gd` (`127.0.0.1`), Stylized Clone Wars master shader (`AgX` + rim lighting), headless test runner, and CI workflow. | `godot --headless --import` + `test_runner.gd` exit `0`; clean blank stylized scene renders via Movie Maker. |
| **M1 — Hero Feel & Mos Vespera Vertical Slice** | First-person & non-clipping 3P `SpringArm3D` hero controller; Crouch, Dodge Roll (i-frames), Force Double Jump, Jetpack, Grapple; stylized **Mos Vespera** plaza + enterable Cantina; animated NPCs; blaster & lightsaber combat with hitstop & `78!` floating damage popups; audio bus + SFX. | `check_3d_scene.gd` passes; controller & combat headless tests pass; manual playtest confirms 60 FPS on Ryzen 5625U iGPU. |
| **M2 — Central AAA Server ("Holonet Core") & Co-op** | Authoritative headless server + SQLite DB (Accounts, multiple Locked Heroes, credits, inventory); auto-connect via hardcoded `server_config.gd`; 2–8 player Invite-Code Co-op Sessions + Offline Singleplayer parity; Downed/Revive, Anti-Stuck, & In-Game Comms VoIP. | Automated 2-instance `--server` + `--join 127.0.0.1` handshake & sync test passes with zero `ERROR`/`SCRIPT ERROR` lines. |
| **M3 — 2D Layer-by-Layer Custom Sculptor & Fabrication** | Full **Blueprint Studio** 2D slice editor (stamps, symmetry, onion-skin layers, Functional Cores, wiring, live 3D rotating viewport, greedy mesher + collider compiler); fabricate custom **Weapons, Helmets (with real working HUD Chips!), Armor (+8 Gadgets), Commlinks, and Custom Workbenches/Machines**. | Unit tests for `VoxelPlateMesher`, `CoreGraphSolver`, save/load serialization to server DB; visual check of fabricated items held/worn in 3D. |
| **M3.5 — Core Gameplay Loop, RPG Stats & Studio Unlocks** | 5 Hero Presets + 13-point custom attribute buy (`STR/AGI/INT/VIT/FOR`), source-tagged modifier stack, XP/leveling (1–30), `INT`-scaled Blueprint Studio tech tree, world salvage crates + enemy loot rewards, `/unslop` `Tab` Character Sheet, and **custom weapon equip bug fix** (3P & 1P stock mesh hiding + barrel alignment). | `HeroStats` modifier symmetry & XP tests, `StudioTechTree` `INT` gating tests, custom weapon 3P/1P equip tests, multi-res UI check, 2-instance ENet smoke test. |
| **M4 — Walkable Starships, 6-DOF Flight & Hyperspace** | All **8 iconic ship classes** (Blender MCP stylized `.glb` + animated X-Wing S-foils) + custom 2D-sculpted fighters & walkable freighters (cockpit, lounge, Sabacc table, hyperdrive core, bacta pod, ramp); 6-DOF flight + Power Routing (`WEP/ENG/SHD/BAL`) + Vintage Vector HUD + 3D Spherical Holo-Radar + Lead Pip + Hyperspace tunnel + Galaxy Map. | Flight math/lead-pip unit tests; multiplayer boarding & flying together on one walkable ship verified in dual-window playtest. |
| **M5 — Living Galaxy, Snapped Building, Force Training & Resource Economy** | Expand to all **3 planets** (Kessara, Ignis Prime Volcanic Foundry, Virelia Kyber Moon); Fortnite-style `2m` snapped grid building on planets & ships; playable **Corellian Sabacc** (AI + MP); Bounty Guild contracts; **Imperial Heat (0–5 pips)**; **Force Training Progression** (untrained baseline block vs Force Double Jump, Precision Deflect, Force Push, Force Dash & Heavy Guard unlocked at Force Shrines/trials); **World-Gathered Resource Economy** (ore veins, salvage caches, bounties & vendors replacing M3's prototype free-materials toggle); Custom Droids; ambient sky traffic. | Per-planet `check_3d_scene.gd`, Sabacc rules unit suite, Imperial Heat escalation test, Force progression & resource economy tests, full MP session persistence test. |
| **M6.1 — Mos Vespera Gold-Bar & Core Cast** *(Polish Gate)* | Rebuild **Mos Vespera** into a 3-tier terraced canyon-rim city matching `concept_05` (hand-painted 2K PBR textures + baked cavity AO, painted twilight panorama skybox with cratered twin moons, crepuscular god rays, cantilevered cliffside pad + crane, dense bazaar micro-props, catenary lantern garlands, SSAO & dust motes). Rebuild **5 core characters/droids** (*Hero Exile*, *Merchant*, *Twi'lek Scout*, *Armored Raider*, *Gonk & Astromech*) with organic Clone Wars sculpts, articulated elbow/knee rigs, baked 1K PBR textures, and full 8-keyframe animation remake (zero arm wiggle). | Strict 10-point self-review vs. `concept_05` (`>= 8/10` on all 10 items), `<= 16.6 ms/frame` GPU on Ryzen 5 5625U, full automated tests + ENet smoke exit `0`. |
| **M6.1.5 — World Physics, Flight-Sim & Kessara Planet Rebuild** ✅ | Continuous periodic round Kessara terrain (`1440×1440m` wrap-around + shader horizon curvature), 7 outer biomes with nature & enterable frontier houses, zoomable Nano Banana hand-drawn surface map (`M`), fixed Mos Vespera stairs/turrets/LOS/solid props, interactive market booths/droids/barkeep/vaporators, default flight-sim mouse roll + `0–100%` W/S throttle + unmanned gravity & organic autopilot (`P`), visible ship/speeder wreckage breakup, crash-after-exit respawn fix, single-planet + distant moon orbit fix, 1P gloved hands + raised ADS + walk bobbing, aerial lightsaber plunge & enemy split, unified ESC stack, Studio 3D preview fix, Character Reset, temporary Developer Mode (`F9`), and temporary loading screen with progress bar. | All unit/regression tests pass, `check_3d_scene.gd` & `test_ui_layout.gd` exit `0`, background visual verification captures reviewed. |
| **M6.1.6 — Character Customization Mode** ✅ | Add `hero_data["appearance"]` schema (skin tone incl. Twi'lek cyan & Mirialan sage, 4 hair styles + 7 hair colors, primary/accent outfit swatches, poncho toggle, glove color synced to 1P hands, kyber crystal). Live front-facing 3D drag-to-orbit preview in Main Menu Hero Creator AND in-world Wardrobe Mirror Locker in Mos Vespera & YT-1300 cabin; co-op appearance sync on `RemoteHero`. | Appearance serialization + co-op sync tests, visual review of custom presets & 1P glove tint match. |
| **M6.2 — AAA Ships, Cabin (`concept_02`), Cockpits (`concept_04`), Capital Ships, Speeders & Curved Planets** ✅ | Full curved-planet shader fix (`MAIN_CAM_INV_VIEW_MATRIX`, no flat baseplate, chunked Ignis/Virelia terrain, uniform curvature across ships/speeders/NPCs/builds) + low-speed-only planetary gravity (`0–34 m/s`, zero drag at high speed); walkable `YT-1300` cabin (`concept_02`, grated floor, arched ribs, curved sofa, rug, Sabacc holo, bacta pod, CC0 wrenches); 4 dedicated 1P cockpits (`fighter`, `tie`, `freighter`, `capital_bridge`) with live 256×256 3D holographic spherical radar (`concept_04`) & animated sticks; 7 fleet hulls; **3 massive capital ships** (`CR90` 64m, `Arquitens` 105m, `Venator` 185m) moored overhead with `/unslop` `ShipyardSelectorUI` shuttle terminal; 3 sculpted speeder GLBs (connected `74-Z` steering stem); procedural PBR shaders for all 3 orbital planets & moons. | Strict 9-category visual audit (`>= 8.6/10`), all 6 headless Godot gates exit `0`, 13 PBR sets & 8 Sozai CC0-1.0 attributions logged in `art_manifest.json`. |
| **M6.3 — Complete Settings & Keybinding Menu** ✅ | Redesign `SettingsPanel` into `/unslop` 4-tab modal (**Controls**, **Keybindings**, **Graphics & Camera**, **Audio**) accessible from Main Menu, Ground HUD & Flight HUD pause menus; live key/mouse/gamepad rebinding with conflict swap + reset, graphics presets (`iGPU`/`Balanced`/`Cinematic`), FOV slider (`65–105°`), shake/flash accessibility toggles, full 6-bus audio mixer (`Master`/`Music`/`SFX`/`Ambience`/`Voice`/`UI`) persisted in `user://settings.cfg`. **Bundled AAA character & traversal pass:** rebuilt `hero_exile.glb` (29 clips incl. 6 climb/mantle) & all 3 humanoid NPCs (`npc_frontier`, `npc_scout`, `npc_raider`) with deterministic `align_roll` + twist-free 2-bone IK + `Foot.R/L` boot weights + `verify_rig_sanity()` (zero reversed arms/feet), brushed beskar/gunmetal armor & Sozai CC0-1.0 fabric PBR maps, Mos Vespera twilight terrace alcove `HeroPreviewViewport`, Force-only lightsaber gating (`HeroStats.has_force_access()`), Mos Vespera Staircase 1 / north archway / Black-Market booth overlap fix, upgraded auto step height (`MAX_STEP_HEIGHT = 0.58m`, `floor_max_angle = 52°`), and full Climbing FSM (`FREE_CLIMB`, `LEDGE_HANG`, `LEDGE_MANTLE`, wall-kick, crouch drop, holster/restore). | All 6 headless Godot gates exit `0` (`572 passed, 0 failed`, `82/82` scripts, `15` shaders, `0` scene issues, `0` UI layout failures) + 6 GPU review screenshots verified. |
| **M6.4 — Ignis Prime & Virelia Gold-Bar Overhaul** ✅ | Full terraced curved-world rebuild of **Ignis Prime** (`Cinderforge Citadel` 1:1 from concept art w/ arched steel bridge, Blast Spire w/ blue plasma vents, Foundry Hall, animated `lava_river.gdshader` canal & cliff magma waterfalls, + living towns `Slag Harbor` & `Ashfall Refinery`) and **Virelia** (`Sylvan Spire Sanctuary` w/ smooth-shaded gnarled canopy trees, carved temple arch, twin Kyber spires, Sanctuary Lodge, animated `water_pool.gdshader` ritual pool & lagoon, + living towns `Mistwood Canopy Village` & `Emerald Terraces`). 12 custom Blender Lab MCP `.glb` kits, 2 seamless 2:1 painted twilight skyboxes, **2 exact 1:1 hand-drawn parchment maps** (`ignis_surface_map.png` & `virelia_surface_map.png` aligned to orthographic guides + 7 pins each), safe per-planet NPC outfit tinting, and **8 total town vehicle spawner terminals** (`VehicleSelectorUI`) across all 3 planets. | All 5 headless gates exit `0` + 8 Vulkan review screenshots verified + `80–83 FPS` on AMD Radeon Graphics (`~540` draw calls). |
| **M6.5 — Hand-Drawn Reference-Faithful UI & Loading Screen Art** ✅ | Unified Hytale-inspired hand-drawn **`FrontierTheme`** (`scripts/ui/frontier_theme.gd`) design system — procedural 9-patch chamfered slate-navy & hammered-brass panels with engraved diamond corner pins, parchment grain, ornate diamond-flanked dividers, keycaps, brass-trimmed bars & callsign crest badges — applied across **every** UI surface: `LoadingScreen` (full-bleed 4-slide Ken Burns painted slideshow + top-right callsign badge + chamfered brass progress bar + rotating tips + Cancel), expanded `MainMenuUI` (`Continue`, `Play solo (offline)`, `Co-op Holonet`, 5-tab `Field manual` quick tutorial, 3-planet `Galaxy codex`, `Settings`, `Quit`), `WildSpaceHUD` (incl. framed `Defeated` card w/ clickable `Respawn now` button & mouse release), `FlightHUD`, `WeaponWheel`, `HelmetAbilityWheel`, `SettingsPanel`, `BlueprintStudio`, `ModularOutfitter`, `SmithGuideDialog`, `BountyVendorUI`, `ForceShrineUI`, `SabaccTableUI`, `ShipyardSelectorUI`, `VehicleSelectorUI`, `CharacterCustomizerPanel`, `PlanetSurfaceMap` & `GalaxyAstrogationMap`. *(3 `image-generator` calls hit HTTP 503 capacity error; existing painted vistas in repo/artifacts staged into `assets/textures/ui/loading/`.)* | All 5 headless gates exit `0`, GPU screenshots of Loading Screen, Main Menu, Field Manual, HUD/Defeated, Weapon Wheel, Settings & Studio reviewed. |
| **M7 — Campaign, Economy Overhaul, Unified Space & Co-op (`M7.1 – M7.6`)** | See full standalone handoff plan in [`docs/m7_implementation_plan.md`](m7_implementation_plan.md): **M7.1** Polish, locks, level-up banner, live `InputMap` prompts & sandbox cleanup; **M7.2** Owned-only Studio, loaner drops, 6-booth overhaul, Force Trials & 7-day balance; **M7.3** Intro cutscene, parchment Mission Table (Track A story + Track B scaled ops), living NPC AI & progressive illustrated Field Manual; **M7.4** Unified Space dimension & interactive Slicing Terminal; **M7.5** Death Star two-path crisis, Darth Vader boss & seated turret/crew bodies; **M7.6** Mixamo animation swap pipeline, audio mastering, hero backup & emergency extract. | All 5 headless gates exit `0` + per-sub-milestone unit tests + GPU screenshot & co-op playtest verification. |
| **Optional, near the very end: Voice Lines** | Small optional step once the texts no longer change, because every changed text means recording that line again. **First 3 sample lines** with a free tool (Chatterbox, free for use in the game). **Only if Tom likes them:** voices for the cutscenes and a few main characters, such as Vader's scene and the meditation vision (Chatterbox, or one month of ElevenLabs Starter for better quality). Everybody else stays text, maybe with short sounds (a grunt, a laugh, droid beeps). New voices that fit the characters, never copies of the real actors. | Tom has listened to the 3 samples and said yes; without a yes the step is skipped. |
| **M8 — Pre-Ship Cleanup & 1-Click GitHub Releases** *(Moved from old M7)* | **Pre-ship cleanup: remove temporary Developer Mode (`dev_mode` toggle, `F9` dev drawer, and unlock/cheat actions) before v1.0 release.** Final Ryzen 5625U iGPU LOD/draw-call profiling pass; automated **GitHub Actions Release** pipeline producing: **(1) Windows Client Portable ZIP + Inno Setup Installer**, **(2) Windows Dedicated Server ZIP**, **(3) Linux VPS Dedicated Server Tarball + 1-command `install_vps.sh` (systemd)**. *(Gamepad/controller support deferred post-M8.)* | `--export-pack` smoke test on all 3 targets; Linux binary headless boot check; clean fresh-install test of Windows Installer & VPS script; verify zero dev cheats remain. |

---

## 9. Verification & Quality Gates Plan

### Automated Tests (Run Locally & in GitHub Actions CI)
1. **Fresh Import & Static Script Check:**
   ```bash
   godot --headless --path . --import
   godot --headless --path . --script res://tests/test_runner.gd
   ```
2. **3D Scene Sanity Gate (Zero Black Screens / Missing Lights / Broken UIDs):**
   ```bash
   godot --headless --path . --script tests/check_3d_scene.gd -- res://scenes/worlds/kessara/mos_vespera.tscn
   ```
3. **2-Instance Multiplayer & Central Server Smoke Test:**
   ```bash
   godot --headless --path . -- --server --port 7777 > server.log 2>&1 &
   godot --headless --path . -- --join 127.0.0.1 --port 7777 --smoke-test > client.log 2>&1
   # Assert 0 ERROR / SCRIPT ERROR lines and verified auth + hero spawn + RPC sync
   ```
4. **Export Pack & Dedicated Server Boot Verification:**
   ```bash
   godot --headless --path . --export-release "Linux Dedicated Server" build/linux-server/wildspace-server.x86_64
   ./build/linux-server/wildspace-server.x86_64 --headless --quit-after 300
   ```

### Manual Verification (At Every Milestone Gate)
- Launch Client + Local Server (`127.0.0.1`) on your Windows machine to confirm **60 FPS smoothness**, **visual Clone Wars hand-painted cohesion**, combat hitstop/feel, 2D Sculptor usability, and two-window co-op sync.

---

## 10. User Review Required & Open Decisions

> [!IMPORTANT]
> Please review this Master Plan and confirm before we begin **Milestone 0**:
> 1. **Approve Milestone 0 Start?** (Creates the `star-wars-wild-space` project structure, installs portable Godot 4.7.2 + export templates locally, and sets up the baseline repo & shaders — nothing touches your old repo.)
> 2. **Optional Workspace Folder Note:** Your currently opened folder is named `Star Wars Outer Rim`. Would you like us to initialize the new `star-wars-wild-space` repository cleanly inside a subfolder here or directly in this workspace directory (and push to `KollTom/star-wars-wild-space` on GitHub)?
> 3. **Plugins:** Let me know if you want to add the **GitHub** plugin (strongly recommended for CI & 1-click Releases) and optionally **Tripo 3D** before we start building assets!
