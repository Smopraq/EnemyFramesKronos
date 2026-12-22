# EnemyFramesKronos handoff (updated 2026-12-11)

Port of Enemy Frames 1.4.0 (retail 12.x) to the 1.14.2 Classic Era client
(build 42597) on Kronos (1.12.1 server, build 5875) through jimsproxy
(HermesProxy fork, F:\WOW1142-2\Hermes, v5.2.3-beta.2).
Addon folder: F:\WOW1142-2\World of Warcraft\_classic_era_\Interface\AddOns\EnemyFramesKronos
(git repo, branch main). Original, untouched: ..\EnemyFrames (keep disabled).
Plan doc (older): https://claude.ai/artifact/BXR5wRBPBdTBMrWSq3MNhi
Latest code tag: rollback/2026-11-23-13 (commit 4b676e3); handoff tags -14/-15/-16. Full history in git log.

## Current state (2026-12-11, thread "Build config mode and aggro fix")
Latest code: see `git tag` (rollback/2026-12-11-8 = config mode + aggro fix; -14 = BG frame look; -15 = layout presets + Cast behind).
rollback/2026-12-11-6 = last state before config mode.
- BG roster (Roster.lua), GroupTarget.lua, Max bars, fades: built earlier,
  see git log. BG features untested in a BG (L avoids PvP).
- Config mode replaces test mode: `/efkc` (`/efkc still`: frozen), or the
  settings window's "Config mode" button. A config bar at the top of the
  screen: World / Battleground, preview team WSG 10 / AB 15 / AV 40,
  Settings, Done. Drag anywhere on a sample bar to move the frames; mouse
  wheel over the bars = Scale (5%, Shift 1%). Dragging the list title works in config mode even when
  Lock position is on. A fight or loading screen ends config mode.
- Two setting profiles: EnemyFramesKronosDB (world) and
  EnemyFramesKronosDB.bg (battlegrounds; copied from the world's the first
  time, with bar color Class and Class color on Name and bar). ns.db is the
  active one; ns.UseProfile(bg) switches (EnemyFrames.lua). Roster.lua
  switches on entering/leaving a BG; config mode's state switches too. Every
  settings tab edits the active profile; the window's subtitle says which.
- Battleground tab (Settings.lua, usable only in the BG profile):
  Arrangement (bgArrange AUTO = one list, two above 20 players / ONE / TWO;
  two lists: bars 4 px apart, left list's debuffs mirrored to its left via
  slot.mirrored + Auras.lua PlaceAuras; List.lua TwoSpot), Sort by (bgSort CLASS/NAME/HEALTH/JOIN),
  Out-of-sight players (bgOutOfSight DIM/HIDE), Class color on
  (bgClassColor NAME/BAR/BOTH; BAR and BOTH set barColor CLASS), Bar
  height, Cast bars, Debuffs, Preview team (bgPreview 10/15/40).
- Aggro fix (Frames.lua NewCell): all bar text and icons moved to a `text`
  frame at health level + 8, above the aggro mark (+4) and glows (+5..7);
  cast bar +10, crowd-control bar +12, aura holder +14. Border Thickness
  is 1-3 px (default 2; saved values above 3 are clamped). Soft glow also
  shows a 3 px left-edge stripe in the highlight color.
- BG frame look (thread "Fix BG frame name and level text", tag
  rollback/2026-12-11-14, untested in game): in the BG profile the name is
  big (Text size + 4) at the top left, the level small right after it and
  only below 60 (InfoText), the health big (+4) at the bottom right, who
  they attack at the bottom left (Frames.lua PlaceName/ApplyStyle). Debuffs
  and buffs small (40% of bar height) inside the bar's top right (Auras.lua
  Inside/AuraSize); the crowd control icon stays full size left of the bar.
  Red border on out-of-sight bars: source not proven by reading; stand-ins
  now Hide() the aggro mark, threat warning and low health glow
  (Roster.lua StyleStandIn; ShowStandInMarks for live samples).
  L wants enemy cooldowns emphasized next to the bar (own thread, not built).
- Layout presets (rollback/2026-12-11-15, untested in game): Core.lua
  PRESETS/PRESET_KEYS (Classic, Cast behind, Cast under, Compact, Big; each
  sets barHeight, textSize, showInfo, spacing, castPosition, castHeight,
  iconSize only). Picker: Settings > Layout "Preset" dropdown (shows Custom
  when nothing matches; dropdown spec.get/spec.set) and the config bar's
  "Preset: <name>" button (shared menu).
- Cast bar position "Behind the bar" (castPosition BEHIND): health bar is
  now cell level + 4; behind, the cast frame/bar/flash sit at health -3/-2/-1,
  cast.front (icon, shield, spell name, who, timer) at health + 9. While it
  casts (Frames.lua SeeThrough): backing + background hidden, health fill
  alpha = 1 - castSeeThrough (slider "Health see-through", Cast bars tab,
  0-90%, default 50%), gradient layers scaled by slot.seeAlpha, bar text
  layer (slot.textLayer) hidden. Over the bar: cast levels health +9..+11,
  under the crowd control bar (+12).
- Enemy cooldowns (Cooldowns.lua, thread "Add enemy cooldown tracking"):
  COMBAT_LOG_EVENT_UNFILTERED SPELL_CAST_SUCCESS from hostile players
  (srcFlags TYPE_PLAYER + REACTION_HOSTILE), matched by spell NAME
  (1.14.2 gives spellId 0 for players; names via GetSpellInfo, so any
  client language). ~80 spells, seconds = max(RecoveryTime,
  CategoryRecoveryTime) from 1.12.1 Spell.dbc (fields 19/20, name 120;
  F:\VC\Projects\wowdev\wow 1.12.1\DBFilesClient), no talents. PvP trinket
  spells 5579/23273/23274/23276/23277 = 300 s, Net-o-Matic 600 s (jimsproxy
  build-single\CSV\ItemEffect1.csv). Shocks share key 19; Preparation /
  Cold Snap clear ROGUE / FROST groups. Stored per player name, wiped on
  PLAYER_ENTERING_WORLD; one C_Timer.After per cooldown end; numbers on
  Auras.lua's ticker (icons reuse Auras NewIcon/StyleIcon/ShowIcon via
  ns.NewAuraIcon etc.). Up to 4 icons (IconSize) right of the bar, mirrored
  lists left; soonest first. slot.cooldownRoom: Auras Show starts outside
  debuffs past it, ns.ShiftAuras moves them (and mirrored cc icon) when it
  changes. Hooks: Auras UpdateSlot, Roster StyleStandIn (stand-ins keep
  cooldowns), Test ShowSample (ns.ShowSampleCooldowns per class, every 3rd
  sample has a trinket). Chain checked in code (vmangos SendSpellGo
  broadcast, jimsproxy HandleSpellGo forwards); untested in game for enemy
  players and the proxy's hostile flag. List.lua IconRoom doesn't count
  cooldown room (multi-column world lists may overlap).
- Not done yet: List.lua's per-frame OnUpdate scripts (rule break, fix later).

## PvP queue info (2026-12-11, thread "Plan PvP queue info display", tag rollback/2026-12-11-17)
- Queue.lua (TOC after Kronos.lua): sends ".qi wsg", ".qi ab", ".qi av" as WHISPER to yourself,
  1 s apart, and parses the CHAT_MSG_SYSTEM reply "Queue info for wsg:" / "Players in queue:
  Alliance: 0, Horde: 7" (format seen by L for wsg only). A chat filter hides those lines for 3 s
  after each ask. Asks only while a display is shown or you are queued (GetBattlefieldStatus
  "queued"), never in a BG or in combat, at most every 30 s (one C_Timer chain, no OnUpdate).
- Shown in: Settings > Battleground tab ("Players in queue", right column), a strip under the
  config bar in the Battleground state, and a line by the enemy list title while queued.
- Tested in game: the whisper send path and the wsg reply. Not yet: the build itself, ab/av replies.

## Older notes (2026-11-23)

## Next step (agreed with L)
Build a **BG roster** for battlegrounds: every enemy player from the
scoreboard (GetBattlefieldScore, RequestBattlefieldScoreData,
UPDATE_BATTLEFIELD_SCORE; faction vs UnitFactionGroup("player")) gets a
fixed row for the match: name in class color, dimmed while not visible,
live health/casts/auras when their nameplate exists. Every row has its own
click spot ("/targetexact <name>", set out of combat), so clicks work
mid-fight too (player names are unique). Unverified: that Kronos/jimsproxy
fills the scoreboard with names. The proxy logs show MSG_PVP_LOG_DATA
arriving (112x on 2026-11-20) but log only opcode+size, not contents.
First in-game check: in a BG, `/dump GetBattlefieldScore(1)`.
Size: medium-large; show L a short plan first.

## BG roster: agreed design + L's "go" (2026-11-23, not built yet)
L doesn't do PvP: untested until a BG visit. Proxy source checked: 1.12
MSG_PVP_LOG_DATA has GUIDs only; proxy adds race/class/faction from its
player cache, fallback Human/Warrior/Horde (BattleGroundHandler.cs 262-302).
- New Roster.lua (TOC after Targeting.lua). Only in BG (IsInInstance "pvp");
  outside: no events. C_Timer ticker 5 s: RequestBattlefieldScoreData (skip
  if WorldStateScoreFrame shown; SetBattlefieldScoreFaction(nil) if exists).
  UPDATE_BATTLEFIELD_SCORE -> flag + one C_Timer.After, read max 1/s.
  NO per-frame code (L's hard rule).
- Rows change only when a name joins/leaves. A name counts only after it
  shows (not nil/""/UNKNOWNOBJECT) on 2 updates in a row; class token (10th
  return) taken then. Enemy = not you and not in your raid (GetRaidRosterInfo,
  rebuilt on GROUP_ROSTER_UPDATE; empty raid -> change nothing).
- Rows: ghost bar per name (NewCell, EnableMouse false, ApplyStyle,
  PlaceName), name in class color, row dimmed; live nameplate slot replaces
  the ghost in the same spot. Hooks: List.IsFighting also true for roster
  names; List.Layout shown = ns.RosterList(listed) (park unused ghosts; also
  park in testing/groupCombatOnly); skip closest-first sorter when roster
  active; Targeting Arrange/PlaceButtons use slot.rosterName or UnitName;
  Dim keeps slot.nameColor; Kronos.UpdateSize restyles ghosts.
- Side note for L (not requested): List.lua already has always-on OnUpdate
  scripts (closest-first sorter, hover watcher, pulse, caster waiter).

## Open items (in this order)
1. BG roster (above). First step: the /dump check in a battleground.
2. L to confirm in game: right-click marker menu; closest-first sorting;
   in-combat clicks with several differently named mobs (gray bars only
   for mid-fight newcomers).
3. Idle enemies' bars should look faded (UpdateFade); in one screenshot
   they looked bright. Unchecked.

## Rollback tags 2026-11-23 (git checkout <tag> / git reset --hard <tag>)
-1 Phase 4 handoff | -2 settings window | -3 handoff | -4 close X fix |
-5 secure click buttons per nameplate (dead end) | -6 /efk clicks switch
(removed in -10) | -7 GetCenter pcall | -8 unit watch (dead end) |
-9 /targetexact by name | -10 switch removed | -11 gray names |
-12 click spots + in-combat arranging | -13 closest first (LibRangeCheck) |
-14, -15, -16 handoff.

## Settings window (Settings.lua)
Own widgets (no Blizzard templates): dark panel, 1-pixel black edges,
soft shadow (ns.NewGlow), amber accent; checkbox, slider (wheel), dropdown
(shared menu, click outside closes), color swatch (Blizzard ColorPickerFrame
via OpenColorPicker, Cancel restores), help line at the bottom. Tabs:
General (show idle enemies, only while group fights, only in instances,
join sound), Layout (scale, bar height, bars per column, spacing, growth,
title, count, lock), Look (texture, bar color + swatches per mode,
background opacity, font, text size, outline), Cast bars (on, position
over/under, height under, spell name, icon, glow, only interruptible),
Auras (debuffs, from whom, count, dispellable, crowd control, breakable
only, icon size, clock), Aggro & glows, Enemy info.
Changes apply via ApplyAll (UpdateSize + UpdateSlot); Defaults = current
tab, second click within 3 s. Left out on purpose: bar width, Target of
target style, Beta options.

## What works now (L verified in game unless noted)
- Bars per enemy nameplate: health, name, level/type/class line, health
  numbers (MobHealth3 bridge), enemy's target, elite icon, raid marker, soft
  glows (target blue, focus gold, mouseover white, aggro red), casts via
  embedded LibClassicCasterino, debuffs/dispellable buffs/crowd control via
  UnitAura (+ embedded LibClassicDurations fallback). (now `/efkc`; was `/efk test`, `/efk
  test still`, `/efk auras`.
- Settings window (Settings.lua), addon's own dark soft style, `/efk`,
  Escape closes, Interface > AddOns entry. 7 tabs. Cast bar over/under the
  bar option. Bar width fixed at 150 (no slider; L's rule).
- Click a bar = `/targetexact <name>` (Targeting.lua). Works out of combat
  and in combat (L). Right-click = own dark raid-marker menu (SetRaidTarget;
  not yet confirmed by L).
- Out of combat the list sorts closest first (embedded LibRangeCheck-2.0,
  copied from RangeDisplay, public domain; 1 s, not while the mouse is over
  the list). Not yet confirmed by L in game.

## How clicking works (Targeting.lua + List.lua)
- 40 SecureActionButtons = list SPOTS under header EnemyFramesKronosClicks
  (positioned over the holder, out of combat only). type1 "macro",
  macrotext "/targetexact <name>" set out of combat (PlaceButtons).
- Bars stay insecure children of the grid, mouse off; buttons under them
  take the clicks; button OnEnter shows the tooltip of button.slot.unit.
- In combat (Arrange): each spot gets a bar with the name its button holds;
  leftovers (names that joined mid-fight) go after them, name dimmed
  (gray), click inactive until combat ends. Bars may swap rows in combat.
- Spot(index) in List.lua: count-independent corner math shared by bars
  and buttons (grid grows from GridCorner of the holder).
- Header visibility via RegisterStateDriver: "show", "[combat] show; hide"
  (testing / groupCombatOnly), or "hide" (not Active).

## Hard limits found on 1.14.2 + Kronos (all tested, don't retry)
- SendChatMessage(..., "SAY") from a timer (no click) is ADDON_ACTION_BLOCKED; WHISPER works.
- The client refuses nameplate unit tokens for targeting: a macro
  `/target nameplate1` does nothing; secure buttons with unit=nameplateN
  don't target. Macro conditions don't know them either:
  SecureCmdOptionParse("[@nameplate1,exists] y; n") = "n" while
  UnitExists("nameplate1") = true.
- Same-name mobs: /targetexact always picks the closest one; no level
  filter, clicking twice doesn't cycle. Tab cycles any enemy, not a chosen
  one. Accepted by L.
- Restricted (secure) code can't read anything insecure code knows in
  combat (GetHandleFrame needs protected frames), has no UnitName.
- Nameplates can't be measured: plate:GetCenter() -> "Can't measure
  restricted regions" (so no screen-position sorting; caught with pcall).
- Focus doesn't work (L: /focus then /target focus does nothing); Classic
  Era has no native focus (added in 2.0).
- No target-by-raid-marker command (checked SecureCmdList in 1.14.2 UI).
- Addons can't read files at runtime (proxy logs can't feed the addon), and
  there's no target-by-GUID API.
- nameplateMaxDistance: `/console` does nothing; 20 -> 41 yd only via the
  launcher's "Nameplates" client-modification switch. Beyond 41 needs a
  client patch (like SuperWoW/nampower on 1.12.1, up to 200 yd). The server
  allows long distances. L may ask Jim (jimsproxy author); jimsproxy source
  is open (F:\VC\Projects\ChronicleCompanion\jimsproxy).
- nameplateShowOffscreen CVar doesn't exist in 1.14.2.
- Unit watch (RegisterUnitWatch) does see nameplate units (used briefly,
  then dropped when targeting by token proved impossible).

## Reference material
- 1.14.2 UI source dump: F:\VC\Projects\wowdev\incomplete 1.14.2 client\interface
  (framexml: securetemplates.lua, restrictedframes.lua,
  restrictedenvironment.lua, securestatedriver.lua, chatframe.lua,
  uidropdownmenu.lua (OpenColorPicker), interfaceoptionsframe.lua).
- Spy addon 1.2.1 (installed): sets /targetexact only out of combat in
  PreClick; same limits.
- BugSack/SavedVariables for L: WTF\Account\JOHANNLEBAM\ (not JOOPSTRA).
- Proxy logs: F:\WOW1142-2\Hermes\Logs\*.jsonl (100-600 MB; ask L before
  reading).

## Files
Core.lua (constants, defaults, grid, holder, title drag blocked in combat),
Frames.lua (bar), Auras.lua, List.lua (who's listed, Spot/PlaceList,
Layout, Refresh, closest-first sorter), Test.lua (/efk slash, samples),
Targeting.lua (click spots, marker menu), Kronos.lua (stubs), Settings.lua
(window), EnemyFrames.lua (events, saved-variable migrations).
media\: glow_*.tga, cast_fill.tga, ui_check/arrow/knob/close.tga
(generator: tools\make_ui_tga.py). libs\: LibStub, CallbackHandler,
LibRangeCheck-2.0, LibClassicCasterino, LibClassicDurations.
New files / TOC changes need a full client restart, not /reload.

## Verify and commit routine
- luajit -bl on every .lua; stubbed harness in the old session's scratchpad
  (not durable; rebuild if needed: stub WoW API, run secure snippets, error
  on protected calls in combat).
- Commit, then tag rollback/<date>-<n> (next: rollback/2026-11-23-15), and
  tell L the tag with `git checkout <tag>` / `git reset --hard <tag>`.

## L's preferences (important)
- One step at a time during in-game tests; wait for the result. One test
  or question per message.
- No unrequested extras (no on/off switches, no "fluff").
- No dependencies on other addons: embed libraries.
- Ask before reading big files; keep reads small.
- Visual polish matters: soft glows, thin dark borders, no hard boxes
  (Kui nameplate look). "Amazing, not good."
- Verify before claiming; flag guesses plainly.

## Potion, healthstone and explosive cooldowns (2026-12-11, thread "Add pot and explosive cooldowns")
- Plan step 1 of project file efk-pvp-auras/PLAN.md, in Cooldowns.lua (ITEMS + GROUPS tables, untested in game).
- Three shared groups, one icon each (shows the last item used): POTION 120 s, STONE (healthstones,
  Whipper Root, Night Dragon's Breath, Demonic/Dark Rune) 120 s, EXPLOSIVE 60 s. Item categories from
  jimsproxy build-single/CSV/ItemEffect1.csv (SpellCategoryID 4 / 1153 / 24); spell names and buff
  durations from 1.12.1 Spell.dbc (field 120 name, 30 duration index -> SpellDuration.dbc).
- Buff phase: Free Action 30, Living Free Action 5, Invulnerability 6, Speed 15, Restoration 30,
  Mighty Rage 20, Invisibility 18, Lesser Invisibility 15 s. While it lasts the icon has a green glow
  (ACTIVE_GLOW) and counts the effect down, sorted first; a C_Timer at its end switches it to the
  group cooldown. Only buffs shorter than the cooldown get this (protection potions last 1 h).
- Own item cooldowns as a second icon: Invisibility / Lesser Invisibility 600 s, Goblin Sapper Charge 300 s.
- Same-name check (rule 18): "Speed" and "Restoration" are also the BG power-ups, but those are cast
  by the game object (vmangos GameObject.cpp trap CastSpell), so the player-source filter skips them.
  "Speed" is also the Nifty Stopwatch trinket's spell: a stopwatch use shows as a Swiftness Potion.
- Look (L: icons were too dark): cooldown icons use a 25% swipe (SWIPE_ALPHA; debuffs keep 60%), and
  the holder ignores the row's alpha, so out-of-sight rows (cell alpha 0.6) keep bright cooldowns.
- Config mode samples (ShowSampleCooldowns): every 3rd bar PvP trinket, the next a Free Action Potion
  with green glow, the next a Thorium Grenade cooldown.
- Checked in a stubbed luajit harness (cloud container): glow phase, switch to cooldown, own cd, samples.
  Inferred, needs a game test: item uses arrive as SPELL_CAST_SUCCESS from enemy players.

## Debuff and cooldown strip (2026-12-11, same thread, L said go)
- One strip beside the bar in both profiles (BG debuffs no longer inside the bar): cooldowns first,
  a 1 px separator in the highlight color (faint 3 px halo) in a 5 px gap, then debuffs and dispellable
  buffs, all Icon size. Backing: black 1 px edge, dark fill, soft outer shadow (Auras.lua Strip /
  PlaceStrip, frame level health + 13, ignores the row's alpha). Mirrored lists: leftward.
- Icons start at ns.STRIP_START (ICON_GAP + 2, exported by Auras.lua); Cooldowns room = end x of the
  cooldown icons; ns.ShiftAuras(slot, room, oldRoom) moves debuffs and refits the strip.
- Every aura icon (Auras NewIcon, also cooldowns and the cc icon): swipe 25% black (was 60%), and the
  timer sits at the bottom on a soft dark band (media glow_edge turned upward, 65% of icon height,
  shown with the timer), so spell art stays bright and numbers readable (L: too dark, then numbers lost).
- Color boost (L: more vibrance): each icon has a second copy of its art in ADD blend at 35% (VIVID, icon.vivid); swipe 15%, band 55% high at 75% black.
- Compile checked (luajit, cloud container); Cooldowns harness rerun. Untested in game.

## Icon cleanup (2026-12-11, thread "Fix white rim on cooldown icons", tag rollback/2026-12-11-22)
- L: white rim on all sides of every icon, and the number band drew a hard line across the art.
- Band removed (glow_edge with TexCoord 0,1,1,0 is opaque at its TOP: the file is opaque at its bottom).
  Timers now THICKOUTLINE on the bare art.
- Art crop 0.11/0.89 (was 0.08/0.92) on texture and vivid: likely cause of the rim is the icon files' own
  light bevel, lit up by the VIVID ADD copy (inferred, not proven). Icon glow (made white) is now hidden with
  Hide()/SetShown instead of alpha 0, so it can never show white.
- VIVID kept (L undecided). A previous worker's uncommitted VIVID removal is saved as .git/prev-worker-vivid-removal.patch.
- AV / two lists fix (tag rollback/2026-12-11-23): when a row changed side (slot.mirrored), only debuffs and
  the strip moved; cooldown icons stayed right and covered the right list. Cooldowns.lua now keeps icon.cooldownX
  and ns.PlaceCooldowns(slot) re-anchors them (List.lua calls it). L: left list all left, right list all right;
  List sets slot.rightList and the cc icon goes past the strip there. IconRoom still ignores cooldown width.
- AV layout (tag rollback/2026-12-11-24, L: "compact preset is it, default for av"): each BG kind keeps its
  own preset-key values (db.bgLayouts[kind], db.layoutKind = whose values the settings hold; EnemyFrames.lua
  UseBGLayout, run from ns.UseBGScale). AV starts as Compact; WSG/AB keep the settings as they are.
- Per-BG spot and size (tag rollback/2026-12-11-39, L said go): each BG kind keeps its own position,
  castersPosition and frameScale in db.bgFrames[kind] (db.framesKind = whose values db holds; EnemyFrames.lua
  UseBGFrames, run from ns.UseBGScale). Replaces db.bgScales (migrated once). Scale is set before the spots are
  placed, so nothing is converted. A kind never set up starts where the last one was. World stays its own profile.
  Untested in game.
- Icon kinds + one-list split (tag rollback/2026-12-11-25, L said go; full color, no greying):
  Cooldowns.lua byName kind: CONSUME (potions, stones, runes), ENGI (explosives, Net-o-Matic), MAJOR (class
  spells, PvP trinkets). Edge colors via aura.edge in ShowIcon: consumable green, engineering orange, CC red,
  others black; active effect also glows in its edge color. One list (not mirrored, not rightList): CONSUME
  and ENGI go on the bar's other side on their own backing (Auras PlaceSideStrip, slot.sideStrip, max 4);
  MAJOR stays in the strip before the separator. Two lists (AV): all in the outer strip as before.
  CC icon (non-breakable CC) is now the first icon in the strip, red edge (parts.ccIcon removed).
  Cooldown icons are made lazily. ns.PlaceCooldowns = UpdateCooldowns (List.lua on side change).
- Config mode wheel: Test.lua "wheel" frame under the grid (320 px margins) catches the wheel in gaps and
  over strips; shown only in config mode.

## Active right / waiting left (2026-12-11, thread "Re-sort icons by active vs cooldown", L said go)
- One placer for every icon beside a bar: Auras.lua Layout (ns.LayoutIcons, also ns.PlaceAuras). One icon pool
  per slot (slot.auras.icons, made lazily), holder ignores the row's alpha. Auras Show stores slot.auraData
  (debuffs, buffs, ccIcon); Cooldowns Show stores slot.cdActive / slot.cdWait (sorted soonest) and calls Layout.
  Removed: ns.ShiftAuras, ns.CooldownRoom, ns.PlaceSideStrip, ns.STRIP_START, cooldown holder/Room/Anchor.
- One list (WSG/AB/world): bar's right (outer, strip) = active: non-breakable CC icon (red), running effects
  (consumable green, engineering orange, gear purple, class skill in the highlight color), dispellable buffs;
  ending soonest nearest the bar, max 4, size round(icon*1.18) capped at barHeight+spacing, soft glow in the
  edge color (a dispel type keeps its own glow). Left (sideStrip) = cooldowns (max 5, soonest nearest),
  separator, debuffs; max 8 total.
- Two lists (AV): one row on the outer side, max 4: active first, then only PvP trinket (TRINKETS) and
  CONSUME cooldowns. Cut in AV: debuffs, buffs, engineering/gear/class cooldowns.
- Cooldowns.lua: EFFECTS (class skill effect seconds, highest rank, 1.12.1 Spell.dbc), GEAR (on-use trinket /
  gear auras: { cooldown from jimsproxy ItemEffect CSV, effect from Spell.dbc, engineering }). Same-name checks
  are in the comment. A buff cast on another hostile player (BoP, Power Infusion, ...) puts the effect on that
  player's list ("effect <name>" entry) and the cooldown on the caster's.
- Tooltips: every icon is mouse-enabled (beside the bar, never over it): name, dispel type, kind label
  (Crowd control / Buff / Debuff / Consumable / Engineering / Gear / Skill), time left or "Ready in".
  Read once on enter. In config mode the icon forwards the wheel to ns.WheelScale.
- Config samples: Evasion, Ice Block, Divine Shield, Earthstrike, Kiss of the Spider show as active.
- Checked: luajit -bl on all 21 TOC files (cloud container LuaJIT 2.1); stubbed harness for one list, AV
  left/right, BoP on another player, Evasion effect then cooldown. Untested in game.

## Icon brightness (tag rollback/2026-12-11-27)
- L: icons "superbright". Cause found in code: the VIVID copy of the art in ADD blend at 35% on every icon
  (sum = 135%, colors clip to white/neon). Removed (VIVID, icon.vivid gone); art now drawn plain like Blizzard's.
  This supersedes the VIVID notes above. Active-icon edge glow softened 0.9 -> 0.6 alpha. Layout unchanged.
- Checked: luajit -bl Auras.lua. Untested in game.

## Icon shapes and colors (tag rollback/2026-12-11-28)
- L: a distinctive color and shape per kind. Auras.lua LOOKS (aura.look key): BUFF gold hexagon (buffs on them,
  class skill effects), CONSUME green circle, ENGI orange diamond, GEAR purple shield, SKILL steel square (class
  cooldowns), CC red triangle, DEBUFF teal octagon (dispel type stays as the soft inner glow). Replaces aura.edge,
  Cooldowns.lua EDGES/skillEdge and CC_EDGE.
- Per shape 3 files in media\ (64x64 TGA, white + alpha): icon_<shape> (edge, tinted), _mask (art mask, ring
  3.2/64 inside), _glow (soft inner glow, tinted; replaces the icon's NewGlow). Made by tools-free script kept in
  project files efk-shapes/gen.py (numpy, analytic SDF). Swipe uses _mask via SetSwipeTexture when present.
- Inferred, not seen in game: 1.14.2 has CreateMaskTexture/AddMaskTexture and Cooldown:SetSwipeTexture (guarded:
  without masks the art falls back to a square inset 1 px).
- Checked: luajit -bl Auras.lua, Cooldowns.lua; TGA md5 match on device. Untested in game.

## Shapes only + legend (tag rollback/2026-12-11-29)
- L: no color coding, just shapes. LOOKS now { shape, legend label }; every icon edge is black (thin dark
  border). Active effects: soft neutral inner glow (ACTIVE_GLOW); dispel-type glow kept (TYPE_COLORS).
- Shape legend: ns.NewShapeLegend(bar) in Auras.lua, built by Settings.lua BuildBar as bar.legend, a child of
  the config bar, so it shows only in config mode. Grey shape silhouettes + labels. Settings.lua frames it
  (Framed + shadow, like the queue strip) and places it under the queue strip when that shows, else under the
  bar (queue OnShow/OnHide hooks; was overlapping the queue strip, tag rollback/2026-12-11-30).
- Checked: luajit -bl Auras.lua, Settings.lua. Untested in game.
- Icon timer numbers: bottom middle of the icon (L changed bottom-left back), tag rollback/2026-12-11-33.
- Cast bar text (L, tag rollback/2026-12-11-32): Frames.lua PlaceTwoLines, tall bar: enemy name small top left (class color), spell name bottom right beside the timer (bottom right). Short bar: spell left, timer right. SeeThrough hides the bar's big name (textLayer) while a cast shows over or behind the bar. Also used by the CC bar (Auras.lua). Untested in game.
- Icon outline follows the shape (L, tag rollback/2026-12-11-34): the strips' square dark backing (edge, fill, shadow) is gone, the strip keeps only the separator. Each icon has its own soft shadow in its shape (media icon_<shape>_shadow.tga: shape in the middle 80%, made with SCALE=0.8 gen2.py in project files efk-shapes/), sized in StyleIcon. Untested in game.
- Red separator removed (L, tag rollback/2026-12-11-35): NewBacking/FitStrip and slot.strip/sideStrip are gone entirely; cooldowns and debuffs keep a SEPARATOR (5 px) gap. Untested in game.
- Cast bar two lines also on short bars (tag rollback/2026-12-11-36): PlaceTwoLines threshold 18 -> 14 px (Compact's 18 px bar gives a 16 px cast bar, which fell back to the old one-line layout); ApplyStyle caps cast text/who font at half the bar. Untested in game.
- Cast bar (L, tag rollback/2026-12-11-37): no small name (cast.who hidden in PlaceCastBar); the bar's big name stays visible during a cast (SeeThrough no longer touches textLayer). Spell name bottom right beside the timer. Note: textLayer:SetAlpha(0) did NOT hide the big name in game with Cast behind (cause not found).
- Config samples (L, tag rollback/2026-12-11-38): every third sample (index % 3 == 2) also has a Free Action Potion in its cooldown stage (POTION_WAIT, 75 s left of 120); index % 3 == 1 keeps the active one (POTION). Untested in game.

## Steady cast bar spell name + BG names (2026-12-12, thread "Fix jittery cast bar spell name", tags rollback/2026-12-12-1, -4)
- Jitter cause: the spell name was anchored to the timer, whose text width changes as it counts.
- -1 (rejected by L): fixed-width "88.8" right-aligned timer left a gap; the +4 -> +1 BG name change was not visible.
- -4 (L said go): the spell name is in its old place, but the timer's left edge and the name's right edge are fixed offsets from the bar's right end, measured once from "0.0" in the timer font (ApplyStyle sets timer.slot; PlaceTwoLines uses it). Casts of 10 s+ reach a little further right. The crowd-control bar (Auras.lua, no timer.slot) keeps the old anchoring.
- Cast behind (L, rollback/2026-12-12-5): names back at their old left spot (no icon offset). During a cast the icon (bar height, square) sits right in front of the spell name, one line centered on the bar: "[icon] Frostbolt 1.2". PlaceTwoLines has a timer.behind branch (set in PlaceCastBar); FitCastText (once per cast/interrupt) sizes cast.text to its words, capped to the bar; cast.bar starts at x 0 when behind. Over/under modes unchanged. Untested in game.
- Cast behind icon (L, rollback/2026-12-12-6): the spell icon is half the bar height (rounded) and cropped (SetTexCoord 0.08-0.92) so the icon file's dark rim no longer shows as a black square; over/under modes reset it to full texcoords. FitCastText reserves cast.icon:GetWidth(). Untested in game.
- BG frames: no name size boost; names use Text size. Health stays +4.
- Untested in game.

## Clock instead of timer numbers (2026-12-12, thread "Replace aura timer numbers with clock sweep", tag rollback/2026-12-12-7)
- L: no numbers on aura and cooldown icons. Auras.lua: the timer font string, ShowIconTime and TimeColor are gone;
  the old 15% dark swipe over the art is gone too (art fully clear).
- Clock: the icon's Cooldown frame draws media/icon_<shape>_ring (the shape's edge band, from the art's edge out to
  the texture border, warm light SWEEP_COLOR) only in the last 10 s (SWEEP), not reversed: the ring is the time left
  and runs out clockwise from the top. Set in SetShape via SetSwipeTexture.
- No ticker for icons: ArmSweep uses one C_Timer.After to start the ring at 10 s left, and one at the end for test
  loop samples; icon.sweep counts arms so stale timers do nothing. ShowIcon skips re-arming when nothing changed.
  Frozen samples (/efkc still) under 10 s show a paused ring. The shared OnUpdate ticker now only runs the crowd
  control bars.
- Settings: "Show timers" and "Timer size" removed (showTimer, timerSize defaults dropped from Core.lua);
  "Cooldown swipe" renamed "Clock" (same key showSwipe).
- Ring TGAs: project file efk-shapes/gen3.py (gen2 + _ring output; RINGONLY=1 writes rings only).
- Checked: luajit -bl on Auras, Settings, Core (cloud container); ArmSweep/StartSweep in a stubbed luajit harness
  (start at 10 s left, loop restart, frozen paused, stale timers ignored). Untested in game.

## Icon grid (2026-12-12, thread "Align aura and cooldown icons", tag rollback/2026-12-12-8)
- L ("alligning yes"): alignment only, L's sort logic untouched (short/long sides, short-to-long outward, AV one row + ROW_GAP).
- Auras.lua Layout: every icon takes one fixed grid step = big + 1 (big = the 130% offensive size, capped by the row);
  each icon sits centered in its cell on whole pixels (x + floor((big - iconSize) / 2)), so columns line up across rows
  and a big icon grows in place instead of pushing its neighbours. Normal icons now have big - size + 1 px between them.
- Checked: luajit -bl on all 21 TOC Lua files (LuaJIT 2.1, cloud container). Untested in game.

## Optional timer numbers (2026-12-12, thread "Add optional timer numbers to icons", tag rollback/2026-12-12-9)
- L: the clock ring stays the default; numbers are an option. Settings > Icons: "Timer numbers" dropdown
  (key timerText: OFF default / ON "On icon" / BESIDE "Beside icon") and "Timer size" back (key timerSize, default 1,
  shown when numbers are on). Defaults in Core.lua.
- Auras.lua: icon.timer font string (overlay, THICKOUTLINE). Old text format and colors back (white, yellow < 60 s,
  orange < 10 s, red < 5 s; "12", "2m", "1h"). No ticker: ShowNumbers (called from ArmSweep) sets the text and
  schedules one C_Timer.After to the next whole second/minute/hour; icon.sweep arm counter stops stale timers.
- On icon: bottom middle, font = icon size * 0.56 * Timer size (StyleIcon). Beside: one font size for all
  (BesideFontSize, from Icon size), on the icon's outer side; Layout widens the fixed grid step by one text column
  (2 px gap + 1.3 x font size), text anchored from the icon area's edge, so columns stay aligned (rollback/2026-12-12-8 grid).
- List.lua IconRoom was not changed (it does not count the beside column).
- Checked: luajit -b on Auras, Core, Settings (cloud container). Untested in game.

## Last 3 seconds number with the clock (2026-12-12, thread "Show numbers in last 3 seconds", tag rollback/2026-12-12-10)
- L: with Timer numbers = Off (clock ring default), the number shows in the last 3 seconds only, red, small.
- Auras.lua ArmSweep: Off mode calls ShowNumbers when <= LAST (3) s are left, else one C_Timer.After to that moment
  (arm counter guards it); ShowNumbers then ticks once a second (red, < 5 s color). Frozen test samples at <= 3 s show it.
- StyleIcon: Off font = icon size * 0.42 (like the stack count), OUTLINE, bottom middle inside the icon.
  On icon / Beside icon unchanged. Settings tooltip updated.
- Checked: luajit -bl on Auras.lua and Settings.lua (LuaJIT 2.1, cloud container). Untested in game.

## BG frames use the world's look (2026-12-12, thread "Make BG frames look as good as World", L said go to A-D)
- Cause found (L's SV): BG kinds WSG/AB/AV were all on Compact, bgClassColor BOTH (class name on class bar), stand-ins faded, WSG 10 preview had no casters. Texture/border were already the same.
- A: EnemyFrames.lua BGProfile, once (bg.worldLook): bgLayouts WSG and AB = the world's preset-key values (L's world is Classic); AV unchanged (Compact). Frames.lua PlaceCastBar: the cast bar's small name line (cast.who) shows again over/under the bar; only Cast behind hides it (Classic's cast bar covers the big name).
- B: bgClassColor BAR (new BG_START and the once-migration): class color on the bar, white names.
- C: Roster.lua StyleStandIn: stand-ins at full strength (bar alpha 1, cell/text alpha 1), class bar; out of sight = no glow, no health number. row.standColor / row.classColor; GroupTarget.lua Unlight/Light use them (no fades). Settings label "Out-of-sight players: Dim" not renamed (Settings.lua was being edited by another thread).
- D: Test.lua BGSamples: every in-sight player of a casting class casts (WSG 10: Druid + Priest; AB 15: + Mage).
- LuaJIT syntax check ok. Tag rollback/2026-12-12-11. Untested in game.

## Exact targeting through boss1 (2026-12-22, threads "Build exact targeting into Enemy Frames" and "Build reusable boss slot function", L said go)
- Step 2 of the plan in the thread "Plan exact targeting for Enemy Frames". Step 3 (clickable bars for mobs that join mid-fight) is not built.
- A click hits the exact mob among mobs with the same name: hovering a bar puts its mob (UnitGUID) in boss1 through the proxy, the click targets boss1. Supersedes "Same-name mobs: /targetexact always picks the closest one" above when the proxy supports it.
- libs\BossSlot.lua: one file any addon can include (no dependencies, shared global BossSlot, newest version wins). BossSlot.Set(slot, guid), BossSlot.Clear(slot), BossSlot.IsReady(); slots 1 to 5. The slots are shared: the last Set wins. Enemy Frames uses slot 1.
- Messages: C_ChatInfo.SendAddonMessage("JP", ..., "WHISPER", own name). "BOSS\tHELLO" (at a loading screen until the proxy answers with a hidden "JP" message "BOSS\tOK"; it changes no slot), "BOSS\tSET\t<slot>\t<guid>", "BOSS\tCLEAR\t<slot>". The proxy keeps them from the server.
- Targeting.lua: exact (the proxy answered; CheckProxy), EmptyBoss (clears slot 1 at every loading screen), SendHovered (OnEnter; also ns.SendHovered from the end of List.lua Layout, which only sends when the mob under the mouse changed), HideBossFrame (Boss1TargetFrame:UnregisterAllEvents: that frame updates all five). Players, roster stand-ins and empty spots: boss1 is emptied, the click goes by name.
- Macro with an answer: /target [@boss1,exists], /cleartarget [dead], /stopmacro [@boss1,exists], then the old by-name lines. Without an answer: the old macro, no SET or CLEAR, boss frames untouched.
- Test proxy: F:\VC\Projects\wowdev\jimsproxy-bosstest (RUN-TEST-PROXY.bat), jimsproxy v5.2.5-beta.1 plus _source\boss-slots-test-build.patch. BossSlots.cs, HandleBossSlotSideband in ChatHandler.cs. Log event boss_slot.set. L's normal proxy (F:\WOW1142-3\Hermes) does not have it. This addon version and this proxy version belong together (the messages now carry the slot number).
- Project files: efk-bossslots (boss-slots.patch = clean diff, test build patch, proxy files), efk-exact\ISSUE.md (issue text with all code). The one-slot proxy files are still in efk-exact.
- Works in game (L, 2026-12-22, one-slot version): targeting boss1 and boss2, swapping in combat, clicking the bars. Don't ask L to test that again.
- Not run in game: the version with the slot number, slots 3 to 5, and a slot filled while the lower ones are empty (boss2 was only seen filled after boss1; the packet carries a priority, and that it picks the slot number in that case is not shown).
- Checked: luajit -bl on all 22 TOC Lua files (LuaJIT 2.1, cloud container); BossSlot.lua and Targeting.lua in a stubbed luajit harness; proxy test suite 1654 passed, 0 failed.
- Rollback: rollback/2026-12-22-1 is the state before all this, -2 the one-slot version, -3 this version.
