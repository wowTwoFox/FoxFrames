# FoxFrames

FoxFrames customizes Blizzard's party and raid frames in World of Warcraft Retail.
In a party, FoxFrames customizes only Blizzard's raid-style party frames.
Enable **Use Raid-Style Party Frames** in Edit Mode for the active layout to
use those customizations. Party settings remain editable even when it is off.
The **Party Frames** section on the main settings page includes **Show In Solo**,
which displays the compact party frame regardless of that setting.
Blizzard controls the party-frame preview in Edit Mode; the solo preference
resumes when you exit.

FoxFrames shows a startup reminder when raid-style party frames are off. When
FoxAuras is also enabled, it shows one reminder for both addons instead.
**Don't Ask Again** dismisses the startup reminder for both when they are
enabled together; it does not hide the warning in the Party Frames settings section.

## Libraries

FoxFrames embeds the following libraries:

- **Ace3**: AceAddon-3.0, AceConsole-3.0, AceDB-3.0, and AceEvent-3.0 provide
  addon lifecycle, commands, saved variables, and events.
- **CallbackHandler-1.0** provides callback registration used by the embedded
  broker libraries.
- **LibStub** provides shared library registration.
- **LibDataBroker-1.1** supplies the minimap and DataBroker integration API.
- **LibDBIcon-1.0** renders and positions the minimap button.

FoxFrames is licensed under GPLv2 or later. See [LICENSE](LICENSE).
Bundled libraries retain their own licenses and attribution; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Features

- Always show the party frames, even when solo.
- Re-center the party frames and choose their anchor point.
- Custom health bar texture and role icons.
- Edit player name and status text placement, and toggle role icon visibility per role.
- Settings profiles that switch automatically with your Edit Mode layout.

The health-bar texture selector offers the built-in Raid and Flat textures and
translucent Fox gradient, astral, nature, and class-themed textures. Select the
health bar in the **Editor** and choose **Blizzard**, **Class Textures**, or
**Custom**. Class Textures matches each raid or raid-style party member to their
class pattern, using Fox Grain when their class cannot be resolved. Choose
Custom to browse the full texture picker. In Class Textures mode, the Editor
opens a separate **Class Textures** section with a picker for each class,
limited to that class's patterns. Its preview-class dropdown lets you check
the selected pattern for each class. Forever shows only its available classes
and class-texture options.
Bundled smooth gradients and glow textures use 256x128 RGBA images;
patterned textures use 256x64.
All textures use the native status-bar rendering, with no extra clipping frames,
replacement surfaces, or color/resize hooks. Astral, nature, and class patterns
use native-size cropping or repetition rather than stretching. Smooth gradients,
including Center Glow, and Astral Star Glow retain their stretched fitting.
Astral Star Glow combines subtle stars and the glow in one image, with no separate
star overlay. Centered left/right cropping is not applied.
Nature textures include Canopy, Water, Moss, Wood Grain, Vines, and Fern.
Each of the 13 classes has a selectable themed pattern. The nine Forever classes
also have two additional patterns inspired by class motifs such as Shaman totems
and Warrior swords. These tint with the health-bar color. Both clients default
to each class's base pattern; the icon-inspired Shaman and Warrior textures
remain optional variants.
Previously saved texture paths are preserved, but textures supplied by another
addon remain available only while that addon provides their files.

FoxFrames follows your Edit Mode settings for icon sizes and aura layout.
Blizzard's built-in party and raid aura countdown text remains hidden.

## Settings

On the first Retail startup with this update, all FoxFrames saved addon data
(`FoxFramesDB` and `FoxFramesGlobalsDB`) is reset to defaults, including every
profile and global preference. A saved marker prevents this reset on later
logins, reloads, or profile changes. Forever data, Blizzard settings, Edit Mode
layouts, and other addons' data are not changed. Old settings are no longer migrated.

Open the **Fox Frames** window with `/ff`. Use its right-hand tabs to switch
between **Settings** and **Editor**. Left-click the draggable minimap button to toggle
the Editor; **Show Minimap Button** controls its visibility.
The setting is always available. If no preference has been saved, the button
defaults to shown without FoxBar and hidden when a compatible FoxBar is
available. Any saved preference is honored, so you can enable the minimap
button alongside FoxBar.
On the main page, **Player Frame** controls the
standalone player frame. **Party Frames** contains solo visibility, the party
title, and anchoring controls. In the **Editor**, select the health bar to edit
class colors and the custom health bar texture. Those settings apply to both
raid frames and raid-style party frames, not standard party frames. Class colors
change Blizzard's setting, rather than a FoxFrames profile setting.
Select the resource bar to change Blizzard's resource-bar visibility and
healer-only settings for those frames. These are Blizzard settings, not
FoxFrames profile settings; PvP frame settings remain separate. Resource-bar
settings are disabled during combat.

Player name and status text use **Follow Edit Mode** by default, leaving their
positioning to Blizzard, including its role-icon and aura-layout adjustments. Choose
**Custom** in the **Editor** to place the player name inside the unit frame
or health bar, or place status text at the top, middle, or bottom of either.
Select a text in the preview to edit its expandable
**Placement** and **Text** groups. Text settings apply independently of placement: font scale is
relative to Blizzard's current font size, and color can follow Blizzard, use the
unit's class color, or use a custom color.
Returning to **Follow Edit Mode** restores only the text anchors, without rerunning
Blizzard's unit-frame setup or changing its health and heal-prediction update state.
Padding can be set from
-10 to 40 pixels; negative padding moves text past the selected edge. Status-text
vertical padding applies to the top and bottom positions.
Use **Editor** to select either text in the preview and drag it to a snapped
position. Both texts can use the unit frame or health bar as their drag frame;
status text snaps vertically within the chosen frame. The selected element's settings open in a side
window; close it to clear the selection. Text following Edit Mode cannot be dragged;
choose Custom in the editor first. The editor also exposes the existing text settings.
Enable **Show preview role icon** to select the role icon and toggle
Tank, Healer, and DPS visibility. The role icon itself remains positioned by Blizzard
and cannot be dragged. This preview toggle does not change role-icon visibility.
Use **Selected item** to select the health bar or other items when they overlap.
Changes apply immediately to frames and the preview. The preview's resource bar
uses a flat color; health-bar texture choices do not affect it. **Show preview
resource bar** controls only the preview and can show a sample even when the live
frame has no resource bar. The resource bar remains selectable from **Selected
item** even when its preview is hidden.
Opening the window closes Blizzard Settings; drag its title bar to move the window.
In Follow Edit Mode, the preview uses Blizzard's full-width status-text anchors.
Status text font scale changes only the text, not its container or selection bounds.
The preview matches readable live text metrics and shows sample status text in grey
when its color is set to Default. Each layout
profile remembers the last readable unscaled status font size for use when the live font
is unavailable; other unavailable metrics use preview defaults.

## Quickbar

The built-in FoxFrames toolbar has been removed. Install FoxBar for a
separate customizable toolbar; its arrangement is not migrated from FoxFrames.

If the optional FoxBar addon is enabled, FoxFrames contributes a
standalone Editor action, and FoxAuras contributes a
standalone Buff Organizer action. Add actions to the toolbar using the Quickbar organizer
(`/foxbar`); actions are not added automatically. The Editor
shortcut is unavailable during combat.
Quickbar marks Editor active while that tab is visible.

## Auras (FoxAuras addon)

Auras show markers on party or raid frames while a player has selected helpful buffs.
Use `/foxauras` to open the buff organizer, which matches
the Cooldown Manager's settings window, and drag buffs into the Primary, Secondary, and
Tertiary groups. Drop a buff on a group's header to add it to the end, or between icons
to place it exactly. Select a buff in a colored-dot group to edit its dot color, or use
a group's cog to configure style, placement, direction, spacing, size and, on Retail,
**Appearance > Flash when expiring** for all buffs in that group. Buff lists and
per-buff settings are saved per specialization, and the window remembers where you move it.
Buffs default to colored dots; previous group-wide style settings are no longer used.
On Retail, group flashing uses Blizzard's pandemic refresh window where the aura supports it;
it does not use a separately configured time or percentage. It defaults to off for
buff groups and works for both dots and spell icons. Flashing is hidden and disabled
on Forever; old per-buff overrides are ignored.
Select a buff in the organizer and set **Countdown threshold** to 1–60 seconds to display a
colored countdown below that remaining time; 0 means never (the default). It rounds down to 0
during the final second. Thresholds are saved per buff and specialization.
The former global countdown setting no longer controls them.
It uses Blizzard's duration binding, not the pandemic window; the organizer preview shows
a sample. The Retail group pandemic flash remains separate.

Available buffs include a curated set of familiar buffs whose names match non-passive
spells in your current spellbook, plus eligible auras observed on you or your group.
Seed IDs are provisional: spellbook spells may apply a different aura ID. Different
IDs with the same name share one entry, and an observed name change for an existing ID
updates its entry and dot settings. Passive abilities are not seeded, but their
eligible auras can still be discovered. Aura data can be restricted, so new buffs and
ranks must first be seen when their names and IDs are readable. Use `/foxauras spells clear`
to reset discovered entries for the current character and specialization; seeds remain
and current auras are scanned again. Unavailable assigned auras are hidden until they
are seeded or rediscovered. Clearing discoveries and the organizer's Reset button
both preserve saved per-buff colors and category layout settings. Reset clears
assignments and other per-buff settings. Each category has its own settings reset.
Some familiar buff names have fixed default colors; other names receive a stable
default color. These color hints do not add buffs or spell IDs to discovery, and
your chosen colors take precedence.

## Commands

| Command | Description |
|---|---|
| `/ff` | Open Fox Frames on the Settings tab |
| `/ff status` | Print client version, compatibility, group and frame diagnostics |
| `/ff debug [on\|off]` | Toggle debug logging in chat (saved across reloads) |
| `/ff list [setting]` | List settings and their values; changed ones are marked. Example: `/ff list partyFrame` |
| `/ff get <setting>` | Show one setting |
| `/ff set <setting> <value>` | Change a setting. Example: `/ff set partyFrame.showTitle on` |
| `/ff reset <setting>` | Restore a setting to its default |
| `/ff export` | Show all settings in a copyable window |
| `/ff export diff` | Show only the settings that differ from their defaults |

Setting paths are the ones shown by `/ff list` (without the leading `profile.`).
Booleans take `on` or `off`.
FoxFrames' experimental buffs have been removed. Use FoxAuras for buff
customization and its settings to control Blizzard buff visibility. Saved
experimental settings are no longer used, and existing Blizzard buff visibility
preferences are not changed.

`/foxframes` works as an alias for `/ff`.
The Fox Frames window also has an **Editor** tab for positioning and styling
name and status text and configuring health bars and role icons. The minimap and
FoxBar Editor shortcuts open that tab.

## Supported clients

The TOC targets Retail 12.0.1, 12.0.5, 12.1.5, and 12.1.7 (Interface `120001`,
`120005`, `120105`, `120107`), and Forever (Interface `16001`). Blizzard UI
APIs may differ between clients.

## Development

From the FoxFrames repository, generate its Dev TOC and update its Retail and
Forever AddOns symlinks with:

```
python3 scripts/link_dev.py
```

The script generates a git-ignored Dev TOC from `FoxFrames.toc` and creates
`FoxFramesDev` links for both clients. It removes old production-named links
only when they point to the local project; installed addon folders are left
untouched. It checks for unexpected links before changing anything and can be
rerun safely. It expects WoW under `/Applications/World of Warcraft`; use
`--wow-dir` to override that location. FoxBar and FoxAuras each have their own
`scripts/link_dev.py`.

After changing the production TOC, rerun the script to refresh the Dev TOC.
Restart WoW if the new Dev addon is not yet listed; Lua changes only need a UI reload.
Dev TOCs are local development files and must not be included in release packages.

Run `python3 scripts/check_release.py` before releasing FoxFrames. It checks that every file in
`FoxFrames.toc` exists, that no source file is missing from the TOC, and that
`CHANGELOG.md` has an entry for the TOC version.

Install `lua` and `luacheck` (`brew install lua luacheck`) to lint before reloading:

```
luacheck .
```

The `.luacheckrc` lists the WoW globals the addon uses and skips `Libs/`.

Run `lua tests/quickbar_integration.lua` for optional FoxBar registration and shortcuts.
Run `lua tests/minimap_button.lua` for minimap visibility and interactions.
Run `lua tests/settings_main.lua` for the main settings controls. FoxAuras has its own
tests and release checks in `../FoxAuras`. In-game testing is still needed for Blizzard's
actual APIs.

Enable only one copy of each addon at a time; development and release copies
use the same global names and can conflict.
