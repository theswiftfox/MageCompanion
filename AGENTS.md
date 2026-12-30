# Mage Companion

Small World of Warcraft addon (Forever client, `## Interface: 16001`) with helpers
for mages. It loads only for mages and is configured through `/mc` (options
panel) or `/mc <food|scroll|bar|conjured|shield|stats|travel> <on|off|reset>`. Settings live in the
per-character `MageCompanionDB`.

- `MageCompanion.lua` — defaults, saved variables, slash commands, the
  "MC Food" macro that always uses the highest known Conjure Water/Food rank,
  and the "MC Scroll" macro that casts Comprehend Scroll on a scroll in the bags.
- `ComprehensionBar.lua` — bar for the Comprehension skill; also defines the
  shared style helpers `ns.AddGlow` and `ns.NewIconSlot`.
- `ConjuredTracker.lua` — two icon slots with counts of conjured water/food in
  the bags; clicking casts the conjure spell (out of combat).
- `ShieldBar.lua` — absorb bar for Ice Barrier / Frost Ward / Fire Ward and a
  timer strip for Mana Shield. With `shieldStyle = "effects"` a vertical
  `StatusBar` shaped by `media/crystal|flame|shield.tga` replaces the bar
  (same saved position), plus a full-screen `media/frost|arcane.tga` tint
  (toggled per tint by `screenFrost` / `screenArcane` / `screenIceBlock`,
  scaled by `shieldScreenStrength`). `crystal|flame|shield` are Gemini art cut out of their
  backdrop with PIL (256 px, square); `frost|arcane|iceblock` are generated with PIL
  (`iceblock` is a darker frozen-over screen shown for Ice Block's 10 s).
- `TravelWheel.lua` — round portal launcher that unfurls spiral arms, one per
  known destination (teleport halfway, portal at the tip); clicking casts the
  spell. Unlike the other frames it uses round masked icons and the textures
  in `media/` (`mask`, `ring`, `runes`, `wisp` — generated with PIL) instead
  of `ns.NewIconSlot` / `ns.AddGlow`.
- `SpellStats.lua` — adds damage per mana and damage per second of cast to
  damage spell tooltips, parsed from the spell description; skips secrets.
- `Options.lua` — the settings panel.

Modules share the private `ns` table from `local _, ns = ...` and are loaded in
`.toc` order, so helpers defined in `ComprehensionBar.lua` are available to the
files after it.

## Layouts

All on-screen frames follow the same scheme:

- Parent is `UIParent`; default anchor is `TOP` of `UIParent` with a negative
  y offset: comprehension bar `-120`, conjured tracker `-150`, shield bar `-160`, travel
  wheel `-200`.
- Bars are `StatusBar` frames with `BackdropTemplate`, `220 x 16`, texture
  `Interface\TargetingFrame\UI-StatusBar`, a dark colour-texture background and
  a `UI-Tooltip-Border` edge (`edgeSize = 10`, insets 2). The fill is a vertical
  gradient (bottom -> top colour) with a `UI-CastingBar-Spark` at its edge.
  The shield bar has a `6 px` Mana Shield strip anchored `3 px` under it.
- Icons use `ns.NewIconSlot(parent, size)`: a rimmed, dark-backed square with
  `.icon` inset by 3 px. Bars place one of `HEIGHT + 8` to their left
  (`RIGHT` -> bar `LEFT`, x `-3`); the tracker lays out `36 px` slots `10 px`
  apart from its `LEFT`.
- Every frame gets `ns.AddGlow(frame, size, alpha, color)` — four gradient
  strips plus `glow.tga` corners on the `BACKGROUND` layer at sub-level `-1`.
- Text is `GameFontHighlightSmall` with `SetShadowOffset(1, -1)`; counts on the
  tracker use `NumberFontNormal`.
- Frames are `SetClampedToScreen`, `SetMovable` and drag with `LeftButton`.
  Position is saved as `{ point, relPoint, x, y }` in `MageCompanionDB.<name>Pos`
  (`compBarPos`, `conjuredPos`, `shieldBarPos`, `travelPos`) and restored against `UIParent`
  on `PLAYER_LOGIN`; `nil` means the default anchor. Each frame has a
  `<name>Locked` flag, an `ns.Set<Name>Locked`, and an `ns.Reset<Name>` that
  clears the saved position.
- Frames holding secure buttons (conjured tracker) and the shield bar must not
  be moved, shown or hidden in combat; defer to `PLAYER_REGEN_ENABLED`.
- Colours: arcane violet for comprehension and the tracker
  (`FILL_TOP {0.62,0.36,1.0}`, `RIM {0.55,0.40,0.95}`), per-shield palettes
  (`top`/`bot`/`rim`) in `SHIELDS`, and `|cff69ccf0` for the addon name.

## Rules
- Check every change with both (from the repo root):
  - `forever-lint --fail-on note .`
    - Install once: `python3 -m venv .venv && .venv/bin/pip install forever-lint`, then run `.venv/bin/forever-lint`.
    - `forever-lint --explain <API>` tells whether a function exists in Forever.
  - `for f in *.lua; do luajit -bl "$f" >/dev/null || echo "FAIL $f"; done`
- Before using an atlas, template or event, check it exists in Ketho's Forever resources:
  `https://raw.githubusercontent.com/Ketho/BlizzardInterfaceResources/forever/Resources/{AtlasInfo,Templates,Events,FrameXML}.lua`
  (download to `.cache/`, which is ignored by git).
