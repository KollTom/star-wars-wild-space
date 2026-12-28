# Star Wars: Wild Space — Core Gameplay Loop & RPG Progression Plan

This design doc defines the **M3.5** progression spine connecting combat, salvage exploration, hero creation, and the **2D Blueprint Studio** into a cohesive AAA-style sandbox loop.

## 1. Core Loop

```text
Choose Preset or Custom 13-Point Hero
  → Explore Mos Vespera & Frontier (Salvage Crates, Raiders, Turrets, Ship Orbit)
  → Earn XP, Credits & Alloys (Durasteel, Circuits, Tibanna, Beskar, Kyber)
  → Level Up (+2 Attribute Points per level) & Unlock Higher Blueprint Studio Tiers
  → Design Custom Weapons, Helmets, Armor, Machines & Starships (faster with higher INT)
  → Fabricate at Workbench / Shipyard → Equip Live Gear & Launch to Orbit
```

## 2. Five Hero Presets & 13-Point Attribute Allocation

Every attribute starts at base `2` and accepts up to `10` at creation (`CUSTOM_POOL = 13`, total sum = `23`). Archetypes remain permanently locked to each hero slot.

| Preset | Archetype | STR | AGI | INT | VIT | FOR | Kyber |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Kaelen Voss** | Force Exile | 4 | 4 | 3 | 4 | 8 | Cobalt |
| **Bex Daro** | Slicer / Engineer | 2 | 5 | 9 | 5 | 2 | Amber |
| **Tala Wren** | Frontier Hunter | 5 | 7 | 4 | 5 | 2 | Cobalt |
| **Dax Kor** | Frontier Hunter | 7 | 3 | 5 | 6 | 2 | Amber |
| **Nira Sol** | Ace Drifter | 3 | 7 | 5 | 4 | 4 | Viridian |

### Source-Tagged Modifier Stack & Derived Formulas
All temporary buffs, gear bonuses, and level perks flow through `HeroStats.add_modifier(source, stat, op, value)` and `remove_source(source)` so equipping/unequipping always restores exact baseline stats.

- `max_hp = 80 + VIT * 15`
- `max_stamina = 70 + VIT * 8`
- `melee_mult = 1.0 + (STR - 2) * 0.06`
- `block_cost_mult = clampf(1.0 - (STR - 2) * 0.04 - (FOR - 2) * 0.03, 0.45, 1.2)`
- `move_speed_mult = 1.0 + (AGI - 2) * 0.025`
- `crit_chance = clampf(0.05 + (AGI - 2) * 0.015, 0.05, 0.75)`
- `studio_xp_mult = 1.0 + maxf(0.0, INT - 2) * 0.08`
- `craft_cost_mult = clampf(1.0 - maxf(0.0, INT - 2) * 0.03, 0.70, 1.0)`
- `effective_eng_level = level + maxi(0, INT - 3) / 2`
- `force_sensitive = (FOR >= 4)`
- `mitigate_damage(raw, defense) = raw * 100.0 / (100.0 + maxf(0.0, defense))`

## 3. XP Curve & Leveling (1–30)

`xp_to_next(level) = 120 + (level - 1) * 95 + (level - 1)^2 * 28`

| Action | Base XP | Rewards |
| :--- | :---: | :--- |
| Salvage Crate (`E`, respawns 45s) | +35 | Credits + Durasteel / Circuits / Tibanna (rare Beskar/Kyber) |
| Craft / Fabricate Blueprint | +45 | Scaled by `INT` `studio_xp_mult` |
| Canyon Raider | +75 | +25 cr + salvage alloy drop |
| Sentry Turret | +55 | +15 cr + circuits/durasteel |
| Orbital TIE Fighter (M4) | +90 | +40 cr + ship salvage |

Each level grants **+2 unspent attribute points** spent in the `Tab` Character Sheet.

## 4. INT-Scaled Blueprint Studio Unlock Table

Unlocks compare against `effective_eng_level` (`level + floor(max(0, INT - 3) / 2)`), so high-`INT` engineers like **Bex Daro** (`INT 9`, +3 bonus levels) reach mid/late-tier schematics noticeably sooner. A sandbox toggle remains available in M3/M4 prototypes for testing.

| Effective Eng Lvl | Categories | Shapes & Tools | Materials | Functional Cores |
| :---: | :--- | :--- | :--- | :--- |
| **1** | Weapon, Device | Cube, Bevel | Durasteel, Ochre, Sandstone, Leather | Power cell, Grip & trigger, Blaster emitter |
| **3** | Helmet | Wedge 45°, Glasteel, Mirror X, Box fill | Ivory Plastoid, Olive Drab | Optic scope, Cooling fin, Visor glass, Rangefinder |
| **5** | Armor | Cylinder, Corner | — | Threat tracker, Minimap holo, Plate matrix, Wrist grapple, Bacta injector |
| **8** | Machine | — | Cobalt Hull, Rebel Crimson | Armor power pack, Plasma coil, Weakspot scan, Jetpack core, Energy buckler, Sensor pulse |
| **12** | — | — | Weathered Beskar | Kyber chamber, Alloy smelter, Thermal cloak, Micro-darts, Mag-boots, Reactor core |
| **16** | Ship | — | Plasma Trim | Pilot seat, Thruster, Laser cannon, Shield gen, S-Foil hinge, Hyperdrive |

## 5. Force Training Ladder (Preview for M5)

- **Rank 0 (Untrained):** Basic blade swing, standard block (drains full stamina), limited deflect cone.
- **Rank 1:** Expanded deflect cone & Force Push impulse boost.
- **Rank 2:** Force Double Jump unlocked cleanly through shrine trial.
- **Rank 3:** Precision Deflect window widened & Force Dash.
- **Rank 4:** Heavy Guard mastery & Saber Throw.

## 6. Real-Game Ship Fabrication Drydock Queue (Planned)

For the full survival/progression loop (outside sandbox testing), custom starships designed in the Studio will assemble over real time at the **Shipyard Pad** or onboard **Fabrication Workbench** rather than appearing instantaneously:

- **Assembly Timer:** Small interceptors `~45s`, corvettes `~90s`, freighters `~180s`, driven by a live diegetic holographic construction scaffold above the pad.
- **Moderate Material Costs:** Sized so a couple of salvage runs / outpost raids comfortably fund a ship (`Durasteel`, `Circuits`, `Tibanna`, plus optional `Beskar`/`Kyber` for high-tier parts) without tedious grinding.
- **INT & Machine-Tier Speedup:** Higher `INT` and an upgraded fabricated `Machine` bay cut drydock build times by up to `-45%`.
