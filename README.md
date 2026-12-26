# Enemy Frames (Kronos)

A port by Smopraq of **Enemy Frames 1.4.0** (retail, by Krelock) to the **1.14.2 Classic Era client** (build 42597),
for playing on **Kronos** (a 1.12.1 server) through jimsproxy (a HermesProxy fork).

It shows a raid-frame style bar for every enemy you are fighting: health, name, casts, debuffs and
cooldowns, with click-to-target that works in combat.

Version: `1.5.0` (from `EnemyFramesKronos.toc`).

## Screenshots

World frames, Classic preset (test mode):

![World frames, Classic preset](docs/screenshots/world-classic.png)

Battleground frames, Warsong Gulch (10), Classic preset:

![Battleground WSG 10, Classic preset](docs/screenshots/battleground-wsg10-classic.png)

Battleground frames, Warsong Gulch (10), Compact preset:

![Battleground WSG 10, Compact preset](docs/screenshots/battleground-wsg10-compact.png)

## Features

- **Enemy bars** from enemy nameplates: health, name, level/type/class line, health numbers, the
  enemy's target, elite icon, raid marker.
- **Soft glows**: target, mouseover, aggro (a mark on enemies attacking you), low health.
- **Click to target, also in combat**: clicking a bar runs `/targetexact <name>` through secure
  buttons. Right-click opens a raid marker menu.
- **Cast bars** (embedded LibClassicCasterino): over, under or behind the bar, with spell icon,
  spell name and timer.
- **Debuffs, dispellable buffs and crowd control** beside the bar (UnitAura, with embedded
  LibClassicDurations as fallback). Each icon kind has its own shape; a clock ring shows the last
  10 seconds. Timer numbers are optional (off, on the icon, or beside it).
- **Enemy cooldowns** from the combat log: about 80 class spells, PvP trinkets, potions,
  healthstones, engineering explosives and on-use gear. Running effects show on one side of the
  bar, cooldowns on the other.
- **Closest first** sorting out of combat (embedded LibRangeCheck-2.0).
- **Battlegrounds**: a roster from the scoreboard keeps a fixed row per enemy player, also while
  their nameplate is not up. Separate settings profile for battlegrounds, with its own position,
  size and layout per battleground (WSG, AB, AV; AV starts on the Compact preset, one or two lists).
- **PvP queue info**: players in queue for WSG, AB and AV (asked with `.qi` whispers to yourself,
  at most every 30 seconds, never in combat or in a battleground).
- **Config mode**: sample bars with fake casts, auras and cooldowns, for the world or a
  battleground preview (WSG 10, AB 15, AV 40). Drag to move, mouse wheel to scale (Shift for 1%
  steps). Layout presets: Classic, Cast behind, Cast under, Compact, Big.
- **Settings window** in the addon's own style, also under Interface > AddOns.

## Install

1. Copy the `EnemyFramesKronos` folder into
   `World of Warcraft\_classic_era_\Interface\AddOns\` (the folder name must match the `.toc`).
2. Restart the game client fully (new addons and `.toc` changes are not picked up by `/reload`).
3. If you also have the original `EnemyFrames` addon, keep it disabled.

No other addons are needed: all libraries are embedded under `libs\`.

## Slash commands

| Command | What it does |
|---|---|
| `/efk` or `/enemyframes` | Open or close the settings window (`/efk options` does the same) |
| `/efkc` | Config mode on or off: sample bars to set up the world and battleground frames |
| `/efkc still` | Config mode with samples standing still and not casting |
| `/efk auras` | Print your target's auras as the game gives them (to check timers) |

Any other `/efk` text prints this list in chat.

## Moving and sizing the frames

1. Type `/efkc` out of combat to start config mode. Sample bars and the config bar show up.
2. **Move:** click and hold the "Enemy" title or any sample bar, then drag.
3. **Size:** roll the mouse wheel over the sample bars or just beside them. Each notch is 5%, or 1% while
   you hold Shift. The size goes from 50% to 200%, and the bars stay 150 wide. The Scale slider in the
   settings window sets the same thing.
4. The world frames and each battleground (WSG, AB, AV) keep their own spot and size. To set one up,
   click World on the config bar, or click Battleground and then WSG 10, AB 15 or AV 40.
5. Type `/efkc` again to leave config mode.

Outside config mode you can still drag the list by its "Enemy" title, unless "Lock position" is ticked
in the settings. The frames can't be moved in combat.

## Known limits on 1.14.2 + Kronos

These were tested and cannot be worked around from an addon:

- **Same-name enemies**: Without the proxy patch, a click targets the closest enemy when
  several have the same name. With the patch it targets the exact one. Clicking twice does not cycle.
- Enemies that appear mid-fight get a gray name; their click works once combat ends (secure
  buttons can only be set up out of combat).
- Nameplate unit tokens can't be used for targeting, and nameplates can't be measured on screen.
- No focus target (Classic Era has none) and no target-by-raid-marker command.
- Nameplate range is 20 yards, or 41 with the launcher's "Nameplates" client option. Farther needs
  a client patch.
- Enemy cooldowns are matched by spell name (the client gets spell id 0 for players), without
  talent changes.

## Credits

- **Enemy Frames** (retail) by **Krelock**: the original addon this is ported from.
- **Port to 1.14.2 / Kronos** by **Smopraq** ([github.com/Smopraq](https://github.com/Smopraq)).
- **LibStub** (public domain) and **CallbackHandler-1.0**.
- **LibClassicCasterino** and **LibClassicDurations** by d87.
- **LibRangeCheck-2.0** by mitch0 (public domain).
