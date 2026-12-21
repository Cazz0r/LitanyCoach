# Changelog

## 0.2.10
- The About window now points to the comments on the Litany Coach page on CurseForge for bug reports, comments and feature requests.
- After an update, the addon no longer tells you to close and reopen the game when only the version number changed. It still does when a new part of the addon could not load, which is the case that needs it.

## 0.2.9
- New "Coach in" row on the settings page: untick Open world, Dungeons, Raids or Battlegrounds to keep the warning quiet there. Everything is ticked by default, and your heals are still tracked in the places you untick.
- The "When to coach" section is laid out in two aligned rows: In combat and Out of combat, then the places.
- After updating from 0.2.8, the game may ask you to close and reopen it once. That is only the version number in the addon's file list changing, and nothing is wrong.

## 0.2.8
- Hardened every event handler against values the game hides from addons (the cast's unit, IDs, spell name, the clock and your combat state), so none of them can raise an error. A hidden combat state counts as in combat, and a cast whose details are hidden is skipped.
- After updating from 0.2.7, the game may ask you to close and reopen it once. That is only the version number in the addon's file list changing, and nothing is wrong.

## 0.2.7
- Fixed an error ("attempt to compare local 'target' (a secret string value)") that could appear when casting a heal, because the game hides the cast target's name in some situations. The addon now skips what it cannot read instead of comparing it.
- After updating from 0.2.6, the game may ask you to close and reopen it once. That is only the version number in the addon's file list changing, and nothing is wrong.

## 0.2.6
- The racial heals Desperate Prayer and Divine Grace now count in your heal chain, so casting one between two of the same heal is not treated as a repeat.
- Resize the panel by dragging its bottom-right corner. The corner only appears while the panel is unlocked, and the size is remembered.
- After updating from 0.2.5, the game may ask you to close and reopen it once. That is only the version number in the addon's file list changing, and nothing is wrong.

## 0.2.5
- The About window now says where to report a problem: the GitHub issues page or the Litany Coach page on CurseForge.
- The line under the settings page title now reads "Audible alerts for Litany of Light."
- After updating from 0.2.4, the game may ask you to close and reopen it once. That is only the version number in the addon's file list changing, and nothing is wrong.

## 0.2.4
- Heals are now recognised by spell ID, so the addon works on a game client in any language.
- The warning's Sound and Timing options grey out while the warning is off. Its Test button keeps working.
- Your best streak (the most different heals in a row) is remembered, with the date and time you set it, in a Records box at the top right of the settings page, along with your lifetime proc rate. Its Clear button forgets the records (click twice to confirm).
- New settings page layout: section headings, drop-down lists for the sound, its timing and the sound channel, a Test button for the warning and for the chime, and a tooltip on every setting.
- Coaching always requires Litany of Light to be learned, so that option is gone.
- Commands that only repeated the settings page are removed, along with the rarely used "forget the last heal after" timer. Everything is on the settings page; `/lcoach help` lists the commands that remain.
- The panel keeps a fixed, wider width and shrinks long text to fit.
- New About window: click the small version number beside the title on the settings page, or type `/lcoach about`.
- Licence: All Rights Reserved. The addon folder now contains a LICENSE.txt.

## 0.2.3
- Updates now apply with `/reload` where the game allows it. If an update needs the game closed and reopened (for example, when it adds a new part to the addon), the addon says so once at login. `/lcoach version` shows the addon version and whether that is needed. This release needs the game closed and reopened once.
- Saved-settings handling is shared with Auction Gap Finder. Your settings load exactly as before; settings saved by a newer version are no longer written over.
- Settings that no longer exist in the current version are removed on load, including inside the minimap settings, so old versions leave nothing behind.
- `/lcoach data` replaces `/lcoach db` (the old name still works): `check`, `restore` and `reset` (reset keeps a backup).

## 0.2.2
- `/lcoach` now shows the version of the code that is running, so you can tell that a `/reload` picked up an update.

## 0.2.1
- Saved settings are now versioned and checked on every load. Settings from older versions are upgraded automatically (with a backup kept), new settings are filled in, removed ones are dropped, and damaged or out-of-range values are corrected instead of causing errors.
- Settings saved by a newer version are left untouched if you go back to an older one.
- New: `/lcoach db` shows the state of the saved settings; `/lcoach db restore` puts the backup back; `/lcoach db reset` returns everything to defaults.

## 0.2.0
- Talent check: coaching only runs while Litany of Light is learned in your active talents. Switching between primary and secondary spec is picked up automatically, with no toggling.
- Coaching can be limited to in combat, out of combat, or both. Out of combat is off by default.
- Settings page under Options > AddOns > Litany Coach.
- Minimap button: left-click opens settings, right-click turns the addon on or off, drag to move.
- New commands: `/lcoach config`, `/lcoach combat`, `/lcoach ooc`, `/lcoach talent`, `/lcoach minimap`.

## 0.1.0
- First release.
- Tracks your last heal and whether your current one triggers Litany of Light (a different spell from the previous heal).
- Audible warning when you repeat the same heal, played as the cast begins so you can still cancel. Five sounds to choose from.
- Small movable panel: last heal, status, procs, repeats and current streak.
- Optional soft chime when Litany triggers.
- Slash commands: `/lcoach` (or `/litanycoach`).
