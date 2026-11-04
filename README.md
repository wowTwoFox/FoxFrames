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
Buff and debuff timers are not supported on Retail: Blizzard draws party and raid
auras through private auras and always hides their countdown text.

## Settings

Open the settings with `/ff`. The Party and Raid pages each have Player Name and
Player Status groups with three sections:

- **Text Style**: Custom or Blizzard Default. Custom unlocks Size and Opacity.
- **Color**: Blizzard Default, Class Color or Custom. Custom unlocks the color picker.
- **Placement**: Custom or Blizzard Default. Custom unlocks Anchor To (unit frame or
  health bar), Position (inside or outside the frame), Position Offset, Align and
  Alignment Offset.

Raid adds "Same as Party" to each dropdown, which is the default.

## Dots

The Dots settings page shows a marker on a party or raid frame while that player has a
chosen helpful buff, such as Renew. Buffs are added to one of three groups (Primary,
Secondary, Tertiary). Each group has its own placement (inside or outside the frame,
following the Edit Mode layout; the health bar by default), direction, spacing, style, size and outline, and each
buff has its own color and flash setting. Buff lists, colors and flash settings are saved per specialization. The Add Buff menu offers the built-in buffs your current spec knows, plus any buffs you cast that were seen on you or your group (recorded per spec while out of combat). It works in combat. `/ff spells` lists every built-in buff.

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
| `/ff spells [filter]` | List the built-in spell names and IDs, optionally filtered by name or class |
| `/ff dots` | Print the configured dots (set them up on the Dots settings page) |
| `/ff export` | Show all settings in a copyable window |
| `/ff export diff` | Show only the settings that differ from their defaults |

Setting paths are the ones shown by `/ff list` (without the leading `profile.`).
Booleans take `on` or `off`. Colors are set one channel at a time, for example
`/ff set partyFrame.playerName.text.color.r 0.5`.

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

To test a dev build alongside a release, link the repository into the AddOns folder as
`FoxFramesDev`; the game loads `FoxFramesDev.toc` (gitignored) for it. Enable only one
copy at a time, since both use the same saved variables.
