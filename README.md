# HunterHelper

A set of small, separate add-ons for hunters on WoW Forever. Install only the ones you want.

## AutoTrack

**[Download AutoTrack 0.3.0](https://github.com/sage42k/HunterHelper/releases/latest/download/HunterHelper_AutoTrack-0.3.0.zip)**

For hunters on WoW Forever. An icon pops up on your screen when your target needs a different Track spell. Press your AutoTrack macro or key, the icon goes away. Nothing ever switches by itself.

Other classes see nothing: no chat, no commands, no icon.

### Install

Copy the `HunterHelper_AutoTrack` folder into `World of Warcraft\_forever_\Interface\AddOns\` and restart the game. A brand new add-on needs a full restart, not just `/reload`.

If the old AutoTrack add-on (or HunterHelper's AutoTrack module) is also enabled, you get one line at login. Remove the old `AutoTrack` and `HunterHelper` folders from your AddOns folder: they switch tracking by themselves and clash with this one.

### What you see

When you target something whose type has a Track spell you know (beast, humanoid, undead, demon, elemental, giant, dragonkin) and that track is not active, an icon of the Track spell pulses gently in the middle of your screen. Players always count as humanoid. Hover it to read: "Not tracking your target. Press your AutoTrack macro."

The icon hides the moment the right track is active, when you lose the target, when the target dies, or when you have not learned the track. If your game has a reduced motion setting on, it does not pulse.

### The macro

Make a macro and put it on your bar:

```
/click HunterHelperAutoTrackButton
```

Or bind a key: Options, Keybindings, AddOns, HunterHelper - AutoTrack, "Track my target's type". One press casts the track once.

### Moving the icon

It starts locked in the centre of the screen.

- `/autotrack unlock` shows the icon with a green border and "drag me", so you can drag it where you want it.
- `/autotrack lock` fixes it again.
- `/autotrack scale 1.5` sizes it, from 0.5 to 2.
- `/autotrack test` shows the icon for 5 seconds.

Position and size are saved.

### Commands

- `/autotrack` shows help
- `/autotrack on` and `/autotrack off` turn the reminder icon on or off. The macro keeps working.
- `/autotrack unlock`, `lock`, `scale 0.5-2`, `test`
- `/autotrack report` lists recent errors, if there were any
- `/autotrack reset` puts the icon back in the centre and clears the error list

### The in-combat limit

The game does not let add-ons change what a key casts during combat. So if you switch to a different creature type in the middle of a fight, the key keeps the previous track until combat ends. The icon still shows what is needed, and the key is brought up to date the moment combat ends.

### Saved data

`HunterHelper_AutoTrackDB`: on or off, locked, scale, position, and a small log of the last 20 errors.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/sage42k/HunterHelper/issues).

MIT licensed. By Sage42k.
