# F/A-18 Hornet HUD and RWR Tones

Fly the Hornet with Hornet symbology. This mod adds an F/A-18 style HUD and F/A-18 RWR missile warning tones to **ACE COMBAT 8: WINGS OF THEVE**. It only activates in the F/A-18C, F/A-18E, F/A-18F and EA-18G, so other aircraft keep the game's own HUD and sounds.

## Features

- **AIM-120 mode (2AAM, 4AAM, 6AAM):** radar circle, steering dot, range readouts, ACT / TTG / LOST cues and SHOOT cue
- **VISUAL mode:** a large dashed circle when there is no air target in AIM-120 mode
- **AIM-9X mode (QAAM):** Sidewinder symbology with a tracking diamond and lock circle
- **AIM-9M mode (MSL):** fixed HUD symbology that comes on only with an air target selected
- **Target tracking:** the diamond follows your selected target, and the lock circle follows the game's lock
- **Flight data:** angle of attack, Mach and G on the left, lined up with radar, closure speed and range on the right
- **AC8 look:** uses the game's HUD font, colour and glow
- **RWR tones:** F/A-18 sounds replace AC8's missile warning tones

Press **F6** to show or hide the HUD.

## Requirements

- ACE COMBAT 8: WINGS OF THEVE on PC
- UE4SS
- AC8AudioHandler (needed for the RWR tones only)

## Installation

Close the game first, and install UE4SS (plus AC8AudioHandler if you want the tones).

### ACE8 Mod Launcher

Drag `FA18HUD.zip`, and `FA18RWR.zip` for the tones, onto the launcher.

### Manual

Extract `FA18HUD.zip`, and `FA18RWR.zip` for the tones, into:

```
ACE COMBAT 8\Game\Binaries\Win64\
```

Let the `ue4ss` folder merge with the existing one.

`FA18RWR` needs `FA18HUD` 4.18 or later to switch the sounds on.

### Updating

Close the game and any window that has the mod folder open, then replace the old files.

### Uninstalling

Delete these folders:

```
ue4ss\Mods\FA18HUD
ue4ss\Mods\AC8AudioHandler\Replacements\FA18RWR
```

## Compatibility

- Made for offline single player only.
- Built to run alongside Enhanced Cockpit HUD and AC8AudioHandler.

## Known limits

- The G readout is scaled down to suit AC8's arcade turning.
- The RWR mod does not add new-contact beeps.

Found a bug? Post the aircraft, weapon, a screenshot and your `UE4SS.log`.

## Changelog

| Version | Changes |
| --- | --- |
| 4.18 | HUD and RWR tones locked to the F/A-18C, E, F and EA-18G. FA18RWR now needs this version or later. |
| 4.17 | Radar, closure speed and range lined up with angle of attack, Mach and G. |
| RWR first release | F/A-18 tones replace AC8's missile warning tones. |
| 4.14 – 4.16 | Angle of attack, Mach and G moved lower, made smaller and spaced apart. |
| 4.13 | Fixed the game's box still showing on the selected target. |
| 4.12 | Lock circle now follows the game's lock. Missile range now comes from the game. |
| 4.7 – 4.11 | Added AIM-9M mode for MSL, against air targets only. |
| 4.4 – 4.6 | Added AIM-9X mode for QAAM, with a tracking diamond and lock circle. |
| 4.3 | Added VISUAL mode for when there is no air target. |
| 4.0 – 4.2 | Added the SHOOT cue and refined the off-nose arrow. |
| 3.0 – 3.2 | First version: AIM-120 symbology with Mach, angle of attack and G. HUD toggle moved from F8 to F6. |

## Credits

- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) by the RE-UE4SS team and contributors
- AC8AudioHandler ([Simple Audio Handler](https://www.nexusmods.com/acecombat8wingsoftheve/mods/138)) by neuclyd
- [ACE8 Mod Launcher and Loader](https://www.nexusmods.com/acecombat8wingsoftheve/mods/64) by NotalieNNA
- [Flight HUD Additions](https://www.nexusmods.com/acecombat8wingsoftheve/mods/434) by 09ball (MIT License), a reference for reading flight data
- [Enhanced Cockpit HUD](https://www.nexusmods.com/acecombat8wingsoftheve/mods/198) by neuclyd, a reference for reading flight data and for compatibility
- Growling Sidewinder's YouTube videos, a visual reference for the Hornet symbology
- Code written with the help of Claude (Anthropic)

ACE COMBAT is a trademark of Bandai Namco Entertainment. This is an unofficial fan mod.
