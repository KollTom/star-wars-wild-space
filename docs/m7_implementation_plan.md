# Milestone 7 Master Plan — Campaign, Economy Overhaul, Unified Space & Co-op (M7.1 – M7.6)

> **Self-Contained AI Handoff Document.** A new conversation can read this single file to execute **M7.1 → M7.6** and **M8** cleanly without needing prior chat history.
> **Roadmap Renumbering:** This document introduces **M7** (6 playable sub-milestones **M7.1 – M7.6**) and moves the previous **M7 (Pre-Ship Cleanup & 1-Click GitHub Releases)** to **M8**.

---

## 1. AI Handoff & Workspace Reference

- **Workspace root:** `c:\Users\Tom\Documents\Coding\Star Wars Wild Space`
- **GitHub repo:** `KollTom/star-wars-wild-space` (branch `main` — **do NOT push** unless explicitly asked)
- **Godot 4.7.2 binary:** `C:\Users\Tom\Tools\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe`
- **Blender 5.3 binary:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`

### Mandatory Headless Verification Gates (Run After Every Sub-Milestone)
```powershell
$g = "C:\Users\Tom\Tools\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $g --headless --path . -s tests/check_scripts_compile.gd
& $g --headless --path . -s tests/compile_shaders.gd
& $g --headless --path . -s tests/test_runner.gd
& $g --headless --path . -s tests/check_3d_scene.gd -- res://scenes/worlds/kessara/mos_vespera.tscn
& $g --headless --path . -s tests/test_ui_layout.gd
```
Every gate must exit `0` (`0` broken scripts, `0` shader errors, `0` failed tests, `0` 3D scene problems, `0` UI layout failures).

### Core Project Rules
1. **Never push to GitHub** unless the user explicitly asks.
2. **Import hygiene:** After any `godot --headless --path . --import`, run `git checkout -- "*.import"` to revert CRLF churn on *tracked* `.import` files while keeping new *untracked* `.import` files.
3. **Never commit scratch screenshots or `.godot/` files.**
4. **Character rig contract:** Every hero/NPC `.glb` uses `HeroArmature/Skeleton3D` (`Hips`, `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`, `Forearm.L/R`, `Hand.L/R`, `Thigh.L/R`, `Shin.L/R`, `Foot.L/R`, `WeaponSocket.R`) and must pass the 9-pose `RIG_SANITY_PASSED` check (`verify_rig_sanity()`). Note: `Head` and `Chest` local `+Z` point **forward** and `-Z` points **back**.
5. **UI style contract:** Use `FrontierTheme` (`scripts/ui/frontier_theme.gd`) — hand-drawn chamfered slate-navy & hammered-brass panels, diamond corner pins, parchment book/paper accents, quiet chrome, 4px spacing grid.
6. **SceneTree test compile order:** Inside `tests/test_runner.gd`, load autoload-dependent scripts dynamically (`load("res://...").new()`) rather than referencing class names directly to avoid compile-order errors on `AudioDirector`.
7. **Gamepad / controller support:** Explicitly **deferred** until after M8 (do not spend M7 scope on it).

### Current State Summary (Post-M6.5 Baseline)
- **Planets & Towns (M6.4):** Kessara (`Mos Vespera`), Ignis Prime (`Cinderforge Citadel`, `Slag Harbor`, `Ashfall Refinery`), Virelia (`Sylvan Spire Sanctuary`, `Mistwood Canopy Village`, `Emerald Terraces`), each with hand-drawn parchment surface maps and skyboxes.
- **Per-Hero `.glb` Models & Made-Up Identities:**
  - `assets/models/characters/` holds 6 playable hero `.glb` files replaced from `new_heroes/`:
    - `ilan_voss` (**Ilan Voss**, `Force Exile`) → `hero_luke_skywalker.glb`
    - `nia_calder` (**Nia Calder**, `Slicer / Engineer`) → `hero_sabine_wren.glb`
    - `salvage_ranger` (**Salvage Ranger**, `Frontier Hunter`) → `hero_din_djarin.glb`
    - `dax_merrin` (**Dax Merrin**, `Frontier Hunter`) → `hero_boba_fett.glb`
    - `teo_lark` (**Teo Lark**, `Ace Drifter`) → `hero_han_solo.glb`
    - `oren_vale` (**Oren Vale**, `Force Exile`) → `hero_obi_wan_kenobi.glb`
  - NPCs replaced from `new_heroes/`: `npc_frontier.glb`, `npc_raider.glb`, `npc_scout.glb`. Droids (`droid_astromech.glb`, `droid_gonk.glb`) kept unchanged.
  - Legacy aliases retained in `HeroStats.LEGACY_PRESET_ALIASES`.
- **Combat, Slots & Studio (Batch 11 + Follow-up Fixes):**
  - Dual blasters (`weapon` + `weapon_2`), Weapon Wheel (`Hold B` / `Q`) dynamically hides lightsaber for non-Force heroes and locks empty blaster slots.
  - Keybinds: `[1]` Lightsaber (or Primary Blaster for non-Force), `[2]` Primary Blaster, `[3]` Secondary Blaster (empty-hand keybind removed — pressing active slot holsters), `[4]` Aimed Grenade, `[6]` Telekinesis, `[7]` Droid Command.
  - Studio (`ModularOutfitter`): 7 categories (`weapon`, `grenade`, `ship`, `vehicle`, `armor`, `helmet`, `special` with Grappling Hook reach/cooldown upgrades), pay-once ship/vehicle upgrades, `"Build & Equip"` auto-stash for gear, `"Save"` for ships/vehicles, translucent native hover tooltips (`TooltipPanel` / `TooltipLabel`).
  - Real spinning wall-stopping Saber Throw (hides hand saber while thrown).
  - Lightsaber damages `HoverVehicle` / `apply_damage` targets.
  - Speeder vertical aiming fixed (`flight_invert_y`).
  - Climbing preserves entry camera yaw and detaches only past ~105° turn.
  - `FieldManualBook`: 8 chapters, mouse-wheel page turning (1 page per notch).
  - `GameSettings`: releases `MOUSE_MODE_VISIBLE` on `NOTIFICATION_APPLICATION_FOCUS_OUT` / `NOTIFICATION_WM_CLOSE_REQUEST`.
  - Mos Vespera town test raiders/turrets, `GridBuilder`, and companion droid pet already removed (decorative `R4-K7` & `GNK-7` kept).

---

## 2. Confirmed Design Decisions

1. **Unified Connected Space Dimension (`M7.4`):**
   - Replace per-planet orbital backdrops in `OrbitArena` with **one persistent Wild Space Sector** containing Kessara, Ignis Prime, Virelia, asteroid belts, and fixed mission megastructures (such as the Death Star).
   - **Performance:** Distant planets are low-draw-call LOD spheres (~2 draw calls each) and asteroid fields/stations use `visibility_range_end` culling. Adding 15–20 planets later costs `<1 ms/frame`.
   - **Travel:** Planets sit ~`22,000m` apart (with floating-origin recentering if distance exceeds `8,000m`). Cruise manually in sublight *or* open the Astrogation Map (`M`) for fast Hyperspace jumps.

2. **Owned-Only Studio & Fabrication Schematics (`M7.2`):**
   - Studio **only** modifies items, ships, and vehicles owned by the hero.
   - Gear (weapons, helmets, armor, grenades, special items) unlocks as **Fabrication Schematics** earned through missions, vendors, and exploration. Players craft them at a physical **Fabrication Workbench** (`E`) to own them — `[B]` keybind is **removed**.
   - Ships and vehicles stay on the spawnable hangar/pad model, but only `owned_ships` / `owned_vehicles` can be selected or modified in Studio (pay-once upgrade `Save` preserved).

3. **Co-op Session Loaner Drops (`M7.2`):**
   - When a player drops custom modified gear and a friend picks it up, it gets tagged `loaner: true` (shown with a `[Loaned]` badge in inventory).
   - Friends can equip and use the exact modified item **during that session only** — it never unlocks the schematic in their Studio and never saves permanently to `AccountStore`. It expires when they **die** or **leave the session**.

4. **Player Spawns & Earned Starter Progression (`M7.1` – `M7.3`):**
   - **First-Time Spawn:** After the skippable intro cutscene (`M7.3`), new heroes wake up inside their **Mos Vespera Exile Quarters** (enterable starter house containing the relocated Wardrobe Mirror).
   - **Rejoin / Respawn:** Last visited planet's hub (or onboard docked walkable ship if logged out there).
   - **Starter Gear Earned via Quests:** New heroes start **on foot** with **no ship, no speeder, no lightsaber, and basic rations**. Through the **Tier 0 Starter Quest Chain**, they earn:
     - First **Blaster** schematic & build,
     - First **Lightsaber** (for Force-sensitive heroes) via the Kyber Awakening quest,
     - First **Grappling Hook** (`special` slot),
     - First **74-Z Speeder Bike**,
     - First **Starship** (`Wild Space Outrigger` / `T-65 X-Wing`).

5. **Force Training Trial Milestones (`M7.2`):**
   - No credit fee and no button-spam leveling. Each Force Rank requires completing real **Force Trials** (deflected bolts, Force Push eliminations, Shrine visits across planets, fighters destroyed, bosses defeated) followed by **meditating at a Force Shrine**.

6. **Progressive Illustrated Field Manual (`M7.3`):**
   - **Never sold for credits.** On first launch, the Field Manual shows only core basics (movement, camera, interaction, combat basics).
   - New chapters, mechanics guides, and lore entries unlock **automatically** as the hero levels up, accepts/completes quests, or discovers planets, shrines, ships, and bosses.
   - **Every single page/spread gets a dedicated illustration** (painted/AI-generated art or crisp diagram).

7. **Seated Physical Bodies Everywhere (`M7.5`):**
   - Whenever a hero enters a **pilot seat**, **turret seat**, or **co-op passenger seat**, their physical 3D body visibly snaps into that seat's `SeatSocket` playing `sit_idle`.
   - Exiting a turret, pilot seat, or station returns the player to the **exact floor position** they stood at before entering. Single-rider speeders keep exiting next to the speeder.

8. **Final Polish Inclusions & Deferrals (`M7.6`):**
   - **Included:** Audio Mastering & Spatial Mix Pass, Dynamic Live `InputMap` Keybind Prompts, optional Hero Backup/Restore tool (manual backup button to `user://hero_backups/`), and **Anti-Softlock / Emergency Extract** (an escape button in the Pause Menu that safely teleports a player back to the nearest town/hangar if they ever clip into a wall or get trapped inside a capital ship or the Death Star).
   - **Deferred (Post-M8):** Full gamepad / controller support.

---

## 3. Sub-Milestone Roadmap

```mermaid
flowchart LR
    M71["M7.1\nPolish, Locks,\nLevel-Up & Cleanup"] --> M72["M7.2\nOwned-Only Studio,\nBooths & 7-Day Economy"]
    M72 --> M73["M7.3\nCutscene, Mission Table,\nNPC AI & Field Manual"]
    M73 --> M74["M7.4\nUnified Space &\nSlicing Terminal"]
    M74 --> M75["M7.5\nDeath Star, Vader\n& Seated Crew"]
    M75 --> M76["M7.6\nMixamo Swap &\nFinal Polish"]
    M76 --> M8["M8 (Old M7)\nPre-Ship Cleanup &\n1-Click Releases"]
```

---

## M7.1 — Core Polish, Session Locks, Level-Up Fanfare, Live Prompts & Sandbox Cleanup

**Goal:** Fix remaining visual/OS polish issues, prevent duplicate-hero sessions, remove `[B]` Studio shortcut, add celebratory level-up feedback, and clear prototype clutter from Mos Vespera.

### Changes

1. **Helmet Hides ALL Hair**
   - **[MODIFY]** `scripts/player/hero_appearance.gd`, `scripts/player/hero_controller.gd`, `scripts/ui/hero_preview_viewport.gd`
   - When a modular helmet is equipped, hide `CustomHairAttachment` **and** override the base mesh's `Hair` surface material with `_make_hidden_material()` so no hair strands poke through on any hero `.glb`.

2. **Permanent Windows Cursor-Lock Fix**
   - **[MODIFY]** `scripts/autoload/game_settings.gd`, `scripts/player/hero_controller.gd`, `scripts/flight/six_dof_ship.gd`, `scripts/flight/ship_turret_station.gd`, `scripts/vehicles/hover_vehicle.gd`
   - Release `Input.mouse_mode = Input.MOUSE_MODE_VISIBLE` on `NOTIFICATION_APPLICATION_FOCUS_OUT`, `NOTIFICATION_WM_WINDOW_FOCUS_OUT`, `NOTIFICATION_WM_CLOSE_REQUEST`, and `_exit_tree()`.
   - Guard every `Input.mouse_mode = Input.MOUSE_MODE_CAPTURED` call with `DisplayServer.window_is_focused()`.

3. **Same-Hero / Multi-Instance World Lock**
   - **[NEW]** `scripts/core/session_lock.gd`
   - **[MODIFY]** `scripts/ui/main_menu.gd`, `scripts/server/room_manager.gd`, `scripts/autoload/holonet_net.gd`
   - Maintain `user://locks/hero_<hero_id>.lock` (`{pid, ts}` refreshed every 5s while in-world, deleted on clean exit; stale locks `>20s` ignored).
   - Reject launching Solo or Co-op with an already-locked `hero_id` (and reject duplicate `hero_id` joins server-side in `RoomManager`), showing a clear modal warning.

4. **Remove `[B]` Studio Keybind (Workbench-Only Access)**
   - **[MODIFY]** `project.godot`, `scripts/autoload/game_settings.gd`, `scripts/worlds/mos_vespera.gd`, `scripts/ui/hud.gd`, `scripts/ui/field_manual_book.gd`, `scripts/studio/smith_guide_dialog.gd`
   - Remove the `open_studio` (`B`) shortcut; Outfitter Studio opens **only** via `E` at physical **Fabrication Workbenches** (in towns and walkable ships). Update every prompt, dialogue line, and Field Manual reference.

5. **Full-Screen Level-Up Overlay (`LevelUpBannerUI`)**
   - **[NEW]** `scripts/ui/level_up_banner_ui.gd`
   - **[MODIFY]** `scripts/ui/hud.gd`, `scripts/autoload/audio_director.gd`
   - Near-full-screen translucent hand-drawn scrim matching the loading screen aesthetic:
     - Animated brass-trimmed XP bar filling to 100%,
     - Level number popping/jumping (`LEVEL 4 → LEVEL 5`),
     - Layered fanfare SFX on the `SFX` / `Music` bus (with light music ducking),
     - Bullet list of concrete unlocks gained: new Workbench tiers/modifiers, new Force Mastery cap (if Force-sensitive), `+2 Attribute Points [Tab]`, and any newly unlocked Field Manual pages.
     - Auto-dismisses after ~3.5s (or click/`Space` anytime without freezing controls).

6. **Dynamic Live `InputMap` Keybind Prompts**
   - **[NEW]** `scripts/ui/input_prompt_helper.gd`
   - **[MODIFY]** `scripts/ui/hud.gd`, `scripts/flight/flight_hud.gd`, `scripts/ui/field_manual_book.gd`, `scripts/worlds/mos_vespera.gd`
   - Provide `InputPromptHelper.key_label(action_name: StringName) -> String` reading live bindings from `InputMap` (listening to `GameSettings.keybindings_changed`). Replace hardcoded `[E]`, `[4]`, `[6]`, `[U]`, `[Y]`, `[F]`, `[G]`, `[M]` strings in HUD hints, interact prompts, and Field Manual tip bars.

7. **Sandbox & Prototype Cleanup**
   - **[MODIFY]** `scripts/worlds/mos_vespera.gd`, `scripts/worlds/enterable_house_builder.gd`
   - Move the **Capital Ship Spawner Terminal** out of Mos Vespera's tight central plaza to an open **Badlands Drydock** plateau outside town (and mirror on Ignis Prime Orbital Drydock) where capital ships sit cleanly.
   - Move the plaza **Wardrobe Mirror** inside the player's **Mos Vespera Exile Quarters** starter house (keeping mirrors inside walkable ship cabins).
   - Remove remaining prototype props and stray test markers.

### Verification (M7.1)
- All 5 headless gates exit `0`.
- Unit tests for `SessionLock` (acquire, heartbeat, duplicate reject, stale reclaim, release), helmet hair hiding (`HeroAppearance`), and `InputPromptHelper` rebinding updates.
- GPU screenshot of `LevelUpBannerUI`, Exile Quarters Mirror, and Badlands Drydock.

---

## M7.2 — Ownership Economy, Booth Overhaul, Grenades, Force Trials & 7-Day Balance

**Goal:** Transform progression from open sandbox into a rewarding ~1-week RPG loop where every weapon, ship, grenade, and Force rank is earned.

### Changes

1. **Hero Ownership Schema & Owned-Only Studio**
   - **[MODIFY]** `scripts/rpg/hero_stats.gd`, `scripts/server/account_store.gd`, `scripts/studio/modular_outfitter.gd`, `scripts/studio/modular_catalog.gd`
   - Add persisted per-hero fields:
     - `unlocked_schematics: PackedStringArray` (gear/weapon/helmet/armor/grenade/special templates)
     - `owned_ships: PackedStringArray`
     - `owned_vehicles: PackedStringArray`
     - `force_trials: Dictionary`
     - `completed_missions: PackedStringArray`
     - `active_missions: Array[Dictionary]`
     - `discovered_lore: PackedStringArray`
     - `seen_intro_cutscene: bool`
   - Studio filters/locks templates so players can **only** modify schematics they unlocked (gear) or ships/vehicles they own (pay-once upgrade `Save` retained).

2. **Co-op Session Loaner Drops**
   - **[MODIFY]** `scripts/player/hero_controller.gd`, `scripts/worlds/world_item_pickup.gd`, `scripts/ui/hud.gd`
   - Dropped gear records `owner_hero_id`. Picked up by a different hero → tagged `loaner: true` (`[Loaned]` badge), usable for the current session only, stripped on death/disconnect, and never persisted to `AccountStore` or granting schematics.

3. **6-Booth Town Vendor Overhaul & Grenade Sourcing**
   - **[MODIFY]** `scripts/ui/bounty_vendor_ui.gd`, `scripts/worlds/mos_vespera.gd`
   - 1. **Alloy & Parts Stall:** Common industrial materials only (`Durasteel`, `Circuits`, `Tibanna`). Removes cheap `Beskar` / `Kyber` purchases so rare materials must be mined, salvaged, or earned.
   - 2. **Munitions & Grenade Quartermaster:** Sells grenade packs (`Thermal`, `Ion EMP`, `Cryo` refills), weapon power cells, and basic starter schematics.
   - 3. **Cantina & Food Stall:** Timed buff rations (*Spiced Bantha Jerky*: +15% stamina regen 3 min; *Blue Milk*: gradual HP regen; *Bacta Stimpack*: instant heal).
   - 4. **Black-Market Slicer Booth:** Imperial Heat wipe, encrypted **Slicer Spikes** (bonus time/windows in `M7.4` Hacking Terminal), and pricey illicit schematics.
   - 5. **Relic & Curio Trader:** Shrine coordinates, rare crystal rumors, and Force artifact exchanges *(NO paid Field Manual pages!)*.
   - 6. **Shipyard & Speeder Broker:** Sells mid-tier starships (`TIE/ln`, `X-Wing`, `YT-1300`, `Firespray`, `U-Wing`) and speeders (`74-Z`, `X-34`, `Skiff`) for credits. **Capital Ships** (`CR90`, `Arquitens`, `Venator`) and the **Death Star** are earned strictly via hard missions & boarding takeovers.

4. **Force Training Trial Milestones**
   - **[MODIFY]** `scripts/rpg/force_training.gd`, `scripts/ui/force_shrine_ui.gd`, `scripts/player/hero_controller.gd`
   - Gate each Force Rank behind real tracked gameplay feats (`bolts_deflected`, `push_eliminations`, `shrines_visited`, `fighters_destroyed`, `bosses_defeated`).
   - Example ladder:
     - **Initiate:** Deflect 5 bolts OR Push 3 targets + Meditate at Kessara Shrine.
     - **Padawan (Double Jump):** Deflect 15 bolts + 8 Force Push hits + Hero Lvl 2.
     - **Knight (Force Dash):** Visit Ignis Prime Shrine + 15 Force Push KOs + Hero Lvl 4.
     - **Jedi Ace (Triple Jump & Saber Throw):** Visit Virelia Sanctuary Shrine + 30 deflections + destroy 5 Imperial fighters + Hero Lvl 6.
     - **Grand Master (360° Guard & Heavy TK):** Complete Darth Vader trial + Hero Lvl 8.

5. **7-Day Progression & Economy Rebalance**
   - **[MODIFY]** `scripts/rpg/hero_stats.gd`, `scripts/flight/ship_catalog.gd`, `scripts/vehicles/vehicle_catalog.gd`, `scripts/worlds/resource_node.gd`, `scripts/worlds/salvage_crate.gd`, `scripts/npcs/frontier_npc.gd`
   - Starting hero balance: `120 cr`, minimal scrap (`4 Durasteel`, `2 Circuits`), `0` owned ships, `0` owned speeders.
   - Tune XP curve (`xp_to_next`), crate/enemy respawn timers, material yields, and ship/schematic prices so mid-game takes ~2–3 days and endgame (Capital Ships, Vader, Death Star) takes ~7 days of normal play.

### Verification (M7.2)
- All 5 headless gates exit `0`.
- Unit tests verifying: Studio rejects unowned schematics/ships; `[Loaned]` gear strips on death/leave and never unlocks schematics; Force Trials advance and promote only when requirements are met; Munitions vendor refills grenades cleanly.

---

## M7.3 — Intro Cutscene, Parchment Mission System, Planned Quest Roster, Living NPC AI & Progressive Field Manual

**Goal:** Deliver a memorable opening, a deep two-track mission system synced across Co-op, living towns with walking NPC AI, and an illustrated progressive Field Manual.

### Changes

1. **First-Time Intro Cutscene (`IntroCutscene`)**
   - **[NEW]** `scripts/ui/intro_cutscene.gd`
   - **[MODIFY]** `scripts/worlds/mos_vespera.gd`
   - Plays once per new hero (`seen_intro_cutscene == false`), skippable anytime via `Space` / `Esc`:
     - ~18–22s letterbox camera sweep over Kessara canyon rim, Mos Vespera bazaar, and Badlands horizon with music swell and atmospheric captions introducing the player's exile.
     - Drops player cleanly inside **Mos Vespera Exile Quarters** with **Starter Mission 1** active.

2. **Hand-Drawn Parchment Mission Table (`MissionTableUI`)**
   - **[NEW]** `scripts/rpg/mission_catalog.gd`, `scripts/rpg/mission_manager.gd`, `scripts/ui/mission_table_ui.gd`
   - **[NEW] Art Assets:** Generated weathered parchment dossier backdrop + unique illustrated mission cards (`assets/textures/ui/missions/`).
   - Physical **Mission Table** placed in Mos Vespera, Cinderforge Citadel, Sylvan Sanctuary, and every walkable starship.
   - Clicking a mission expands a rich parchment dossier: illustrated art, lore briefing, multi-step objectives, difficulty badge, and exact rewards (credits, materials, schematics, gear, vehicles, ships).
   - **Shared Co-op Sync (`HolonetNet`):** Accepting, advancing, or completing a mission broadcasts via RPC so the whole squad shares active missions, beacons, and completion rewards.

3. **Two-Track Quest Architecture**
   - **Track A — One-Time Tiered Story & Lore Missions** (never repeated; completing one unlocks the next tier):

     | Tier | Mission ID & Title | Objective Summary | Key Rewards |
     |---|---|---|---|
     | **Tier 0** | `q_first_blaster` — *Whispers in the Dust* | Meet Mos Vespera contact → gather scrap outside gate → craft your **first Blaster** at a Workbench | `dl44_pistol` schematic, `200 cr`, `4 Durasteel`, `2 Circuits` |
     | **Tier 0** | `q_grapple_rig` — *Heights of the Canyon* | Recover frayed winch coils from canyon lookout tower → craft Grappling Hook (`special`) | `grappling_hook` schematic, `250 cr`, `2 Circuits` |
     | **Tier 0** | `q_kyber_awakening` — *Echo of the Crystal* *(Force heroes)* | Follow Kessara Shrine lead → meditate & bond with a Kyber shard → forge your **first Lightsaber** | `exile_saber` schematic, `1 Kyber`, Force Rank 1 unlock lead |
     | **Tier 0** | `q_canyon_speeder` — *Scrap & Repulsors* | Clear bandit camp outside Mos Vespera → recover repulsor coil | Unlocks **`74-Z Speeder Bike`**, `350 cr` |
     | **Tier 0** | `q_first_ship` — *Wings of the Frontier* | Ride to crash site → defeat raider captain → recover hyperdrive motivator | Unlocks **first Starship** (`Wild Space Outrigger` or `T-65 X-Wing`), `500 cr` |
     | **Tier 1** | `q_smuggler_freighter` — *The Missing Freighter* | Track signal to orbit → rescue/salvage hull → report to shipyard | Unlocks **`YT-1300`** schematic/purchase discount, `e11s_carbine` schematic, `900 cr` |
     | **Tier 1** | `q_ignis_forge` — *Fires of Cinderforge* | Jump to Ignis Prime → clear Ashfall Refinery raiders → harvest Beskar vein | `beskar_exo` armor + `mando_tvisor` helmet schematics, `4 Beskar`, `1200 cr` |
     | **Tier 1** | `q_virelia_sanctuary` — *Mists of Sylvan Spire* | Jump to Virelia → cleanse shrine ambush → meditate at Sylvan Sanctuary | `dlt19x_sniper` + `ion_emp_grenade` schematics, `2 Kyber`, `1200 cr` |
     | **Tier 2** | `q_cr90_heist` — *Blockade Runner Heist* | Hack CR90 hangar via **Slicing Terminal** → board → clear bridge | Unlocks **`CR90 Blockade Runner`** capital ship, `2500 cr` |
     | **Tier 2** | `q_arquitens_board` — *Ironclad Coup* | Disable escort TIEs → slice Arquitens docking bay → seize command deck | Unlocks **`Arquitens Light Cruiser`**, `4000 cr`, `6 Beskar` |
     | **Tier 2** | `q_venator_coup` — *Shadow of the Republic* | Multi-stage assault on rogue Venator in deep sector → hack + capture | Unlocks **`Venator Star Destroyer`**, `7000 cr`, `3 Kyber` |
     | **Tier 3** | `q_darth_vader` — *Shadow of the Obsidian Sanctum* | Travel to Ignis Prime's **Obsidian Sanctum** → defeat **Darth Vader** (`M7.5`) | Exclusive endgame schematic, `10000 cr`, `5 Kyber`, `8 Beskar`, Codex entry |
     | **Tier 3** | `q_death_star` — *The Death Star Approaches* | Holonet alert → **Destroy** reactor OR **Hack, Board & Capture** (`M7.5`) | Flyable Death Star (Path B) or Hero Medal + `15000 cr` + Legendary gear (Path A) |

   - **Track B — Dynamic Scaled Frontier Operations** (always 3–4 available at the Mission Table, rotating every in-game day or after completion, **never** duplicating an active or already-completed Track A quest):
     - Auto-generated templates (*Convoy Interception*, *Raider Outpost Sweep*, *Orbital TIE Wing Purge*, *Ore Extraction Defense*, *Emergency Distress Beacon*).
     - Enemy count, HP/damage, TIE wave size, and credit/material payouts scale dynamically to `hero_level` and co-op squad size (`1 + 0.45 * (squad_size - 1)`).

4. **Living NPC Walking AI & Unique Dialogue**
   - **[MODIFY]** `scripts/npcs/frontier_npc.gd`, `scripts/worlds/mos_vespera.gd`, `scripts/worlds/ignis_terrain_builder.gd`, `scripts/worlds/virelia_terrain_builder.gd`
   - Add a lightweight town patrol/stroll FSM (`IDLE_WAIT`, `WALK_TO_WAYPOINT`, `FACE_PLAYER`, `REACT`):
     - Ambient citizens stroll smoothly between plaza/market/cantina waypoints with pauses and idle gestures.
     - Named NPCs keep their posts (or patrol small local zones), turn to face the player when interacting, deliver unique lore-grounded lines, and can directly offer/advance Track A missions.
     - Ambient filler citizens without dialogue show **no** `[E] Talk` prompt.

5. **Progressive Illustrated `FieldManualBook`**
   - **[MODIFY]** `scripts/ui/field_manual_book.gd`, `scripts/rpg/hero_stats.gd`
   - First-time players start with **basic guide spreads only** (Movement, Interaction, Basic Combat).
   - Additional spreads & lore entries (Force Training, Materials, Outfitter Studio, Flight & Capital Ships, Slicing & Hacking, Planet Guides, Death Star Dossier, Darth Vader Dossier) unlock **automatically** on level-up, quest triggers, and world discoveries — never sold for credits!
   - Every single spread displays a unique illustration (`assets/textures/ui/manual/`) with a subtle toast: *"New Field Manual page unlocked"*.

### Verification (M7.3)
- All 5 headless gates exit `0`.
- Unit tests for `MissionManager` (prerequisite chain, Track A non-repeat, Track B scaling & de-dup, Co-op RPC sync), progressive `FieldManualBook` unlocking, and NPC waypoint AI states.
- GPU screenshots of `IntroCutscene`, parchment `MissionTableUI` (list + expanded card), and illustrated `FieldManualBook` spreads.

---

## M7.4 — Unified Space Dimension, Interactive Slicing Terminal & Rare Space Encounters

**Goal:** Turn space into one connected persistent galaxy and add tactile ship-hacking gameplay for boarding missions.

### Changes

1. **Unified Wild Space Sector**
   - **[MODIFY]** `scripts/worlds/orbit_arena.gd`, `scripts/flight/galaxy_map.gd`, `scripts/worlds/mos_vespera.gd`
   - Place **Kessara**, **Ignis Prime**, and **Virelia** in one continuous space scene (`~22,000m` apart) with floating-origin recentering when exceeding `8,000m` from `(0,0,0)`.
   - Use lightweight LOD spheres + atmosphere shaders for distant planets and `visibility_range_end` culling for asteroids/props.
   - `M` (`GalaxyAstrogationMap`) triggers fast Hyperspace jump tunnel transit between worlds and fixed megastructure beacons (e.g., Death Star).

2. **Interactive Slicing / Hacking Terminal (`HackingTerminalUI`)**
   - **[NEW]** `scripts/ui/hacking_terminal_ui.gd`
   - **[MODIFY]** `scripts/worlds/mos_vespera.gd`, `scripts/flight/ship_catalog.gd`, `scripts/worlds/ignis_terrain_builder.gd`, `scripts/worlds/virelia_terrain_builder.gd`
   - Physical **Slicing Console** placed in major towns and walkable starships.
   - **Target Dropdown:** Lists **only** active mission targets (e.g., *CR90 Hangar Shield Relay*, *Arquitens Docking Locks*, *Death Star Docking Bay 327 Forcefield*) — zero random ship clutter.
   - **`INT`-Scaled Interactive Minigame:** Animated terminal boot text, live phosphor waveform, and interactive **key-sequence + frequency-lock / node-routing puzzle**. Higher `INT` and Black-Market **Slicer Spikes** widen timing windows and reduce required stages.
   - Success broadcasts via `HolonetNet` to disable the target ship's hangar shields/turrets so any squad ship can fly inside and land.

3. **Rare Space Encounters**
   - **[NEW]** `scripts/flight/space_encounter_manager.gd`
   - Low-frequency ambient encounters while cruising sublight space: Imperial patrol corvettes, distressed freighters, or a rare roaming Star Destroyer that can emit a Holonet alert or optional Dynamic Mission.

### Playtest Pass after M7.4

- **Progression for about a week:** Studio parts need Eng Lvl 1-21 (`modular_catalog.gd`, `studio_tech_tree.gd`), Force ranks need hero level 4/8/13/18 plus bigger trials (`force_training.gd`). Salvage, lockers and vaporators refill in 15-25 minutes. Ships, speeders, schematics, ordnance and food cost about 2.5-5x as much.
- **Lightsaber slot:** `equipped_gear["saber"]`. "Build & Equip" fills it directly and hands back the old saber's materials. Older saves are moved over in `HeroStats._move_sabers_to_own_slot()`.
- **Food** is bought into the inventory and eaten from there (`HeroController.eat_food_item`).
- **Enemies** (`enemy_brain.gd`): patrol, notice, call allies, flank, strafe, take cover, search and return home. They steer with short rays because the wrapping terrain has no navmesh.
- **Imperial Heat:** pips at the 1st, 4th, 8th, 14th and 22nd trooper. Patrols start 50-65 m away; from pip 3 squads land by skiff (`imperial_troop_skiff.gd`). Heat only decays once those hunters are dead or shaken off.
- **Dialogue** for named people outside the hubs lives in `npc_dialogue.gd`, keyed by display name.

### Verification (M7.4)
- All 5 headless gates exit `0`.
- Unit tests for Unified Space coordinate separation & floating-origin shift, `HackingTerminalUI` dropdown filtering & `INT` scaling, and encounter spawn caps.
- GPU screenshot of Unified Space view with multiple distant worlds + `HackingTerminalUI` active minigame.

---

## M7.5 — Flagship Lore Missions (Death Star & Darth Vader) + Seated Turrets & Co-op Crew Seats

**Goal:** Deliver the signature Star Wars set-piece missions and physical seated crew/turret immersion.

### Changes

1. **The Death Star Crisis (`q_death_star`)** — *built 2027-01 with Tom's changes, which replace the two paths below: the station is only there while its mission runs; blast door or air pipe to the overbridge; steer it away from Virelia under fire; overload the reactor; escape from Vader; it is destroyed for good and cannot be flown. See `scripts/missions/death_star.gd` and `docs/lore.md`.*
   - **[NEW]** `assets/models/ships/death_star_exterior.glb`, `assets/models/ships/death_star_interior.glb`, `scripts/ships/death_star_controller.gd`
   - **Holonet News Alert:** Broadcasts when entering the sector once Tier 3 unlocks, announcing the Death Star approaching Kessara/Ignis/Virelia with a dramatic countdown timer.
   - **Fixed Persistent Space Location:** Lives at a fixed coordinate in Unified Space every time you join while active or captured (never spawned at a shipyard pad).
   - **Playable Interior Slice:** Large **Docking Bay 327 Hangar** (fits squad fighters/freighters), armored corridor wing, **Command Overbridge**, and **Main Reactor Chamber**.
   - **Path A — Canonical Destruction:** Fight through TIE defenses, fly the exterior trench / reactor shaft, fire proton torpedoes into the **Main Reactor Core** before countdown expires, and outrun the shockwave for huge rewards.
   - **Path B — Hack, Board & Take Over:** Hack Docking Bay 327 via the **Slicing Terminal** (`M7.4`), fly inside and land with your squad, clear the Imperial garrison, and claim the Command Overbridge. Captured Death Star remains persistently parked in space with a working hangar and is **flyable** at deliberately ultra-slow dreadnought speed (slower than every capital ship).

2. **Darth Vader Boss Mission (`q_darth_vader`)**
   - **[NEW]** `scripts/npcs/darth_vader_boss.gd`, `assets/models/characters/npc_darth_vader.glb` *(or dedicated stylized boss rig)*
   - Set inside a new **Obsidian Sanctum** landmark on **Ignis Prime**.
   - **Multi-Phase Smart Combat AI:**
     - Phase 1: Stalks aggressively, blocks/deflects blaster bolts, telegraphed heavy crimson 3-hit combos, Force Push shockwave.
     - Phase 2 (<50% HP): Faster tempo, Force Pull/Choke hold (counterable by dash/push), sweeping jump-cleave, iconic breathing ambience, boss health bar HUD.
   - Exclusive endgame rewards (schematic, rare Kyber & Beskar, credits, Field Manual dossier).

3. **Seated Physical Bodies (Turrets, Pilot & Co-op Passenger Seats)**
   - **[MODIFY]** `scripts/flight/six_dof_ship.gd`, `scripts/flight/ship_turret_station.gd`, `scripts/vehicles/hover_vehicle.gd`, `scripts/player/remote_hero.gd`, `scripts/autoload/holonet_net.gd`
   - Add named `SeatSocket` transforms for **turrets**, **pilot helms**, and **passenger seats** (`YT-1300`, `U-Wing`, `Firespray`, `CR90`, `Arquitens`, `Venator`, `X-34 Landspeeder`, `Armored Repulsor Skiff`).
   - Entering a turret, pilot seat, or passenger seat snaps the player's **visible 3D character body** into `SeatSocket` playing `sit_idle` (synced via `HolonetNet` to squadmates).
   - Exiting a turret, pilot seat, or station restores the player to the **exact floor position** they stood at before entering (single-rider speeders keep exiting beside the speeder).

### Verification (M7.5)
- All 5 headless gates exit `0`.
- Unit tests for Death Star state machine (active → Path A destroyed / Path B captured & ultra-slow speed check), Darth Vader phase transitions, and exact pre-entry exit position restoration on turrets/stations.
- GPU screenshots of Death Star exterior/hangar/reactor, Obsidian Sanctum Vader arena, and seated turret/passenger bodies.

---

## M7.6 — Mixamo Animation Swap Pipeline & Final-Final Polish

**Goal:** Upgrade character locomotion via Mixamo retargeting, master the audio mix, and lock down final quality-of-life safety features.

### 1. Mixamo Animation Swap Pipeline
Our rigs (`HeroArmature/Skeleton3D`) use a clean 20-bone humanoid hierarchy (`Hips`, `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`, `Forearm.L/R`, `Hand.L/R`, `Thigh.L/R`, `Shin.L/R`, `Foot.L/R`, `WeaponSocket.R`).
- **Workflow:**
  1. User batch-downloads the clips below from Mixamo with: **Format: FBX Binary (`.fbx`), Skin: Without Skin, 30 FPS, Keyframe Reduction: None**, and **`In Place` checked** on all locomotion clips.
  2. Drop all `.fbx` files into `_blender_source/mixamo_clips/`.
  3. Run **[NEW]** `tools/blender_scripts/retarget_mixamo_to_heroes.py` in Blender 5.3 CLI to map `mixamorig:*` bones onto `HeroArmature`, preserve `WeaponSocket.R`, run `verify_rig_sanity()`, and re-export all hero/NPC `.glb` files.
  4. Upgrade `scripts/player/hero_animator.gd` to a directional `BlendSpace2D` (`walk_forward`, `walk_back`, `walk_start`, `walk_armed`, `strafe_left`, `strafe_right`, `sit_idle`).

| Target Filename | Mixamo Search Term | Settings |
|---|---|---|
| `idle_unarmed.fbx` | *Breathing Idle* / *Standing Idle* | Without Skin, 30 FPS |
| `walk_start.fbx` | *Start Walking* | Without Skin, In Place |
| `walk_forward.fbx` | *Walking* | Without Skin, In Place |
| `walk_back.fbx` | *Walking Backwards* | Without Skin, In Place |
| `walk_armed.fbx` | *Rifle Walk* / *Pistol Walk* | Without Skin, In Place |
| `run_unarmed.fbx` | *Standard Run* | Without Skin, In Place |
| `sprint.fbx` | *Fast Run* | Without Skin, In Place |
| `strafe_left.fbx` | *Left Strafe Walking* | Without Skin, In Place |
| `strafe_right.fbx` | *Right Strafe Walking* | Without Skin, In Place |
| `crouch_idle.fbx` | *Crouching Idle* | Without Skin |
| `crouch_walk.fbx` | *Crouched Walking* | Without Skin, In Place |
| `aim_idle.fbx` | *Pistol Aim* / *Rifle Aiming Idle* | Without Skin |
| `jump_start.fbx` | *Jump* | Without Skin, In Place |
| `fall.fbx` | *Falling Idle* | Without Skin |
| `sit_idle.fbx` | *Sitting Idle* | Without Skin |
| `dodge_roll.fbx` | *Stand To Roll* | Without Skin, In Place |

### 2. Final-Final Polish Items
1. **Audio Mastering & Spatial Mix Pass** (`scripts/autoload/audio_director.gd`, `default_bus_layout.tres`): Normalize SFX loudness, add smooth music ducking during cutscenes/dialogue/hacking, and tune 3D attenuation on ships, speeders, and cantina ambience.
2. **Optional Hero Backup & Restore** (`scripts/server/account_store.gd`, `scripts/ui/main_menu.gd`): Simple *"Backup Hero"* / *"Restore Backup"* utility copying hero JSONs to `user://hero_backups/`.
3. **Anti-Softlock / Emergency Extract** (`scripts/ui/hud.gd`, `scripts/worlds/mos_vespera.gd`): Pause-menu button that safely teleports the player back to the current planet's hub or hangar deck if ever clipped or trapped inside a wall, capital ship, or the Death Star.
4. **Performance Pass:** Confirm steady `60+ FPS` target on integrated Ryzen 5 5625U / AMD Radeon Graphics across all 3 planets, Unified Space, and the Death Star.

---

## M8 — Pre-Ship Cleanup & 1-Click GitHub Releases *(Moved from old M7)*

- Remove temporary Developer Mode (`dev_mode` toggle, `F9` dev drawer, and unlock/cheat shortcuts).
- Final iGPU profiling pass (draw calls, VRAM, texture compression audit).
- Automated GitHub Actions Release pipeline producing:
  1. **Windows Client** Portable ZIP + Inno Setup Installer,
  2. **Windows Dedicated Server** ZIP,
  3. **Linux VPS Dedicated Server** tarball + `install_vps.sh` (systemd).
- *(Future post-M8 backlog: Full gamepad / controller support.)*
