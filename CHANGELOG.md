# Changelog

## 1.5.2

- Reduce repeated work when refreshing unit-frame text and role icons.
- Refresh editor and settings artwork.

## 1.5.1

- Fix class textures on reused group frames and when class information arrives late.
- Use a sample character name and improve text and bar rendering in editor previews.
- Keep FoxBar action indicators synchronized with position editor visibility,
  and refresh addon artwork.

## 1.5.0

- Add bundled health-bar texture collections with class-based texture choices.
- Add resource-bar settings to the editor and move raid settings into it.
- Refine the position editor, preview controls, and preview bar backgrounds.

## 1.4.2

- Stable release.
- Support local development installations and FoxBarDev integration.
- Remove LibSharedMedia integration; the health-bar texture selector offers Raid and Flat.

## 1.4.1

- Remove legacy settings components and the LibEQOL dependency.
- Simplify position text placement and settings previews.
- Update licensing documentation and improve lint coverage.

## 1.4.0

- Compact editor sidebars and align settings content padding.
- Unify Settings and the position editor.
- Add standalone minimap access to position editing and Settings.
- Add position controls for player name and status text, including role-icon placement controls.
- Update FoxFrames artwork and icons to blue and gold fox designs.

## 1.3.0

- Remove the FoxBar Settings shortcut; keep the Edit Positions shortcut.
- Add a draggable Edit Positions minimap button and visibility setting when FoxBar is unavailable.
- Use the health and mana bars artwork for the FoxBar Edit Positions shortcut and the minimap button.
- Use a separate minimap variation with fewer, smaller aura wisps for readability.
- Update the addon and editor icons with a blue and gold fox.
- Restore Follow Edit Mode text placement without rerunning Blizzard's full unit-frame
  setup, avoiding a taint path into its deferred heal-prediction updates.
- Reset all FoxFrames saved addon data once on Retail before loading either database.
  Forever data, Blizzard settings, Edit Mode layouts, and other addons' data are untouched.
- Remove the obsolete profile migration framework and Outside-position conversion.
- Removed the automatic PartyFrame layout reapplication workaround for the anchoring issue.
- Update the party container layout after solo visibility changes so its size matches the displayed frame.
- Removed the built-in toolbar and its organizer. FoxBar can provide
  optional Settings and FoxAuras Organizer shortcuts; toolbar arrangements are not migrated.
- Moved buff markers, discovery, and their organizer into the independent FoxAuras addon.
- Moved aura organizer command handling to FoxAuras; `/foxauras` and `/foxaura` work independently of FoxFrames.
- Register FoxFrames Settings as a standalone Quickbar action without creating a group.
- Show the standard party-frame warning above the first Party settings section with a larger gold heading and wrapped text aligned with the section title.
- Removed the empty Main heading from the FoxFrames settings page.
- Grouped shared raid and raid-style party appearance settings under Raid Frames.
- Added a movable FoxAuras-style position editor for player name and status text; opening it closes Settings.
- Added a standalone FoxBar action for the position editor and selectable role-icon visibility controls; role-icon placement remains Blizzard-controlled.

## 1.2.0

- Support WoW 12.1.5 (Interface 120105).
- Removed the aura buff/debuff countdown timers. Blizzard now draws party and raid
  auras through private auras and hides their timers, so addons can't enable them.
- Removed unused SpellIcon, SpellBar and IncomingCasts code.
- Added `/ff status` to print client, compatibility and frame diagnostics.
- Added `/ff debug [on|off]` for persistent, readable debug logging in chat.
- Frame refreshes triggered by group and login events are now batched into one pass.
- Aura caching now ignores non-group units (nameplates, target, and so on).
- Blizzard hooks are installed through a guarded helper, and a warning is printed
  when a required Blizzard frame or API is missing.
- Simplified Player Name and Player Status options: separate Customize switches for
  Text and Placement, a Position dropdown (inside top/center/bottom, or outside
  left/right/above/below), an Align dropdown (which edge to line up with), a Position
  Offset slider (gap from the frame edge) and an Alignment Offset slider (slide along
  the aligned edge). "Anchor To" stays last. Raid keeps its "Use Party Settings /
  Enabled / Disabled" choice for each. Old placement settings are not migrated and
  reset to defaults.
- Player Name and Player Status color now has its own Color dropdown (Blizzard Default,
  Class Color or Custom; raid adds Same as Party). It replaces the Use
  Class Colors checkbox, and the color picker is enabled only for Custom.
- Player Name and Player Status settings are grouped into collapsible Text Style, Color
  and Placement sections (collapsed by default). Anchor To is the first Placement control.
- Color now defaults to Blizzard Default, so existing profiles stop recoloring text until
  Class Color or Custom is chosen again.
- Added a `.luacheckrc` for linting and removed unused locals found by it.
- Removed the aura cache. It only fed debug logging and caused a taint error when it read
  secret auras.
