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

## Commands

| Command | Description |
|---|---|
| `/ff` | Open the settings |
| `/ff status` | Print client version, compatibility, group and frame diagnostics |
| `/ff debug [on\|off]` | Toggle debug logging in chat (saved across reloads) |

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
