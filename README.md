# Star Wars: Wild Space

A stylized **Clone Wars / 1977–1983 Original Trilogy "Used Future"** sandbox game built in **Godot 4.7.2** (Jolt 3D Physics, Forward+, AgX filmic tonemapping) with a **zero-cost Blender 5.3 MCP + procedural audio pipeline**.

## Quick Start

1. Double-click `run_game.bat` (uses portable Godot 4.7.2 at `C:\Users\Tom\Tools\Godot_v4.7.2\`).
2. Or from terminal:
   ```powershell
   & "C:\Users\Tom\Tools\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe" --path .
   ```

## Controls (Milestone 1 Vertical Slice)

| Key | Action |
| :--- | :--- |
| `WASD` | Move |
| `Shift` | Sprint |
| `Space` | Jump / **Force Double Jump** / Hold in air for **Jetpack** |
| `C` / `Ctrl` | Crouch (press while sprinting for **Slide**) |
| `Alt` | **Dodge Roll** (`0.28s` i-frames) |
| `G` | **Grapple Hook** (raycast zip tether) |
| `V` | Toggle **First-Person / Third-Person** Camera |
| `1` / `2` / `Q` | Lightsaber / Blaster / Swap |
| `R` | Ignite / Retract Lightsaber |
| `LMB` | Swing Lightsaber (3-hit combo) / Fire Blaster |
| `RMB` | Hold Block / **Timed Perfect Deflect** incoming blaster bolts (ADS with blaster) |
| `F` | **Force Push** |
| `E` | Interact |
| `H` | Toggle Controls HUD |
| `Esc` | Pause Menu |

## Repository Milestones

- **M0 — Bootstrap & Pipeline:** Portable Godot 4.7.2 + export templates, `server_config.gd`, Clone Wars stylized PBR/lightsaber/trail/hologram shaders, audio bus layout, headless verification suite, GitHub Actions CI.
- **M1 — Hero Feel & Mos Vespera Vertical Slice:** Blender 5.3 MCP rigged exile hero with dedicated lightsaber hold/swing/block/deflect animations, dual 1P/3P camera, full movement kit, blaster deflection with hitstop & floating damage popups, stylized Mos Vespera plaza + enterable Cantina + landing pad freighter + canyon training courtyard.

See [`docs/implementation_plan.md`](docs/implementation_plan.md) for the full Master Game Design & Implementation Plan.
