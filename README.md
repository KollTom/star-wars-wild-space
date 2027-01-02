# Star Wars: Wild Space

A stylized **Clone Wars / 1977–1983 Original Trilogy "Used Future"** sandbox action-adventure built in **Godot 4.7.2** (Jolt 3D Physics, Forward+, AgX filmic tonemapping) with a **Blender 5.3 + procedural audio pipeline**.

## Playing the Game (No Godot Required!)

1. Go to [**GitHub Releases**](https://github.com/KollTom/star-wars-wild-space/releases).
2. Download either:
   - **`Star-Wars-Wild-Space-v0.7.5-Setup.exe`** — Windows Setup Installer (adds Start Menu & Desktop shortcuts + uninstaller, updates an older version and keeps its heroes), or
   - **`Star-Wars-Wild-Space-v0.7.5-win64-portable.zip`** — Portable build (unzip and run `StarWarsWildSpace.exe`).

### Playing with friends

One of you also downloads **`Star-Wars-Wild-Space-v0.7.5-Server.exe`** and leaves it open. Its window shows the address the others type in under **Co-op Holonet**. Everyone needs the same version. The [guide](tools/installer/README.txt) explains ports, friends outside your home network and voice chat.

## Running from Source (Dev Run)

1. Double-click **`run_game.bat`**.
   - Automatically locates Godot 4.7.2 (`GODOT_BIN`, `PATH`, or common install directories).
   - If Godot 4.7.2 is not installed on the PC, **`run_game.bat` automatically downloads & extracts official portable Godot 4.7.2** into `.tools/Godot_v4.7.2/` and launches the game!

## Controls

| Key | Action |
| :--- | :--- |
| `WASD` | Move / Ship gas, brake and turn (the ship flies where you look with the mouse, `A` or `D` twice is a barrel roll) |
| `Shift` | Sprint / Boost |
| `Space` | Jump / **Force Double Jump** / Hold in air for **Jetpack** / Liftoff / Speeder jump over small cliffs and gaps |
| `C` / `Ctrl` | Crouch (press while sprinting for **Slide**) |
| `Alt` | **Dodge Roll** (`0.28s` i-frames) |
| `G` | **Grapple Hook** (raycast zip tether) |
| `V` | Toggle **First-Person / Third-Person** Camera |
| `1` / `2` / `Q` | Lightsaber / Blaster / Swap |
| `R` | Ignite / Retract Lightsaber |
| `LMB` | Swing Lightsaber (3-hit combo) / Fire Blaster / Ship Lasers |
| `RMB` | Hold Block / **Timed Perfect Deflect** / ADS |
| `F` | **Force Push** / Exit Pilot or Speeder Seat |
| `J` / `MMB` | **Lightsaber Throw** |
| `E` | Interact (Workbench, Ships, Speeders, Sabacc, Bounties, Vendors, Shrines) |
| `B` (hold) | Open the **Weapon Wheel** (the Outfitter Studio opens with `E` at a Fabrication Workbench) |
| `I` | **Inventory** (equip & drop gear to co-op friends) |
| `Tab` | **Character Sheet & Skill Tree** |
| `L` / `O` | Ship lights / ramp (pilot seat) |
| `N` | Start or call off the **Hyperdrive** (set a course on the map first) |
| `U` / `K` / `Enter` | Ship scan / droid repairs (fires only without a droid) / landing assist |
| `E` at a broken ship | Patch it up (a **Portable Repair Droid** from the Shipyard & Speeder Broker is faster). Shot down ships of others fly only for a while |
| `M` | **Galaxy Astrogation Map** (in space) / planet map |
| `H` | Toggle Controls HUD |
| `Esc` | Pause / Settings Menu |

## Current Progress (Through Milestone 7.5)

- **M0–M2:** Stylized Clone Wars combat & parkour, lightsaber deflection & throw, slide/climb, ENet co-op server & room codes, proximity/radio voice chat, remote hero replication.
- **M3–M3.5:** 3D Modular Blueprint Outfitter (weapons, armor, ships, droids with snap previews & INT-gated unlocks), physical Fabrication Workbench, RPG stats & inventory sharing.
- **M4–M5:** Seamless single-world flight (Mos Vespera ↔ walkable hollow Frontier Freighter ↔ atmosphere ↔ orbital planet sphere ↔ hyperspace to Ignis Prime & Virelia), multi-crew co-op turrets, hover speeders, crash physics, Corellian Sabacc, Bounty Guild, Imperial Heat, Force Shrines, Companion Droids, and Outpost Grid Building.
- **M6.1:** Mos Vespera Gold-Bar City Showcase & Core Cast Overhaul — 3-tier terraced bazaar, twin hammered bronze domes, cantilevered octagonal landing pad & gantry crane, sculpted weathered walkable Freighter, richly furnished Cantina interior, luminous twin crescent moons, seamless Clone Wars character sculpts, running at **~82 FPS (`12.15 ms` GPU)** on AMD Radeon iGPU.
- **M7.1–M7.5:** Rebuilt planets with new towns, a Mission Table with 30 missions up to Darth Vader and the Death Star, ownership economy and shops, slicing terminals, living townspeople, camps and animals, big ships with crew seats, shared enemies, team missions and voice chat in co-op.

See [`docs/implementation_plan.md`](docs/implementation_plan.md) for the full roadmap.
