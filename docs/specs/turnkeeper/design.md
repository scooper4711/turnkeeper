# Turnkeeper: design

## Layout
A SwiftPM package with a thin Xcode project for the iPad and the iPhone, following the Scrollkeeper pattern.

| Path | Contents |
|---|---|
| `Sources/TurnkeeperKit` | Models and rules, with no UI: Bestiary, Rules, Library, Combat, Sharing, Text. |
| `Sources/TurnkeeperUI` | SwiftUI shared by iPad, iPhone and Mac: themes, board, battle cards, planning, bestiary browser. |
| `Sources/Turnkeeper` | Mac app entry point. |
| `Sources/FoundryImport` | Library that parses Foundry documents, converts rules text and matches art. |
| `Sources/BestiaryImport` | CLI around FoundryImport that writes `Generated/`. |
| `Sources/CharacterImport` | Demiplane character import (links and QR codes, the sheet PDF reader, the client) and the Table Buddies' pregen catalog. |
| `ios/Turnkeeper.xcodeproj` | iPad and iPhone app (one target, device families 1 and 2; the target and scheme are still named `Turnkeeper-iPad`). It references the package as `..` and bundles `Generated/` as a folder reference. |
| `scripts/extract_pdf_art.py`, `scripts/pdfart/` | PyMuPDF extractor for token, pawn and card art from the Paizo PDFs, run in the project `.venv`. |
| `Generated/` | Import output, gitignored and bundled into both apps. |

## Bestiary import
The creature model, stat-block presentation, conditions and the pf2e import live in
[Tabletop Kit](https://github.com/scooper4711/tabletop-kit) (`Bestiary` and `CreatureImport`), shared with Field
Guide; its spec describes the import pipeline. `make bestiary` runs Turnkeeper's `BestiaryImport` executable on it.

The import counts the books its creatures and glossary entries come from, and `BestiaryImport` writes the ORC and OGL
notices that name each one into `Generated/Licenses`, with the kit's catalog of source books (`SourceAttribution`). It
stops at a book the catalog doesn't know, so a pf2e release with a new book needs that book in the kit first; the weekly
update then fails until a kit release has it. `scripts/build-app.sh` leaves the catalog out of the app.

## Release
`pf2e.release` holds a pf2e commit and the system release tags on it. `make bestiary` fetches that one commit
from `foundryvtt/pf2e` into `build/pf2e` (`scripts/fetch-pf2e.sh`) and imports it; `PF2E_REPO` reads another
checkout for development. `scripts/latest-pf2e-release.sh` finds the newest `pf2e-*` or `sf2e-*` release.
- **Release workflow** (called, or run by hand): fetches the `Artwork` submodule with the `ARTWORK_SSH_KEY`
  deploy key, runs the import with `REXARD_PACKS=Artwork/rexard`, tests, builds the universal app and attaches
  `Turnkeeper-<version>.dmg` (`scripts/make-dmg.sh`) to the release, creating a draft if there is none.
- **Signing.** `scripts/sign-app.sh` signs the app with the first Developer ID Application certificate in the
  keychain, with the hardened runtime and a secure timestamp, or ad hoc when there is none (`SIGNING_IDENTITY`
  overrides it). On GitHub, `scripts/add-signing-certificate.sh` puts the certificate from the
  `DEVELOPER_ID_CERTIFICATE` and `DEVELOPER_ID_CERTIFICATE_PASSWORD` secrets into a temporary keychain; without it a
  release fails and a trial build is signed ad hoc. For a release, `scripts/notarize.sh` signs the disk image, has
  Apple's notary service check it (the `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID` and `NOTARY_PASSWORD` secrets, or a
  notarytool keychain profile on a Mac) and staples the ticket to it. The team ID is kept only in the secrets and
  the keychain.
- **App Sandbox** (R8). `scripts/build-app.sh` signs with `Resources/Turnkeeper.entitlements`: the App Sandbox,
  network client (Demiplane, following a table) and server (sharing one), audio input (Voice
  Initiative), read-write access to files the user picks, app-scoped bookmarks for the watched folders and
  PDFs, and the Tableside Toolkit's App Group (`TEAM_ID.io.github.scooper4711.tableside`, into which the script puts
  the team of the Developer ID certificate, or `TEAM_ID`, leaving the group out of an ad hoc build). It copies `Resources/container-migration.plist` into the bundle; on the first sandboxed launch macOS
  moves `Application Support/Turnkeeper` and the preferences into the container.
- **Fingerprint.** `make bestiary` writes `import.sha256`, a SHA-256 of `Generated/Bestiary`
  (`scripts/fingerprint.sh`); fonts and pictures are left out, since tool versions change their bytes. The
  release workflow warns when its import doesn't match it.
- **pf2e update workflow** (Mondays, or by hand): when pf2e has a newer release, a Linux job lists the files
  changed between the two commits (fetched without their contents). If none is under `packs`, `static/lang`
  or `static/fonts`, it commits `pf2e.release` alone. Otherwise a macOS job imports the new release; an
  unchanged fingerprint commits `pf2e.release` alone, and a changed one commits it with `import.sha256` and,
  if the app has a `v*` tag, tags the next patch version and calls the release workflow. Commits go through
  the GraphQL API (`scripts/commit-to-github.sh`) so GitHub signs them; tags made with the workflow's token
  don't start workflows themselves.

## Creature art
- Tabletop Kit's `CreatureArtStore` (an actor, in its `CreatureArt` product) owns the kit's `ArtLibrary`;
  Turnkeeper's `standard()` puts it in Application Support/Turnkeeper/Creature Art (apart from
  pasted art's `Art` folder, whose unused files are swept at launch). Import from Scrollkeeper asks
  `ScrollkeeperDownloads.folder()` (TurnkeeperKit) for the downloads in the App Group: tabletop-kit's
  `TablesideShared` gives Scrollkeeper's folder there (`ToolkitGroup.scrollkeeperFolder()`) and its library list,
  whose `downloadFolderURL(in:)` is the shared `Files`, or nil for a folder the user chose; without a list
  Turnkeeper can read, `Files` is used when it holds anything. On iOS the group is
  `group.io.github.scooper4711.tableside`, in `ios/Turnkeeper.entitlements`. Otherwise it opens the folder
  picker; picking a folder again relinks its PDFs (Tabletop Kit 0.15.1). Import from Scrollkeeper watches the chosen folder and runs `addNewFiles`, by reference; Add PDFs… commits each file
  kept. At launch the store refreshes the PDFs' statuses and adds new files from the watched folders. Pictures
  are drawn by `ArtLibrary.picture(of:maxPixels:)` and cached by entry and size.
- Creature Art names folders with tabletop-kit's `FolderName` (`TablesideShared`, R2.3b): a watched folder as a
  `Label` with its title and location, a PDF's folder with `place(ofFile:)`.
- After each change the store publishes a catalog: per entry its id, name, game, whether a remastered product
  (Monster Core, NPC Core, Alien Core, Howl of the Wild, Rage of Elements) prints it, whether its first print is
  a token, whether it can be drawn, the titles of the PDFs printing it, and whether it is an item's art.
  Tabletop Kit's `LibraryArtMatcher` (`Bestiary`) indexes it by game and normalized name, items apart so a
  creature never takes an item's art, with the same rules as the old PDF matcher: words compared as a set,
  a "FAMILY, MEMBER" title also under the member alone, a creature's name tried as is, without "spellcaster"
  and without parentheses, `art-overrides.json` first. Remastered creatures prefer entries a remastered product
  prints, legacy ones the others, drawable entries first.
- `AppModel.entry(_:)` fills a bestiary creature's `ArtReference` from the matcher: `library:<entry id>` paths
  for the portrait (a non-token entry, else the token) and the token (a token entry, else the portrait).
  `ArtImage` asks the store for `library:` paths and loads other paths from files as before. A creature whose
  matched art can't be drawn gets `missingArt`, the titles of the PDFs it needs, shown on its card.

## Rules
Ported from the pf2e system, with tests.
- **`TemplateAdjuster`.** Elite and weak: level ±1, with the special cases elite on -1 or 0 = +2 and
  weak on 1 = -2. Statistics, AC, DCs and attacks get ±2, and damage gets ±2, or ±4 for
  limited-frequency inline damage. HP changes by bracket on the base level.
- **`EncounterBudget`.** XP by level difference, clamped to -4…+4: 10, 15, 20, 30, 40, 60, 80, 120,
  160. For 4 PCs the tiers are 40, 60, 80, 120 and 160, and each extra or missing PC adds or removes
  10, 15, 20, 30 or 40 for those tiers.
- **`ConditionEffects`.** A table that mirrors the FlatModifier selectors, with statistic domains: `all`,
  str-based, dex-based, con-based, int/wis/cha-based, ac, attack, perception and saves. Granted
  conditions and overrides are applied. Only the worst status penalty and the worst circumstance
  penalty count.
- **`TurnAdvancer`.** A pure function from session state and Next to the new state plus a reminder
  queue. The order is end-of-turn, end-of-round, start-of-round, initiative-count events, expiring
  durations, then start-of-turn.
- **`ReminderRules`.** Condition reminders by timing, with their actions.
  `Reminder.persistentDamage` gives the card its damage, and `DamagePart.fixedAmount` says whether there is anything to
  roll. `PersistentDamageSteps` draws the steps; `ReminderStack` keeps what was typed. Reminders aren't saved.
- **Voice entry** (R4.3). `VoiceInitiativeScreen` opens from `VoiceInitiativeButton` or the I key as
  `BoardSheet.voiceInitiative`. `VoiceInitiative` keeps the audio engine running while the screen is open and
  splits speech into utterances: one ends when the transcript stays the same for 0.7 s or the recognizer calls
  it final. After each utterance, after an error and before Apple's one-minute limit it starts a new
  recognition task. Its tap also feeds `SpectrumAnalyzer` and publishes about 20 sets of levels a second for
  `ListeningMeter`. `VoiceInterruptions` pauses it for a call or Siri and restarts the microphone afterward or
  when the input device changes. `--fake-voice a,b,c` plays each scripted utterance half a second apart, for UI tests. `VoiceInitiativeHelp` opens
  before listening starts until the `hidesVoiceInitiativeHelp` default is set; demos clear it.
  `SpokenNameMatcher` finds the names in a partial transcript, and `InitiativeRoster` builds the rows (R4.3a,
  R4.3b) and picks among several matches. `Party.seating` holds the member IDs in seating order; a PC finds its
  member through `Combatant.memberID`, or its `pc.` key in sessions saved before it.
- **`SpokenNumberParser`.** Turns a transcript into an initiative number. Number words, digits and
  ties are supported, and the last number heard wins. `spokenInitiative(from:)` also says whether "nat",
  "natural" or "natty" came just before it. The screen hears table talk, so "oh" isn't zero, "one" isn't a
  number where it is the pronoun ("which one", "one more"), and only digits count as digits (not "nan").
- **`SpectrumAnalyzer`.** A Hann window and a real FFT (vDSP), with the bins grouped logarithmically from 80 Hz
  to 8 kHz into levels from 0 to 1 (a −60 dB floor).

## Library
- **Storage.** A Codable `Library` value holds campaigns, parties, scenarios, encounters and saved combat
  sessions. It is saved as `library.json` in Application Support on each device, with its stored `format` (see
  Formats). Value records make undo,
  merging and testing simple, and avoid SwiftData's limits with enums that carry values.
- **Change stamps.** `ChangeClock.now()` never repeats or goes back within a run, so two quick edits never
  share a `modifiedAt` and the merger always sees that both sides changed.
- **Records.** Every record has `id`, `modifiedAt`, `deletedAt` (a tombstone; records are never removed)
  and `sharedVersions`: the `modifiedAt` of each recent version it has sent to or received from another
  device, capped at 32. `Library.sending()` adds each record's current version whenever a package is built,
  for a file. `sharedVersion`, the version last received, is still read from older libraries and
  devices. A save that changes nothing returns early, so it doesn't stamp `modifiedAt` and look like an edit.
- **Custom creatures.** `CustomCreature` records hold a full `Creature` under the key `custom.<id>`;
  `AppModel.entry`/`creature` look them up before the bestiary. `CreatureDraft` is the editor's text form
  of a creature, and `StatBlockText` reads and writes the printed forms (skills, speeds, resistances,
  damage, spell ranks, rules text with check and damage tokens).
- **Stat blocks from Pluck.** `PluckStatBlock` mirrors Pluck's pasteboard JSON
  (`io.github.scooper4711.pluck.statblock`, `{ "format": 1, "blocks": [...] }`) and also reads Pluck's plain
  text. `StatBlockConverter` reads each labeled entry with the `StatBlockText` parsers into a `Creature`;
  anything it can't read is kept as ability text and reported. `StatBlockImport` plans the import: one
  custom creature per block, placed in the variant whose label names the block's subtier.
- **Pasted artwork.** A `CustomArt` record points a creature key at an image file in the `ArtStore`
  (`Application Support/Turnkeeper/Art/`); `library.json` never holds image bytes. Images are downscaled to
  2048 px (`PreparedImage`) and saved as JPEG, or PNG with transparency. A new image gets a new file; files
  no live record points to are swept at launch. `LibraryPackage.images` carries the bytes of the packaged
  records' files, written to the store before the library is merged. `AppModel.entry` swaps pasted art in as
  `Pasted/<file>` paths, which `AppModel.artURL` resolves to the store, so every view and the player view
  show it; the card back is cleared so the drawn back frames it.
- **Shared creature library.** `SharedCreatureStore` keeps custom creatures and pasted art in Tabletop Kit's
  `SharedLibrary`, moved in once at launch with the PDF art library (`SharedLibraryOpening`). `Library` stays the
  model the app edits: saving pushes changed rows, then pulls, and `library.json` keeps only deletions, which
  sharing carries to other devices. If the shared library can't be written, `library.json` keeps everything. The
  row's name and size win over the stat block's and are written back. Only deletions the store recorded since this
  app's saved position remove a creature from encounters, so another build's separate library can't empty them. A
  record this version can't decode is left untouched. Pasted art lives in the store's `Custom` folder; the launch
  sweep only touches the app's `Art` folder, which holds handouts once moved.
  A build outside the App Group (ad hoc) shares the signed app's container, so it skips the move and keeps using
  the app's own library; moving would strand the creatures in a folder the signed app never reads.
- **Handouts.** `Handout` records (scenario, name, image file) store their image in the same `ArtStore`
  and travel in packages the same way. `PlayerDisplay` shows either a handout or, while the player screen is
  on, the fight. A copy (`Library.copyHandout(_:to:)`, R3.5f) is a new record that names the same image file: the
  sweep keeps a file while any live handout names it, a new image always gets a new file, and each record sends its
  own copy to iCloud. `Library.copyScenario(_:to:)` (R3.5g) gathers what `exporting(_:)` would put in a file, saves
  each record under a new ID, and points the subsystem cards' pictures at the copied handouts. Other IDs inside an
  encounter stay, as they only have to be unique within it.
- **System paste buttons.** Pasting uses SwiftUI's `PasteButton`, which reads the pasteboard without iOS's
  Allow Paste prompt. It always sits in the page, never in a toolbar: iOS ignores a paste button it can't see
  in full, and iOS 27 hands a toolbar's paste button the clipboard's types but refuses their contents
  (`PBErrorDomain` 13, "Operation not authorized"), which broke pasting art from a battle card's toolbar
  (`ArtworkPasteButton` is under the card now).
- **Notes.** `CreatureNote` records (scenario, creature key, text) merge one note at a time, so editing
  one mid-fight never makes a conflict copy of a scenario. Encounter notes are `Encounter.notes`, edited in
  both places; the old per-session scratch notes are gone (old sessions still load).
- **Lenient loading.** `Library` decodes each kind of record as a lossy array, so older libraries and
  unreadable records don't stop the rest from loading. Record fields added later decode with defaults.
- **Variants.** An encounter keeps one `EncounterVariant` (slots and events) per scenario variant label.
  `CombatSetup` turns a variant and a party into the opening `CombatState`.
- **Merging.** `LibraryMerger` compares each record with the other device's copy. If one side's version is
  among the other's shared versions, only the other side changed it, and that change wins. If both changed,
  the newer one wins, and for scenarios and encounters the other is kept as a "(conflict copy)". The copy's ID
  is derived from the record and the losing version (`conflictCopyID(of:)`), so both devices make the same
  copy. The merged record keeps both sides' shared versions, plus the losing version, which it replaces.
  Deletions merge like any change.
- **The difficulty last run** is read from the scenario's most recently changed fight
  (`Library.lastRunVariantLabel(in:)`), so starting a fight doesn't edit the scenario. `Scenario.lastVariantLabel`
  is only a fallback for libraries from before.
- **Party members.** `Library.save(_: Party)` stamps `PartyMember.modifiedAt` on each member that changed
  and records removed members in `Party.removedMembers`. When both sides changed a party,
  `Party.merging(newer:older:)` keeps the newer party's name, level and order, takes each member's later
  version, keeps members added on either side, and leaves out members removed after their last edit. The
  later-fetched Demiplane sheet wins when both versions are linked, so an unlink isn't undone.
  Members saved before stamping read as `.distantPast`.
- **Files.** `LibraryPackage` is the `.turnkeeper` file (UTType `io.github.scooper4711.turnkeeper.library`).
  The type conforms to `public.data` and `public.content`, not to JSON (R1.2c): a type that is text gets a thumbnail
  of its first lines from Finder and Files in place of its icon. The Mac app declares
  `Resources/DocumentIcon.icns` for it (`CFBundleTypeIconFile`, `UTTypeIconFile`), drawn by `make icon`
  (`scripts/icon`), which also draws the app icons.
- **Export picker** (R1.2a). `ExportSelection` is what's checked in one campaign: the IDs of scenarios,
  encounters, handouts and parties. `include` and `exclude` keep it whole (a scenario with its contents, an
  encounter or handout with its scenario), so the dialog only draws it. `Library.exporting(_:)` builds the part
  of the library it names, live records only, with the custom creatures, art and notes they use, and no fights.
  `ExportSheet` shows the lines, and presents the file exporter itself, over the sheet: the sheet closes when the
  file is saved and stays when the save is canceled.
- **Art carried in a file** (R1.2b). `AppModel.exportDocument(for:)` asks the art library for the portrait of each
  creature in the package that has no pasted art (`Library.creatureKeysWithoutPastedArt`), encodes it
  (`PreparedImage(picture:)`) and adds it with `LibraryPackage.add(_:image:)` as a `CustomArt` record made by
  `CustomArt.carried`. The record exists only in the file. Its ID comes from the art's ID in the art library and
  the creature's key, and its `modifiedAt` is a fixed time long ago (`carriedDate`), so the merger's ordinary
  rules give R1.2b's three promises with no rule of their own. Drawing is asynchronous, so the dialog shows a
  spinner in place of Export… until the file is ready.
  On import, `Library.replaceArt(withThatOf:)` runs after the merge and marks deleted every other live art record
  of each creature the file brought art for, which is what `Library.save(_:)` does for a paste; the shared library
  deletes the picture with its record. It skips a creature whose art from the file is deleted on this device.
  `LibraryPackage.compressingImages()` then stores every PNG in the package as HEIC (ImageIO writes HEIC with
  alpha, and can't write WebP) and renames it in the package's art and handout records; the library's own records
  keep their PNG. It runs off the main actor. In one real export 11 MB of PNG became 1.7 MB.
- **iCloud sync** (R1.3). `CampaignSync` is a `SyncZoneHandler` on tabletop-kit's `CKSyncEngine`, beside `LibrarySync`,
  which syncs the shared library, in the suite's container `iCloud.io.github.scooper4711.tableside`, private database.
  - *Records.* One zone, `Turnkeeper`, with one CloudKit record per library record, named `<kind>-<UUID>`, of the
    types `TurnkeeperCampaign`, `TurnkeeperParty`, `TurnkeeperScenario`, `TurnkeeperEncounter`, `TurnkeeperSession`,
    `TurnkeeperHandout` and `TurnkeeperCreatureNote`. Fields: `format` (Int64), `payload` (the record's JSON) or
    `payloadAsset` past 512 KB, and for handouts `imageName` and `image`. Deletions are tombstones, saved like any
    change. These types must be deployed to Production in the CloudKit Console before a release.
  - *What to send.* `campaign-sync-state.json`, beside `library.json`, holds each record's system fields and the
    digest of the last version both sides agreed on. The digest leaves out `modifiedAt` and the shared versions. A
    record whose digest differs is sent, so receiving a record never echoes it.
  - *Merging.* `LibraryMerger.mergeSynced` uses that version as the base, as `sharedVersions` caps at 32 and constant
    syncing would pass it. Only one side moved: that side wins. Both moved: the rules above. Same content: no conflict
    however it is stamped, because every device strips a deleted custom creature from its encounters on its own.
    With no base, on a first sync, `sharedVersions` decides.
  - *Held records.* The version of the fight on screen and a record in a later `format` are kept in the state and
    not sent over; `releaseHeldRecords()` applies them when they can be.
  - *Starting.* `AppModel.startCloudSync()` runs after the move to the shared library, and only when the build's
    `Info.plist` names the container: CloudKit stops an app that opens a container without the entitlement. Simulator
    scripts empty `TABLESIDE_SYNC_CONTAINER` for that reason, and demos have no library file, so they never sync.

## UI
- **Themes.** `BoardTheme` defines a Pathfinder look (parchment and red) and a Starfinder look (teal,
  neon cyan and a starfield). Magnet colors are shared by both.
- **Board.** The left half holds the ladder, the bench and event tiles.
  The ladder is a scroll view, so strips use `SwipeableStrip`: a sideways `DragGesture` (ignored when the
  drag starts more vertical than sideways, so scrolling and `.draggable` still work) that slides the strip
  over a colored action and fires it past a threshold. On the Mac a drag gesture only follows a click and drag,
  and a two-finger trackpad swipe arrives as scroll events, so `TrackpadSwipeCatcher`, an `NSView` behind the
  strip that takes no clicks, reads the window's scroll events with a local monitor. `TrackpadSwipeTracker`
  (TurnkeeperKit) decides: a gesture that begins over the strip and moves more sideways than up and down slides
  it the same way, and its events and the coasting after it are kept from the ladder; anything else scrolls.
- **Adding a creature** (R4.8a). The Add menu's Creature opens `BestiaryBrowser` as `BoardSheet.creature`, the
  browser the planner uses, with a Joins as picker that only the board passes (`joiningSide`). `BoardController.addCreature` looks the key up and calls `CombatState.addCreature`
  (TurnkeeperKit, tested), which names and numbers the combatant and appends it to the order. It goes through
  `change`, so it is saved, undoable and reaches the player screen like any other edit.
- **The ladder alone** (R1.1a). `BoardArrangement` (TurnkeeperKit, tested) decides from the board's size:
  `sideBySide`, or `ladderOnly` below 760 pt of width or 480 pt of height, and whether the turn buttons get a
  bar of their own (`hasTurnBar`). `BoardContent` then shows `CompactTopBar`, the ladder and
  `CompactTurnButtons`, and sets the `isCompactBoard` environment value, which `MagnetTile` (a tap opens
  `BoardSheet.card`), `TileMenu` (Show Card) and `BeginCombatButton` read.
  `CompactCardSheet` shows `BoardCard` and the notes, which `CardPanel` shows too; `BoardNotes` gives both
  their bindings. Closing the sheet clears `pinnedID`. `LadderView` puts the voice button and the bench beside
  the strips when the vertical size class is compact.
- **Sheets on an iPhone** (R1.1b). `sheetFrame(minWidth:minHeight:)` gives a sheet its minimum size on the Mac
  and the iPad and none in a compact width, where a minimum wider than the screen pushed content off both
  edges. `fittedSheet()` measures a short sheet and sets a height detent to match, or on an iPhone on its
  side lets it scroll. Rows that may not fit use `ViewThatFits` with a stacked second choice; the row's
  buttons are `fixedSize` in the first, since a form row would otherwise wrap their titles and call it a fit.
- **Player names.** `PartyMember.playerName` and `notes` are blank in libraries saved before them.
  `CombatSetup` copies the player's name onto the PC's `Combatant.playerName`, so a fight keeps the name it
  started with. `MagnetTile` adds it after the character's name while `PlayerNamesToggle`'s `@AppStorage` key
  `showsPlayerNames` is on; `PlayerScreenLine` takes only `name`.
- **Delay.** `Combatant.isDelaying` keeps a delaying strip in `CombatState.order`. `TurnAdvancer.next`
  skips delaying strips and takes `actingNow`, the GM's answer about `delayedStripsAhead`, which
  `BoardController` asks for (an alert for one, a sheet for several) before passing the turn.
  The right half holds the battle card and notes.
- **Battle cards.** `StatBlockPresenter` (in the Kit) produces adjusted values with breakdowns: the
  template adds an untyped ±2, conditions add their typed penalties, and the first damage instance of a
  Strike or ability takes the template's damage change.
  Tabletop Kit's `BattleCard` and `CardBack` render them, with the UI art in `Generated/CardArt` passed as the
  `cardArt` environment value (the root view, the player display and card snapshots).
- **Interactive cards.** `CreatureBattleCard` wraps Tabletop Kit's `InteractiveBattleCard`, with
  `CreatureCardBack` (the kit's `CardBack` around its `ArtPicture`) as the back. `battleCardEnvironment(_:)`
  sets what cards take from the app: the glossary, the card UI art, and an `ArtPictureLoader` that calls
  `AppModel.artPicture(for:maxPixels:)`. The root view and `CreaturePreview` apply
  `battleCardFullScreenHost()`, so a Mac card fills its window or sheet. The board's card is keyed by
  combatant (`.id`), so a new turn starts it on its front. Condition tags and `ConditionLabel` are the kit's;
  the strip chips use the same `ConditionLabel`.
- **Player screen.** `CombatState.playerScreen(maxHitPoints:)` (tested) builds a `PlayerScreenFight`: the
  ladder as `PlayerScreenLine`s with a `HealthEstimate` (Tabletop Kit) for enemies, and the acting
  combatant's creature key. `BoardView` pushes `BoardController.playerScreen` to `PlayerDisplay.fight` on
  every change and clears it when the board closes. `PlayerScreenToggle` sets
  `PlayerDisplay.isPlayerScreenOn`: on the Mac it opens or dismisses the Players window (whose appearing
  and disappearing set it too); on the iPad without a second screen it presents `PlayerScreen` in a
  `fullScreenCover`. `PlayerScreen`, the root of the external-display scene and the Players window, uses
  the app's own `AppModel` and lays the order and art side by side, or stacked when taller than wide.
  Its strips (`PlayerStrip`) draw through the skin as the board's `MagnetTile` does: `skinFace(.strip` or
  `.stripCurrent`, tinted by `stripTint`), `PlateNameStyle`, the health estimate in `skinNumberBox`, and
  `PadBackground` behind them. `TableViewer` puts the skin of the fight's game (from its card backs) on a following
  device's screen.
  `PlayerScreenPicture.png(of:model:)` draws the player screen with `ImageRenderer` at 1600 by 900: a
  `PlayerScreenPage` (`PadBackground`, the caption, `PlayerScreenLayout`) in the board's skin. A rendering runs no
  `.task`, so the acting combatant's art is loaded first (`AppModel.artPicture`) and drawn in the card back as an
  image, not through `ArtPicture`. `PlayerScreenPictureItems` adds Copy (through `AppModel.pasteboard`, an
  `ImagePasteboard`: the system clipboard in the app, `InMemoryImagePasteboard` in the demo and UI tests, since the CI
  Macs have no clipboard) and, on iOS, a `ShareLink` of a `Transferable` that draws the picture when a destination is
  picked. A Debug demo also writes the copy to its temporary folder, as `player-screen.png`, to look at.
  `PlayerScreenLine.conditions` are the combatant's conditions without custom reminders
  (`AppliedCondition.isShownToPlayers`), drawn by `ConditionChipRow`, the board's chips without their button. They
  travel to followers as `TableLine.conditions`, optional: a follower from before ignores the key, and a host from
  before sends none. So it needs no new `TableProtocolVersion`.
- **Glossary links.** `BestiaryStore.glossaryEntry(_:)` loads `glossary.json` on first use. Linked words are
  `CardSegment.link` runs, drawn as `Text` links (`tabletop-glossary:<id>`) with a dotted underline in the
  card's ink. `CardLineView` handles the link with an `OpenURLAction` and shows a `GlossaryPopover`
  anchored to the line; the popover's own lines do the same one level deeper. The `glossaryDepth`
  environment value stops links at two levels, and without a glossary in the environment (snapshots) links
  are plain text. Text of the creature's own embedded entries (Strike effects) is adjusted for the template
  and conditions; other entries are shown as written.
- **Card and notes split.** `SplitLayout` (in the Kit, tested) keeps the three panes as fractions of the
  height, with minimums, collapsing and a hidden creature-notes pane whose share is kept. `PaneStack` draws
  it with drag grips; the layout is saved per device in user defaults, not synced. A drag is measured in the stack,
  which doesn't move, and only moves the two panes beside the grip: collapsing, and saving, wait for its end.
- **Fonts.** Roboto Condensed and Roboto, converted from the pf2e system's woff2 files, plus Paizo's
  Pathfinder-Icons font for the action icons, which `make bestiary` copies unaltered from the private `Artwork`
  submodule (Tabletop Kit's `ActionIcons` maps costs to its code points).
- **Condition icons.** The game-icons.net SVGs, unaltered but named by condition slug, live in
  `Resources/ConditionIcons` with `CREDITS.md` naming each icon's author. `make bestiary` renders them with
  `sips` to `Generated/Conditions/<slug>.png`, which the palette shows.
- **About.** Tabletop Kit's `AppNotices`: `AboutCommands` on the Mac, an `AboutSheet` from the campaign
  sidebar's More menu on the iPad, both with `AboutInfo.turnkeeper` (`App/About.swift`).
- **Campaign sidebar toolbar** (R1.3a). `CampaignSidebar` shows Add Campaign and one `Menu` (`moreMenu`) for
  the rest. A row of toolbar buttons in a narrow sidebar is cut off without an overflow menu on the Mac, so
  only two items share the toolbar. The menu's label turns to `exclamationmark.circle` and carries a badge
  while art PDFs are missing.
- **No campaign yet** (R1.3a1). `NoCampaignView` is `PlannerDetail`'s empty page while the library has no campaign, and
  a row of the Campaigns list where the split view shows one column. The content column is blank while no campaign is
  selected: an iPad mini held upright opens without it. `PlannerView` reads the size class for the row: inside the
  split view, a narrow column is compact on an iPad too. A row rather than an overlay, so that large text scrolls and
  never covers People.
- **Library sheets and File menu** (R1.3b). The sheets for a new campaign, creature art and About
  (`LibrarySheet`), the import picker and the export picker are presented by `RootView`, from
  `AppModel.librarySheet`, `isImportingLibrary` and `exportSelection` (`beginExport(of:in:)`), so they open with
  the sidebar hidden or a fight on screen. The planner's context menus and `LibraryCommands` (the File menu, on
  both platforms) set those. Renaming stays in the sidebar, from a campaign's context menu.
- **Names with pasted art** (R3.5c1). `CustomArt` has `subjectName` and `subjectSize`, the keys Tabletop Kit's
  `ArtSubjectLabel` reads from the shared library's record. `Library.labelArtSubjects(_:)` fills them for live art
  whose subject is neither a custom creature nor a character, from a lookup the app gives (the bestiary), and
  stamps the art as changed only when they differ. `AppModel.labelArtSubjects()` runs it after a paste and each
  time the shared library is read (`followSharedLibrary`), which covers launch and art from Field Guide.
- **Open in Pawn Shop** (R3.9; the link is the Mac's). `PawnTally` (`TurnkeeperKit/Library`) builds Tabletop Kit's
  `PawnSheetRequest` from encounters, the difficulty labels and a resolver from a creature key to its name and pawn
  ID: it sums a fight's slots by pawn (the pawn ID, else the creature key), keeps the largest count across fights
  and the order of first appearance. `AppModel+PawnShop` gives the resolver (`matchedArt(for:).portrait` for a
  bestiary creature, or `SharedLibrary.pawnID(forSubject:)` when it has pasted art or is a custom one) and opens
  the request's link with
  `WorkspaceLauncher`. `canOpenInPawnShop` is stored, asked of `WorkspaceLauncher.canOpen` whenever the app becomes
  active (`NSApplication.didBecomeActiveNotification`, which also follows launch), so rows don't ask Launch Services
  as they draw. `OpenInPawnShopMenu` is the item in
  `ScenarioRows`' context menus: a submenu when `shownVariantLabels(of:)` has several labels.

## Character import
- **Share Pawn Sheet** (R3.9.5, R3.9.6; iPad and iPhone). `PawnSheetMenu` (`TurnkeeperUI/Planning`) is the menu
  both platforms share: the item or the submenu of difficulties, generic over the control that hands a sheet over.
  `OpenInPawnShopMenu` fills it with a button that opens the link, `SharePawnSheetMenu` with one that calls
  `AppModel.sharePawnSheet`: it builds the request, has `PawnSheetShareFile` (`TurnkeeperKit/Library`) write the
  kit's `sheetFile` into a folder of its own inside the temporary one, with the reader's version
  (`PawnExtractor.version`), and shows the share sheet with `ShareSheet` (`UIActivityViewController`, in the middle
  of the app's window, since the menu item is gone by then). So the pawns are counted and the file is written when
  the item is chosen, not as menus draw.
  - The share sheet gets the file's URL itself. A `ShareLink` of a `Transferable` that promised the file was tried
    first: the sheet then offered Copy and Save to Files but no app, so Pawn Shop couldn't be chosen.
  - `ios/Info.plist` imports Pawn Shop's type `io.github.scooper4711.pawnsheet` as Pawn Shop declares it.
  - A share sheet was chosen over a second link because SwiftUI's document apps can't open a document from code on
    iOS, while the system already hands a shared file to the app that owns its type.
  - `PawnSheetUITests` opens the share sheet from an encounter's menu. Its second test goes on into Pawn Shop and
    runs only with `TEST_RUNNER_PAWN_SHOP_HANDOFF=1`, on a simulator that has Pawn Shop too.

## Sharing the player screen (R9)
- **Protocol** (TurnkeeperKit, tested over real loopback connections). Network.framework TCP, found by Bonjour
  (`_turnkeeper-table._tcp`), each message a 4-byte length and JSON (`MessageFraming`), on a `MessageChannel`, with
  a 4-digit `PairingCode`. It is a stream from one device to many: `TableMessage` is `join(code, name, version)`,
  `welcome` or `refused`, then `snapshot` from the sharing device whenever the player screen changes, and
  `needArt(id)` answered by `art(id, image)`.
- **What is sent.** A `TableSnapshot` is whole, never a change: `waiting`, a `handout` (name and art ID) or a
  `fight` of `TableLine`s, each a `PlayerScreenLine` without its creature key plus a `TableCard` (name, game,
  traits, art ID), which is all Tabletop Kit's `CardBack` needs, or a `subsystem`, its `PlayerScreenSubsystem`.
  Snapshots are numbered, and a follower drops one older than it has, since a newcomer's first snapshot can cross
  one being published. `TableHost` welcomes a newcomer before adding it to the followers, since a follower takes
  anything before the `welcome` for a broken connection.
- **Versions.** A follower can't decode content newer than itself, so `join` names its `TableProtocolVersion` (2;
  a join without one is 1) and `TableHost` sends each follower every snapshot as `Content.downgraded(for:)` its
  version: below 2, a `subsystem` goes as `waiting`, under the same number. Any later change to what is sent that
  an older follower can't decode (a kind of content, a required field, an enum case) needs a new version and its
  downgrade.
- **`TableHost`** keeps a channel per follower (the `Followers` actor), sends each newcomer the latest
  snapshot, refuses a wrong code after a second's wait and a 25th follower, accepts messages of at most 64 KB,
  and answers `needArt` only for art IDs in the latest snapshot (`Content.artIDs`): an ID is an art path on the
  sharing device, so anything else could name another file. `TableFollower` is one connection; it throws
  `TableError.refused` or `connectionLost` when it ends.
- **Sharing device.** `TableSharing` (a singleton, like `PlayerDisplay`) owns the host. `PlayerDisplay` calls
  `refresh()` when its fight, subsystem or handout changes, which gives `TableHost.show` the content built from them
  (one task sends what `show` is given, in order and skipping to the newest; a task per change would race): the
  handout, else the fight, else the subsystem, whether or not this device's own Player Screen is on. Art is the file
  itself for pasted art and handouts, else `artPicture` at 1024 px as a PNG, which keeps a pawn's cut-out edges. iOS
  closes a listener in the background, so the app restarts it on becoming active again. The code is made once and
  kept in user defaults.
- **Following device.** `TableFollowing` runs a loop: connect to the table's Bonjour service by name
  (`TablePeer.endpoint`, so no browsing is needed to go back), follow until the connection ends, then wait
  `ReconnectDelay` (0.5 s doubling to 5 s) and try again; a refusal stops it. Becoming active again
  (`returnedToForeground`) makes a new connection at once, which brings the current snapshot. Art is kept in
  memory by ID, asked for once however many views want it, and never written to disk; views key on
  `connections` so art that failed while reconnecting is asked for again.
- **Not found (R9.9).** `NetworkWait` counts ten seconds, for the announcement in `TableSharing` (`AdvertisedName`
  ends it) and for the first table in `FollowTableSheet`. The system has no way to ask for the local network
  permission, and a listener whose announcement is held back is still ready without an error, so the time is the
  only sign. On an iPhone or iPad it counts only while the app is active, since the system's own question may be in
  front. `--no-local-network` announces no table and finds none,
  for UI tests.
- **Views.** `TableShareSheet` and `FollowTableSheet` are library sheets. `TableViewer` is an overlay on
  `RootView`, so nothing under it is closed. It draws `PlayerScreenLayout`, now generic over where its art
  comes from and able to report a tapped strip (`LocalPlayerScreen` is this device's own), with card backs
  whose `ArtPicture`s load through a loader that asks `TableFollowing`; a subsystem it draws with
  `SubsystemPlayerScreen`. It keeps the screen awake.
- **For tests.** `--share-table <code>` shares from launch and `--follow-table <name|self> <code>` follows from
  launch; `--demo-art` gives the demo's creatures drawn stand-in art (`DemoArt`), kept as pasted art.
  `SharingUITests` follow the app's own table on one device; `scripts/sharing-check.sh` runs an iPad sharing
  and an iPhone following in two simulators and saves pictures of both, through a turn and through a change
  made while the iPhone had another app in front.
- **Try the Demo (R1.3a2).** `ShownLibrary` has the GM's own `AppModel` and, while it is open, the demo's; the root view
  takes the one shown and has its identity, so no selection or open sheet crosses over. Scene phases, quitting and
  files opened from outside always go to the own model, which stays alive. The demo's has no file, `sharedCreatures`,
  `creatureArt` or `librarySync`, so nothing in the features asks "is this the demo?"; `DemoLibrary.tour` gives it
  stand-ins: `DemoNetwork` for Demiplane and covers (always fails), `PaizoOrganizedPlayAccount.demo()` (signed in, in
  memory) and `DemoReportPage`. Its pictures are in a temporary folder that goes when it is left.
  - The made-up content and `DemoOptions` are in `DemoContent`, a package target with tests that knows nothing of
    `AppModel`. The launch arguments fill the same options (`DemoOptions(arguments:)`), for the UI tests.
  - Tests: `ShownLibraryTests` (the own library's files are byte for byte the same, the background reaches the own
    model, the demo has nothing that saves or sends), `DemoContentTests`, `TryDemoUITests`.
- **Store screenshots.** `--demo scenario` puts every kind of encounter in one scenario (`DemoSubsystems.addAll`),
  and `--store-art <folder>` (`DemoStoreArt`) gives the demo's creatures and four influence guests
  (`DemoSubsystems+Store`) pictures named after them, and makes the parties Table Buddy pregens with their
  portraits. The art is Community Use art only (`scripts/store/art.txt`), prepared by `scripts/store/prepare-art.sh`
  and never committed. `StoreScreenshots` takes ten shots a device for `scripts/store-screenshots.sh`;
  `scripts/store-screenshots-mac.sh` takes the Mac's ten, its player screen being the Players window.

## Victory Point subsystems (R10)
- **Stored model** (`TurnkeeperKit/Subsystems`). `Encounter.subsystemKind` says which subsystem an encounter is (nil
  for a fight). `EncounterVariant.subsystem` is the `SubsystemPlan` at that difficulty: its targets (obstacles, NPCs
  or research checks, with their `CheckOption`s and goals), its `PointTrack`s (a party's, an opposition's or
  Awareness, each with an end point and thresholds), the round limit and length, the Victory Point `OutcomeTable`,
  and what one kind needs (`ChaseSettings`, `Objective`s, `EdgePoint`s, an NPC's `NPCDetails`, an infiltration
  target's `InfiltrationDetails`). `Encounter.plan(_:)` gives a variant's plan, or `SubsystemPlan.starting(kind)` when
  it has none of the encounter's type. The whole model for all five kinds came at once, so the later kinds add rules
  and screens but no stored fields.
- **Runs.** `CombatSession.subsystem` is a `SubsystemRun`, a value like `CombatState` (whose `state` then stays
  empty): its own copy of the plan, the round (0 until begun), `Participant`s, a log of `TurnRecord`s from which
  "has acted this round" is worked out, `PointTally`s by `PointPlace` (a track, a target, or a target for one
  player), and what is revealed, reached, resolved and active. `add(_:at:)` never takes points below 0 and returns
  what it really added. `SubsystemSetup.run(for:kind:party:)` builds the opening run: seated members first, every
  total at its start, every target revealed except a chase's.
- **No sets.** Stored subsystem types hold arrays, never a `Set` or a `Dictionary` keyed by anything but strings,
  whose JSON order varies between runs and would change a record's content digest.
- **Missing fields.** Every stored subsystem type with a defaulted field decodes it with
  `KeyedDecodingContainer.decode(_:or:)`, so a record saved before a field existed reads it as its default instead
  of failing (and the session being dropped). A field added later does the same.
- **Rules.** `SubsystemAdvancer` (pure, like `TurnAdvancer`) begins a run, records a `TurnRequest`, starts the next
  round (passing first for players the GM chose; at the round limit the round stays, the run stores
  `hasReachedRoundLimit`, and Next Round then changes nothing until the GM raises the limit) and applies the GM's
  adjustments. `SubsystemRun.ending` is the kind's ending or, failing that, `.outOfRounds`. Each kind's
  `SubsystemRules` says what a turn changes, what the edges of a round do and when its state has ended it;
  `VictoryPointRules` applies the plan's `OutcomeTable` to the party's total and the
  opposition's. After every change the advancer settles: each threshold of a total or an NPC is announced once when
  met and forgotten when no longer met, and a run that has just ended gets one `.ended` notice. `preview` labels the
  outcome buttons ("+2", "+1 Rival").
- **Chases.** `ChaseRules` keeps positions as indexes into the plan's obstacles (their count is past the last). A
  turn goes to the party's `currentObstacle`: +2, +1, 0, −1, a turn without a check's points, −1 for a pass. Reaching
  the obstacle's goal (none counts as 1) marks it resolved, moves the party on and reveals the next; extra points
  stay behind. The NPC side moves one obstacle after spending that obstacle's `opponentRounds` there: at the start
  of each round when it is pursued (Chase Down, round 1 included), at the end when it pursues (Run Away), following
  "the pursued act first", never past the last obstacle. `ending(of:)` judges caught and escaped by the positions,
  and by `hasEscapedByLead`: a lead of `escapeLead` is judged only at the end of a round, so `endOfRound` stores it
  and only the GM's moves of either side clear it. A run that the end of a round has just ended stays in that round;
  `hasEndedRound` keeps that round's end (passes, the kind's end of round, its events) from running again when the
  GM goes on, after Keep Going or a raised round limit. An ending that turns into another is announced again.
  Points the GM adds by hand overcome an obstacle as a turn does (`SubsystemRules.afterAdjust`). Three rounds at one
  obstacle give a `.hint`. `SubsystemAdvancer.moveParty(to:in:)` and `moveOpponent(by:in:)` are
  the GM's moves; `playerScreen.path` shows where both sides are. On the board, `ChasePath` shows the party's
  obstacle as a full `TargetCard` with a Pass button, and the others one line each with a menu (Move the Party
  Here, Reveal to Players); `chaseStanding` heads it with − and + for the NPC side. Ending a round early offers
  Pass for Them (−1 each) or Next Round Anyway (no turns). `SubsystemRun.title(of:)` and `isWon(_:)` word the end
  sheet in the party's terms ("Caught them!", "You got away!"). `--demo chase` opens six obstacles on the docks.
  The GM can skip an obstacle (`SubsystemRun.skipped`), such as the other of two ways around: both sides pass over
  it, the NPC side spends no round on it, and `chaseStep(at:)` counts only the obstacles not skipped for the
  standing, the lead, the endings and the player screen's path, which leaves skipped ones out. The app supports the
  GM rather than playing the scenario: a quarry that reaches the end shows the end sheet, and Keep Going plays on.
- **Influence.** `InfluenceRules`: Influence gives the chosen NPC +2, +1, 0 or −1 (`.target(npc)`); Discover
  changes no points but is logged, so the player has acted. `discoveries(for:)` (2, 1, 0, and 1 false on a critical
  failure, `isFalseLead`) and `bestUndiscoveredCheck` (the lowest DC not yet revealed) give the GM what to reveal; the
  GM reveals it. Thresholds are each NPC's own; only the round limit ends it. The player screen lists every NPC, with
  only the Influence skills and facts revealed. Any target can have a picture (`pictureHandoutID`): a handout of the
  scenario, which already syncs, exports and reaches the players.
- **Influence board.** `NPCCard`: the picture (a handout's image, `AppModel.picturePath(handoutID:)`), the stat
  block, `NPCPoints` (a bar to the highest threshold and each threshold, lit once reached), `NPCDiscoverables` (each
  Influence skill and fact with an eye the GM taps to show or hide it), Influence (`OutcomeButtons`) and Discover
  (`DiscoverButtons`) results, and after a Discover a `DiscoveryBanner` ("Reveal 1", or a false lead) that offers the
  best skill left only on a success. More › Change Round Limit… edits the run's limit for every kind. The player
  screen's items carry their picture's art path (`playerScreen(picturePath:)`), listed in `Content.artIDs`, so a
  follower fetches it as it does a handout's; `SubsystemPlayerScreen` draws it large above the card.
- **Infiltration.** `InfiltrationRules`: +2 or +1 Infiltration Points to the player (`.targetFor`) on an
  individual obstacle or the pool (`.target`) on a group one; a failure +1 Awareness, a critical failure +2, and +1
  at the end of each round. `InfiltrationProgress` works out, from the points alone, what each player has overcome
  and the objective they are on (the first whose count is below its `obstaclesNeeded`), and `canAct`; the run is
  infiltrated when every player at the table is through the last objective, discovered when Awareness reaches its
  end point. On the board, `InfiltrationBoard` groups the cards by objective (the selected player's open), each
  `InfiltrationCard` shows the pool's bar or the selected player's own, `PlayerMarks` checks off who has overcome an
  individual obstacle, and the results are disabled with the reason (`whyNot`) for a player who can't work on it. The
  players column shows each player's objective (`boardNote`). The player screen notes each player's objective, shows
  the current objectives' obstacles, marks on individual ones and the pool on group ones.
- **Research.** `ResearchRules`: a study gives the topic (a card) +2, +1, 0 or −1, never past its Maximum RP
  (`goal`), and the same to the total (the party track). A topic's own `thresholds` are announced as reached and are
  what the players learn (`uncovered(of:)`); a topic shows on the player screen once studied or shown, with only those.
  Research has no rounds: setup starts it at round 1, `hasActed` is false, the board (`ResearchCard`) has no Begin or
  Next Round and its subtitle is the total (`boardSubtitle`). Run asks to open the encounter's research in progress at
  another difficulty (`Library.researchInProgress`).
- **Overcome lines.** `CheckOptionParser` splits a printed line at each "DC <number>": the skills run to the first
  " to " or " (", without "check" or "save", and the rest is the note. A line without a DC is one option. A line
  with skills before its first DC ("Thievery DC 20, Athletics (DC 15) to climb") is split at commas and semicolons
  instead, one DC per piece; a line that can't be split that way is kept whole, with no DC.
- **Gauges.** `PointGauge` is how far along something with an end is, its points out of a total: toward an
  obstacle's or a research check's goal (a player's own on an individual obstacle), an NPC's highest threshold or a
  total's end point, with its thresholds as marks. A total that counts down is out of its start, so its bar drains.
  Its `warning` says which end turns the bar red.
- **Player screen.** `SubsystemRun.playerScreen` builds `PlayerScreenSubsystem`: the round, the players at the table
  and who has acted (no player names), the totals shown, and the revealed targets with their checks (DCs only when
  shown, taken out of a kept-whole line's words too; an NPC's only once discovered) and gauges (only when points are
  shown). Marks, GM notes and thresholds' notes never go to the players. `SubsystemPlayerScreen` draws it in the
  same two halves as the fight's (`PlayerScreenHalves`), with the GM's `PointBar`; `RoundTitle` words the round for
  both screens.
- **Layout.** `SubsystemArrangement` puts the players beside the cards from 600 points of width, in a column of 30%
  between 220 and 320 points, and above them below that.
- **Board.** `RootView` shows `SubsystemBoardView` for a session with a run, else the fight's `BoardView`.
  `SubsystemController` mirrors `BoardController`: every change goes through it, to be saved and kept for undo
  (100 runs). It holds the notices, shown one at a time in one sheet, then the ending. What the board says that
  needs no view is in the Kit (`SubsystemRun+Board`): whose turn a `TurnSelection` stands for, the round's title,
  the order the players are listed in and the warning before ending a round early. `PointBar` is the one view that
  draws a `PointGauge`; tapping it shows − and +.
  The board sets `PlayerDisplay.subsystem` as it changes and clears it on closing, and has the fight board's Player
  Screen toggle and Share with Players.
- **Sessions.** `Library.unfinishedSession` passes over a session that no longer `matches` its encounter's type, so
  Run starts a new one. Reset on an old one's board uses the encounter's plan, or the run's own type when the
  encounter has become a fight. `Encounter.canRun(with:)` keeps a subsystem from starting without players.
- **A fight's plan changed in setup.** `AppModel.open` builds what the plan and party would give now and asks
  `CombatSession.isFightOutdated`, which compares the two setups and their dates: the creatures and events with
  the encounter's (`CombatState.hasSamePlan`), the characters with the party's (`hasSameCharacters`). Nothing
  about it is saved: a flag for "changed on the board" that one edit forgot to set would lose a setup silently, while
  a wrong comparison only asks once too often or opens the old fight. Keep This Fight stamps the session
  (`Library.keepSetup`), so it is newer than the plan.
- **Planner.** `AddEncounterMenu` adds a fight or one of `SubsystemKind.available`; a kind joins that list with its
  planner. `PlannerDetail` picks `SubsystemEditorView` for an encounter with a type. Both editors share
  `EncounterRunControls`: the details, the difficulty and party (`RunSelection`) and Run or Resume. Every plan edit
  goes through `AppModel.editPlan`, which drops one that changes nothing and otherwise, like a fight's edits, asks
  before ending a run in progress. A change to only what the players see doesn't ask: the run takes it over. While a
  run is in progress a `PlanTextField` keeps what is typed until the GM leaves the field, so the question doesn't come
  at the first key. Run builds a run that was never begun again when it `isOutdated`: its encounter or party was saved
  since, or the party is another. A run the GM changed on the board before Begin (`isAdjusted`) is in progress like a
  begun one, so it is kept; undoing the change or Reset clears that. The views get the plan and that one way to change it as a `PlanEditing`, and
  find totals by role, since a plan not yet saved gets new IDs each time it is read. The rules of editing are in the
  Kit (`SubsystemPlan+Editing`, `SubsystemPlan+VictoryPoints`, `Encounter+Planning`).
- **Rules help.** `SubsystemKind.help` (Kit) holds the steps and what Turnkeeper decides. The book's text is checked
  in as `TurnkeeperUI/Resources/Rules/<game>/<kind>.md`, extracted from Pathfinder's and Starfinder's GM Core under the
  ORC License (`Resources/Licenses/GM Core Rules.md` is the notice) and ending with its source line. It is a small part
  of Markdown, since the glossary's `RulesText` has no headings, tables or sidebars; `RulesPage` (Kit) parses it and
  `RulesPageView` draws it. The apps bundle the folder as `Rules` (`scripts/build-app.sh`, the Xcode project), and
  `RulesLibrary` reads it. `scripts/check-rules-text.py` lists the sentences of pf2e's GM Screen pages, from Field
  Guide's catalog, that a file lacks. `SubsystemRulesButton` presents the sheet itself, apart from the board's own.
- **Demo.** `--demo victory-points` opens a Victory Points encounter in round 1.
- **Formats.** `StoredFormat.required(for:)` puts an encounter that is a subsystem (or holds a plan of one) and a
  session that runs one in format 3, so a version from before the subsystems holds them rather than saving them
  without their plans; every other record is 2, so that version keeps syncing the rest. iCloud sends each record in
  its own format, `library.json` records the newest its records need, and `LibraryPackage` numbers the same formats
  one lower (2 for a file that holds a subsystem, 1 otherwise), so older versions still open other files.
- **New stored values.** A value an older build can't read, such as a new case of a stored enum, raises
  `StoredFormat.current`, and `required(for:)` asks for it only of the records that use it. An older build then
  holds those records in iCloud and asks for an update; a build with `library.json`'s format refuses a later file
  without saving over it. `StoredFormatTests` lists the cases of every Codable enum in TurnkeeperKit and in the kit's
  Bestiary in exhaustive switches, so a new case, or a kit bump that adds one, doesn't compile until it is added there, as a reminder (#189).
- **Creatures' own names.** `EncounterSlot.ownName` is a new field on an existing record, so `StoredFormat` 8
  (`creatureNames`) is asked of an encounter that has one: an older build would otherwise save the encounter without
  it. The cost is that such a build gets no later change to that encounter until it updates. The field is optional and
  nil isn't written, so other encounters keep their bytes and digests. `rename(to:)` is the only way to set it, and
  stores no blank. `CombatSetup` puts the name in `Combatant.name`, which every version reads, so a fight stays in
  format 2.


## Painted boards (R11)
- `Skins/BoardSkin.swift` holds Turnkeeper's catalog: the kit's Parchment and Starship tables with its own `strip` and
  `stripCurrent` faces, the result buttons' icons as extra pieces, and `boardSkin(for:)`, which sets `\.skin`, the
  board theme's ink and the card art from the style in user defaults. The style is the kit's
  `SkinStyleSetting(key: "boardStyle")` (`AppSkins.style`, the old key, so no choice changes), read everywhere with
  `@AppStorage(AppSkins.style)`. The kit's `SkinStylePicker` is in the board's and subsystem's menus and the
  Campaigns ⋯ menu, and `SkinStyleCommands` puts it in the Mac's View menu, each offered when
  `AppModel.offersStyle` (`SkinCatalog.offersStyle(in:)`).
- A strip's tint comes from its magnet through `Skin.stripTint`, and its ink from the face for that tint, so text and
  symbols agree with the paint. `StripShape` repeats the kit's plate geometry for the template border and the lifted
  preview; `plateInset` pads content clear of a hexagon's points.
- `scripts/import-bestiary.sh` copies the skins' art with the kit's `SkinArtImport --with edges,forms,levels` (the
  kit's groups the planner paints with, `SkinTable.withPlanner`) and `skin-pieces.json` into `Generated/SkinArt`. CI
  reads the packs from the `Artwork` submodule.
- The planner (R11.7): `Skins/PlannerSkin.swift` holds its modifiers, after Chronicle Keeper's (`skinnedPage`,
  `neutralSidebar`, `plannerRow`, `plannerListTitle`, `plannerAddRow`, `gameHeader`, `quiet`). The root's
  `boardSkin(for: model.game)` paints the content column; the sidebar gives each game's section its own
  `boardSkin(for:)`. Rows are List rows with a painted `listRowBackground`, so the List keeps selection, context
  menus and VoiceOver. A row's background spans the whole row on the Mac, so an indented row draws its face inside
  it, moved over, on the ground (`plannerRowGround`, the sidebar's neutral gray, else the background face's color),
  which also hides the system's selection beside the plate. Starship rows are `TerminalRow`s
  (`Skins/TerminalRow.swift`), drawn in SwiftUI with the kit's `ElongatedHexagon` and `Scanlines`; `PlannerName` puts the selected row's cursor inside the name's text,
  so it follows the last letter when the name wraps. `CampaignName` sets Pathfinder's campaign names in Cinzel, which
  the import copies from `Resources/Fonts` into `Generated/Fonts` (its license into `Generated/Licenses`); its lines
  are tightened with `lineHeight` on iOS and macOS 26. A Society campaign's icon is its Society's emblem, the
  kit's `SocietyEmblem` (OrganizedPlay's resource bundle, which the Mac build copies into `Contents/Resources`);
  without the bundle the game's symbol stands in. The page's background is the kit's `skinnedPage(bar: .clear)`. The Mac's window toolbar spans all three columns and the
  Campaigns column is neutral, so it isn't painted; on iOS the content column's bar stays clear (a filled one hides
  the large title) in the dark scheme. The detail column and the planner's sheets stay Flat until their phases of #223.

## Society scenario lookup (R12)
- **Catalog.** Tabletop Kit's `OrganizedPlay` library (1.29.0): `WarhornCatalog` behind `AdventureSearching`, which
  returns `PublishedAdventure`s (`title` in Paizo's spelling, `code`, `levelRange`, `coverArt`). The app makes one
  `WarhornCatalog` and keeps it in `AppModel`: each one opens its own ephemeral `URLSession`. Tests and the demo pass
  `NoAdventureSearch`, which finds nothing, so neither reaches Warhorn.
- **Game.** `Campaign.societyCampaign` maps `.pathfinder` to `.pathfinder2` and `.starfinder` to `.starfinder2`, and
  is nil for a home campaign. First editions aren't offered until a campaign records its edition.
- **Searching.** `ScenarioNameField` (TurnkeeperUI), the Name field with its matches as rows under it, holds them and
  a failure line for the text they answer, and runs the search with `.task(id: text)`: it waits 400 ms, then asks the
  catalog, so typing cancels a search that is out of date (Warhorn allows 300 requests in 5 minutes). A search skipped
  by the catalog (under 3 characters, no number) shows nothing. `ScenarioSearch.failureText` picks "Offline" over the
  catalog's own reason. It draws up to 8 matches as rows under the field, in New Scenario and in `ScenarioView`;
  picking one calls `Scenario.apply(_:)`. Only typing searches: the name a field opens with isn't sent, and nor is the
  title just picked; typing anything else searches again.
- **Model.** Only `Scenario.coverURL` (`URL?`) is stored, set by `Scenario.apply(_: PublishedAdventure)`, which also
  sets the name and fills `levelRange` ("1–4", en dash) only when it is empty, and keeps a cover only
  `CoverHost.isAllowed`. It decodes leniently, so records saved before it, or with an address that doesn't read, have
  none. `Scenario.code` is computed from the name, by the rule of the kit's `PublishedAdventure.code`: the part before
  the first ": " when it holds "#". paizo.com's reporting form starts each scenario's name with it (#200), and reading
  it at report time lets the GM change the name freely until then. `ScenarioView` renames through
  `Scenario.rename(to:)`, which keeps the cover only while the name keeps a code and it is unchanged.
- **Format.** `StoredFormat` 4 (`scenarioLookup`): `required(for:)` asks for it of a scenario with a cover, which a
  2.4.0 build would save without it; every other scenario stays at 2, and is written byte for byte as 2.4.0 wrote it,
  so its sync digest doesn't change on upgrade.
- **Covers.** `CoverCache` (TurnkeeperKit, an actor) keeps each cover in `Caches/Covers/<SHA-256 of the address>`,
  fetched on first display with the kit's ephemeral `URLSessionHTTPClient`, and drawn through `ArtLoader`'s cache. A
  miss, a refused host or an image that won't decode is silent: the row shows the map symbol, drawn as before. An
  address the server refused isn't asked for again until the app restarts; one that couldn't be reached is tried again
  on its next display. `CoverImage` draws it, on the scenario's page and in `ScenarioRows` (28 pt).
- **The scenario's details (R12.4.1).** `ScenarioDetailsSection` is the page's first section: one row, the fields
  in a column with dividers of their own, and the cover in an `AnyLayout` around them. `ScenarioView` reads the
  Form's width (`onGeometryChange`): from 560 pt with a cover it is an `HStackLayout`, the cover at the left in a
  box of 150 by 200 pt (covers are portrait, and the box keeps the fields still while the cover loads); below
  that it is a `VStackLayout`, the cover centered above the fields at up to 160 pt. The fields are never separate
  Form rows, because the arrangement changes while the GM types (a new code in the name drops the cover, R12.2),
  and rows rebuilt then would take the keyboard away; with one row and a changing layout they keep their identity.
  `ViewThatFits` can't choose here: text fields take any width, so the wide arrangement always "fits".
- **A cover in the demo.** `--demo-cover` gives the demo's scenario a cover drawn in code (`DemoCover`), put into
  the cache under a paizo.com address with `CoverCache.keep(_:for:)`, so the demo and the UI tests show the layout
  without downloading anything.

## Reporting to Paizo (R13)
- **Record.** `SessionReport` (`LibraryRecord`): `scenarioID`, `partyID`, `day` ("2026-12-04", a calendar day with no
  time zone), `gmSocietyID`, `gmCharacterNumber`, `tableReputation`, `flags` (A to D), `players` (`ReportedPlayer`:
  the member's ID, name, Society ID, character number, slow track, replay, died, and whether paizo.com knew the
  character), the scenario's name as sent, and `reportedAt`. `Library.reports` holds them;
  `Library.lastReport(scenarioID:partyID:)` is the newest live one. They merge whole (no conflict copies), retire with
  a deleted scenario, and `ExportSelection` leaves them out. CloudKit type `TurnkeeperSessionReport`, to deploy to
  Production before a release.
- **Who was reported (R13.12.2).** `SessionReport.gmName` and `ReportedPlayer.paizoName` are paizo.com's names,
  optional, so the synthesized coding leaves them out when there are none: a report without them is written byte
  for byte as before, its sync digest doesn't change, and one from before reads back. `fillHeader` returns the
  GM's name field after the lookup, `fillPlayer` already returned each row's; `PaizoReporter` carries both in the
  `ReportReceipt` of `.reported`, through `sendAnyway()` too, and `ReportRun` puts them into the record with
  `SessionReport.keepNames(gm:players:)`, by row. They are text from a web page: kept as one line, cut to 80
  characters, and dropped when empty. `Library.reportedTables(of:)` gives each line its GM ("GM Name (123456)", or
  "GM 123456") and its characters (`ReportedPlayer.reportedName`: paizo.com's name, else Turnkeeper's). No new
  stored format: format 5 has only been in development builds, so no released build reads these reports. A
  development build from before the names does drop them when it saves the library, since `library.json` is
  rewritten whole without the keys a build doesn't know; the line then falls back to the ID and the names sent.
- **A name paizo.com has differently (R13.12.3, #332).** Nothing new is stored: `ReportedPlayer.nameReminder`
  holds the name sent (`name`) against paizo.com's (`paizoName`) with `PaizoNames.areSame` (case, accents and
  runs of spaces folded). `SessionReport.nameReminders` feeds `ReportedTable.nameReminders` for the scenario's line
  and `Library.nameReminders(of:)` for the session's page (`SessionNameReminders`). The demo's stand-in page names
  every character "Demo PC n", so a demo report always shows the reminders.
- **Event.** `Campaign.defaultGMID`, decoded with `decodeIfPresent` and encoded only when it isn't empty, so a
  campaign without one is written byte for byte as before and its sync digest doesn't change.
- **Format.** `StoredFormat` 5 (`reporting`): asked of a `SessionReport` and of a campaign with a `defaultGMID`, which
  an older build would save without it.
- **Draft.** `ReportDraft` (TurnkeeperKit, pure) is what the sheet edits: built by
  `ReportDraft(campaign:scenario:party:)` from the members who aren't away, leaving out a Table Buddy
  (`PartyMember.isTableBuddy`) that has no Org Play ID, with the event's default GM ID. `problems` lists what Submit
  still needs (R13.6). `ReportDraft.readiness(campaign:party:)` is the part of it the scenario's page can know
  without a sheet (R13.1.1): the Event ID and the players, in the same words, not the GM. `gmNote` says whether the
  GM's ID is the event's default (R13.2.1). `Library.reportDraft(scenario:party:date:)` is a fresh draft with the
  table's last report prefilled.
- **What the sheet remembers (R13.14).** `ReportEntry` is what a GM enters in a draft (`ReportDraft.entry`, put back
  with `restore(_:)`, players matched by member ID). `ReportDraftStore` keeps entries by scenario and table in
  `report-drafts.json` beside `library.json`, written atomically on each change; in memory in the demo and in tests.
  It is not part of the library, so it neither syncs nor exports, and an older build ignores the file. The sheet's
  draft binding calls `remember(_:unless:)` on every change with the fresh draft's entry: an entry equal to the
  fresh one is forgotten rather than kept, so a sheet that was only looked at leaves nothing, and a stale date can't
  come back from it. `opening(from:)` is the draft the sheet shows for a table, at its start and when another
  table is chosen: the fresh one with that table's entry put back, and nothing from the table shown before. A file
  that can't be read counts as empty; one that can't be written is reported once per
  sheet. Entries of scenarios and tables that are gone are dropped at launch (`prune(to:)`).
- **Removing a line (R13.12.1).** `Library.reportedTables(of:)` gives each line with its table's ID
  (`ReportedTable`); `Library.deleteReports(scenarioID:partyID:)` marks all of that table's reports of the scenario
  deleted, as tombstones like any record's, so the removal syncs. All of them, since the line shows the newest and
  an older one would take its place.
  `submission` is the `ReportSubmission` the form is filled from: the session type ("4" Pathfinder, "5" Starfinder),
  the scenario's needle (its code and a colon, or its whole name), the date as MM/DD/YYYY, the GM, the flags and each
  player with the reputation to send (`ReportDraft.reputation(table:slowTrack:)`; none for a death or for Starfinder).
  `report(unknownPlayers:)` makes the record. The date and the record's day are always Gregorian, in the device's time
  zone: paizo.com takes no other calendar.
- **Engine.** A target of its own, `PaizoReporting` (like `CharacterImport`), so it has tests: TurnkeeperUI has none.
  `PaizoReporter` is the state machine; it talks to the site through `ReportPage` (load an address, run one function
  of the script, wait for a page to load), which `WebReportPage` implements on a `WKWebView` and tests on a fake. The
  JavaScript is one Swift string, `PaizoScript`, not a bundled file: the Mac app is assembled by
  `scripts/build-app.sh`, and a string needs no resource bundle on either platform. Each step is one
  `callAsyncJavaScript` that returns JSON; Swift keeps the state and JavaScript only reads and writes the page.
  Values, the password among them, go in as arguments, never spliced into the script.
- **The steps.** (1) Load the Coordinator page; if it shows the sign-in form (`input[name=zzz]`), fill it in, press
  Sign In and load it again. The email and password are filled in only on an https page whose host is paizo.com (or
  ends in .paizo.com), checked on the page that is showing, after any redirect; a sign-in form anywhere else is
  `unexpectedPage`. After that: a form still there means the sign-in wasn't taken. A kept password counts
  as refused only when paizo.com said so in words that weren't on the page before the attempt: a CAPTCHA in answer, or
  a form still there with no message (a slow or troubled site), stops the report, and it says to use Update
  Password… in Accounts if the password has changed. Refused, it stays in the Keychain and isn't sent again (see
  Credentials). A new password that isn't taken is
  asked for again. The script checks the page's address itself, too, before it types. (2) Find the `tr` whose "#
  7,654,321", commas removed, is the Event ID, and follow its `reportEvent` link. (3) Wait for
  `form[name=editObject]`, set the session type, and let the page post back. (4) Choose the one scenario option that
  contains the needle, and post back; none or several is a `scenarioNotListed` stop. (5) Fill in the date, flags and
  GM, then the players one row at a time, failing closed: a field or box the report has a value for and the form
  lacks, or a value the form didn't keep when read back, is named and stops the report before it is saved (a
  scenario that can be replayed has no Replay box, so a Replay checked for it stops there too). Each row is filled
  firing `change` on each ID and waiting until `jQuery.active` is 0: filling them all at once made paizo.com open an
  alert. More than six players press Add Extra Character first, a postback each. (6) Read each filled row: an empty
  name means paizo.com doesn't know the character (R13.10). (7) Press Save This Session and read the page that comes
  back. From the press on the session may exist on paizo.com: nothing is ever tried again (a sign-in that runs out is
  retried only before it), and whatever isn't a clean save, a message, no session number, a sign-in page, a page that
  never loads, is a stop of its own, `afterSave`, which says the session may have been saved and to check before
  reporting again. A clean save shows the small-print row under each row the report filled, and anything styled as an
  error that the page is showing (the form keeps a red warning ready, hidden). Empty rows always read "Missing
  character number.", so only filled rows count. A saved session's heading has its number ("Session # 8"); a heading
  that still says "New Session" isn't taken for a save.
- **Pacing and retries (R13.15, #334).** The kit's `PaizoQueue` and
  `PaizoRetries` (`OrganizedPlay`) are the policy, with an injected clock so tests wait for nothing; `PaizoCalls` (PaizoReporting) pairs one of each.
  `PaizoCalls.shared` is the app's (`AppModel.paizoCalls`, set in `useTheSystem`); the demo and tests use
  `.immediate()`, since their pages reach nothing. The reporter asks for a page with `open(_:)` and runs the
  script's functions that call paizo.com with `send(_:_:loads:)` (the sign-in button, a dropdown or Add Extra
  Character posting back, `fillHeader` and `fillPlayer`, whose changes set off the form's lookups, and Save); both
  wait in the queue. The functions that only read the page are asked directly. The script's `idle()` no longer
  pauses for its own sake: it gives a lookup 150 ms to start, then waits until `jQuery.active` is 0. Retries are
  `PaizoReporter.retrying`, around the sign-in and finding the event (`newSessionLink`, which starts from the
  Coordinator page) and around opening the sign-in page in `checkSignIn`; nothing from opening New Session on,
  since paizo.com keeps a session once it is opened (#339). `PaizoFailure.isTransient` says what may pass:
  `URLError`s of the connection and a `ReportPageError` marked `isTransient` (`WebReportPage`'s load timeout, and a
  main-frame answer with status 5xx, noted in `decidePolicyFor navigationResponse`). `UnreadablePage`, which
  `waitForForm` throws when another page shows where the form should be, comes after New Session and stops the
  report. A `Halt` never passes. `passwordsTyped` stops a report before it would type the password a third time,
  and `TypedPassword` keeps one the GM typed from going out twice. `retriesUsed` counts a report's retries over both
  its starts. `attempt` holds the queue from the Sign In button to the answer. A lookup's new sign-in is a retry
  (`SignInRanOut`, not told to the row), unless the lookup had just signed in (`hasSignedIn`); when nonsense stays, `pauseInBackground` keeps the next characters of a table from
  each sending the password once more.
  The queue throws `CancellationError` for a caller canceled before its call (R13.15.5). `outcome` turns it into
  `.canceled`, which puts `ReportRun` back to `.editing`; `save` notes the press inside its turn (`isSavePressed`),
  so only a press that went out is an `afterSave`; a lookup's `.canceled` has no `CharacterLookupState`; and the kit's
  sign-in form is silent on it already. `KeptPassword` throws the same error when the account changed meanwhile, so
  `outcome` and the lookup also ask `Task.isCancelled`.
  Only the sign-in running out after New Session opened still opens it again, and may leave an empty session
  behind on paizo.com (#339).
- **Outcomes.** `ReportOutcome`: `.reported(unknownPlayers:)`, `.needsCredentials(message:)`, `.unknownCharacters`
  (the one warning a GM may send past, with `PaizoReporter.sendAnyway()`), and `.stopped(ReportStop)` for the rest
  (`notAuthorized`, `scenarioNotListed`, `siteMessages`, `unexpectedPage`, `network`, and `afterSave`, whose
  `mayBeSaved` the sheet words differently and offers Mark as Reported for), each with the lines to show. The page
  stays loaded after a stop, so Open Browser shows that same web view. `ReportRun` (`@Observable`, in the engine so it
  has tests) is one sheet's run: its phase for the sheet to show, the names of the unknown characters, and the
  `SessionReport` of a report paizo.com took.
- **Alerts.** `WebReportPage` is the web view's `WKUIDelegate`: a JavaScript alert is recorded and dismissed, a
  confirm is refused, so the page never waits on a dialog no one can see. A recorded alert while filling stops the
  report with its text.
- **Credentials (R13.15.3, #395).** One `PaizoPassword` for the whole app, over the kit's `KeptPassword`
  (`KeychainCredentialStore` in the app, memory in tests and the demo). Reports, lookups and Accounts share it, and
  nothing else reads the store. The kit's rule: a refusal is remembered in `UserDefaults` under `paizoRefusedSignIn`
  (a date or `true`, never the password or anything made from it), so also after a relaunch only the GM's own sign-in
  sends a password; without an answer it goes out at most twice in one run, and once more for each Submit
  (`userAsked`). A refusal used to delete the password, on every device through iCloud Keychain. Now each device that
  still holds the old one sends it once and learns by its own refusal, so there are at most as many refused sign-ins as
  devices; in return, an old password sent just before the new one arrives can't delete the new one everywhere. A
  lookup that meets a CAPTCHA, a wordless form, no answer, or nonsense after a new sign-in pauses the lookups' sign-in until one works again or
  the app is relaunched (`isPausedInBackground`): one typing for each launch against a CAPTCHA. Each page has
  cookies of its own, so a page that waited for another's sign-in takes its own turn, three at most
  (`signInWithKeptPassword`). Each report sheet has a `WebReportPage` of its own with a non-persistent `WKWebsiteDataStore`,
  so paizo.com's cookies never reach the disk and end with the sheet; signing out in Accounts gives the sheet a new
  page (it watches the account's `signOuts`),
  so a sign-in already made on the old one goes too. A Keychain that won't keep the account is told to the GM
  (`PaizoReporter.keychainProblem`), not passed over. The Mac mini has no login Keychain (see the CI rule): no test
  touches the real one.
- **Accounts (R13.7.1, R13.7.2).** `PaizoOrganizedPlayAccount` (PaizoReporting) is the kit's `AccountProvider`
  (`TablesideAccounts`) over the same `PaizoPassword` the reports use (`AppModel.paizoAccount.password`), so the Keychain item for paizo.com is unchanged. Its `signIn` makes a `PaizoReporter` on a page from
  its own factory (a new `WebReportPage`, whose non-persistent data store is its own) with an in-memory store, and
  calls `checkSignIn`: the Coordinator page must show the sign-in form (a page already signed in fails, so no
  session can pass the check), the same guards and typing as a report's step 1, and a form still there is a
  `PaizoSignInError` with paizo.com's words. Then `Task.checkCancellation()`, then the save. A report sheet runs each
  step inside `sendingReport`, and a check while one runs is refused at once (one paizo.com call at a time). The
  password is typed once: only opening the sign-in page is tried again when paizo.com stumbles (R13.15.3), and a
  refused password never is. `state` is read from the store by `refresh()`, after a sign-in or out, when
  Accounts or the report sheet appears, and after each report step (a report keeps a new account too). The
  Mac shows `AccountsSettingsTab` in a `Settings` scene; the iPad shows `AccountsSheet` as `LibrarySheet.accounts`.
  The report's sign-in step shows the kit's `SignInFields` for the shared look, but keeps its own button and its
  run: the fields are gone, replaced by the progress, as soon as the run works.
- **UI.** `ReportSessionSheet` holds the draft and the run, and can't be closed while a report is under way (Cancel is
  off, and a swipe or Escape does nothing): it would go on unseen. `ReportForm` is its form, with a line at the foot
  naming the account and pointing to Accounts (R13.7.3). While the run works, a progress overlay names the step. What needs the GM comes up
  in one sheet over it, `ReportAttentionSheet`, shown while `ReportRun.needsAttention`: it stays up, with the progress
  in it, while work started from it runs (a sign-in, Submit Anyway), because an iPad loses a sheet that closes and
  opens again within a moment. It shows the sign-in (email and password, `.textContentType(.username)` and
  `.password`, so Passwords AutoFill offers the saved entry), the unknown characters with Submit Anyway, or a stop's
  lines; Open Browser pushes `PaizoWebView` (the run's own `WKWebView` in a representable), with Mark as Reported for
  a report finished by hand. `AppModel.reportTarget` opens the sheet from `ScenarioView`'s toolbar and the scenario
  row's menu, both shown by `AppModel.canReport(_:)`; `ScenarioView` lists the tables reported
  (`Library.reportedTables(of:)`). `CampaignSheet` gains the Default GM Org Play ID with them, not before: setting one
  raises the event to format 5.
- **Tests.** `ReportDraft`, the record's coding, merging and format, and the campaign's unchanged bytes in
  TurnkeeperKitTests. In PaizoReportingTests: `PaizoReporter`'s every path and `ReportRun` against a scripted
  `ReportPage`; `PaizoScript`'s every function against saved pages in a real `WKWebView` (`Fixtures`: the sign-in
  page, the Coordinator page, and the form as it opens, with its type chosen, with its scenario chosen and saved, each
  with names, numbers and session IDs replaced and a small script standing in for paizo.com's lookups); and a whole
  report through the web view, with every page load answered from those pages and none from the network. Each web view
  test has a time limit. `ReportSessionUITests` reports the demo scenario on `DemoReportPage` (`--demo-report`;
  `signin` makes it ask to sign in, `unknown` not know the first player), which reaches nothing. No UI test types into
  the password field: with the keyboard on it XCUITest waits a minute before each step, and iOS then offers to save
  the password (which it will for a GM too, after the first sign-in: the price of fields that Passwords AutoFill can
  fill). What paizo.com shows after a save isn't known yet: the first live report, Stephen's, settles it.

## Org Play sessions (R14)

- **Records.** `OrgPlaySession` and `OrgPlayPlayer` (`Sources/TurnkeeperKit/OrgPlay/`) are library records like the
  others, kept in `Library.orgPlaySessions` and `Library.orgPlayPlayers` (written only when not empty, so a library
  without them is saved as before). The code's *session* is a fight (`CombatSession`); the new record is always
  `OrgPlaySession`, and the UI never says "session" for a fight.
- **Start time** (R14.1.4). `OrgPlaySession.startsAt` is optional, so a record without it decodes as before and no
  format change was needed (no build had written sessions yet). `OrgPlaySession.starting(campaignID:scenarioID:)`
  sets it with `Date.roundedToQuarterHour(calendar:)`; `start(at:)` moves it and the day together; `label()` is the
  name the UI shows. It merges with the rest of the record, by its newer edit.
- **Sync.** Two new `CampaignRecordKind`s, `orgPlaySession` and `orgPlayPlayer`, so the CloudKit record types are
  `TurnkeeperOrgPlaySession` and `TurnkeeperOrgPlayPlayer` (`TurnkeeperSession` is already the fight's). An older
  build can't read the record name's kind (`CampaignRecordReference(recordName:)` is nil), so it skips the record and
  never deletes it. Both types must be deployed to CloudKit Production before the first TestFlight build that
  writes them.
- **Records an older build skipped** (#248). The skipped record isn't held, and the engine's change token moves past
  it, so an update alone would never bring it. `campaign-sync-state.json` therefore keeps the kinds it was built
  with (`kinds`; none in a state from before). While this build knows a kind the state lacks, `CampaignSync` asks
  the kit to fetch the zone `Turnkeeper` from the start (`zonesToRefetch`, tabletop-kit 1.37.0 or later), applies
  only the records the state has no entry for (`refetched`: every other record comes through the engine, and an
  older page must not undo a newer change), and records the current kinds when every page came
  (`refetchFinished`). A failed refetch is tried again at the next start. A new install, or an older build saving
  the state again without `kinds`, costs one more fetch of the zone. The same covers `sessionReport` records made
  before a device had a build that knew that kind.
- **Files that didn't arrive** (#275). A handout's image or a form's PDF comes with its record's one fetch; when that
  download fails, nothing brings it again. So the same refetch is asked for at a start while a live handout or form
  names a file this device lacks (`CampaignSync.missingFiles`). Of a record the state knows, `refetched` takes only
  the file, and only when the record names exactly that file. A file the server doesn't have either would fetch the
  zone at every start: its name goes into `filesServerLacks` in `campaign-sync-state.json`, only once a refetch has
  finished and only when it was missing at the start and no record came with it (a file that is there but didn't
  download isn't listed). A live handout whose picture is missing isn't sent until it is on that list, so its record
  can't take the picture off the server (#388); a form without its PDF is never sent. A
  name leaves the list when its file arrives or no live record names it. An older build drops the field when it
  saves the state, which costs one more fetch.
- **Format.** `StoredFormat` 6 (`orgPlay`) is asked of both new records, and so of any library that holds one: an
  older build on the same device refuses that `library.json` rather than saving it without them. A dev build from
  before this work therefore can't open the library once it has moved in.
- **The fields are complete from the start.** A field added later to either record is a new field on an existing
  record, which needs format 7. So the session already holds what later phases fill in: `fightIDs`, `difficulty`,
  `outcome` (A to D, reputation, bonus faction goal, treasure bundles), each seat's flags and XP, `wrappedUpAt`, `handedInAt`, `reportID`
  and `formScans` (unused: the kept form became a record of its own, below).
- **Links point one way.** The session points to its fights (`fightIDs`) and its report (`reportID`); neither points
  back, so `CombatSession` and `SessionReport` are unchanged.
- **Merging.** A session: the newer edit wins. A person: when both sides changed it, the newer one wins field by
  field and the characters are combined by ID, less those either side removed (`removedCharacterIDs`), as a party's
  members are.
- **Moving in** (`Library.adoptOrgPlayRecords()`, R14.11) is idempotent and gives each record it makes an ID seeded
  from its source (`UUID(seed:)`): a session from its report's ID, a person from their Org Play ID (else player
  name and character name), Me as GM from a fixed seed. Two devices moving in on their own make the same records,
  whose contents digest alike, so the sync sees no conflict. A seeded ID already present, deleted or not, is never
  made again, so a removed record stays removed. What it makes is appended, not upserted, with `modifiedAt` set to
  `OrgPlayAdoption.movedInAt` (the reference date): a new device moves in at its start, from the old tables and
  reports, before the sessions and people another device made arrive, and a copy stamped now would beat their
  edits and tombstones in the merge. Characters keep their source's stamp. A party whose ID is a session's
  `tableID` is skipped (R14.11.6).
- **Moving in after a sync** (`CampaignSync.phaseChanged`, R14.11.8, #298). `CampaignSync.apply` only notes that
  a move-in is due. It runs when the engine reports the end of a fetch (`SyncPhase.didFetch`) that didn't fail,
  when a refetch finishes outside a fetch, and when held records are released outside one: a page can hold half
  of a change, such as a report without the session that sent it. The app still moves in at every start and
  after an import, so a move-in can see half of a change anyway (a fetch cut short, a sender's upload split in
  two), and takes back what it then made.
- **The seats as a table** (`Library.table(for:)`, R14.20): an in-memory `Party` whose ID is seeded from the
  session's (`OrgPlaySession.tableID`) and whose members have the seats' IDs. It is what `startCombat` gets, what the
  CP are counted from, and the report's `partyID`, so `deleteReports(scenarioID:partyID:)` finds a session's reports.
  Use `forgetReports(scenarioID:partyID:)` instead, which also clears the sessions' `reportID` (R14.23).
  Since `AppModel.party(_:)` also gives sessions' tables, every save of a table goes through `AppModel.saveTable`
  (`Library.saveTable(_:)`), never `library.save(_: Party)`: a session's table goes back to the session with
  `OrgPlaySession.takeBack(_:)` (seat order and levels; the rest is dropped, R14.20.1), so it never becomes a party
  that moving in would copy into People. `AppModel` finds sessions' tables and seats through an
  `OrgPlaySessionIndex` it builds again only when `library.orgPlaySessions` changes.
- **Reporting from a session** (`Library.reportDraft(for:)`, `keepEdits(of:onOrgPlaySession:)`, R14.24): the
  draft is built from the seats' table with the event's Default GM swapped for Me as GM's ID, so the draft's
  `defaultGMID` is Me's and an override equal to it is no override. `markReported(orgPlaySession:with:)` saves the
  report, points the session to it and tombstones its fights (R14.9).
- **What a move-in takes back** (`takeBackMoveIns()`, run at the end of `adoptOrgPlayRecords()`, #298). Every
  rule reads only the records at hand, so devices decide alike whenever they run it:
  - Twins (`deleteMovedInTwins()`, R14.11.5): a session whose ID is `OrgPlaySession.movedInID(reportID:)` is
    deleted, stamped now, while another live session has the same `reportID`.
  - People (R14.11.9): a person still stamped `movedInAt`, not Me, seated in a twin or ghost and in no other
    session, whose seeded ID no Society table's member would get, is deleted at `Library.moveInTakenBackAt`
    (`movedInAt` plus a second, as stand-ins are), but only while another live person has the same Org Play ID
    or, without one, one of the same characters: a tester may have deleted the other copy by hand.
  - Forms (R14.11.10): a live form on a deleted twin gets the `sessionID` of the live session with the twin's
    `reportID`, and its `modifiedAt` plus a millisecond, so the change is sent and loses to any real edit.
    `retireOrphans` leaves such a form alone, so a twin's deletion from another device can't tombstone it first.
  - Ghosts (R14.11.11): a live moved-in session still stamped `movedInAt`, without a form, whose report is
    deleted and has a session's `tableID` as its `partyID`, is deleted at `moveInTakenBackAt`. Only a session's
    own report qualifies: a table's report forgotten on a build from before sessions leaves its moved-in session
    as it was.
- **The kept form** (R14.28, #245). `OrgPlayForm` (`Library.orgPlayForms`, written only when not empty) is a record
  of its own, kind `orgPlayForm`, CloudKit type `TurnkeeperOrgPlayForm`: `sessionID`, `fileName`, `pageCount`,
  `byteCount` and `keptAt`. Its PDF goes with the record as a handout's image does (`imageName`, `image`), into
  `ArtStore.forms()`, the folder `Forms` beside `Art`. It is not a field of the session, whose `formScans` stays
  empty: the first build with sessions writes `TurnkeeperOrgPlaySession`, and saving a session there would set the
  record's `image` to nil. That build skips the new kind in iCloud, never sweeps `Forms`, and refuses a
  `library.json` that holds a form: `StoredFormat` 7 (`orgPlayForms`) is asked of every form record, removed or
  not, because rewriting the file without `orgPlayForms` would lose the forms on that device for good (the sync
  state would still say they are in step).
  - A session has one form: `Library.orgPlayForm(of:)` is its live form changed last, so two devices that each kept
    one agree. `keepForm` (replace) and `addFormPages` point the same record at a new file; `FormFile.newFileName()`
    names each file anew, since the sync takes a file it has by name as the same pages. Files no live form names
    are swept at launch and after a save. Both sweeps keep `CampaignSync.heldFileNames`, the files of records held
    back (a later format, a failed merge), and so does the handouts' at launch: the server won't send them again.
  - `CampaignSync.cloudRecord` never sends a live form whose PDF isn't on the device.
  - `Library.markOrgPlaySessions(_:where:)` deletes sessions with their forms, and `retireOrphans` retires a form
    under a deleted session at the session's time. A form kept on a moved-in twin moves to the
    session that stands for it (R14.11.10).
  - Scanning is tabletop-kit's `DocumentCapture` (1.39.0). `FormScan` holds one place's capture and the scan that
    waits for Replace or Add Pages; `formScanHost(_:)` presents them and is applied twice, on the planner and
    inside the report sheet, since a picker comes up over the view that presents it. `ScanFormItems` are the menu
    items, and `takesDroppedForms(for:)` the session page's drop target.
  - `ReportWithForm` lays the form beside the report's fields from 900 pt of width, else above them. A report
    asked for while its session has a form opens over the whole screen on an iPhone or iPad
    (`ReportTarget.opensFullScreen`), decided when it opens so a form scanned in the sheet doesn't reopen it.
  - `--demo-form` adds Demo Form to Scan Form (`DemoForm`), a drawn page handed over as a scan is, for
    `KeptFormUITests`.
- **Reading the kept form** (R14.29, #246). Nothing is stored: no field, no record kind and no `StoredFormat`
  change, so an older build has nothing to lose. The logic is pure and in the kit
  (`Sources/TurnkeeperKit/OrgPlay/Form*.swift`):
  - `RecognizedLine` is one line of a page's text: its text, its page, a `LineBox` in parts of the page from the
    top left, and the recognition's confidence. `Library.formReading(of:for:)` turns the lines and a session into
    a `FormReading`: a `FormFinding` for each seat a number was read for (which of its two fields it fills, the
    line, and the row's text for the GM to check), and the `UnassignedNumber`s.
  - `FormNumber.numbers(in:of:)` finds the numbers in a line (R14.29.1) by hand, from each dash outward, so that
    what stands next to a number decides whether it is one. `FormWords` folds a name or a row to words and matches
    them (R14.29.2). `FormReader` puts each number with its row and the seats the row names, then gives a seat its
    number only when both sides are unambiguous and what the seat has filled is the number's own
    (`Seat.agrees(with:)`, R14.29.3); `FormReading.leastConfidence` is the threshold.
  - `FormFillChoices` is what the GM chose: the findings turned off and the seat each unassigned number was given
    to, with the rule that a seat takes one number. `OrgPlaySession.fillEmptyNumbers(_:)` writes the choices to
    the seats' fields that are empty at that moment.
  - `FormRecognizer` (R14.29.5), in the kit behind `#if canImport(Vision)` so the tests reach it: `lines(inPDF:)`
    draws each page with Core Graphics (`image(of:)`; the context scales, since a PDF's drawing transform never
    enlarges) and runs `VNRecognizeTextRequest` (accurate, no language correction, en-US) on it, off the main
    actor. Vision counts a line's box from the bottom left, `LineBox` from the top left. A canceled task stops
    between pages and cancels the request under way. Vision blocks its thread while it reads, so the tests that
    read a picture are one serialized suite, and that suite runs only where a probe reads a drawn number: on some
    hosted CI virtual machines Vision finds nothing.
  - `ReadFormSheet` (R14.29.7) is presented by the session's page (`readsKeptForm(of:isPresented:)`), which holds
    what the form's row asks for in `KeptFormPrompts`. Its `.task` calls `AppModel.readForm(of:)`, so closing the
    sheet cancels the reading; the rows are `FormFindingsSection` and `UnassignedNumbersSection`
    (`ReadFormRows.swift`), thin over `FormFillChoices`. Open Form presents the kept form from the sheet itself:
    a sheet closed and another opened at once loses the second on an iPad.
  - `AppModel.fillIn(_:of:)` (R14.29.8) changes the session as a seat's number field does, so the page's
    `savesSeatNumbers` takes the numbers to People when the page is left, and reports what People keeps.
  - `--demo-form` also puts the demo form's first player, A. Player on Kyra, into People without numbers
    (`DemoForm.addPlayer(to:)`): `ReadFormUITests` seats them with a tap, keeps the demo form and reads it. The
    test skips where a probe in its own process shows that Vision reads nothing.

- **Looking a character up (R14.30, #332).** Pure parts in `TurnkeeperKit/Paizo/`: `CharacterNumbers` (nil until
  both numbers are complete; `formBody` is what the reporting form posts for a row: `playerID`, `characterID`,
  `playerNum`, `canReplay`), `CharacterLookupAnswer(json:)` (`{}` is `.unknown`; anything but a JSON object throws
  `notAnAnswer`, as the sign-in page of a sign-in that ran out), `PaizoCharacter` (`faction` through
  `SocietyFactions.name(ofAbbreviation:)`, `game` and `isFirstEdition` from `characterType`), and
  `CharacterLookupState` with the note, the warning and `otherName(than:)` a row shows, and `fill(from:)` on
  `CharacterDraft` and `NewPlayer` (`NewPlayer.faction` is new and transient; `Library.fillFaction(from:forSeat:)`
  for a seat). The client is `PaizoCharacterLookup` (PaizoReporting): a `PaizoReporter` on a page of its own, kept
  for the app's life (`WebReportPage(loadLimit: 10 s)`, cookies in memory), signed in by
  `signInQuietly()`, which keeps and forgets nothing; the script's `characterInfo` posts
  `…/wa/PathfinderSociety/getCharacterInfo` with `fetch` from that page (same origin, the page's cookies, jQuery's
  headers, an `AbortController` after 5 s) and returns status and text, only from an https paizo.com page. One
  lookup has the page at a time (`turns`), each call waits in `PaizoCalls.queue`, and `calls.retry` tries again
  what `LookupFailure` marks transient. With no account in the store, or one paizo.com refused, no page
  is opened, and a page signed in for an account that is no longer the kept one is dropped
  (`signedInAs`). `CharacterLookups` (`@Observable`, `AppModel.characterLookups`) holds a state per pair of numbers:
  `typed(_:in:)` restarts a row's 800 ms pause, a lookup under way runs to its end, an answer is never asked for
  again. Views: `looksUpCharacter(_:row:fill:)` and `CharacterLookupLine` (`PersonCharactersSection`,
  `WhosHereNewPlayer`, `SeatRow`). The client of a `--demo` launch runs on `DemoReportPage`, whose `characterInfo` answers
  "network", so a demo shows "Not looked up: sign in to paizo.com in Accounts" and, once signed in there, "Not
  looked up: offline". Tests never reach paizo.com: the client's run on `ScriptedPage`, and `LookupScriptTests`
  replace the page's `fetch` and stop if the stand-in isn't in place.

## Testing on devices
- `make ipad-uitest` runs the UI tests on an iPad and `make iphone-uitest` on an iPhone, with tabletop-kit's
  `run-ipad-uitests.sh`. `TestDevice.isPhone` and the `XCUIApplication` helpers in `ios/UITests/DeviceSupport.swift`
  cover what differs: the card is opened from Card, and the planner's list is one page back. `SessionSupport.swift`
  has the way to a session of the demo (`startDemoSession`), its page (`scrollSession(to:)`), and what its row in the
  event's list says (`lookInTheEventList`), which on an iPhone is a trip back and forth. An iPhone Duo (iOS 27.1)
  has a vertical bar along one side, a safe-area inset, which holds the status bar and the navigation bar's buttons;
  the tests find Back by its identifier, since it isn't in the navigation bar there.
- Every UI test starts with the device upright: `UprightDevice`, the test bundle's principal class, turns it before
  each test, whatever an earlier job left. A test that needs it on its side turns it after that.
- `ScreenshotTour` (`make screenshots`, `scripts/screenshot-tour.sh`) walks the demo library and saves a picture
  of each screen, upright and on its side, to `tmp/screenshots/<simulator>`; it is skipped unless
  `SCREENSHOT_DIR` is set. tabletop-kit's `simulator-choice.sh` finds the simulator by name or kind.

## Known limits
- The iPad build uses a free personal team, so it must be reinstalled every 7 days.
- PDF art is 192–330 px, so it looks soft when shown full screen.
- Pasted art is newest-wins when both devices paste art for the same creature; there are no conflict copies.
- Creatures in a `.turnkeeper` file are referenced by bestiary key, so both devices should run the same
  bestiary import.
- Demiplane's sheet PDF has the wrong max HP, so PCs show only a max HP the GM types.
- Demiplane's web endpoints are undocumented and may change without notice.
