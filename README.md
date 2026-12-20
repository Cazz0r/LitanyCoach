# Litany Coach

Made for **World of Warcraft Forever**. Litany of Light gives you mana back when you cast a heal that is a different spell from your previous heal. Litany Coach plays an audible alert when your next heal will not trigger it, and an optional chime when it does.

## How it works
- Heals are matched by spell ID and compared by spell name, so Greater Heal rank 1 followed by Greater Heal rank 2 is a repeat.
- The warning plays when the cast begins, so you can cancel a slow heal. You can change it to play when the cast lands.
- Damage Penance on an enemy is ignored. Power Word: Shield and other non-heals do not count as heals. The racial heals Desperate Prayer and Divine Grace do.
- Only runs on Priests, and only while Litany of Light is learned in your active talents. Swapping spec is detected for you.
- Coaching in combat is on and out of combat is off by default. You can also choose where it plays: open world, dungeons, raids or battlegrounds. Your heal chain is tracked either way.
- A small panel shows your last heal and your procs, repeats and streak. Drag it to move it, and drag its bottom-right corner to resize it (untick Lock the panel position first).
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

## Support
Bug reports and suggestions are welcome as issues at https://github.com/Cazz0r/LitanyCoach/issues. Please include the output of `/lcoach version`. Code contributions are not accepted.

All rights reserved. See LICENSE.txt.
