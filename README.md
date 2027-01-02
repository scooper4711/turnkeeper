# Turnkeeper

[![CI](https://github.com/scooper4711/turnkeeper/actions/workflows/ci.yml/badge.svg)](https://github.com/scooper4711/turnkeeper/actions/workflows/ci.yml)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=scooper4711_turnkeeper&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=scooper4711_turnkeeper)
[![Coverage](https://sonarcloud.io/api/project_badges/measure?project=scooper4711_turnkeeper&metric=coverage)](https://sonarcloud.io/summary/new_code?id=scooper4711_turnkeeper)
[![GitHub Release](https://img.shields.io/github/v/release/scooper4711/turnkeeper)](https://github.com/scooper4711/turnkeeper/releases)
[![GitHub Downloads](https://img.shields.io/github/downloads/scooper4711/turnkeeper/total)](https://github.com/scooper4711/turnkeeper/releases)
[![Platforms](https://img.shields.io/badge/platforms-macOS%2015%2B%20%7C%20iPadOS%2018%2B%20%7C%20iOS%2018%2B-informational)](./Package.swift)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)

Running a Pathfinder or Starfinder fight at the table means keeping a lot in your head: the initiative order, hit
points, conditions that change every round, who is delaying, the persistent damage and frightened values that tick
at the end of a turn, the stat block of whoever is up, open in a book or a PDF somewhere, and the rules for
whatever spell or condition just came up.

Turnkeeper is an encounter builder and initiative tracker for the iPad, the iPhone and the Mac that puts all of it
on one screen. The left half is the initiative ladder: the creatures roll their own initiative, you say the
players' numbers aloud or tap them in, and Next passes the turn. The right half shows the battle card of whoever's
turn it is, and your notes. Reminders hold the turn until persistent damage and the like are dealt with, and the
players can watch the creature's art on a second screen.

The players can follow along on their own phones, too: share the player screen and each of them sees the
initiative order, how hurt the enemies look and the art of whoever they tap, never your stat blocks.

On an iPhone the ladder fills the screen, Next sits under your thumb, and a tap on a strip opens its battle card
and notes in a sheet, so the whole app fits in a pocket.

The battle card is the creature's whole stat block, and everything on it is linked. Tap a spell, an item, an
action, a trait or a condition and its rules open right there, so "what's the range of that spell again?" and "what
does frightened actually do?" are answered without leaving the app or stalling the fight.

Conditions change the numbers for you. Make a creature frightened 2 or clumsy 1 and its card's AC, saves, skills
and attacks change with it, tinted so you can see what moved, with the breakdown a long-press away.

Plan ahead, too. Build a scenario's encounters once, with a version for each difficulty (Pathfinder Society's
challenge-point brackets, or Starfinder Society's easier, base and harder), and run them again and again for
different tables. Turnkeeper adds up the challenge points of the players in front of you and picks the matching
difficulty, and the encounter budget updates as you add creatures.

Not every encounter is a fight. For a Victory Point subsystem, plan the points, thresholds and obstacles beside
your fights, then tap each player's degree of success while Turnkeeper keeps the rounds, who has acted and the
total. See `docs/specs/turnkeeper/` for the requirements and design.

## Build
- `make bestiary` imports creatures, conditions and the glossary into `Generated/` (needed before the first app
  build) from the pf2e release named in `pf2e.release`, which it downloads into `build/pf2e`; set `PF2E_REPO` to
  read your own pf2e checkout instead. Font conversion runs in a project venv (`.venv`, from `requirements.txt`),
  created on first use. `art-overrides.json` (optional) maps a creature name to the name its art has in a PDF.
  Check `Generated/import-report.md` afterwards. The import stops when Tabletop Kit's catalog doesn't know a source
  book, since the license notices name every one: add the book there first.
- `make run` builds and opens the Mac app; `make install` moves it to /Applications (the build copy is removed so Finder launches the installed one).
- `make update-pf2e` switches to pf2e's newest release and re-imports. GitHub does this every Monday, and
  when the new release changes the bestiary and Turnkeeper has a release, it builds the next patch version into
  a draft release. Commit `pf2e.release` and `import.sha256` after a local import.
- `make dmg` builds `build/Turnkeeper-<version>.dmg`. A `v*` tag builds nothing: it marks the build Apple accepted
  for the App Store.
- `make ipad-simulator` and `make iphone-simulator` run the app in an iPad or iPhone simulator.
- `make ipad-install` and `make iphone-install` install on a connected iPad or iPhone. Put your team in
  `ios/Local.xcconfig` (`DEVELOPMENT_TEAM = …`). A free team's signature lasts 7 days, so reinstall weekly.

## Use
- **Creature art** comes from your own Paizo pawn, token and Battle Cards PDFs, read on the device with
  [Tabletop Kit](https://github.com/scooper4711/tabletop-kit): Creature Art (in the sidebar's toolbar) ▸ Import
  from Scrollkeeper watches Scrollkeeper's download folder and uses its PDFs where they are, picking up new
  downloads; Add PDFs… keeps copies of others. PDFs deleted from Scrollkeeper are listed as missing.
- **Plan:** add a campaign (Pathfinder or Starfinder), a party, and scenarios. Each scenario has
  difficulty variants (PFS challenge-point brackets, SFS easier/base/harder). Plan each encounter per
  variant, with creatures, a bench and events, and watch the budget bar. The scenario page shows every
  encounter at every difficulty.
- **Run:** press Run (or a cell in the scenario grid). In setup, open Voice Initiative and say each player's
  total (or their name, then the total), or tap a strip to type it. Then Begin Combat. During the fight,
  drag strips to reorder, tap one to pin its card, long-press for actions, and press Next (or space).
  Reminders block Next until dismissed.
- **Show players:** the eye button shows the creature's card back, with its art, on an external display or
  AirPlay screen (iPad), in the Players window (Mac), or full screen.
- **Share with players:** in the Fight menu (or the campaign list's More menu) choose Share with Players and
  turn it on. On each player's iPhone, iPad or Mac, More ▸ Follow a Table, pick your device and enter the
  code it shows. They see the order, health descriptions, handouts and the art of anyone they tap; a phone
  that was in another app catches up by itself when they come back. Everyone needs to be on the same network.
- **Your devices:** signed in to the same iCloud, your iPad, iPhone and Mac stay in step by themselves. Edits made on
  two devices at once are kept as conflict copies.
- **Share:** export a campaign, or only the scenarios, encounters and parties you check, as a `.turnkeeper` file
  (AirDrop, Files, Finder) and open it on the other device.
- **Demo:** launch with `--demo planner`, `--demo setup`, `--demo board`, `--demo starfinder` or `--demo scenario`
  (every kind of encounter) for an in-memory sample that leaves the saved library alone; the subsystems have
  their own modes too. `--demo-art` adds drawn stand-in art, and `--store-art <folder>` the pictures for the App
  Store screenshots (named after the demo's creatures and guests).
- **Store screenshots:** `scripts/store-screenshots.sh <out-dir>` takes ten per device on fresh iPhone, iPhone Duo
  and iPad simulators (the `StoreScreenshots` UI test), and `scripts/store-screenshots-mac.sh <out-dir>` ten on
  the Mac, from `make app`. Both use the Community Use art listed in `scripts/store/art.txt`.

## Artwork

The `Artwork/` folder is a private Git submodule ([toolkit-artwork](https://github.com/scooper4711/toolkit-artwork)).
Clone with `git clone --recursive`, or run `git submodule update --init` after cloning. Its contents are
licensed and not redistributable. Without access to it, the build still works and falls back to built-in
artwork. `make bestiary` copies Paizo's Pathfinder-Icons font from it, unaltered, for the cards' action icons
(the [Paizo Compatibility License](https://paizo.com/licenses/compatibility)); without it they show stand-in
symbols.

## Tableside Toolkit

Turnkeeper is part of the Tableside Toolkit, free apps for the Mac, iPad and iPhone for running Pathfinder and
Starfinder games in person. Like any good toolkit, each one grants a +1 item bonus to game prep.

- [Scrollkeeper](https://github.com/scooper4711/scrollkeeper) keeps your Paizo library in order and downloads your
  purchases.
- [Pluck](https://github.com/scooper4711/pluck) gets the art, text and stat blocks out of a PDF.
- [Pawn Shop](https://github.com/scooper4711/pawn-shop) prints just the pawns you need, single-sided, from your
  pawn PDFs. On the Mac, right-click a scenario or an encounter and choose Open in Pawn Shop to get a sheet of the
  pawns it needs; on the iPad and iPhone, touch and hold it and choose Share Pawn Sheet, then Pawn Shop.
- [Mapsmith](https://github.com/scooper4711/mapsmith) prints battle maps at true scale on ordinary paper.
- **Turnkeeper** builds encounters and runs initiative at the table, with the battle card of whoever's turn it is.
- [Field Guide](https://github.com/scooper4711/field-guide) carries the Pathfinder and Starfinder compendium,
  offline.
- [Chronicle Keeper](https://github.com/scooper4711/chronicle-keeper) keeps a record of your Organized Play
  characters: their sessions, XP, level, reputation and Fame.

## Supporting the project

The app is free and always will be. If it saves you time and you would like to say thanks, you can leave a
tip on [Ko-fi](https://ko-fi.com/coop207627). A donation is entirely optional and unlocks nothing.

## Paizo notices

Turnkeeper uses trademarks and/or copyrights owned by Paizo Inc., used under Paizo's Community Use Policy
([paizo.com/licenses/communityuse](https://paizo.com/licenses/communityuse)). We are expressly prohibited from
charging you to use or access this content. Turnkeeper is not published, endorsed, or specifically approved by
Paizo. For more information about Paizo Inc. and Paizo products, visit [paizo.com](https://paizo.com).

Pathfinder and Starfinder are registered trademarks and copyrights of Paizo Inc.

The creature and rules text comes from the [pf2e system for Foundry VTT](https://github.com/foundryvtt/pf2e) and is
used under the ORC License and the Open Game License 1.0a. The subsystems' rules are from Pathfinder GM Core and
Starfinder GM Core, under the ORC License
([the notice](Resources/Licenses/GM%20Core%20Rules.md)). The condition icons are from
[game-icons.net](https://game-icons.net), by DarkZaitzev, Delapouite, Lorc, Sbed, Skoll and Zeromancer, used under
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/);
[Resources/ConditionIcons/CREDITS.md](Resources/ConditionIcons/CREDITS.md) credits each one. The Roboto and Roboto
Condensed fonts are by Google, under the Apache License 2.0. The same notices and credits, with the licenses' full
texts, are in the app's About screen (the app menu on the Mac, the campaign list's More menu on the iPad and the
iPhone).
Contact: [Turnkeeper's issues on GitHub](https://github.com/scooper4711/turnkeeper/issues).

## Test
`make test` and `make lint` (Swift); `make ipad-uitest` and `make iphone-uitest` (UI tests, against the demo
fight, on an iPad and an iPhone); `make screenshots` saves a picture of every screen to `tmp/screenshots` for
checking a device's layout by eye (`SIMULATOR="iPhone 17e"` names the simulator); `scripts/sharing-check.sh`
shares the player screen from one simulator to another and saves pictures of both;
`.venv/bin/python -m pytest` and `.venv/bin/ruff check .` (Python). `make cards KEYS="<creature key>[:elite]"`
renders battle cards to `tmp/cards` for comparing with the printed decks.

## Layout
- `Sources/FightRules`: the rules of a fight and of a subsystem
- `Sources/TurnkeeperKit`: the stored library, its sync, and Organized Play
- `Sources/TurnkeeperUI`: SwiftUI shared by iPad, iPhone and Mac
- `Sources/Turnkeeper`: Mac entry point; `ios/`: iPad and iPhone project
- `Sources/BestiaryImport`, `scripts/extract_pdf_art.py`: the bestiary import

## License

The code is under the [MIT License](LICENSE). The game text, art and fonts the app imports or bundles keep their
own licenses; see Paizo notices above.
