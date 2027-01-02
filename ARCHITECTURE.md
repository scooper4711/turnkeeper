# Turnkeeper: architecture

Read from the code at commit `61edc20`, and the demo at `41ad98c`. This page shows the parts and how they hang together. The details of each feature are in the [design document](docs/specs/turnkeeper/design.md), and what the app has to do is in the [requirements](docs/specs/turnkeeper/requirements.md).

**Part 1** describes the code as it is. **Part 2** is a proposal for tidying it up.

## In short

- Turnkeeper helps a game master plan and run Pathfinder and Starfinder sessions on an iPad, an iPhone or a Mac.
- It is one Swift package with two thin entry points: an Xcode project for iPad and iPhone, and an executable for the Mac.
- **FightRules** holds the rules of a fight and of a subsystem. **TurnkeeperKit** holds the stored library, the sync and Organized Play. **TurnkeeperUI** holds every screen, and one object, `AppModel`, that they all go through.
- Two small modules talk to the outside: **CharacterImport** (Demiplane) and **PaizoReporting** (paizo.com).
- **DemoContent** holds what the demo shows, and its stand-in for the internet.
- Everything shared with the other Tableside apps comes from **Tabletop Kit**.

> **A word to watch.** In the code a *session* is a fight or a subsystem run (`CombatSession`). An evening of Organized Play is always an `OrgPlaySession`.

# Part 1: Today

## Components

### Inside the app

The app is a stack: thin entry points, one big screen module, and the logic under it. *An arrow means "uses".*

```mermaid
flowchart TB
    ios["iPad and iPhone app"]
    mac["Mac app"]
    ui["TurnkeeperUI"]
    imp["CharacterImport"]
    paizo["PaizoReporting"]
    demo["DemoContent"]
    core["TurnkeeperKit"]
    fight["FightRules"]
    kit["Tabletop Kit"]
    ios --> ui
    mac --> ui
    ui --> imp
    ui --> paizo
    ui --> demo
    ui --> core
    demo --> imp
    demo --> core
    imp --> core
    paizo --> core
    ui --> fight
    core --> fight
    core --> kit
    fight --> kit
```

### Outside the app

Turnkeeper always starts the exchange itself. *An arrow means "starts an exchange with".*

```mermaid
flowchart LR
    app["Turnkeeper"]
    app --> cloud["iCloud private database"]
    app --> shared["Shared library folder"]
    app --> table["Devices at the table"]
    app --> paizo["paizo.com"]
    app --> warhorn["Warhorn"]
    app --> demi["Demiplane"]
    app --> pawn["Pawn Shop"]
    app --> pluck["Pluck's clipboard data"]
    app --> scroll["Scrollkeeper's downloads"]
```

| Outside | What Turnkeeper gives | What it takes |
| --- | --- | --- |
| iCloud private database | Its library records, and the shared library's | The same, from the user's other devices |
| Shared library folder | Custom creatures, pasted art, PDF art | The same, from the other apps |
| Devices at the table | The player screen, and the art on it | Another table's player screen |
| paizo.com | A session report, the GM's sign-in, character numbers | The result, and characters' names |
| Warhorn | The name being typed | Published scenarios: title, levels, cover address |
| Demiplane | A character's ID | The character sheet and portrait |
| Pawn Shop | A list of the pawns that encounters need | Nothing |
| Pluck | Nothing | Stat blocks and pictures, by paste or drop |
| Scrollkeeper | Nothing | The folder of downloaded PDFs, read in place |

What two apps agree on is described once, in Tabletop Kit's [COOPERATION.md](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md). These parts are about Turnkeeper:

- [Scrollkeeper's shared folder](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-shared-folder)
- [The shared library](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#the-shared-library)
- [iCloud](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#icloud)
- [Pawns to print](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#pawns-to-print)
- [Stat blocks](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#stat-blocks)

## Dependency graph

No target points back up, so there are no cycles between modules. *An arrow means "declares a dependency on".*

```mermaid
flowchart TB
    mac["Turnkeeper"] --> ui["TurnkeeperUI"]
    snap["CardSnapshots"] --> ui
    ui --> paizo["PaizoReporting"]
    ui --> imp["CharacterImport"]
    ui --> demo["DemoContent"]
    ui --> core["TurnkeeperKit"]
    ui --> fight["FightRules"]
    core --> fight
    fight --> kit
    ui --> kit["Tabletop Kit"]
    paizo --> core
    paizo --> kit
    imp --> core
    demo --> imp
    demo --> core
    demo --> kit
    core --> kit
    best["BestiaryImport"] --> kit
```

**Method:** the arrows are the non-test targets of `Package.swift`, as printed by this command. The products of Tabletop Kit are drawn as one box.

```sh
swift package dump-package | python3 -c '
import json, sys
for target in json.load(sys.stdin)["targets"]:
    print(target["name"], [next(iter(d.values()))[0] for d in target["dependencies"]])'
```

- The iPad and iPhone app isn't in `Package.swift`. `ios/Turnkeeper.xcodeproj` links the product `TurnkeeperUI`.
- `BestiaryImport` is a tool that writes the bundled bestiary. `CardSnapshots` is a tool that draws cards to files. Neither is part of the app.
- There are test targets for TurnkeeperKit (which tests FightRules too), PaizoReporting, CharacterImport, DemoContent, BestiaryImport and TurnkeeperUI. The last one is small: most screens are covered only by the UI tests in `ios/UITests`.

### Which kit products each target declares

| Target | Tabletop Kit products |
| --- | --- |
| FightRules | Bestiary |
| TurnkeeperKit | Bestiary, CreatureArt, OrganizedPlay, PictureText, SharedLibraries, TablesideShared, TablesideSync |
| TurnkeeperUI | AppNotices, ArtExtraction, ArtPieces, BattleCards, CreatureArt, DocumentCapture, OrganizedPlay, PaintedSkins, SharedLibraries, TablesideAccounts, TablesideShared, TablesideSync |
| PaizoReporting | OrganizedPlay, TablesideAccounts, TablesideShared |
| DemoContent | Bestiary, OrganizedPlay |
| BestiaryImport | CreatureImport, SourceAttribution |

Some files import a module that their target doesn't declare. The manifest is incomplete there:

| Target | Imports without declaring |
| --- | --- |
| TurnkeeperKit | ArtExtraction |
| TurnkeeperUI | Bestiary |
| CharacterImport | Bestiary |
| CardSnapshots | Bestiary, TurnkeeperKit |

## AppModel, the hub

`AppModel` holds the library, the current selection, what is on screen, and nearly every service. It is one `@Observable` class on the main actor, with 17 extension files.

Every group of screens depends on it. *An arrow means "reads or calls".*

```mermaid
flowchart LR
    plan["Planning"] --> model["AppModel"]
    org["Org Play and reporting"] --> model
    board["Fight board and cards"] --> model
    sub["Subsystem boards"] --> model
    look["Skins and shared views"] --> model
```

Behind it are the services it creates and hands out. *An arrow means "holds".*

```mermaid
flowchart LR
    model["AppModel"]
    model --> lib["Library"]
    model --> store["Stores for files"]
    model --> sync["CampaignSync and LibrarySync"]
    model --> art["CreatureArtStore"]
    model --> paizo["Paizo account and lookups"]
```

What this means in practice:

- **Any screen can change anything.** `model.library` is readable and writable everywhere, and a change is saved by itself 0.6 seconds later.
- **The app's launch is in there too.** `AppModel.live()` opens the files, moves older data along and starts the sync.
- **It also carries screen state**: open sheets, questions waiting for the GM, progress texts and error messages.
- **Planning leans on it most**, then Org Play. The two boards need far less.
- **Three shared objects sit beside it.** `PlayerDisplay`, `TableSharing` and `TableFollowing` are singletons, and the first two hold a reference to `AppModel`.
- **There can be two models at once.** `ShownLibrary` holds the GM's own, and the demo's while Try the Demo is open. It tells the player screen and table sharing which of the two they show.

## Subsystems

*In every diagram of this section an arrow means "calls".* Two tables come first: who does what, and where.

| Subsystem | Responsible for | Not responsible for | Owns | Called by |
| --- | --- | --- | --- | --- |
| **Library and sync** | Records, saving, merging, iCloud, `.turnkeeper` files | What a rule or a screen means by a record | `Library`, `library.json`, the sync state | AppModel |
| **Planning** | Campaigns, scenarios, encounters, parties, handouts | Running a fight | Nothing stored: it edits the library | `RootView` |
| **Fights** | Turn order, hit points, conditions, reminders, undo | The stat blocks and their math (the kit) | The `CombatState` in a `CombatSession`. Undo is in memory. | `RootView` |
| **Voice initiative** | Hearing names and numbers | Deciding the turn order | The microphone while its screen is open | The fight board |
| **Subsystem boards** | Chase, infiltration, influence, research, victory points | Fights | The `SubsystemRun` in a `CombatSession`. Undo is in memory. | `RootView` |
| **Org Play** | Society sessions, People, seats, kept forms | Sending anything to paizo.com | `OrgPlaySession`, `OrgPlayPlayer`, `OrgPlayForm` | Planning, `RootView` |
| **Reports to Paizo** | Signing in, filling in the form, looking characters up | Which players and numbers are right | The web page of a report. The account is in the Keychain. | The report sheet, Accounts, People, seats |
| **Player screen and sharing** | What the players see, here and on their devices | The GM's view | What is on show, and the followers. Nothing in the library. | Both boards, handouts, `RootView` |
| **Creature art** | Finding and drawing a creature's picture | Reading PDFs (the kit) | The match between creatures and art, in memory | Every view that shows a creature |
| **Skins** | The Flat and painted looks | What a page contains | The style setting | Every screen |
| **Character import** | Demiplane sheets and the iconic pregens | Saving them | Nothing | AppModel, the party's screens |
| **Demo** | Sample data and stand-ins for the outside | Real data: it has no library file | Nothing stored; its pictures are in a temporary folder until the GM leaves | `AppModel.live()`, `ShownLibrary` |

Where each one lives and runs. Most subsystems cross a module line: the rules are in one module and the screens in another.

| Subsystem | Module | Runs on |
| --- | --- | --- |
| **Library and sync** | TurnkeeperKit. Opening the files and starting the sync: TurnkeeperUI. | Main actor. The kit's `LibrarySync` is an actor of its own. |
| **Planning** | TurnkeeperUI. Its records: TurnkeeperKit. The encounter budget: FightRules. | Main actor |
| **Fights** | Rules: FightRules. Board: TurnkeeperUI. | Rules: anywhere, they are values. Board: main actor. |
| **Voice initiative** | Listening and its screen: TurnkeeperUI. Understanding: FightRules. | Main actor. Sound arrives on an audio thread. |
| **Subsystem boards** | Rules: FightRules. Boards and editors: TurnkeeperUI. | Rules: anywhere. Board: main actor. |
| **Org Play** | Records and rules: TurnkeeperKit. Screens: TurnkeeperUI. | Main actor. Reading a form's text runs off it. |
| **Reports to Paizo** | Talking to paizo.com: PaizoReporting. The draft, the record and the lookup's answers: TurnkeeperKit. Sheets: TurnkeeperUI. | Main actor. Calls wait in one queue. |
| **Player screen and sharing** | What is sent, and the network: TurnkeeperKit. Views, `TableSharing`, `TableFollowing`: TurnkeeperUI. | Main actor. `TableHost` has a queue and an actor. |
| **Creature art** | Lookup and views: TurnkeeperUI. Pasted art and its files: TurnkeeperKit. | Main actor. `CreatureArtStore` and `ArtLoader` are actors. |
| **Skins** | TurnkeeperUI | Main actor |
| **Character import** | Reading sheets: CharacterImport. The character types: TurnkeeperKit. Sheet: TurnkeeperUI. | Anywhere |
| **Demo** | What it shows, and the stand-in for the internet: DemoContent. Building the library, and `ShownLibrary`: TurnkeeperUI. The stand-in for paizo.com: PaizoReporting. | Main actor |

### Library and sync

`Library` is one value with an array for each of 13 kinds of record. Deleted records stay as markers, so a deletion can reach the other devices.

A save has two destinations, the shared library and `library.json`, and each has its own sync.

```mermaid
flowchart TB
    model["AppModel"] --> shared["SharedCreatureStore"]
    model --> file["LibraryFile"]
    model --> ls["LibrarySync (kit)"]
    model --> cs["CampaignSync"]
    model --> pack["LibraryPackage"]
    ls --> cs
    cs --> merge["LibraryMerger"]
    model --> merge
    shared --> sl["SharedLibrary (kit)"]
    merge ~~~ room[" "]
    style room fill:none,stroke:none
```

- **Custom creatures and pasted art** go to the shared library. The kit's `LibrarySync` syncs them.
- **Everything else** goes to `library.json`. `CampaignSync` syncs it, one iCloud record for each library record.
- `CampaignSync` doesn't know `AppModel`. It asks for what it needs through the protocol `CampaignSyncHost`, which `AppModel` implements. This is the cleanest seam in the app, and a pattern to copy.
- `LibraryMerger` serves both iCloud and imported files.

Details: [Library](docs/specs/turnkeeper/design.md#library).

### Planning

The planner is a page for each kind of thing, and each page saves through the hub.

```mermaid
flowchart LR
    root["PlannerView"]
    root --> lists["Sidebar and campaign list"]
    root --> scen["ScenarioView"]
    root --> enc["EncounterEditorView"]
    root --> sub["SubsystemEditorView"]
    root --> party["PartyEditorView"]
    lists --> model["AppModel"]
    scen --> model
    enc --> model
    sub --> model
    party --> model
```

- `PlannerView` also opens handouts, and the session and person pages of Org Play.
- A plan edit goes through `editVariant` or `editPlan`. They ask first when the edit would reset a fight in progress.
- The five subsystem editors live here, not with the subsystem boards.

### Fights

The board never changes a fight directly: each change goes through its controller, which saves it and keeps it for undo.

```mermaid
flowchart TB
    view["BoardView"] --> ctrl["BoardController"]
    view --> players["PlayerDisplay"]
    ctrl --> adv["TurnAdvancer"]
    ctrl --> setup["CombatSetup"]
    ctrl --> model["AppModel"]
    model --> setup
    adv --> rem["ReminderRules"]
```

- `CombatSetup` turns a planned encounter and a party into the opening state.
- `TurnAdvancer` and `ReminderRules` take a state and give back a new one. They know no screen and no library.
- The controller reaches the library through `AppModel`. That is its only tie to the rest of the app's state.

### Voice initiative

Hearing and understanding are separate: one side turns sound into text, the other turns text into names and numbers.

```mermaid
flowchart TB
    screen["VoiceInitiativeScreen"] --> voice["VoiceInitiative"]
    screen --> num["SpokenNumberParser"]
    screen --> ctrl["BoardController"]
    voice --> feed["VoiceAudioFeed"]
    feed --> spec["SpectrumAnalyzer"]
    ctrl --> name["SpokenNameMatcher"]
    ctrl --> roster["InitiativeRoster"]
```

### Subsystem boards

All five kinds share one board, one controller and one engine. Only the rules differ.

```mermaid
flowchart TB
    view["SubsystemBoardView"] --> ctrl["SubsystemController"]
    view --> players["PlayerDisplay"]
    ctrl --> adv["SubsystemAdvancer"]
    ctrl --> model["AppModel"]
    model --> setup["SubsystemSetup"]
    adv --> rules["SubsystemRules"]
```

- `SubsystemRules` is a protocol with one implementation for each kind: chase, infiltration, influence, research and victory points.
- A run keeps its own copy of the plan, so a later plan edit doesn't change it by surprise.
- The subsystem rules use a few combat types. No combat file names a subsystem type.

Details: [Victory Point subsystems](docs/specs/turnkeeper/design.md#victory-point-subsystems-r10).

### Org Play

The screens are thin, and the rules are extensions of `Library`.

```mermaid
flowchart TB
    page["OrgPlaySessionView"] --> here["WhosHereSheet"]
    page --> model["AppModel"]
    here --> model
    people["PeopleListView"] --> model
    read["ReadFormSheet"] --> model
    model --> rules["Library's Org Play extensions"]
    model --> form["FormRecognizer"]
```

- **A session's seats look like a party.** `AppModel.party(_:)` builds an in-memory `Party` from the seats, so fights and reports need no second code path. Every save of a table therefore goes through `saveTable`, which puts it back where it came from.
- **Moving in.** Tables and reports from before sessions existed become sessions and People. This runs at launch, after an import and after a sync, and gives the same result on every device.
- `FormRecognizer` reads the text of a kept form. The GM confirms every number before it is filled in.

Details: [Org Play sessions](docs/specs/turnkeeper/design.md#org-play-sessions-r14).

### Reports to Paizo

Three features need paizo.com, and all three go through `PaizoReporter`.

```mermaid
flowchart TB
    sheet["ReportSessionSheet"] --> run["ReportRun"]
    run --> rep["PaizoReporter"]
    look["PaizoCharacterLookup"] --> rep
    acc["PaizoOrganizedPlayAccount"] --> rep
    rep --> page["ReportPage"]
    rep --> queue["PaizoCalls"]
    rep --> pass["PaizoPassword"]
    queue ~~~ room[" "]
    style room fill:none,stroke:none
```

- `ReportPage` is a protocol. In the app it is `WebReportPage`, a web view. In the demo and the tests it is a stand-in that reaches nothing.
- `PaizoCalls` is the app's one queue, so a report, a sign-in and a lookup never call at the same time.
- `PaizoReporter` decides. The script in the page only reads and writes fields.

Details: [Reporting to Paizo](docs/specs/turnkeeper/design.md#reporting-to-paizo-r13).

### Player screen and table sharing

Whatever the players may see goes through one object, `PlayerDisplay`.

```mermaid
flowchart TB
    board["BoardView"] --> display["PlayerDisplay"]
    sub["SubsystemBoardView"] --> display
    hand["HandoutView"] --> display
    display --> sharing["TableSharing"]
    sharing --> host["TableHost"]
    sharing --> model["AppModel"]
```

A device that follows another table uses a separate path.

```mermaid
flowchart TB
    root["RootView"] --> viewer["TableViewer"]
    viewer --> following["TableFollowing"]
    following --> follower["TableFollower"]
```

- Sharing sends **data, never a look**. The follower draws with its own skin.
- The follower keeps art in memory only.
- `PlayerDisplay` and `TableSharing` call each other: one says "something changed", the other reads what is on show.

Details: [Sharing the player screen](docs/specs/turnkeeper/design.md#sharing-the-player-screen-r9).

### Creature art

A view asks for a picture by its path, and `AppModel` finds out where it is.

```mermaid
flowchart TB
    img["ArtImage"] --> model["AppModel"]
    page["CreatureArtView"] --> model
    page --> dl["ScrollkeeperDownloads"]
    model --> match["LibraryArtMatcher (kit)"]
    model --> store["CreatureArtStore (kit)"]
    model --> loader["ArtLoader"]
    model --> sync["LibrarySync (kit)"]
    loader ~~~ room[" "]
    style room fill:none,stroke:none
```

- Pasted art wins. Next comes art that the creature already has, then art matched from the user's PDFs.
- `LibrarySync` is asked for a picture only when this device lacks it.

Details: [Creature art](docs/specs/turnkeeper/design.md#creature-art).

### Character import and the demo

Both bring in people and data that nobody typed.

```mermaid
flowchart TB
    sheet["DemiplaneImportSheet"] --> model["AppModel"]
    model --> imp["DemiplaneImporter"]
    imp --> client["DemiplaneClient"]
    model --> pregens["PregenCatalog"]
    model --> demo["DemoLibrary"]
    shown["ShownLibrary"] --> model
    shown --> demo
    demo --> content["DemoContent"]
```

- **Try the Demo** opens a second model beside the GM's own, through `ShownLibrary`. The GM's own is saved first, and stays the only one that saves and syncs. The demo's requests end in `DemoNetwork`, which reaches nothing, and its report page is a stand-in.
- That the demo is open is stored nowhere, so quitting leaves it. A file opened from outside the app leaves it too, because it is meant for the GM's own library.
- The demo's bar says what is open and leads out. On a Mac it is in the title bar (`DemoBarInTitle`): in the window's content it would push the toolbar's shadow onto the first rows of every list.

- `--demo` at launch gives a model without a library file. It saves no library, never syncs, and has stand-ins for paizo.com, Warhorn, the Keychain and the clipboard.
- The UI tests and the store screenshots run on the demo. Its launch arguments are therefore a contract with the tests.

### Skins

There is no diagram, since everything uses it: `boardSkin(for:)` puts the skin of the current game into the environment, and views read it there. The tables and the painted controls come from the kit. Turnkeeper adds its own strips, chips and planner rows. Details: [Painted boards](docs/specs/turnkeeper/design.md#painted-boards-r11).

## How data moves

### A change arrives from iCloud

The library is saved **before** the sync state. The other way around, a crash in between would make the old library look like a new edit.

*An arrow is a call, and a dashed arrow is an answer.*

```mermaid
%%{init: {"sequence": {"mirrorActors": false, "bottomMarginAdj": 70}}}%%
sequenceDiagram
    participant K as LibrarySync (kit)
    participant C as CampaignSync
    participant M as LibraryMerger
    participant A as AppModel
    K->>C: received(changes)
    C->>C: hold back what can't be applied yet
    C->>M: mergeSynced(record)
    M-->>C: merged library
    C->>A: set library
    C->>A: saveNow()
    C->>C: save the sync state
    K->>C: phaseChanged(didFetch)
    C->>C: move in Org Play records
    C->>A: set library, saveNow()
```

- Two kinds of record are held back: the fight on screen, and a record in a later format than this build reads.
- The move-in waits for the end of the fetch, because one page can hold half of a change. It saves only when it made something.

### A session is reported to paizo.com

From the moment Save is pressed, nothing is tried again, because the session may already exist.

```mermaid
%%{init: {"sequence": {"mirrorActors": false, "bottomMarginAdj": 70}}}%%
sequenceDiagram
    participant S as ReportSessionSheet
    participant R as ReportRun
    participant P as PaizoReporter
    participant W as paizo.com page
    participant A as AppModel
    S->>R: submit(draft)
    R->>P: report(submission)
    P->>W: sign in, find the event
    P->>W: open a session, fill in the form
    W-->>P: names of the GM and characters
    P->>W: save
    W-->>P: session number
    P-->>R: reported
    R-->>S: the record to keep
    S->>A: markReported(session, record)
```

- When paizo.com doesn't know a character, the run stops before Save and asks the GM.
- `markReported` stores the report, points the session to it and deletes the session's fights.

### Share with Players

Each snapshot is complete, so a follower can join or come back at any time.

```mermaid
%%{init: {"sequence": {"mirrorActors": false, "bottomMarginAdj": 70}}}%%
sequenceDiagram
    participant B as BoardView
    participant D as PlayerDisplay
    participant S as TableSharing
    participant H as TableHost
    participant F as Follower's device
    F->>H: join
    H-->>F: welcome, latest snapshot
    B->>D: set fight
    D->>S: refresh()
    S->>H: show(content)
    H->>F: snapshot
    F->>H: needArt(id)
    H->>S: ask for the picture
    S-->>H: image
    H-->>F: art
```

## What is stored where

This is what a refactoring must not break.

### Files and settings

The first five are in the folder `Turnkeeper` in Application Support.

| Thing | Where it lives | Owner | Who else reads it |
| --- | --- | --- | --- |
| The library, without live custom creatures and art | `library.json` | Library | An older build on the same device |
| What iCloud holds, and what is held back | `campaign-sync-state.json` | Sync | An older build |
| Pictures of handouts | `Art/` | Planning | Sync, table sharing |
| PDFs of kept forms | `Forms/` | Org Play | Sync |
| How far the shared library was read | `shared-library-position.json` | Library | Nobody |
| Custom creatures, pasted art, PDF art | The shared library, in the app group | Tabletop Kit | The other Tableside apps |
| Scenario covers | `Covers/` in Caches | Planning | Nobody. The system may empty it. |
| Paizo account | Keychain | Reports to Paizo | The user's other devices, with iCloud Keychain |
| That paizo.com refused the password | Settings, `paizoRefusedSignIn` | Reports to Paizo | Nobody: each app keeps its own under this name |
| Look, last campaign, pane sizes, table codes and other choices | Settings | The screen that shows them | Nobody |
| An exported campaign | A `.turnkeeper` file | Library | Turnkeeper on another device, also an older one |

If the shared library can't be opened, `library.json` keeps everything and `Art/` holds the pasted art too. That fallback is a real path, not a leftover.

### iCloud records

All are in the zone `Turnkeeper` of the suite's private database. Each holds the record as JSON, and its format number.

| Record type | Holds | Owner | File with it |
| --- | --- | --- | --- |
| `TurnkeeperCampaign` | A campaign or event | Planning | |
| `TurnkeeperParty` | A party and its members | Planning | |
| `TurnkeeperScenario` | A scenario | Planning | |
| `TurnkeeperEncounter` | An encounter, or a subsystem's plan | Planning | |
| `TurnkeeperHandout` | A handout | Planning | Its picture |
| `TurnkeeperCreatureNote` | A note on a creature | Planning, fights | |
| `TurnkeeperSession` | A fight or a subsystem run | Fights, subsystem boards | |
| `TurnkeeperSessionReport` | A report sent to Paizo | Reports to Paizo | |
| `TurnkeeperOrgPlaySession` | A Society session | Org Play | |
| `TurnkeeperOrgPlayPlayer` | A person | Org Play | |
| `TurnkeeperOrgPlayForm` | A kept form | Org Play | Its PDF |

The other readers are Turnkeeper on the user's other devices, **including older versions**. Custom creatures and pasted art are not in this zone. They travel with the shared library.

## Rules that hold it together

**Between modules**

- FightRules imports no SwiftUI, and nothing from the other Turnkeeper modules.
- TurnkeeperKit imports no SwiftUI, and only FightRules from the other Turnkeeper modules.
- CharacterImport and PaizoReporting don't know each other, and neither knows TurnkeeperUI.
- DemoContent knows no screens. What it needs from the app is told to it (`DemoOptions`).
- Only PaizoReporting reports to, signs in to or looks characters up on paizo.com. TurnkeeperUI shows its web view, but doesn't drive it.
- `Package.swift` keeps our own modules apart. The rest is habit, and **between the folders of one module nothing is enforced.**

**For stored data**

- An older build must never lose data. A new stored value needs a new `StoredFormat`, required only of the records that use it.
- A new kind of record gets an iCloud type of its own.
- Some record IDs are made from a text (`UUID(seed:)`), so that every device makes the same one. Those texts are part of the format.
- Stored subsystem types hold no sets, because their order would change the digest that sync compares.
- A change to what table sharing sends needs a new `TableProtocolVersion`, and a downgrade for older followers.

**For changes**

- A change to a fight or a run goes through its controller. Otherwise it can't be undone.
- Every save of a table goes through `AppModel.saveTable`.
- A screen that keeps a draft must save it when the app leaves the foreground and when the Mac app quits.
- Every request to an outside service names the app. `OutsideRequests` and the kit do that.

## Where it has sprawled

- **Two modules hold nearly everything.** Both are over the suite's size limit for a module, and CI lets them pass only through a ceiling of their own.
- **The screen folders form a knot.** They name each other's types in both directions:

| Folder | Uses | And is used by it for |
| --- | --- | --- |
| `Planning` | `OrgPlay`: session and person pages | The party picker, the scenario grid, the number field |
| `Planning` | `Subsystems`: the rules button | The target editor, `HandoutImage`, `WrappingRow` |
| `Planning` | `Board`: the condition editor | The bestiary browser, the event editor |
| `Board` | `Cards`: the battle card, the player screen | The board's background, the condition chips |
| `Cards` | `Sharing`: "something changed" | The player screen's layout |
| `OrgPlay` | `Reporting`: the name reminders | The GM's rows, Scan Form |

- **TurnkeeperKit has one too.** `Library` names types from `OrgPlay`, `Characters`, `Rules` and `Sync`, and all of those name types from the `Library` folder. `Sharing` stays out of it.
- **The sync knows Org Play.** `CampaignSync` calls the move-in itself.
- **The manifest is incomplete**, as listed under the dependency graph.
- **A leftover:** the app uses `ReportDraftStore` only to delete the file that an older version wrote. The rest of it is unused.

# Part 2: Where it should go

This is a proposal. Each step stands alone, and the app can ship after any of them.

**Why:** the limit is 5,000 lines of code for a module. TurnkeeperKit has about one and a half times that, and TurnkeeperUI nearly four times. More important than the number: today nothing stops a new screen from reaching into everything.

## The logic: three cuts

The first is done: the fight rules are at the bottom, in FightRules. Org Play moves on top of the stored library. *An arrow means "imports".*

```mermaid
flowchart TB
    paizo["PaizoReporting"] --> org["OrgPlayLogic (new)"]
    paizo --> core["TurnkeeperKit"]
    imp["CharacterImport"] --> core
    org --> core
    org --> fight["FightRules"]
    core --> fight
    share["TableLink (new)"] --> fight
```

| Module | Holds | Why |
| --- | --- | --- |
| **FightRules** | Combat, subsystem rules, layouts, spoken names and numbers | It needs nothing of ours, and touches nothing stored outside its own types. |
| **TableLink** | The network part of table sharing | It needs only what a player screen shows. |
| **OrgPlayLogic** | Seating, People, reading forms, lookups, the move-in | It is the largest part that isn't storage. |
| **TurnkeeperKit** | Records, formats, merging, sync | The stored types stay together, Org Play's three among them. |

What stands in the way:

- **FightRules** (done): the few files that join a fight or a subsystem to the library stayed behind. `InitiativeRoster` stayed too, because it names a stored character.
- **OrgPlayLogic:** the sync must stop calling the move-in. It asks its host instead, through `CampaignSyncHost`, at the same point and still before the save. This comes first, as a change of its own with a test for the order.
- **OrgPlayLogic:** the library calls a few small Org Play functions when it deletes and cleans up. They have to move down to it.

## The screens: one cut, then decide

The knot becomes layers, with the look at the bottom. *An arrow means "imports".* Arrows that follow from others are left out.

```mermaid
flowchart TB
    app["TurnkeeperUI: AppModel, windows, demo"] --> plan["PlanningScreens (new)"]
    plan --> org["OrgPlayScreens (new)"]
    plan --> board["BoardScreens (new)"]
    board --> sub["SubsystemScreens (new)"]
    org --> look["TurnkeeperLook (new)"]
    sub --> look
```

**The pattern:** a screen module declares a small protocol with what it needs, and `AppModel` implements it. `CampaignSyncHost` already works that way.

How many members of `AppModel` each group uses today shows how hard its cut is:

| Order | Group | Members of `AppModel` | In the way |
| --- | --- | --- | --- |
| 1 | Look | 5 | Four files that read `AppModel` |
| 2 | Subsystem boards and their editors | 13 | Small views shared with the fight board, the rules texts in `Resources` |
| 3 | Fight board, cards, sharing | 24 | The bestiary browser and event editor from Planning, two singletons |
| 4 | Org Play and reporting | 53 | Pickers from Planning, drafts saved on the way to the background |
| 5 | Planning | 92 | Everything above |

- **Only the first two are proposed now.** The pattern is untried here, and a view that binds to `$model.something` needs another way to do it. The subsystem boards are the smallest place to find out.
- **Org Play shouldn't get a protocol with 53 members.** That would be `AppModel` under another name. Its extensions should first become an object of their own that `AppModel` holds, and that doesn't hold `AppModel`.
- **The other three are a choice for later:** more cuts, or a ceiling with a written reason.

## What must not change on the way

- Stored names, formats and the texts behind seeded IDs.
- The messages between two devices at a table.
- Launch arguments, accessibility identifiers and the names of settings. The UI tests and the users' choices depend on them.
- The coverage rule. The scripts name the measured modules one by one, so a new module has to be added there.
- A move is only a move: files keep their content, apart from imports and what has to become visible.
