# Changelog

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
