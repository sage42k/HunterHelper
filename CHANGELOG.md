# Changelog

## 0.1.0

- First release. HunterHelper is a home for hunter features, built the way PortalHelper is for mages: a core file plus modules. Hunters only; every other class gets no chat, no commands and no saved data.
- First module, AutoTrack, moved in from the standalone AutoTrack 0.1.2 with its behaviour kept: automatic switching including in combat, the combat block queue, the keybind fallback, the on or off keybind, the secret value guards and the commands.
- Fix: switching targets quickly no longer drops the switch. Hunter Track spells start the global cooldown, and a switch made during it fails. AutoTrack now checks the global cooldown (C_Spell.GetSpellCooldown on spell 61304) before it switches. During the global cooldown it sends nothing and queues one switch, which runs when the cooldown ends (also on SPELL_UPDATE_COOLDOWN) and reads your current target again, so quick retargeting ends on the latest target with one switch.
- Fix: a switch lost to the global cooldown no longer counts toward the keybind fallback or the "blocked" detection. A switch replaced by a newer target inside the three second confirmation window counts as neither success nor failure.
- Saved variable `HunterHelperDB` with an `autotrack` section. Your `AutoTrackDB` settings (on or off, scope, default) are copied in when both addons are enabled together; the game only loads `AutoTrackDB` while the old addon is enabled. Nothing is recorded unless something was really copied, so a later login with both can still migrate. `AutoTrackDB` itself is left alone.
- `/hunterhelper` (alias `/hh`) with `/hh track on|off|status|scope|default|retry`. `/autotrack` keeps working.
- Key bindings under HunterHelper: "AutoTrack: track my target's type" and "AutoTrack: turn on or off". They are new names, so bind them again.
- If the standalone AutoTrack addon is still enabled, HunterHelper says so once and leaves tracking to it. This is checked at login with every addon loaded, and the toc lists AutoTrack as an optional dependency so it loads first. `/hh track` then prints one line instead of acting.
