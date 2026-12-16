# Litany Coach

Litany of Light gives you mana back when you cast a heal that is a different spell from your previous heal. Litany Coach tells you, by sound, when you are about to repeat yourself. Think of it as lane-keep assist for healing.

## How it works
- Heals are compared by spell name, so Greater Heal rank 1 followed by Greater Heal rank 2 is a repeat.
- The warning plays when the cast begins, so you can cancel a slow heal. You can change it to play when the cast lands.
- Damage Penance on an enemy is ignored. Power Word: Shield and other non-heals do not count as heals.
- Only runs on Priests, and only while Litany of Light is learned in your active talents. Swapping spec is detected for you.
- Coaching in combat is on and out of combat is off by default. Your heal chain is tracked either way.
- A small panel shows your last heal and your procs, repeats and streak. Drag it to move it.
- Your best streak (and when you set it) and your lifetime proc rate are saved and shown in a Records box on the settings page.

## Settings
Options > AddOns > Litany Coach, the minimap button (left-click), or `/lcoach config`. Every setting has a tooltip.

## Commands
| Command | Effect |
|---|---|
| `/lcoach config` | Open the settings window |
| `/lcoach on` / `off` | Turn the addon on or off |
| `/lcoach test` | Play the warning sound |
| `/lcoach reset` | Clear the counters and the last heal |
| `/lcoach about` | Who made it, the version and your game details |
| `/lcoach version` | The addon version, and whether the game needs closing and reopening after an update |
| `/lcoach data` | State of your saved settings; `data check`, `data restore` and `data reset` |

All rights reserved. See LICENSE.txt.
