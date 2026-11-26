# HunterHelper

**[Download HunterHelper 0.1.0](https://github.com/sage42k/HunterHelper/releases/latest/download/HunterHelper-0.1.0.zip)**

Made for **WoW Forever** (game version 1.60.1).

A home for hunter helpers on WoW Forever (Interface 16001). Today it has one module,
AutoTrack. More hunter features will land here as modules.

If you are not a hunter, HunterHelper does nothing: no chat, no commands, no saved data.

## AutoTrack

Stop opening the tracking menu. Target a creature and your minimap tracking switches to
match it: Track Beasts for a wolf, Track Undead for a ghoul, and so on.

| Target type | Tracking |
|-------------|----------|
| Beast | Track Beasts |
| Humanoid | Track Humanoids |
| Undead | Track Undead |
| Demon | Track Demons |
| Elemental | Track Elementals |
| Giant | Track Giants |
| Dragonkin | Track Dragonkin |

It only uses tracks you have learned, leaves tracking alone when the right one is already on,
and switches in combat too. If your client turns out to block that, it waits until the fight
ends instead and tells you once.

### Quick switching

Track spells start the global cooldown, and the game refuses a switch while it runs. So when
you change targets quickly, HunterHelper waits for the global cooldown to end, then looks at
your current target and switches once. Click through five mobs in a second and you end on the
track for the last one, with one switch. A switch lost to the global cooldown never counts as
"the game blocks addons", so it never pushes you into keybind mode by mistake.

## Install

1. Close the game.
2. Unzip the download. You get a folder called `HunterHelper`.
3. Move it into `World of Warcraft\_forever_\Interface\AddOns\`.
4. Start the game and make sure HunterHelper is ticked on the AddOns screen.

Already using AutoTrack? HunterHelper replaces it. Leave AutoTrack enabled for your first login so your settings come across, then remove the AutoTrack folder.

The Enable it on the character select AddOns
screen, or `/reload` in game.

Coming from the separate AutoTrack addon: `/autotrack` keeps working. Your old settings (on or off,
scope, default track) are copied over only if both addons are installed and enabled at the same
time, because the game loads AutoTrack's saved data only while AutoTrack is enabled. So enable both
once, log in, then turn the old AutoTrack off. If you turn it off first, HunterHelper starts with
defaults. While the old addon is still enabled, HunterHelper tells you once and leaves tracking to
it, because two addons switching tracking at once get in each other's way.
Your key binds are new, so bind them again under HunterHelper.

## Keybinds

Options, Keybindings, AddOns, HunterHelper:

- "AutoTrack: turn on or off" flips AutoTrack, same as `/hh track on` and `off`. Safe in combat.
- "AutoTrack: track my target's type" is only for keybind mode, below.

## If the game will not let an addon switch tracking

On some clients, changing tracking needs a real key press. If the switch did not work and the
global cooldown is not the reason, HunterHelper says so once in chat and changes to a keybind
mode:

1. Open Options, Keybindings, AddOns, HunterHelper.
2. Bind a key to "AutoTrack: track my target's type".
3. Target something and press the key. It casts the matching Track spell.

HunterHelper sets the spell each time you change target, but never during combat (secure
buttons cannot change in combat), so press the key after the fight if you targeted something
during it. `/hh track retry` goes back to automatic mode.

## Commands

`/hunterhelper` or `/hh`. `/autotrack` still works as before.

- `/hh` shows the version and the state of each module
- `/hh track on` and `/hh track off` turn AutoTrack on or off
- `/hh track status` shows on or off, mode, scope and default
- `/hh track scope attackable|any` only switch for creatures you can attack (default), or any creature
- `/hh track default beasts|humanoids|undead|demons|elementals|giants|dragonkin|none` the track to use for creatures that have no hunter track, such as critters. Default none
- `/hh track retry` go back to automatic mode after a fallback

## Saved data

`HunterHelperDB`, account wide, with an `autotrack` section. Nothing leaves your machine.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/sage42k/HunterHelper/issues).

MIT licensed. By Sage42k.
