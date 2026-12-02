# Changelog

## 0.4.0 (beta, 2026-12-01)

- Settings: the Calibrate and App panes are one pane now, called App, so the bar is Run, Hotbar, App and Danger. It has four plain groups: Roblox (Detect Roblox, the Windowed or Full screen choice next to it, the Backpack and At the hive readout, and the fold with the bar picture), Permissions (folded and marked "All on" while everything is granted, open and red as soon as one is missing, with the ... tools menu), General (stop key, phone remote, updates) and Log and files (Keep a log, snapshots with Save snapshot, Show data folder). It fits one screen at the default window size. Nothing was removed. The gear still opens this pane. `HIVEMAC_PANE=Calibrate` now selects it too.
- Updates: HiveMac can now install a new version itself. A quiet row under Start says "Update available: vX.Y.Z" with Install and Release notes (not a pop-up, Start stays the only filled button). Install downloads the zip from the project's GitHub releases, checks its SHA-256, that it holds exactly HiveMac.app, its signature, bundle id and Team ID, and that the version inside is the new one, then a helper swaps the app and reopens it, and puts the old app back if anything fails. It never swaps or restarts while a run is going (it says so), and never touches the data folder. Settings, App has one switch, "Check for updates automatically" (on by default; it replaces the old "Check on launch" box and keeps your earlier answer). Off means no outside connection from the updater at all: no timer, no launch check, Check now and Install unavailable. The request carries only the name "HiveMac-updater" and the normal network address, no cookies, token or identifiers. "What does this send?" explains it. `HIVEMAC_NO_UPDATES=1 swift/scripts/make-app.sh` builds a copy that can never go online, and `HIVEMAC_DISABLE_UPDATES=1` does the same at launch. `release.sh` now writes the .sha256 file next to the zip and signs ad hoc. Pre-releases count as updates while HiveMac ships as a beta.
- Log: the Log tab is hidden while "Keep a log" is off and comes back when it is turned on. Turning logging off while on the Log tab moves you to Settings. The "Logging is off" note is gone because the tab can no longer be open then. The phone page shows "Logging is off in HiveMac." instead of old lines. Save snapshot moved to Settings, App, Log and files so it stays reachable.
- UI: an expanded field row is about 40 percent shorter and uses the width. "Use this field" is a small switch in the header next to the name, Pattern size and the sprinkler spot (a smaller grid with its name and the best-spot hint beside it) sit on one wrapping line with More, and the options behind More lay out in a grid that wraps with the window width. Rows stay collapsed until opened. Nothing was removed.
- Log: new Settings switch "Keep a log" (App pane, on by default). Off means no new line is kept anywhere: not in the Log tab, not in the log file, and not in the log.txt of a snapshot. Lines already kept stay until you delete them. The Log tab is then hidden (see the next entry). The older "Log file: Off" choice now counts as the same switch, and the size choice (newest 2 MB or keep everything) sits next to it. The Log tab has one slim top line with the totals and two icon buttons (save snapshot, copy log) instead of a footer.
- Settings: all settings are in one place now. The Settings tab has five panes: Run (hive, every field, walking, practice mode), Hotbar (sprinkler and slots), Calibrate (Detect Roblox, window mode, what it reads), App (permissions, stop key, phone remote, updates, log and files) and Danger (record a walk, pictures). The gear opens Settings, App, and the separate app settings window is gone. Settings reflow with the window width, the window can be as small as 560 by 520 points, stays on screen when a display goes away, and keeps its size.
- UI: the Fields header is one line: run picker, a ... menu for Manage (new, duplicate, rename, delete), the hive slot as one compact 1 to 6 control, a fold button and an All button (both icons with tooltips and names). Run mode is always visible in one tinted group with short labels: Run mode picker, Boost my field and Keep balloon blessing on one line, the dice and glitter slots on a second line only while boosting. The long boost explanation is now the checkbox tooltip. Nothing was removed.
- UI redesign: the top of the window is half as tall and shows only the state and field (the pattern line is its tooltip), the time, one slim backpack bar with its percent, and Start, or Pause and Stop while running (the Stop key stays as a small hint). Cycles and converts moved to the Log footer, deaths show beside the state only when above 0. Tabs are underlined and centred. The disabled Start no longer shows as a faded honey button. The star in the sprinkler grid is centred. Open field rows are tinted, rows that are off say "Off", empty Fields and Log have a short note, the Log dims the times and brightens the newest line, and the Hotbar slots sit in two columns.
- UI: muted and accent text colours now reach 4.5:1 contrast; Start is the only filled button (Detect Roblox and Save are quiet); rows can be moved with Move up and Move down (right-click a row); the gear and remove buttons have 24 pt hit areas; number fields and icon buttons have names for VoiceOver.
- UI polish: outlines of fields, menus, quiet buttons and the backpack bar reach 3:1 contrast (new edge colour); Record and Apply to all are quiet buttons; the trash icon and sprinkler cells have 24 pt hit areas; the selected tab is announced to VoiceOver; Delete this run asks first; Danger zone title matches the other titles; brand colours and the window colour live in Theme; radii and gaps follow the 4 pt grid; filled buttons are all 32 pt high.
- **Status: fields work. Everything else is untested** (bug runs, collecting things, planters, run modes, quests, memory match, balloon blessing, all cannon routes except Pine Tree).
- The tool is swung by clicking about 4 times a second during a gather (a held button counts as one click on macOS Roblox). HiveMac keeps the Mac and display awake while a run is going. The cannon prompt is found by picture first, like Natro. The gather stall guard and the learned walk speed are removed.
- Cannon routes now follow Natro more closely: speed is settings times buffs only, the cannon scan holds Right for 20 s with 10 tries, and every cannon route has a quick second jump.
- Buff bar reading: haste, bear morph (optional setting) and oil are read while walking, so walk timing follows speed buffs.
- Reset clicks the menu button, Respawn and presses Enter (Esc does not open the menu on the newer Roblox).
- Return to hive looks for the hive prompt in short steps, left then right; backpack text accepts periods as thousands separators; a refused sprinkler placement (the game says you are not in a field) steps toward the middle twice and then redoes the trip from a reset; the run start line shows the hive slot.
- Fixed: a field cycle that walked back and converted then converted again after the reset. The second press is skipped and empty-bag presses no longer count as converts in the stats.
- Fixed: screen spots follow the Roblox window size. The backpack bar, hive message, health pixel and hive prompt area are worked out from the window at every read (they were saved as shares of the window size at Detect time, so a bigger window cut the hive banner, read the backpack as 40 % with an empty bag and sent the reset click to the chat icon). The menu button click uses a fixed pixel spot, "Respawn" is found by its words, the buff strip uses the real window height, and every Start refits the spots like Detect Roblox. Only a bar or prompt area picked by hand in Calibrate stays as saved.
- Tests brought up to date with the new reset, pickup retry, planter clicks and cannon routes (155 pass).

## 0.3.0 (beta, 2026-11-07)

Beta: part of this release has not been tried in the real game yet. See the list below and the README.

- **New, untested in the real game (may not work):** run modes None, Booster mode and Quests with one idle field; quests for five givers (read from the quest log by OCR, with mob-aware waits for Polar Bear); Wealth clock and Keep balloon blessing in the modes; memory match by tile colour; pickup routes rewritten (cannon and walking fallback) with the prompt checked; log and snapshot size limits; two settings places (gear for the app, Settings tab for the macro).
- The stop key is now armed only during a run, so it can be typed in text fields otherwise.
- Tested in the real game: fields, bug runs and collecting pickups work. Planters and Mondo Chick are built and still in beta.
- Bug runs now look for the mob's health bar and fight until it is gone, and gathering in a mob's own field counts as hunting it. New step: Mondo Chick.
- The hive, camera and cannon checks read the words and the honeycomb on screen instead of matching pictures, and the backpack is read from the numbers in the Pollen bar.
- Practice mode (reads the screen, presses nothing), Save snapshot in the Log tab, and bug runs, planters and pickups now take their turn between fields in the order you set and the clock, dispensers, passes and field boosters are collected (route, E press, timer). Bug runs go to the mob's field and gather with the tool for 90 s. Untested in the real game. Planters are built too (open the inventory, drag the planter on, Yes; harvest with E, replant), clicking only after the picture it aims at is found. Coconut crab, king beetle and black bear are still not built.
- Removed the older Python app. HiveMac is the native Swift app only.
- Drag to reorder, bug runs anywhere in a run, planter timers, hotbar section, simpler Calibrate.

## 0.2.0 (unreleased): native Swift app

- HiveMac is now a native Swift app (2 MB, about 30 MB of memory and 0% CPU idle, against about 156 MB and 1.4% for the Python app). (The Python app that came before it has since been removed.)
- Same farming loop, Natro routes and patterns, pixel checks, convert loop, sprinkler and stop key (any key you choose, applies live).
- Run library: named runs, each with its own fields, minutes, backpack percent, return mode, travel, pattern and full per field options.
- Run extras saved per run: bug runs (pick mobs), planters (field and type per slot), clock and dispensers. Each mob and pickup has its own respawn timer, kept across restarts. The macro does not run these steps yet.
- App settings behind the gear: permissions, stop key, phone remote, updates, data folder. Update check against GitHub releases.
- Phone remote page (off by default, token link), watchdog, calibration tools (record a walk, capture pictures), field colour hints for your hive.
- 70 Swift tests, Swift CI job.

## 0.1.0 (unreleased)

- Return to the hive now defaults to walking, like Natro (all 17 walk back routes converted; the
  converter handles Natro's loops, hive slot switches and bee count branches). Reset stays a per field option.
- Hive profile defaults added (colour, bee count 50, average bee level, Cub Buddy, backpack percent).

First packaged version, rebuilt the Natro way.

- Loop: reset to the hive, convert, replay a recorded walk to the field, gather in a
  pattern until the backpack pixel reads full, repeat. Death takes the same path.
- Natro's default walks for 17 fields plus cannon variants, 12 gather patterns, sprinkler
  settings, a Fields tab and a one button Calibrate tab.
- Remote control page for a phone (status, log, start, pause, stop, settings).
- Permissions checked with native macOS calls; Start refuses with a plain reason.
- HiveMac.app bundle with its own icon and launcher, data in
  ~/Library/Application Support/HiveMac; install and release scripts; CI builds the bundle.
- 53 tests, lint and compile clean. Gathering costs about 0.1% of one core.
