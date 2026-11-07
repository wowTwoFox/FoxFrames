# FoxFrames

FoxFrames customizes Blizzard's party and raid frames in World of Warcraft Retail.

## Features

- Always show the party frames, even when solo.
- Re-center the party frames and choose their anchor point.
- Custom health bar texture, role icons, player name and status text.
- Separate Party and Raid settings pages. Player Name and Player Status each have
  collapsible Text Style, Color and Placement sections.
- Settings profiles that switch automatically with your Edit Mode layout.

FoxFrames follows your Edit Mode settings for icon sizes and aura layout.
Blizzard's built-in party and raid aura countdown text remains hidden; the optional
dot countdown below uses a separate aura container.

## Settings

Open the settings with `/ff`. The Party and Raid pages each have Player Name and
Player Status groups with three sections:

- **Text Style**: Custom or Blizzard Default. Custom unlocks Size and Opacity.
- **Color**: Blizzard Default, Class Color or Custom. Custom unlocks the color picker.
- **Placement**: Custom or Blizzard Default. Custom unlocks Anchor To (unit frame or
  health bar), Position (inside or outside the frame), Position Offset, Align and
  Alignment Offset.

Raid adds "Same as Party" to each dropdown, which is the default.

## Toolbar

Open the Toolbar Organizer from FoxFrames settings to drag actions between **Toolbar**
and **Available**, or reorder toolbar actions. The Toolbar Organizer action can also
be added to the toolbar for quick access. Reset restores the default actions. The
arrangement is shared across characters and Edit Mode layouts; toolbar position remains
layout-specific. Debug actions are shown only when debug logging is enabled, without
losing their saved placement when it is disabled.

## Dots

Dots show markers on party or raid frames while a player has selected helpful buffs.
Use `/ff dots` (or the button in the settings) to open the buff organizer, which matches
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

Available buffs are discovered as you play, and only buffs that Blizzard's raid frames
show can be tracked. Use `/ff spells clear` to reset the discovered list.

## Commands

| Command | Description |
|---|---|
| `/ff` | Open the settings |
| `/ff status` | Print client version, compatibility, group and frame diagnostics |
| `/ff debug [on\|off]` | Toggle debug logging in chat (saved across reloads) |
| `/ff debug dots pulse on\|off` | Test the experimental expiry pulse (debug logging must also be on) |
| `/ff list [setting]` | List settings and their values; changed ones are marked. Example: `/ff list raidFrame.playerName` |
| `/ff get <setting>` | Show one setting |
| `/ff set <setting> <value>` | Change a setting. Example: `/ff set raidFrame.playerName.placementScale 70` |
| `/ff reset <setting>` | Restore a setting to its default |
| `/ff spells [filter]` | List built-in spell names and IDs, optionally filtered by name or class |
| `/ff spells clear` | Clear this character's discovered spell list; discovery saves spells again as they are seen |
| `/ff dots [show]` | Open the buff organizer |
| `/ff dots list` | Print the configured dots |
| `/ff export` | Show all settings in a copyable window |
| `/ff export diff` | Show only the settings that differ from their defaults |

Setting paths are the ones shown by `/ff list` (without the leading `profile.`).
Booleans take `on` or `off`. Colors are set one channel at a time, for example
`/ff set partyFrame.playerName.text.color.r 0.5`.
Discovered available spells are saved per character and specialization, independently of shared profile settings.

The debug expiry pulse uses the earlier white circular overlay on colored dots and a red
overlay on icons. It replaces the countdown while enabled because each aura button has
one duration-text binding. It is session-only and turns off when debug logging is disabled.

### Buffs

The experimental buffs feature is normally configured on the Buffs settings page.
Without an argument, `/ff buffs` prints the current status.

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

Run `python3 scripts/check_release.py` before releasing. It checks that every file in
`FoxFrames.toc` exists, that no source file is missing from the TOC, and that
`CHANGELOG.md` has an entry for the TOC version.

Install `lua` and `luacheck` (`brew install lua luacheck`) to lint before reloading:

```
luacheck .
```

The `.luacheckrc` lists the WoW globals the addon uses and skips `Libs/`.

Run `lua tests/dot_secret_diagnostics.lua` to test dot animations, countdowns and debug pulse
configuration with mocked APIs. Run `lua tests/dot_client_settings.lua` to check client-specific
organizer visibility and `lua tests/dot_organizer_layout.lua` to check multi-row spacing and
drag positioning. Run `lua tests/toolbar_organizer.lua` for toolbar ordering and organizer drag
behavior. In-game testing is still needed for Blizzard's actual APIs.

Shared UI pieces live in `Components/` and are registered on the addon table, so any window can
reuse them: `FormRows` (headers, label/control rows, sliders, dropdowns, color swatch, checkbox),
`Panel` (Cooldown Manager style window), `CollapsibleSection`, `BuffTile`, `DotIndicator`,
`DotPreview` (a mock frame showing the dots, drawn through `FF:UpdateDots` with a stand-in container) and
`WindowPosition` (draggable window that remembers where it was left). Each is loaded from
`FoxFrames.toc` before the file that uses it.

To test a dev build alongside a release, link the repository into the AddOns folder as
`FoxFramesDev`; the game loads `FoxFramesDev.toc` (gitignored) for it. Enable only one
copy at a time, since both use the same saved variables.
