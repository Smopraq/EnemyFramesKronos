# EnemyFramesKronos handoff (2026-11-22)

Port of Enemy Frames 1.4.0 (retail 12.x, "Midnight" secret-value API) to the
1.14.2 Classic Era client on a 1.12.1 server (Kronos, through HermesProxy).
Original, untouched: `..\EnemyFrames` (keep it disabled in game).
Plan doc: https://claude.ai/artifact/BXR5wRBPBdTBMrWSq3MNhi

## State (tag rollback/2026-11-22-15)
- Loads with no errors in game (L verified via BugSack). Bars per nameplate
  enemy in combat or targeted; health, elite icon, raid marker, enemy's
  target (crossed swords icon when it's you), soft glows: blue target, gold
  focus, white mouseover, red aggro (style SOFT).
- Casts: 1.14.2 gives cast info only for the player. Enemy casts come from
  embedded LibClassicCasterino (libs\, copied from Kui_Nameplates\lib; no
  license file there, unverified). Bar counts seconds from cast start (game
  ms overflowed single precision -> choppy). Countdown right, outlined text.
- Two-line bar: name/target on top; level (difficulty color, +elite),
  creature type, class (class color), health (MobHealth3's RealMobHealth
  bridge, else percent) below. Bar width must stay 150 (L's rule).
- `/efk test`: sample frames with looping casts (Test.lua, no auras yet).
- Not done: Phase 4 auras (debuff grid with durations, crowd control bars:
  plan = LibClassicDurations from Kui_Nameplates\lib), Phase 5 settings
  panel (smaller is fine), WhatsNew.

- Since -12: own shaded cast fill (media\cast_fill.tga), opaque cast backing,
  aggro and interrupt glows drawn inside the bar, outlined text, darker
  neutral yellow, idle enemies' text not faded, `/efk test still`.
- List.lua keeps no room for debuff/CC icons until `ns.aurasPorted` is true:
  Phase 4 must set it (Auras.lua), or icons won't get their space.

## Key facts
- Probe results: WTF\Account\JOOPSTRA\SavedVariables\EFProbe.lua. Only 3 of
  the original's 26 atlases exist in 1.14.2; the original has NO media folder,
  its look is retail atlases -> parity means recreating textures as our own
  TGAs (see media\glow_*.tga and the generator approach: 32-bit TGA, white +
  alpha, tinted with SetVertexColor).
- New texture files need a full client restart, not /reload.
- L wants "amazing, not good": premium visuals, no hard boxes. Reference:
  retail Enemy Frames screenshot (full-height textured cast fills with big
  icons, debuff grid with big yellow outlined durations).
- Verify: luajit syntax check + stubbed harnesses (scratchpad, not durable:
  rebuild if needed). Commit + tag rollback/<date>-<n> after each change.

## Phase 4 (auras), first build
- Auras.lua: own icons from UnitAura (no aura container in 1.14.2). Durations
  from embedded LibClassicDurations (libs\, copied unchanged from Kui_Nameplates\lib;
  no license file there, unverified) by spell ID or name. "Yours" = caster
  "player" or your SPELL_AURA_* in the combat log (the server may not say who cast).
- Crowd control by NAME (GetSpellInfo of ID lists in Auras.lua): breakable covers
  the bar (blue cast-bar look, spell + enemy name, seconds); stuns/silences = icon
  left of the bar. Dispellable buffs: Magic + Frenzy/Enrage by name, soft type glow.
- Cast bar (and CC bar) show the enemy name small under the spell (L agreed).
- /efk test(+still) show sample auras; /efk auras prints the target's raw aura data
  (use it to check what HermesProxy sends: spell IDs, durations, caster).
- Not verified in game yet. OTHER_CC_IDS were written from memory.

## Phase 4 verified (2026-11-23), tag rollback/2026-11-22-18
- L's screenshots of /efk test and /efk test still: OK. Polish after review:
  seconds round up (no "0"), softer dispel-type glow (3px, 0.7).
- /efk auras in a real fight: UnitAura gives real spell IDs, durations and
  caster="player" on enemy nameplates (Kronos + HermesProxy). The duration
  library is only a fallback.

## Next: Phase 5, settings panel (L said yes, 2026-11-23)
- Settings.lua (12.x Settings.* API) is not in the TOC; needs a rewrite for
  1.14.2 (InterfaceOptions_AddCategory + Blizzard templates, or own widgets).
  Kronos.lua stubs RegisterSettings/RetryDebuffLook; UpdateSize/OnAggroChanged
  are the hooks a setting change calls. Smaller panel than the original is fine.
- Settings that exist (Core.lua defaults): layout (scale, rows, spacing,
  growth, lock, title), bars (texture, colors, font, outline, info line),
  highlight (aggroStyle/aggroOn), casts (showCasts, castPosition TOP/BELOW,
  icon, text, flash, only interruptible, casters list), auras (showDebuffs,
  debuffsFrom, maxDebuffs, showDispellable, iconSize, showTimer, timerSize,
  showSwipe, showCC, ccBreakableOnly). A "cast bar under the bar" option was
  promised to L for Phase 5.
- Open choice for L: Blizzard-template panel (quick, consistent) vs own
  dark, soft-styled widgets (matches the addon's look, more work).

## Phase 5 built (2026-11-23): settings window, own dark style (L's pick)
- Settings.lua rewritten for 1.14.2 and added to the TOC (after Kronos.lua).
  /efk (alone, or config/options) toggles the window; Escape closes it;
  Interface > AddOns > "Enemy Frames (Kronos)" has an Open settings button.
- Own widgets, no Blizzard templates in the window: dark panel, 1-pixel dark
  edges, soft shadow (ns.NewGlow), amber accent. Checkbox, slider (wheel
  works), dropdown (shared menu, click outside closes), color swatch
  (Blizzard's ColorPickerFrame via OpenColorPicker; Cancel restores).
  Help line at the bottom explains the setting under the mouse.
- Tabs: General, Layout, Look, Cast bars (Position: over/under the bar =
  the promised option), Auras, Aggro & glows, Enemy info. Dependent rows dim
  while their parent is off; bar color swatches show only for the chosen mode.
- Every change runs ApplyAll (UpdateSize + StyleAggro + UpdateSlot for listed
  enemies + UpdateHover); colors run a lighter pass; scale runs UpdateScale.
  Test samples update live. Sidebar has Test and Defaults (page only, needs
  a second click within 3 s).
- Left out on purpose: bar width (stays 150), Target of target style, Beta
  options (casters lists, hide minor, threat warning, quest colors), click to
  target. Their code is still in the port, untested on 1.14.2.
- New textures media\ui_check/ui_arrow/ui_knob/ui_close.tga (generator:
  tools\make_ui_tga.py). New files: full client restart, not /reload.
- Verified: luajit syntax, stubbed harness (every slider/button/dropdown
  option driven, swatch + cancel, Defaults, slash toggle; 0 errors). Not yet
  seen in game. Commit c1d5f2a, tag rollback/2026-11-23-2.
- L's first look: window OK; close X fixed (it sat under the title's drag
  area; tag -4).

## CURRENT click design (2026-11-23, tag rollback/2026-11-23-13), supersedes below
- In game: 1.14.2 refuses targeting via nameplate units (/target nameplate1
  does nothing; [@nameplateN] conditions say "no"); nameplates can't be
  measured (GetCenter -> "Can't measure restricted regions").
- Targeting.lua: 40 SecureActionButtons = list SPOTS (header over the
  holder), macro "/targetexact <name>" set out of combat. In combat bars move
  to the spot whose button holds their name; leftovers go after, dimmed.
  Spot() in List.lua = shared count-independent corner math.
- Out of combat: closest first via embedded LibRangeCheck-2.0 (copied from
  RangeDisplay, public domain), 1 s, not while the mouse is over the list.
- Right-click: marker menu (SetRaidTarget). L confirmed clicks out of combat;
  in-combat spot version and distance sort not yet confirmed in game.
- L's rules: one step at a time in tests; no unrequested switches/fluff; no
  dependencies on other addons (embed instead).

## Click to target in combat (2026-11-23, L: core feature; OUTDATED design)
- Targeting.lua: header EnemyFramesKronosClicks (SecureHandlerAttributeTemplate)
  + 40 SecureUnitButtonTemplate buttons (unit nameplateN, type1 target).
  Attribute drivers p1..p40 = "[@nameplateN,harm,nodead] 1; 0" (game checks
  every 0.2 s, also in combat); the _onattributechanged snippet places shown
  buttons in rank order. Each bar (slot.cell) is reparented into its button
  once at PLAYER_LOGIN (cell.pinned, mouse off), so bars follow the buttons.
- Order: out of combat RankByScreen sets rank attributes by nameplate screen
  place (Z-order: TL, TR, BL, BR, 4 levels); in combat a new token gets the
  next rank (end of list); a gone token loses its rank, the rest close up.
- Listing in click mode = every attackable, living enemy nameplate (secure
  code can't see "in combat"); idle ones faded. Show-idle row removed.
  Layout/position/visibility changes only out of combat (PlaceButtons);
  title drag blocked in combat; groupCombatOnly = "[combat] show; hide".
- Right-click a bar: own dark marker menu -> SetRaidTarget (assumed not
  protected in 1.14.2; unverified).
- Unverified in game: secure targeting of nameplateN on Kronos, @nameplateN
  macro conditions (L asked to test /target [@nameplate1,harm,nodead]
  nameplate1), frame levels after reparenting.
