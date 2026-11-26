# Changelog

## 0.3.0

- New add-on, written from scratch and much simpler than AutoTrack 0.1.2 and HunterHelper's AutoTrack module. It never switches tracking itself. It shows a reminder icon and gives you one button to press.
- Icon: shows the Track spell the target needs, while that track is not active. Pulses gently, and does not pulse if the game's reduced motion setting is on. Centred by default, locked. `/autotrack unlock` draws a border and a "drag me" label while it can be moved.
- Button: `HunterHelperAutoTrackButton` (secure, type spell). Use `/click HunterHelperAutoTrackButton` or the key binding "Track my target's type". Its spell is only changed out of combat; a change wanted in combat is applied when combat ends.
- Players are always Track Humanoids. Creatures use the creature type ID. Secret values mean "unknown" and show nothing.
- Every handler is wrapped so one error cannot stop the next event. The last 20 errors are kept in the saved variables, shown by `/autotrack report`, and never printed on their own.
- A light re-check every half second corrects the icon if an event was missed.
- Commands: `/autotrack`, `on`, `off`, `unlock`, `lock`, `scale`, `test`, `report`, `reset`.
- Hunters only. Saved variable `HunterHelper_AutoTrackDB`.
