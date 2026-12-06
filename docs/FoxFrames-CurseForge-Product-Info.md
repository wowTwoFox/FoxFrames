# FoxFrames

FoxFrames customizes Blizzard's party and raid frames while keeping their familiar layout and Edit Mode integration.

## Features

- Show the party frame while playing solo
- Re-center the party frame and choose its anchor point
- Customize health bar textures, including bundled and class-based textures, class colors, and role icons
- Configure resource bar visibility and raid settings in the editor
- Use settings profiles that switch with your Edit Mode layout
- Configure player, party, and raid frame settings

The health-bar texture selector includes the built-in Raid and Flat textures,
bundled gradient, astral, nature, and class-themed textures, and a class-based
texture mode. The editor also provides a scrollable custom texture picker.

## Getting Started

Open the settings with `/ff` or `/foxframes`.

For party-frame customization while grouped, open Blizzard's Edit Mode, select **Party Frames**, and enable **Use Raid-Style Party Frames** for your active layout. Raid appearance settings also apply to raid-style party frames.

## Important: 1.3.0 Settings Reset

On the first Retail startup with this update, FoxFrames resets its saved addon data to defaults, including all profiles and global preferences. This happens once. Forever data, Blizzard settings, Edit Mode layouts, and other addons' data are not changed.

## Commands

- `/ff` - Open settings
- `/ff status` - Show client and frame diagnostics
- `/ff debug [on|off]` - Control debug logging
- `/ff list [setting]` - List settings and their values
- `/ff get <setting>` - Show a setting
- `/ff set <setting> <value>` - Change a setting
- `/ff reset <setting>` - Restore a setting to its default
- `/ff export` - Show settings in a copyable window
- `/ff export diff` - Show settings that differ from their defaults
