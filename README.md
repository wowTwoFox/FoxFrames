# FoxFrames

FoxFrames customizes Blizzard's party and raid frames in World of Warcraft Retail.
In a party, FoxFrames customizes only Blizzard's raid-style party frames.
Enable **Use Raid-Style Party Frames** in Edit Mode for the active layout to
use those customizations. Party settings remain editable even when it is off.
**Show In Solo** displays the compact party frame regardless of that setting.
Blizzard controls the party-frame preview in Edit Mode; the solo preference
resumes when you exit.

FoxFrames shows a startup reminder when raid-style party frames are off. When
FoxAuras is also enabled, it shows one reminder for both addons instead.
**Don't Ask Again** dismisses the startup reminder for both when they are
enabled together; it does not hide the warning at the top of the Party settings page.

## Features

- Always show the party frames, even when solo.
- Re-center the party frames and choose their anchor point.
- Custom health bar texture, role icons, player name and status text.
- Separate Party and Raid settings pages. Player Name and Player Status each have
  collapsible Text Style, Color and Placement sections.
- Settings profiles that switch automatically with your Edit Mode layout.

FoxFrames follows your Edit Mode settings for icon sizes and aura layout.
Blizzard's built-in party and raid aura countdown text remains hidden.

## Settings

Open the settings with `/ff`. On the main page, **Player Frame** controls the
standalone player frame. **Raid Frames** groups class colors, the custom health
bar texture, and role icons. Those settings apply to both raid frames and
raid-style party frames, not standard party frames.

The Party and Raid pages each have Player Name and Player Status groups with
three sections:

- **Text Style**: Custom or Blizzard Default. Custom unlocks Size and Opacity.
- **Color**: Blizzard Default, Class Color or Custom. Custom unlocks the color picker.
- **Placement**: Custom or Blizzard Default. Custom unlocks Anchor To (unit frame or
  health bar), Position (inside or outside the frame), Position Offset, Align and
  Alignment Offset.

Raid adds "Same as Party" to each dropdown, which is the default.

## Quickbar

The built-in FoxFrames toolbar has been removed. Install FoxBar for a
separate customizable toolbar; its arrangement is not migrated from FoxFrames.

If the optional FoxBar addon is enabled, FoxFrames contributes a
standalone Settings action and FoxAuras contributes a standalone Buff
Organizer action. Add either action to the toolbar using the Quickbar organizer
(`/foxbar`); neither is added automatically. The Settings shortcut is unavailable
during combat.
Quickbar marks each shortcut active while its window is visible. Settings uses
Blizzard's shared Settings window, so it is active whenever that window is open.

## Dots (FoxAuras addon)

Dots show markers on party or raid frames while a player has selected helpful buffs.
Use `/foxauras` to open the buff organizer, which matches
the Cooldown Manager's settings window, and drag buffs into the Primary, Secondary, and
Tertiary groups. Drop a buff on a group's header to add it to the end, or between icons
to place it exactly. Select a buff to edit its dot or spell icon style, dot color and, on Retail,
flash behavior, or use a group's cog to configure placement, direction, spacing and size. Buff lists and
per-buff settings are saved per specialization, and the window remembers where you move it.
Buffs default to colored dots; previous group-wide style settings are no longer used.
On Retail, flashing uses Blizzard's pandemic refresh window where the aura supports it;
it does not use a separately configured time or percentage. The per-buff pandemic flash
is hidden and disabled on Forever. Saved flash preferences are preserved.
Select a buff in the organizer and set **Countdown threshold** to 1–60 seconds to display a
colored countdown below that remaining time; 0 means never (the default). It rounds down to 0
during the final second. Thresholds are saved per buff and specialization.
The former global countdown setting no longer controls them.
It uses Blizzard's duration binding, not the pandemic window; the organizer preview shows
a sample. The Retail per-buff pandemic flash remains separate.

Available buffs include a curated set of familiar buffs whose names match non-passive
spells in your current spellbook, plus eligible auras observed on you or your group.
Seed IDs are provisional: spellbook spells may apply a different aura ID. Different
IDs with the same name share one entry, and an observed name change for an existing ID
updates its entry and dot settings. Passive abilities are not seeded, but their
eligible auras can still be discovered. Aura data can be restricted, so new buffs and
ranks must first be seen when their names and IDs are readable. Use `/foxauras spells clear`
to reset discovered entries for the current character and specialization; seeds remain
and current auras are scanned again. Unavailable assigned dots are hidden until they
are seeded or rediscovered. Clearing discoveries and the organizer's Reset button
both preserve saved per-buff colors and category layout settings. Reset clears
assignments and other per-buff settings. Each category has its own settings reset.
Some familiar buff names have fixed default colors; other names receive a stable
default color. These color hints do not add buffs or spell IDs to discovery, and
your chosen colors take precedence.

## Commands

| Command | Description |
|---|---|
| `/ff` | Open the settings |
| `/ff status` | Print client version, compatibility, group and frame diagnostics |
| `/ff debug [on\|off]` | Toggle debug logging in chat (saved across reloads) |
| `/ff list [setting]` | List settings and their values; changed ones are marked. Example: `/ff list raidFrame.playerName` |
| `/ff get <setting>` | Show one setting |
| `/ff set <setting> <value>` | Change a setting. Example: `/ff set raidFrame.playerName.placementScale 70` |
| `/ff reset <setting>` | Restore a setting to its default |
| `/ff export` | Show all settings in a copyable window |
| `/ff export diff` | Show only the settings that differ from their defaults |

Setting paths are the ones shown by `/ff list` (without the leading `profile.`).
Booleans take `on` or `off`. Colors are set one channel at a time, for example
`/ff set partyFrame.playerName.text.color.r 0.5`.
### Buffs

Experimental buffs and their settings are hidden by default.
Use `/ff buffs settings show` followed by `/reload` to reveal them.
Use `/ff buffs settings hide` to disable the experimental renderer without
clearing its configuration, then `/reload` to hide its settings.
While hidden, `/ff buffs on` cannot activate the renderer.
This does not affect Dots or Blizzard's native buff visibility.
When shown, the experimental buffs feature has its own **Buffs (Experimental)**
settings category alongside Party and Raid, rather than appearing inside Party.
Without an argument, `/ff buffs` prints the current status.
Enable **Hide Blizzard Buffs** to hide built-in party and raid buffs independently
of the experimental buff display. The setting persists across reloads and does
not hide debuffs. Changes made in combat apply after combat. You can also use
`/ff buffs blizzard hide` or `/ff buffs blizzard show`. When FoxAuras is
installed, its organizer controls the same native `raidFramesDisplayBuffs` CVar.
This is Blizzard's global preference, not an addon-profile setting. Old saved
hide settings are ignored; the addon no longer modifies Blizzard frame buff counts.
In custom Enabled mode, the default filter is `HELPFUL|RAID` on Forever and
`HELPFUL|RAID_IN_COMBAT` on Retail. Forever's `RAID_IN_COMBAT` filter can exclude
buffs such as Rejuvenation even when Blizzard displays them. FoxAuras
uses its own discovery filters, unaffected by these settings.
An explicitly configured filter still takes
precedence in custom Enabled mode.
On Forever, Cover Blizzard Buffs uses `HELPFUL|RAID` both in and out of combat,
matching the default filter in custom Enabled mode. The filter approximates
Blizzard's buff selection and may not cover every icon.
Cover Blizzard Buffs mode uses Blizzard's default aura ordering rather than the
custom-mode sort setting to help align covered icons with their underlying tooltips.
It matches the frame's buff size, position, and grid arrangement. Blizzard can
also display private buffs or shift its icons for a dispel overlay; the experimental
container cannot always reproduce those private changes, so some icons may still
remain visible or differ from the underlying tooltip.

| Command | Description |
|---|---|
| `/ff buffs on\|off` | Enable or disable the buffs |
| `/ff buffs reset` | Reset all buff settings |
| `/ff buffs max <n>` | Maximum number of buffs |
| `/ff buffs filter <filter>` | Aura filter string |
| `/ff buffs iconsize <px>` | Base icon size |
| `/ff buffs scale <50-200>` | Icon scale in percent |
| `/ff buffs spacing <px>` | Spacing between icons |
| `/ff buffs match on\|off` | Cover Blizzard's buffs |
| `/ff buffs timer on\|off` | Show or hide the cooldown timer text |
| `/ff buffs swipe on\|off` | Show or hide the cooldown swipe |
| `/ff buffs swipe edge on\|off` | Swipe edge line |
| `/ff buffs swipe reverse on\|off` | Reverse the swipe direction |
| `/ff buffs swipe alpha <0-1>` | Swipe opacity |
| `/ff buffs swipe color <RRGGBB>` | Swipe color |
| `/ff buffs swipe reset` | Reset the swipe look |
| `/ff buffs glow style ring\|proc\|alert\|border\|tint\|none` | Expiring glow style |
| `/ff buffs glow color <RRGGBB>` | Glow color (or `r g b` from 0 to 1) |
| `/ff buffs glow alpha <0-1>` | Glow opacity |
| `/ff buffs glow pulse <seconds>` | Pulse length (0 is steady) |
| `/ff buffs glow min <0-1>` | Lowest opacity of the pulse |
| `/ff buffs glow fadein <0-2>` | Fade-in seconds (0 is off) |
| `/ff buffs glow size <n>` | Glow scale, or border pixels for the border style |
| `/ff buffs glow reset` | Reset the glow look |
| `/ff buffs sizes` | Print the icon sizes in use (debugging) |
| `/ff buffs enums` | Dump Blizzard's aura related enums (debugging) |

`/foxframes` works as an alias for `/ff`.

## Supported clients

Retail 12.0.1, 12.0.5 and 12.1.5 (Interface `120001`, `120005`, `120105`).

## Development

After moving the local FoxFrames, FoxBar, and FoxAuras projects into
`~/Developer/wow_addons`, update their Retail and Forever AddOns symlinks with:

```
python3 ~/Developer/wow_addons/scripts/link_addons.py
```

The script does not move projects. It checks for missing projects and unexpected
links before changing anything and can be rerun safely. It expects WoW under
`/Applications/World of Warcraft`; use `--developer-dir` or `--wow-dir` to override
those locations. Reload the game UI after updating the links.

Run `python3 scripts/check_release.py` before releasing FoxFrames. It checks that every file in
`FoxFrames.toc` exists, that no source file is missing from the TOC, and that
`CHANGELOG.md` has an entry for the TOC version.

Install `lua` and `luacheck` (`brew install lua luacheck`) to lint before reloading:

```
luacheck .
```

The `.luacheckrc` lists the WoW globals the addon uses and skips `Libs/`.

Run `lua tests/quickbar_integration.lua` for optional FoxBar registration and shortcuts.
Run `lua tests/settings_main.lua` for the main settings controls. FoxAuras has its own
tests and release checks in `../FoxAuras`. In-game testing is still needed for Blizzard's
actual APIs.

The source folder is named `FoxFrames`. The linker uses `FoxFramesDev` as the Retail
AddOns symlink name to distinguish it from an installed release; Forever uses
`FoxFrames`. The Retail alias loads `FoxFramesDev.toc` (gitignored).
Enable only one copy at a time, since both use the same saved variables.
