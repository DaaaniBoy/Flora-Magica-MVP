# Flora Mágica

A cozy incremental garden game made in **Godot 4.8** (GDScript, GL Compatibility).
You are a little mage running a magic flower shop: plant elemental flowers, water them,
harvest their essences, sell them for gold, and arrange the garden so each flower
helps (or hinders) its neighbours. This version implements the full **GDD v3.0**.

## Download

Grab the latest **`FloraMagica-Setup-<version>.exe`** from the
[Releases](https://github.com/DaaaniBoy/Flora-Magica-MVP/releases) page and run it. It installs
for your Windows user (no admin needed), adds Start menu / desktop shortcuts and can be removed
from *Settings > Apps*. A portable `.zip` is there too. Windows SmartScreen may warn because the
installer is not code-signed: click *More info > Run anyway*.

## How to play

The game opens on a title screen: press any key, then pick **Continue** (shows your
kingdom, gold, scrolls and play time), **New Game** (asks before erasing a save) or
**Options** (window size / fullscreen, light or dark theme, volumes). Arrows + Enter/Z, Esc/X to go back, or use the mouse.
Settings > *Save & title screen* returns there.

1. Pick a seed in the **Seed Shop** (left) and click an empty vase.
2. Flowers grow on their own; **click** a growing flower to water it and cut its timer.
3. Click a ready flower to **harvest** its essences and turn them into gold.
4. Buy **vases** and **upgrades** on the right (Growing Speed, Sell Value, Watering Can).
5. Hover any vase while planting to **preview** the neighbour effects before committing.
6. Use the **Shovel** to remove a flower. Right-click or Esc cancels a tool.
7. Reach **150,000 gold** in one run to **Prestige**: travel to a bigger kingdom,
   earn **Magic Scrolls** and spend them in the **Skill Tree**.

## What is in the game (GDD v3.0)

- **Garden grid** 3x3, 4x4 after the first prestige, 5x5 after the next one.
- **4 basic elements** (Fire, Earth, Water, Air) with the full proximity table:
  value / quality / speed buffs and debuffs, Air's *Pollinating Breath* range changes,
  extended slots hitting the water family at 50%.
- **6 fusions** (Lava, Vapor, Plasma, Mud, Sand, Ice), each with its own aura shape
  (diagonals, 3x3, rings, row/column). The fusion seed is discovered by keeping the
  two parent flowers next to each other for 30 minutes in one run, after the Alchemy
  skill unlocks it.
- **Seasons** rotate on every prestige (Summer > Autumn > Winter > Spring), one element
  abundant (+50% speed, -25% value) and one rare (-25% speed, +50% value).
- **Prestige**: scrolls = floor(cube root of (run gold / 150K)), a permanent gold bonus of 8% x sqrt(prestiges done).
- **Shop upgrades** go up to level 100 (Watering Can to 60): +6% growing speed and +10%
  sell value per level, with costs growing x1.22 per level (x1.25 for the Watering Can).
- **Balance**: all numbers live in `scripts/data.gd`. `tools/sim_balance.gd` is a bot that
  plays the real game rules in simulated time and prints how long each milestone takes
  (`godot --headless --path . -s tools/sim_balance.gd -- --cps=1 --hours=50`). A bot
  clicking once per second reaches the first prestige in ~30 min, the 5x5 garden in
  ~7 h and the full Skill Tree in ~17 h; a person playing normally takes about 2-3x longer.
- **Skill Tree** with the three branches: Alchemy (fusion seeds, producers, Pure
  Extraction), Zoology (Salamander, Armadillo, Ray, Parakeet auto-harvest and
  specialists) and Events (pests, Mana Storm, Golden Ladybug and their upgrades).
- **Events**: pest infestations (click the bugs!), Mana Storm (x2 speed),
  Golden Ladybug (x2 value).
- **Kingdom Orders**: NPCs ask for essences and pay a bonus.
- **Encyclopedia** with silhouettes for undiscovered flowers.
- **AFK gains** (capped at 24h), autosave every 20 s and on exit.
- Its own pixel font for titles (regular + bold, with Portuguese accents), built by `tools/gen_font.py`;
  body text uses the system UI font so it stays sharp at any window size.
- Window size option (1280x720 up to 2560x1440, or fullscreen) and a **dark theme**
  ("night shop"), both saved in `user://config.json`.
- Pixel art and a lo-fi music + shop ambience soundtrack, with volume controls in Settings.

All balance numbers live in [`scripts/data.gd`](scripts/data.gd) so they can be tuned
in one place.

## Project layout

| Path | What it is |
| --- | --- |
| `scenes/title.tscn` | Entry scene: title screen (`scripts/title.gd`) |
| `scenes/main.tscn` | The game (a single Control running `game.gd`) |
| `scripts/data.gd` | Static data and constants (`FM`) |
| `scripts/state.gd` | Pure game logic (`GameState`), no UI |
| `scripts/game.gd` | Controller: layout, input, effects, modals |
| `scripts/slot.gd` | One garden cell |
| `scripts/skill_tree.gd`, `scripts/encyclopedia.gd` | Menus |
| `scripts/ui_kit.gd` | Theme and UI helpers |
| `scripts/save_manager.gd`, `scripts/audio.gd`, `scripts/palette.gd` | Autoloads (save + display options, sound, dark theme) |
| `assets/` | Generated sprites and audio |
| `tools/gen_art.py`, `tools/gen_audio.py`, `tools/gen_font.py`, `tools/gen_icon.py` | Scripts that regenerate the assets (Python + Pillow/numpy/fontTools) |
| `installer/`, `tools/build_installer.py` | Windows installer (IExpress, built into Windows) |
| `tests/` | Headless tests |

## Running the tests

```
godot --headless --path . -s tests/test_state.gd
godot --headless --path . -s tests/test_game_flow.gd -- --fresh
godot --headless --path . -s tests/test_title.gd
godot --headless --path . -s tests/test_fuzz.gd -- --fresh   # randomised playtest
godot --headless --path . -s tests/test_flicker.gd -- --fresh --dark   # no blinking UI
```

Command-line options for the game: `--fresh` starts a new game without loading or
saving; `--demo` opens a late-game garden for showcasing (both skip the title screen).
In debug builds, **M** gives +50K gold and **P** gives +500K gold and 5 scrolls.

## Building

`export_presets.cfg` has a Windows preset that exports to `Build_Flora_Magica_Win/`.

To build the installer and the portable zip into `dist/`:

```
python tools/build_installer.py path/to/godot.exe
```
