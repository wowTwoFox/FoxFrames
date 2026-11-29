# FoxFrames CurseForge Metadata

## Project Name

FoxFrames

## Summary

Customize Blizzard's party and raid frames with configurable appearance, positioning, and Edit Mode profiles.

## Category

Unit Frames

## Suggested Tags

- Unit Frames
- Party Frames
- Raid Frames
- UI
- Edit Mode

## Supported Game Versions

The addon manifest declares these interface values:

- 120001
- 120005
- 120105
- 16001

Select the corresponding game versions available on CurseForge.

## Release Type

Beta

## License and Distribution

FoxFrames does not have an established project license. Its bundled LibEQOL
license restricts redistribution without the author's express written
permission. Confirm distribution rights before uploading or enabling
third-party distribution; an addon license choice does not override library terms.

## Dependencies

None required separately; the addon embeds its libraries.

## Release

- Version: 1.3.0
- Release type: Beta

## 1.3.0 Changelog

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
