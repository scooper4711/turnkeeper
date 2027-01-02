# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Try the Demo shows Turnkeeper with made-up campaigns: run a fight, play every kind of encounter and report a session,
  without an account and without changing your own library. It is on the first screen while you have no campaign, and
  in the ⋯ menu beside Add Campaign. Nothing in it is kept, and nothing goes to Paizo.
- Copy a handout to another scenario, in the same campaign or another of the same game: a long press or right-click on
  it offers Copy To.
- Copy a scenario with everything you prepared for it to another campaign or event of the same game, with Copy To in
  its menu. Sessions, fights and reports stay with the original.
- Delete a fight you started by mistake, such as at the wrong difficulty: from the board's menu while it runs, or with
  the trash button beside Resume on the session's page.
- About on the iPad and iPhone shows Turnkeeper's version and build. Press it to copy it, such as for a bug report.
- Add weak or elite creatures to an encounter: choose Weak, Normal or Elite above the bestiary's results.
- Give a creature in an encounter a name of its own, such as Grisk for a Bandit: tap Name… beside it. The board and the
  player screen show the name, and the board says which stat block it uses above the battle card. On your other
  devices, update Turnkeeper too: an older version doesn't get changes to an encounter with such a name, and can't open
  a file that has one.

### Changed
- The card the players see beside the initiative order has the name on the creature's strip, also after you rename it on
  the board. Before, it still showed the name of the stat block.
- As you type a Society scenario's name, the scenarios that match stand on plates of their own, so you can see they are
  there to pick.
- In Parchment, the selected person in People has a gold and red edge, so it stands out from the names around it.
- The player screen that covers your iPad or iPhone closes with the X in its corner, no longer with a tap anywhere, so a
  player who touches the screen doesn't uncover your board.
- Persistent damage is quicker to handle: a fixed amount, such as 2 bleed, is taken with one tap, dice get the big
  number pad, and the flat check has a button for each result.
- Adding the same creature to an encounter again raises its count, instead of adding another line for it.
- An encounter's threat now switches halfway between two XP budgets, so it has the name of the nearest one: 81 XP for
  four players reads Moderate instead of Severe. The bar's color shades from one threat to the next around that point.

### Fixed
- On an iPhone, Turnkeeper no longer opens to an empty dark screen when you have no campaign yet: it says so, with an
  Add Campaign button. The iPad and the Mac have the button too.
- On a Mac, the report sheet has its Report to Paizo button and its Form menu again, a kept reporting form can be
  removed where you view it, and Voice Initiative has How It Works and Show All. macOS left these buttons out.
- On a Mac, type a number on the hit point, initiative and persistent damage pads, and take back a digit with Delete.
  Before, only clicks on the pad's keys worked.
- On a Mac, a level's menu shows the levels at once, no longer in a submenu.
- The switch on the initiative pad is called Wins ties, which is what it does. Before, it said the opposite: Add ½ to go
  after a tie.
- A duration arrow that counts at the end of a turn, added during that combatant's own turn, lasts until the end of its
  next turn. Before, it ended with the turn it was added in, one turn early.
- When you copy an encounter from another difficulty, its events work with the copied creatures: they bring them in from
  the bench and go off at their turns. In a difficulty you copied earlier, open such an event and choose its creature
  again.
- What you type on a person's page on an iPhone is kept when you go back. Before, it was lost unless you pressed Return
  or tapped another field first.
- Turning an iPhone while you type a new complication or opportunity for an infiltration keeps the sheet open, with what
  you typed. Before, it closed and the text was lost.
- On a Mac, what you were typing on a person's page, and a change made just before you quit, are saved when you quit.
  Before, both could be lost.
- The ORC and OGL notices in About name every book the creatures, spells, feats and items come from.
- 81 feats, items and class features have their full text, such as Spellstrike and Lantern Implement. The part that pf2e
  keeps in another entry was missing, and 16 of them were blank.
- When some of the photos or files you choose for a form can't be read, Turnkeeper says so and asks whether to keep the
  other pages. Before, it left them out without a word.
- A note after a creature's AC or HP stands in one pair of parentheses, no longer in two.
- When a report to Paizo stops on the form, Turnkeeper no longer says that nothing was saved: paizo.com keeps the
  session it opened, and the message says how to finish or delete it.
- A Paizo password that paizo.com refused isn't sent again, also after you restart Turnkeeper, until you sign in
  again. It also stays in your Keychain now instead of being deleted on all your devices.
- A Paizo password you just typed for a report is sent once each time you submit, also when paizo.com's answer gets
  lost, and it is kept when paizo.com turns out to have accepted it.
- Looking characters up no longer signs in to paizo.com again and again while the site has trouble.
- A custom image from another device arrives even when the app was closed just as its change came in. Before, it never
  came.
- Swiping away a creature or event of an encounter whose fight is in progress no longer crashes the planner. During
  a fight, remove it with a long press instead, which asks before it resets the fight.
- An infiltration's objective can be removed while its run is in progress: a long press on it offers Remove
  Objective, which asks before it resets the run.
- Renaming an infiltration's objective while its run is in progress asks once, when you're done typing, instead of
  at the first letter.
- A form or handout from a device with a newer version of Turnkeeper keeps its pages or picture while it waits for
  this device to be updated.
- A kept form's pages or a handout's picture whose download from iCloud failed is downloaded again the next time
  Turnkeeper starts.
- Renaming a handout on a device where its picture hasn't arrived no longer takes the picture off iCloud. The new
  name reaches your other devices once the picture is here.
- Deleting a fight from a campaign's list asks first.
- Run no longer opens a fight that hasn't started with its old plan. When its creatures, events or party have changed
  since you set it up, it asks whether to use the new plan or keep the fight as it is.
- The card of a creature without art no longer has a flip icon that turned to an empty back.
- Share with Players and Follow a Table say what to check when the devices don't find each other within ten seconds,
  such as whether Turnkeeper may use the local network. Before, they just kept waiting.
- On a large iPhone, what you've typed stays when you turn it. Before, renaming a combatant or editing a campaign went
  back to the saved name.

## [2.5.0] - 2026-12-19

### Added
- Society events run in sessions: Start Session on a scenario (or New Session in the event's list) starts one
  today, and Who's here? builds the table on one screen: the seats so far, with what they come to, beside your
  regulars, who sit down with one tap on their last character for the event's game and stay listed,
  marked as seated, so no one is seated twice. A new player is seated in a few taps, with their Org Play # and
  character # if you have them, and Undo takes back the last seating. The session's page shows the seats and what
  they come to as people come and go (such as "14 CP · 14–15 CP", or "11 points · Base"), highlights the
  difficulty those points pick (change it any time), starts each encounter for the seated table and keeps its
  fights, and Done Playing opens Report to Paizo, where you record A to D, reputation and each player's Slow
  track, Replay and Died, then Save it for later (Return, with a keyboard) or report it at once. Your existing Society
  tables and reports move into sessions and People by themselves
- A seat's character is a menu: a regular switches to another of their characters, a new one or an iconic in two
  taps, and only their characters for the event's game are offered (a character number below 2701 is Pathfinder
  Society's, 2701 to 2799 Starfinder Society's). The level is picked from a menu of 1 to 20, and the Org Play #
  and character # can be typed on the seat as soon as you have the paper form: they are saved to the person when
  you leave the page, and a number you correct there corrects the person's too
- People, at the bottom of the sidebar: everyone who has played at your Society tables in one list, with My Card
  always first, where you fill in your own name, Org Play ID and characters, a search by name, character or
  Org Play #, and the people you haven't seated in a year folded away.
  An event still lists the people seated at its sessions. A person's page is where you edit them: their name,
  Org Play # and notes, and their characters by game, each with its character #, level and, in Pathfinder
  Society, faction. It also lists the sessions they played or ran, each a tap away
- Report to Paizo from a session's page: the sheet starts from its seats, day, GM and outcome, keeps what you
  change on the session (the GM is you, credited to one of your characters from a menu, or another GM picked from
  People and credited to one of theirs, or typed in by Org Play ID and character #, chosen the same way on the page
  and in the sheet), and closes the session's fights once it is reported. Mark as Reported does the same for a
  session reported another way, and Reported to Paizo lists a session's report by its day and scenario
- Run for: in a Society event, a scenario's page and its encounters pick one of the scenario's sessions in place of
  a party, starting on the one being played, so a fight started there runs for that session's table. No session
  (trial run) tries an encounter with four stand-ins at the scenario's lowest level, and the fight lands in Other
  fights
- Keep the paper reporting form with its session: Scan Form on a session's page, in its row's menu or in Report
  to Paizo scans it with the camera or takes it from Photos or Files (Attach Form… on the Mac, or drop a PDF on
  the session). Report to Paizo shows the form beside its fields, so you can read the handwriting while you
  type, and the form opens full screen, shares as a PDF and syncs to your other devices
- Read Form…, in a kept form's menu, fills in the Org Play # and character # it can read on the form for the seats
  that lack them, for you to confirm: each number is shown with the form's own text before anything is filled in,
  and a number it can't tie to one seat is yours to give to a seat. Handwriting will often defeat it; the form is
  read on your device
- Not Handed to HQ takes back a session marked Handed to HQ by mistake
- A session records its start time, rounded to the nearest quarter hour and changeable, and is named by its day and
  time, so the same scenario run twice at a con keeps two sessions apart
- Table Buddies: Who's here? adds an extra iconic someone plays when the table is short, at the level the
  scenario's rules give, says what gives it, and offers to change its level when players come or go. A Table Buddy is
  not reported. A player can also play an iconic as their own character, from New player, the … menu on their
  name or their seat's character menu: their seat has the iconic's full sheet and is reported under their Org
  Play ID. An iconic is for that session: next time the player is offered on their own character again, and
  the character number typed on the iconic's seat (the character the play is credited to) stays with that
  session instead of going to the player
- In People you add a person, with their first character if you like, delete one, and merge two that are the
  same player, with suggestions for likely duplicates. A merge asks whose details to keep only where the two
  differ: the name, the Org Play #, the notes (both, by default) and the name of a character # they both have,
  and tells you first which Org Play # is dropped. A player whose name you don't know yet is listed as "Unnamed player", with
  their character beside it
- Done Playing is offered when you end the fight of the scenario's last encounter, and a session's page shows
  where it stands (Playing, To report, Handed to HQ, Reported) in a step strip. A session's scenario can be changed
  until it is reported
- Type a person's Org Play # and a character # and Turnkeeper looks the character up on paizo.com by itself: on a
  person's page, for a new player in Who's here? and on a seat. It fills in the character's name, as paizo.com
  spells it, and its faction where you haven't entered any, and warns when paizo.com doesn't know the character
  or has it as another game's. Nothing you typed is changed and nothing waits for it: without a network, or
  without a Paizo account in Accounts, a small note says it wasn't looked up. After a report, a character that
  paizo.com has under another name gets a reminder for its player to rename it there

### Changed
- Report to Paizo goes easier on paizo.com: it leaves half a second between its calls, so a report takes a few
  seconds longer, and when paizo.com doesn't answer while it signs in and finds the event, it tries again by itself, up to five
  times, before it stops; once the new session is open, it stops instead of trying again.
  It never tries a rejected password again, and never anything after Save This Session
- Style (Painted or Flat) is in the Campaigns ⋯ menu, and in the View menu on the Mac, as well as the board's menu
- Paizo Organized Play sign-in moves to Accounts: Settings (⌘,) on the Mac, Accounts… in the Campaigns ⋯ menu on
  the iPad. Sign in, update the password or sign out there; an account you already use stays signed in. Report to
  Paizo still asks for the password when paizo.com does
- The event's Default GM Org Play ID moved to My Card in People: each session reports as you, or as another GM you
  pick from People or type in. An ID an event already has is still used for its sessions
- A Society scenario without levels counts as levels 1–4 in Pathfinder and 1–2 in Starfinder, so its challenge
  points and the difficulty they pick are worked out; the Levels field's prompt shows the levels assumed, and
  typing levels replaces them
- A Table Buddy's level follows the scenario's difficulties: the Guide's Adding Pregens chart for a scenario with
  Challenge Points, in either game; otherwise the pregen level (1, 3, 5 or 7) at or just below the scenario's
  lowest level, so level 7 adventures get Table Buddies too, and from level 8 none. The app says "by the Guide" only
  for the chart's level, says why a scenario gets none, and the picker tells you when an iconic has no sheet at the
  level wanted and plays at a lower one
- Export… no longer lists a Society event's tables, which are its sessions and People now
- A party member's player name sits right under the character's name, and their level is picked from a menu of
  1 to 20 instead of stepped one level at a time
- Add Creature sets its level range from two menus in one row, as Field Guide does, each level with its
  distance from the party's
- The planner's lists are painted too: campaigns under a Pathfinder and a Starfinder heading, each game in its own
  style, and the selected campaign's scenarios and parties on its stone or a starship's glowing terminal plates, with
  each scenario's encounters and handouts indented under it. Pathfinder's campaign names are in gold Cinzel capitals,
  and Society campaigns show the Pathfinder or Starfinder Society emblem.
  Flat keeps the plain lists, now with the two headings
- The planner's pages and sheets are painted too: a scenario, an encounter and a Society session, the subsystem
  editors and the sheets they open, the hit point, initiative and condition pads, People, sharing a table and Report
  to Paizo, with sections on faces, fields in wells and buttons on plates. Sign-in and Accounts keep the system's
  look, and on the Mac lists do too. Flat is unchanged
- With the Painted style Turnkeeper is always dark, its window, toolbar and sheets too, whatever the system's
  appearance, so nothing draws dark text on the dark paint in light mode. Flat follows the system as before

### Fixed
- Scenario covers are shown whole, with square corners, as Paizo's Community Use Policy asks
- On the Mac, the app no longer starts with only the Players window, and the Window menu's Turnkeeper opens the main
  window again after you closed it
- A "Beat the clock" chase no longer offers "The other side: N rounds" on its obstacles, since it has no pursuer; a value you set earlier is kept if you switch the chase type back
- Multi-line text in the planner's editors, such as What happens, an encounter's Notes, What the players are told and GM notes, reads from the left across the whole row instead of right-aligned, with its title above it on the Mac too
- Text fields in the edit sheets, such as Event ID, keep their label on iPhone and iPad once they have a value.
- An Org Play ID or character number typed quickly keeps every digit; before, the last digits could be
  lost
- A device that ran an older version while sessions reported to Paizo on another device synced now shows them as
  reported after it updates
- Add from Demiplane has one Paste button, for the character's link or a picture of its QR code, and it now takes a
  link copied from Safari's address bar. The note under it says Paste stays gray until you copy one
- On the Mac, an encounter's Add Creature, Add Custom and Add Event buttons no longer look grayed out
- Add Creature's level and rarity filters also apply to custom creatures from Pawn Shop that have no stat
  block: they count as level 0, common creatures
- In the painted style on iPhone and iPad, tapping a session's or a report's date opens the whole calendar; before,
  it showed one day of the week only
- In the painted style on iOS 27, the Form menu in Report to Paizo shows its icon and name again instead of an empty
  button
- Society scenarios show the covers Paizo keeps at Amazon, which were left out before. The privacy policy now says
  covers come from Paizo's servers and the places Paizo keeps its pictures, not from Warhorn, which keeps none

[2.5.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.5.0

## [2.4.0] - 2026-12-08

### Added
- Play by Discord: Copy Player Screen, in the board's menu, puts a picture of the player screen on the clipboard to
  paste into Discord, and on iPad and iPhone Share Player Screen sends it straight to the Discord app
- The player screen shows each combatant's conditions, such as Frightened 2 or Off-Guard, as the board does
- Report to Paizo: report a Society session from the scenario, on iPhone, iPad and Mac. Pick the table and the date,
  check A to D, mark slow track, replays and deaths, and Turnkeeper signs in to paizo.com and fills in and saves its
  reporting form. It warns about characters paizo.com doesn't know and shows anything paizo.com says, with the
  filled-in page a tap away
- Events have a Default GM Org Play ID, which a report starts from
- Society scenarios: type a scenario's name or number to look it up on Warhorn, and pick it to fill in its title,
  levels and cover. The cover shows on the scenario and in the list
- Painted boards: carved stone and parchment for Pathfinder, a starship console for Starfinder, on the player screen
  too. Style, in the board's menu, switches back to Flat
- Victory Point encounters: track a subsystem's rounds, each player's turn and the party's points beside your fights
- The player screen and following devices show a Victory Point encounter's round, who has acted and what you reveal
- Rules, on a Victory Point encounter's planner and board, shows how to run it and GM Core's rules in full
- Infiltration: objectives in order, obstacles each player overcomes alone or the group together, and Awareness
  rising with failures and time. Each player moves to the next objective as they get through
- Infiltration: Edge Points from the party's preparation, each turning a failed check into a success
- Infiltration: complications and opportunities, planned ahead or made on the spot, brought into play when the story
  calls for them
- Research: topic cards kept from session to session, each with its Research Points and what they uncover, reached
  findings plain and the rest grayed. The players see only what they have uncovered
- Influence: NPCs with their stat blocks and pictures, Influence and Discover turns, and each NPC's thresholds. The
  players see what they have discovered, and the NPC's picture large
- Chases: obstacles with Chase Points, the other side moving on each round, and who caught whom worked out for you.
  Skip the way the party didn't take where the path splits
- Choose what to export: Export… asks which scenarios, encounters, handouts and parties go in the file
- An exported file carries its creatures' art, so another GM can run it on a device without your PDFs
- `.turnkeeper` files have an icon of their own on the Mac
- Exported files are much smaller: pictures with transparency are sent as HEIC
- Open an encounter's or a scenario's pawns in Pawn Shop, ready to print, from its context menu on the Mac
- Art pasted onto a bestiary creature prints as a pawn in Pawn Shop
- On the iPad and iPhone, Share Pawn Sheet in a scenario's or an encounter's context menu sends its pawns to Pawn
  Shop, or to another device, as a sheet

### Changed
- Encounters by difficulty shows each fight's threat first, with its XP beneath
- A fight's planner has Add Creature, Add Custom, Paste and Add Event in one row under the XP budget
- In Flat, the result buttons of a Victory Point encounter are filled, so they no longer look disabled
- The star field behind Starfinder boards is now part of the Painted style; Flat is a plain dark console
- Other devices need this version to keep syncing

### Fixed
- A library saved by a newer version of Turnkeeper is no longer opened by an older one, which could lose what it
  couldn't read: it asks you to update instead
- Dragging the grips between the battle card and the notes is smooth: nothing jumps or snaps until you let go
- Typing the fourth digit of a table's code follows it; on an iPad without a keyboard, Follow took two taps
- A followed table's card backs show the card frame and background, as on the GM's device
- Hit points stay on one line on narrow strips, such as on an iPhone
- A device joining a table just as something changes is no longer dropped and made to reconnect
- Devices following a table no longer stay a step behind after two quick changes
- Saving a fight's event without changing it no longer asks to reset the fight
- On the iPhone Duo, the players of a Victory Point encounter no longer run under the clock, and the bestiary's Done
  stays on screen

[2.4.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.4.0

## [2.3.0] - 2026-11-24

### Added
- Hold Society records back from older versions
- Warn before leaving Society play and tighten Society numbers
- Work out what leaving Society play hides
- Show Society features only in Society events
- Add a Society setting to campaigns and Society numbers to members

### Fixed
- Keep the party icon inside the row's highlight on the iPad
- Show one difficulty and keep the Event ID outside Society play
- Pin campaigns outside Society play to the base difficulty

### Changed
- Update tabletop-kit to 1.19.1
- Put a member's Society number under the name, small and faded
- Require tabletop-kit 1.19.0
- Require tabletop-kit 1.18.0
- Pin the App Store tools to tabletop-kit 1.17.0
- Require tabletop-kit 1.17.0
- Require tabletop-kit 1.16.0
- Update the Artwork submodule to 457740e

[2.3.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.3.0

## [2.2.0] - 2026-11-24

### Added
- Explain voice initiative before it first listens
- Replace hold-to-talk with the voice initiative screen
- Add the listening meter and voice initiative rows
- Measure frequency bands for a listening meter
- Keep the party's seating order for voice initiative
- Recognize natural rolls and spoken names
- Sync the library through iCloud in the app
- Add the iCloud sync handler for campaigns
- Merge synced records against their last version

### Fixed
- Keep the voice screen listening through interruptions
- Ignore table talk on the voice initiative screen
- Save changes from iCloud before recording them
- Name imported characters instead of keeping Player 1
- Stop number fields repeating their row's title
- Delete what arrives inside a deleted campaign
- Warn only about PDFs a creature needs
- Stop Creature Art's buttons filling the sheet
- Keep deleted records deleted
- Warn only about PDFs whose art can't be shown

### Changed
- Describe the always-listening voice screen in privacy texts
- Remove the hold-to-talk initiative target
- Specify the voice initiative screen
- Add the shared App Store pipeline
- Require tabletop-kit 1.15.0
- Name the CloudKit environment in iPad builds
- Sign builds for iCloud
- Name the table transport for what it is
- Drop the nearby sync Bonjour service
- Remove Sync with Nearby Device
- Specify syncing the library through iCloud

[2.2.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.2.0

## [2.1.0] - 2026-11-21

### Added
- Rename a strip from its menu on the board
- Mark a strip dead or revive it from the board
- Count dead enemies as down, and gray them out on the player screen
- Skip dead strips in the initiative order
- Add creatures as allies, and switch a strip's side
- Add a creature to a fight from the board
- Share the player screen with the players' devices
- Run on the iPhone

### Fixed
- Show the About screen from the iPad's menu bar
- Knock allies out with the swipe instead of killing them
- Close the gap around a creature's starting conditions on the iPhone
- Paste creature art on iOS 27

### Changed
- Require tabletop-kit 1.12.0
- Update tabletop-kit to 1.11.4
- Time out CI jobs instead of waiting 6 hours
- Require tabletop-kit 1.11.3
- Require tabletop-kit 1.11.2
- Pin the GitHub actions to commit hashes
- Run the tests on the self-hosted Mac mini
- Require tabletop-kit 1.11.1
- Require tabletop-kit 1.11.0
- Require tabletop-kit 1.10.0
- Require tabletop-kit 1.9.0
- Require tabletop-kit 1.8.1
- Require tabletop-kit 1.8.0
- Require tabletop-kit 1.7.0
- Require tabletop-kit 1.6.0
- Require tabletop-kit 1.5.0
- Require tabletop-kit 1.4.1
- Require tabletop-kit 1.4.0
- Drop the AI disclosure rule from CONTRIBUTING
- Keep the release checkout to one with block
- Number every build by the commits on main
- Number every build by the commits on main
- Specify About in the iPad's menu bar
- Specify that a swipe knocks allies out
- Specify renaming a strip on the board
- Specify the Dead status for strips
- Send any protocol's messages over a channel
- Scroll to the creatures before opening a card in the screenshot tour
- Tap the glossary popover's own link

[2.1.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.1.0

## [2.0.1] - 2026-11-13

### Fixed
- Match the Challenge Points presets to the organized play brackets
- Stop the iPad app crashing at launch on a Mac

[2.0.1]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.0.1

## [2.0.0] - 2026-11-13

### Added
- Read Scrollkeeper's App Group folder on iPad
- Build Turnkeeper for the Mac App Store

### Fixed
- Drop the alpha channel from the iOS App Store icon
- Open Device Hub after starting the iPad simulator
- Declare file attributes in the privacy manifest as Pawn Shop does

### Changed
- Set the category to role-playing games
- use the exact Community Use notice wording
- Say what deleting the app leaves on a Mac
- Rewrap the review notes line

[2.0.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v2.0.0

## [1.4.1] - 2026-10-25

### Fixed
- Stop conflict copies of records only one device edited

[1.4.1]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.4.1

## [1.4.0] - 2026-10-25

### Added
- Add Table Buddies (iconic pregens) to parties

[1.4.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.4.0

## [1.3.0] - 2026-10-24

### Added
- Sync party members one at a time
- Offer to open a blank Demiplane sheet on Demiplane
- Show that a nearby sync is in progress

### Fixed
- Name the At Table / Away toggle on party members
- Keep Demiplane sheets when an export is blank or a sync conflicts
- Stamp the iPad build with the release version

[1.3.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.3.0

## [1.2.4] - 2026-10-23

### Fixed
- Paste images copied from a PDF viewer as rich text

[1.2.4]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.2.4

## [1.2.3] - 2026-10-23

### Added
- Paste PDF pages as handouts and creature art
- Reopen the campaign that was open last

### Fixed
- Give Starts on bench its own line on the iPad

[1.2.3]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.2.3

## [1.2.2] - 2026-10-23

### Fixed
- Let the iPad choose a device to sync with

[1.2.2]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.2.2

## [1.2.1] - 2026-10-23

### Fixed
- Show party members' names again, one row per character

### Changed
- Describe the v1.2.0 changes in the CHANGELOG

[1.2.1]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.2.1

## [1.2.0] - 2026-10-23

### Added
- Party members have a player's name and notes
- "Show Player Names" in the board's Fight menu shows "Character (Player)" on PC tiles (GM view only)

### Changed
- Knocking out a strip now applies unconscious and prone alongside dying
- Swiping right to left (or the context menu) on a dying strip stabilizes it: dying ends, unconscious stays, and wounded goes up by 1
- Stabilized and unconscious enemies show as down on the players' screen

[1.2.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.2.0

## [1.1.1] - 2026-10-20

### Added
- Import shared Demiplane characters without signing in
- Run Turnkeeper in the App Sandbox

### Fixed
- Let the whole party member row answer a right-click
- Swipe battle strips with two fingers on a Mac trackpad
- Lay out a creature's row for the Mac, with a trash button
- Bundle the universal binary from where SwiftPM built it

### Changed
- Specify importing shared characters without signing in
- Run the weekly pf2e update off the hour
- Take Tabletop Kit 0.15.1
- Specify running in the App Sandbox
- Watch every pf2e file the import reads
- Gate releases on the coverage check, as CI does

[1.1.1]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.1.1

## [1.1.0] - 2026-10-15

### Added
- List the bundled licenses on the About screen
- Bundle the license texts the app's content requires
- Show and use the picked difficulty for either scheme
- Pick Starfinder's Easier, Base or Harder from the party's points

### Fixed
- Resolve SonarCloud medium and high findings
- Decide sign-in navigation with a completion handler
- Limit the Demiplane sign-in to its own sites
- Write converted fonts only inside the repository
- Keep the Demiplane sign-in on secure pages

### Changed
- Add CI, SonarCloud, release and platform badges
- Exclude asset catalogs from SonarCloud analysis
- Share read-only bindings and alert cancel buttons
- Grant write access per job in the pf2e update
- Add CI with SonarCloud analysis
- Say the toolkit is Mac apps, two also on the iPad
- Credit the Roboto fonts
- Specify the license texts on Turnkeeper's About screen
- Tap the card where no link is, and find a PC card by its trait
- Rename the suite the Tableside Toolkit
- Specify Starfinder's Easier, Base and Harder by party points
- Sell the linked battle cards, live conditions and reusable encounters

[1.1.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.1.0

## [1.0.0] - 2026-10-14

### Added
- Initial release

[1.0.0]: https://github.com/scooper4711/turnkeeper/releases/tag/v1.0.0
