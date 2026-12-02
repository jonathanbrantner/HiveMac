# HiveMac

[![check](https://github.com/jonathanbrantner/HiveMac/actions/workflows/check.yml/badge.svg)](https://github.com/jonathanbrantner/HiveMac/actions/workflows/check.yml)
![status: beta](https://img.shields.io/badge/status-beta-f2b134)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-lightgrey)
![Swift](https://img.shields.io/badge/Swift-native-orange)

**A small native macOS app that farms Bee Swarm Simulator for you.** Pick the fields, how long to
stay on each, and press Start. About 30 MB of memory, no Python, no extra installs.

<p align="center">
  <img src="docs/images/fields.png" width="360" alt="Fields tab: your run, one row per field">
  <img src="docs/images/macro.png" width="360" alt="Settings tab: hive, walking, sprinkler and hotbar">
</p>

> **Beta.** Status, plainly:
>
> 1. **Fields work.** Gathering in fields, with the walk or cannon trip to the field, the sprinkler, converting
>    and the walk back to the hive, is what has been tried in the real game.
> 2. **Everything else is untested.** That means bug runs, collecting things (the wealth clock, dispensers, passes
>    and boosters), planters, Mondo Chick, run modes (Booster mode and Quests), quests, the balloon blessing, the
>    memory match, and every cannon route except Pine Tree. Quest objectives with petals, rage tokens, fire ants
>    or tokens are skipped. They may not work, so watch the first runs and keep your stop key ready.
>
> Expect rough edges. Bug reports are welcome.

## Read this first

- **It uses Natro Macro's open source route files.** The walks from the hive to each field and back
  are converted from [Natro Macro](https://github.com/NatroTeam/NatroMacro) (GPL-3.0). Thank you to
  the Natro team. See [NOTICE.md](NOTICE.md).
- **It is for macOS.** Natro is the Windows macro. HiveMac is a Mac app built the same way, not a port.
- **Automation is against Roblox's rules.** Accounts that use macros can be banned. Use it at your own
  risk, on an account you can afford to lose. HiveMac is not affiliated with Roblox or the game.

## What works today

| | |
|---|---|
| Fields | All 17 fields, each with its own minutes, backpack percent, pattern, size and sprinkler spot. Drag rows to reorder. |
| Runs | Save several named runs and switch between them. |
| Gathering loop | Reset to the hive, convert, walk to the field, gather until the backpack is full or time is up, walk back. |
| Screen reading | A few single pixels and small regions of the Roblox window: backpack bar, health bar, hive prompt. No full screen capture. |
| Stop key | One key (F9 by default) stops everything, even with Roblox in front. |
| Phone remote | Optional page on your Wi-Fi to start, pause and stop. |

**Saved but not run yet:** bug runs, planters, and the wealth clock and dispensers. You can set them up
in a run and HiveMac keeps their timers, but the macro does not carry them out yet. See
[docs/TODO.md](docs/TODO.md) for what is planned.

## Requirements

- macOS 14 or newer. Built and tested on Apple Silicon. Building from source needs Xcode 15 or newer.
- Roblox open, in a window or full screen (choose in the Settings tab, App pane). Camera mode Classic, movement
  mode Keyboard, low graphics set by hand, performance stats and micro profiler off, camera not
  inverted, English. Display colour profile sRGB, because the backpack reading expects it.
- In the game: the Red Cannon and the Glider (Mountain Top Shop, the upgrade of the Parachute) if you
  use cannon travel, and a sprinkler on your hotbar if you use one.

## Install

**Download (beta):** the [releases page](https://github.com/jonathanbrantner/HiveMac/releases) has a zip. It is not
notarized by Apple yet (that needs a paid developer account), so macOS can block it or even move it to the Trash as
"malware". It is not malware, but Apple has no way to know that. On a Mac you manage, building it yourself
(below) always works. On a school or work Mac the block comes from the owner's rules, so use your own Mac.

Build it yourself:

```sh
git clone https://github.com/jonathanbrantner/HiveMac.git
cd HiveMac/swift
scripts/make-app.sh
open build/HiveMac.app        # or copy it to /Applications
```

On the first run macOS asks for **Screen Recording** and **Accessibility**. The Settings tab shows their state.

**Keeping the permissions.** macOS ties them to how the app is signed. `make-app.sh` signs with your
Apple Development certificate when you have one (free with any Apple ID, create it in Xcode under
Settings, Accounts), and then the permissions stay through every update. Without one it signs ad hoc, and
macOS forgets the permissions after each build. If a permission shows as on but does nothing, use
Settings, More, Permissions, Reset and ask again.

## Updates

HiveMac looks for a newer release on GitHub shortly after launch and then about once a day. If there is one,
a quiet row under the Start button says "Update available" with **Install** and **Release notes**. The check
and the download work while a run is going, but Install never swaps or restarts the app during a run: it says
so and waits until you have stopped the run. HiveMac never touches your data folder when it updates.

In Settings, App, Updates the short version is "HiveMac only contacts GitHub to look for new versions. Turn this
off for no connection at all." **What does this send?** there opens the full text, which says the same as this list:

- HiveMac goes online only to ask GitHub if a newer version exists. It contacts the release address of
  github.com/jonathanbrantner/HiveMac and nothing else. (Installing downloads the zip from GitHub too.)
- The request says "HiveMac-updater" as its name and nothing else: no account, no token, no cookies, no identifiers,
  no usage data, nothing about you, your Mac or the game. GitHub sees the normal network address any website sees.
- Nothing is installed until you press **Install**.
- Switch **Check for updates automatically** off (it is on by default) and the updater makes no outside connection at all:
  no timer, no check at launch, **Check now** and **Install** are unavailable, and a check or download that is running is cancelled.
- The **Release notes** button opens the release page in your browser. It does nothing until you click it.
- The phone remote is separate. It is a small page on your own Wi-Fi that you switch on yourself, it listens for your phone
  and is not part of update checks.

A copy that can never go online: build it with `HIVEMAC_NO_UPDATES=1 swift/scripts/make-app.sh` (it adds the Info.plist
key `HiveMacDisableUpdates`), or start HiveMac with the environment variable `HIVEMAC_DISABLE_UPDATES=1`. Settings then
shows updates as switched off and cannot turn them on.

Install downloads the release zip over HTTPS and checks its SHA-256 (published with the release, a release without one is
not installed), that the zip holds exactly `HiveMac.app`, the code signature (`codesign --verify --deep --strict`), the bundle
identifier and the Team ID against the running app, and that the version inside is the release's version and newer than yours.
Only then does a small helper script wait for HiveMac to quit, replace `HiveMac.app` and open it again. If anything fails,
the old copy stays. HiveMac will not replace itself from a disk image, from a quarantined copy macOS has moved
(App Translocation) or from a folder it cannot write to: move it to Applications first.

Pre-releases: HiveMac still ships as a beta, so a release that GitHub marks as a pre-release is offered like any other.
The tag must be plain semver such as `v0.4.0` (not `v0.4.0-rc.1`), and drafts are ignored. When 1.0 ships as a full release,
set `UpdateLogic.acceptsPrereleases` to false so pre-releases stop being offered.

A copy built from source signs with your own certificate, so it will not install the public release (the public zip is
signed ad hoc): update it with `git pull` and `swift/scripts/make-app.sh`. For the public release the check proves the download
is intact and unchanged, not who made it, and because it is signed ad hoc macOS forgets Screen Recording and Accessibility
after an update, so grant them again. Keep an eye on the release page. Release v0.3.0 has no checksum file next to it, so
HiveMac will not install it by itself; the first release made with `release.sh` after this change does.

## Quick start

1. Open Roblox and stand in your hive.
2. **Settings** tab, **App** pane: press **Detect Roblox**.
3. **Settings** tab, **Run** and **Hotbar** panes: hive colour, walk speed without buffs, travel, sprinkler and hotbar. Press Save.
4. **Fields** tab: choose your hive slot (1 to 6) and the fields, then press **Start**.

## If something goes wrong

| Problem | Try this |
|---|---|
| "Roblox was not found" | Open Roblox first, then press Detect Roblox. Check the window or full screen choice in Settings, App, next to Detect Roblox. |
| Start does nothing or stops at once | Turn on Screen Recording and Accessibility for HiveMac in System Settings, then reopen the app. |
| The character walks the wrong way | Check your hive slot on the Fields tab, and your walk speed without buffs in the Settings tab, Run pane. |
| Resets fail or loop | Stand in your hive, press Detect Roblox again, and see More in Settings for the optional pictures. |
| Cannon travel fails | You need the Red Cannon and the Glider unlocked. Switch Default travel back to Walk to test. |

Still stuck? Open an issue. The template asks for the few details that help most.

## Uninstall

Quit HiveMac, delete `HiveMac.app`, and delete `~/Library/Application Support/HiveMac`. Then remove it
from the Privacy and Security lists in System Settings.

## For developers

```
swift/         the app (SwiftPM): HiveMacCore, HiveMacPlatform, HiveMacApp, tests
config/paths/  Natro's route files, converted (GPL-3.0 data)
tools/         the script that converted Natro's routes (only needed to redo that)
docs/          plans, research, live test checklist, TODO
```

```sh
cd swift && swift test
```

Work happens on `dev`. `main` takes pull requests once the checks pass.

## License

MIT for the HiveMac code. The route files in `config/paths/natro/` come from Natro Macro and stay
GPL-3.0. See [NOTICE.md](NOTICE.md).
