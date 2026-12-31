# Turnkeeper: requirements

Turnkeeper is an iPad, iPhone and Mac app for running Pathfinder 2e and Starfinder 2e encounters at an
in-person table. It replaces a paper initiative tracker. The left half of the screen is the initiative
ladder, and the right half is the notes side, which shows the battle card of the active creature. On an
iPhone the ladder fills the screen and the notes side opens in a sheet (R1.1a).

## R1 Platforms and sharing
- R1.1 The same app runs on iPad, iPhone and Mac, with every feature available on all three.
- R1.1a Where the board has no room for both halves (narrower than 760 pt or shorter than 480 pt: an iPhone
  either way up, an iPad's narrow split), it shows the ladder alone:
  - The top bar holds Close, the fight's name and turn on one line each, Player Screen and the Fight menu, which
    there also adds a duration arrow or an event. Duration arrows get a row of their own.
  - Undo, Card and a wide Next sit in a bar below the ladder, in reach of a thumb; in setup, Begin Combat fills
    it. On an iPhone on its side they join the top bar, and the voice button and the bench sit beside the strips.
  - In combat a tap on a strip opens its battle card in a sheet, with a Card page and a Notes page (the
    creature's notes and the encounter's); Card opens the acting combatant's. Closing the sheet goes back to
    following the turn. In setup a tap opens the strip's initiative keypad, and Show Card is in its menu.
- R1.1b On an iPhone every sheet fits the screen's width. A number pad, a reminder and the victory and
  end-of-combat sheets are as tall as their content, with the board in view above; the pads have a close
  button. Rows too wide for the screen stack instead of squeezing their text: an encounter's creature rows (the
  count and the temporary HP on lines of their own), a handout's buttons and Creature Art's. A battle card's
  Weak, Normal and Elite sit above the card instead of in the toolbar. The planner shows one column at a time.
- R1.2 Planning data moves between devices in both directions as `.turnkeeper` files, through AirDrop,
  Files or Finder.
- R1.2c On the Mac a `.turnkeeper` file shows an icon of its own, a page with the app icon on it, and never a
  picture of its contents.
- R1.2a Export… opens a dialog that lists a campaign's scenarios, each with its encounters and handouts, and its
  party; a Society event lists no tables, which are its sessions and People now (R14). Every line has a check mark, and the GM picks what goes in the file.
  - Export… is in the menu of a campaign, a scenario, an encounter and a party, and in the File menu. From a
    campaign everything starts checked; from a scenario, that scenario with what's in it; from an encounter or a
    party, that one alone. The File menu's starts from what the planner has selected, or with everything when
    nothing is. Select All and Select None check and clear every line.
  - Checking a scenario checks what's in it, and clearing it clears that. Checking an encounter or a handout
    checks its scenario, which travels with it so an import has somewhere to put it.
  - The file holds the campaign's name and settings and what's checked, plus what that uses: the checked
    encounters' custom creatures, their creatures' art (R1.2b) and the notes on their creatures, and the portraits
    of the checked parties' characters. An import merges it into the same campaign and scenario, or adds them.
  - Saved fights and deleted records stay out of the file.
  - The file is named for the one scenario, encounter or party it holds, else for the campaign.
- R1.2b A file is enough to run its encounters on a device that has nothing else: an assisting GM's phone, with
  none of the organizer's PDFs. So the file carries the art the exporting device shows for each creature in the
  checked encounters, a bestiary creature's or a custom creature's alike: its pasted art, or else the portrait
  drawn from the GM's PDFs (R2.3), and a checked handout's image.
  - A portrait from the PDFs arrives as the creature's pasted art.
  - Importing acts like pasting: the file's art for a creature becomes its only pasted art, and what the creature
    had is removed with its picture. So an organizer who changes a creature's art and sends the file again leaves
    no unused pictures on the other GMs' devices. Importing the same file again changes nothing. Art the receiving
    GM removed stays removed, and art they pasted after an import stays until the file brings different art.
  - A creature whose PDF has gone missing (R2.3a) is sent without art.
  - Pictures with transparency (PNG) travel as HEIC, which keeps the transparency at about a sixth of the size,
    so a scenario's file stays small enough to send by chat or mail. The pictures on the exporting device don't
    change. A device that can't write HEIC sends them as they are.
  - This is the one way art read from PDFs leaves the device, for a GM handing prepared encounters to the GMs of
    their event. The PDFs themselves never travel.
- R1.3 A GM's own devices stay in step through their private iCloud, in the background, with nothing to press:
  campaigns, parties, scenarios, encounters, fights, handouts and creature notes, and through the shared library
  custom creatures, pasted art and the art read from PDFs (the PDFs themselves don't sync). The first sync merges the
  device's library into iCloud and never replaces it. Signed out of iCloud, or in a build without iCloud, the app
  works on the device alone. A change from another device to the fight on screen waits until the GM leaves it. There
  is no way to exchange a whole library with someone else's device.
- R1.3a The campaign sidebar's toolbar holds Add Campaign and a More menu with Import…, a line saying how iCloud
  sync is doing, Creature Art…, Share with Players… and Follow a Table… (R9), Try the Demo and, on the iPad and the
  iPhone, About, so none of them is lost when the sidebar is too narrow for a row of buttons. When art PDFs are
  missing, the menu's button and its Creature Art item say how many.
- R1.3a1 While there is no campaign, the planner says "No campaign. Add a campaign to start planning." with an Add
  Campaign button, once and in sight on every device: on an iPhone in the Campaigns column, above People; where there is
  room for more columns, in the right-hand one, the only one an iPad mini held upright shows. While People is open, that
  column says "Choose a person." as always.
- R1.3a2 Try the Demo, under Add Campaign on that screen and in the More menu, opens made-up campaigns to look around
  in: a Pathfinder event with a fight, one encounter of every other kind and a session whose players are seated, ready
  to run and to report; a Starfinder event with a fight; and a home game with a party.
  - A bar over every page and board says "Demo: made-up campaigns. Nothing here is kept, and nothing goes to Paizo."
    and has Leave the Demo, which shows the GM's own library again. Quitting leaves the demo too. The bar grows with
    the text only so far that a small iPhone keeps room for the board. On the Mac it is in the window's title bar,
    below the toolbar.
  - It isn't offered while a table is shared or the player screen is on, as the players' screens would go dark.
  - The GM's own library is saved before the demo opens, is never changed by it, and goes on being saved and synced
    behind it. What is changed in the demo is gone when it is left.
  - The demo reaches no website: no paizo.com, Demiplane, Warhorn or covers, and not iCloud or the Keychain. Links the
    GM taps open in the browser, and Share with Players uses the local network, as always.
  - Report to Paizo and the character lookup work in it as with an account, on a stand-in. After a report it says
    that nothing was sent. Where it asks for an account, it says that the account is made up, that any words will do
    and not to type a real password.
  - A `.turnkeeper` file opened from outside the app leaves the demo and goes into the GM's own library. Import… in the
    demo's own menu goes into the demo.
  - The players' devices and the second screen show nothing of the library that was left: sharing stops at both turns.
- R1.3b The File menu has the same, whether or not the sidebar is showing: New Campaign… (⌘N, in place of New
  Window on the Mac, as every window shows the same library), Import Library…, Export… (R1.2a, for the selected
  campaign), the iCloud line, Creature Art…, Share with Players… and Follow a Table…. On the iPad they are in
  the menu bar a keyboard brings up. Try the Demo isn't among them: chosen over a half-typed sheet, it would drop
  what was typed.
- R1.4 Merging never loses edits silently. When both sides changed the same record, the newer one wins
  and the other is kept as a conflict copy, once. A record changed on only one device, however many times and
  across however many syncs, never makes a conflict copy. Opening, viewing or running something doesn't count
  as a change. Deleting a campaign or scenario deletes what's inside it on every device, including anything that
  arrives after the delete, such as a conflict copy. The fight on screen stays until the GM leaves it.
- R1.4a Players are synced one at a time. When both devices changed a party, each player keeps its latest
  edit, players added or removed on either device carry across, and a Demiplane sheet fetched later is
  kept even when the other device edited the same player.
- R1.4b A change arriving from iCloud is saved to disk at once, even in the background, so an app iOS ends while
  suspended can't send its older copy back over the change.
- R1.5 Building and running the Mac app needs no paid Apple developer account; signing releases does, and so does
  iCloud sync, which a build without a provisioning profile leaves out. The iPad project asks for the iCloud
  entitlements, so another team removes them and empties `TABLESIDE_SYNC_CONTAINER` (`ios/Signing.xcconfig`).
- R1.6 Pushing a version tag makes GitHub build the universal Mac app and attach its disk image, signed with the
  Developer ID and notarized, to the tag's release. It bundles the same data as a local build: both import the pf2e
  release named in `pf2e.release` and the art in the `Artwork` submodule.
- R1.7 pf2e updates need no work: weekly, GitHub switches `pf2e.release` to pf2e's newest release. When that
  release changes the imported bestiary and the app has a release, it also tags the next patch version and
  builds it into a draft release to publish; a pf2e release that changes nothing Turnkeeper shows makes no
  release. `make update-pf2e` does the switch locally.

## R2 Bestiary
- R2.1 The bundled bestiary contains every NPC and every complex hazard from the pf2e and sf2e packs of the
  pf2e release in `pf2e.release`. Simple hazards are excluded.
- R2.2 `make bestiary` re-imports the bestiary. Running it twice on the same input produces identical
  output.
- R2.3 Creature art comes only from the user's own Paizo pawn, token and Battle Cards PDFs, read on the
  device by Tabletop Kit's art library; none is bundled. Creature Art (in the sidebar's More menu) offers
  Import from Scrollkeeper, which watches the folder Scrollkeeper downloads to and adds its PDFs by reference
  (no copies; new downloads are added on request and at launch), and Add PDFs…, which keeps copies of other
  PDFs. Art is matched to creatures by name and game, remastered creatures preferring remastered products'
  art; a Battle Card's creature or a pawn gives the portrait, a token the token (else the portrait).
- R2.3a A referenced PDF that a creature needs for its art, and that was deleted, moved or left on another
  device, is listed as missing in Creature Art and counted on the menu. A PDF whose art no creature needs is not
  a warning. A creature whose art came only from missing PDFs says on its card which PDF it needs. Art
  returns when the PDF does (Check Again), or, when Turnkeeper can no longer reach their folder, when the folder
  is picked again with Import from Scrollkeeper.
- R2.3b Creature Art shows watched folders and each PDF's folder by name and place, not by path: Scrollkeeper's
  downloads read "Scrollkeeper ▸ <title folder> · On this Mac" (or On My iPad); the path is in the help tag.
- R2.4 The import writes a report covering counts per pack and enrichers it couldn't parse.
- R2.5 The browser searches by name and trait, and filters by level, game, source, rarity, size and
  kind, and by source book. With a party chosen, the level filter starts at party level −4 to +4. The
  "Name or trait" field sits below the filters, directly above the results.
- R2.6 A creature's battle card can be opened from the browser and from its row in an encounter, with the
  slot's template applied.

## R3 Planning
- R3.1 A campaign has a game (Pathfinder or Starfinder), which sets the look and the default bestiary.
- R3.2 Parties are built separately from encounters. A quick PC has only a name and level; a PC can also
  be linked to a Demiplane character for a battle card (R6).
  - R3.2.1 On a party's page the player's name is shown right under the character's name, from the leading edge.
    A PC's level is picked from a menu of 1 to 20; a Table Buddy's level isn't picked (R6.8).
- R3.2a Campaigns can be renamed and switched between Pathfinder and Starfinder; a new one needs a name.
- R3.2a1 Each PC can have their own level, used for challenge points: the lowest allowed level of the
  scenario's level range gives 2 points, then 3, 4 and 6. The present players' total picks the matching
  difficulty label (such as 16–18 CP), which becomes the encounter's default difficulty. Without a match, a
  new encounter (nothing planned yet) opens at Base when the scheme has one, and others open at the difficulty
  last run. For Easier, Base and Harder (Starfinder Society, and Pathfinder Society from Year 7), each present PC
  at the scenario's lower level (or below) gives 2 points and at its higher level (or above) 3; a total up to 10
  picks Easier, 11–14 Base and 15 or more Harder (four lower-level PCs play Easier, four higher-level or six
  lower-level Base, six higher-level Harder).
  - R3.2a2 A Society scenario without typed levels (#327) counts as levels 1–4 in a Pathfinder event and 1–2 in a
    Starfinder one, everywhere its levels are read: the challenge points and the difficulty they pick (R14.21), a
    new seat's or new character's level (R14.12.2), a Table Buddy's level (R6.8) and a trial run's stand-ins
    (R14.25). Levels typed without a number count as none. Nothing is saved: the Levels field stays empty, and its
    prompt shows the levels assumed for the event's game ("1–4" or "1–2"). A home campaign assumes none; its
    Levels field's prompt is "1–4", as an example.
- R3.2b Name fields capitalize each word and skip autocorrect, so fantasy names stay as typed.
- R3.3 A scenario holds ordered encounters and editable difficulty labels, filled from presets:
  Challenge Points low tier (8–9 … 16–18 CP), high tier (16–18 … 33–42 CP), Easier/Base/Harder, or one
  version. Scenarios can be collapsed in the list; the choice is remembered on each device.
- R3.4 Each encounter has one variant per scheme label. Each variant has its own creatures, bench and
  events. A variant can be copied from another one; its events then name the
  copied creatures. Add Creature, Add Custom, Paste (stat blocks from
  Pluck) and Add Event are one row under a fight's XP budget, wrapping to a second line where it is narrow.
- R3.5 A slot has a creature, count, template (elite, normal or weak), side, whether it starts on
  the bench, and the conditions and temporary HP its creatures start the fight with.
  Slots, events and party members are removed by swiping right to left, and on the Mac from the context
  menu (anywhere on the row) or with the Delete key. On the Mac a slot also has a trash button, since the
  Mac has no swipe to delete. Each count stepper sits right beside its value. Swiping a party member left to right marks them away, or back. The planner's bestiary adds
  weak, normal or elite creatures, normal each time it opens, and shows their level and XP with that template. Adding a
  creature raises the count of the first slot of the same creature and template that is otherwise as it was added: an
  enemy, not on the bench, without conditions or temporary HP, named by no event, and with fewer than 20. Else it adds
  a new slot. Combatants of the same creature are numbered together across
  slots (Wolf 1, Wolf 2, even when one is weak), and on the board weak and elite strips have a colored border,
  a different color for each.
- R3.5h A slot can have a name of its own (#73), such as Grisk for a Bandit: Name… on its row asks for it, and says that
  the players see it. The stat block, level, HP, art and creature note stay the stat block's. The row says
  "Grisk · Bandit". A fight started from the plan calls the creature Grisk, and numbers several from that name
  (Grisk 1, Grisk 2). A blank name goes back to the stat block's. Copies of the difficulty or the scenario keep the
  name, and adding the same creature again never joins a slot that has one. A version from before the names can't
  open a file with one in it, and leaves such an encounter in iCloud alone until it is updated.
- R3.5a Custom creatures and complex hazards are kept in the library the Tableside apps share (Tabletop Kit's shared
  libraries spec, R4), belong to no campaign, and work everywhere bestiary creatures do
  (cards, templates, conditions, budget, initiative). They are made or edited in a form with a live battle
  card; lists are typed as printed ("Acrobatics +5", "2d8+11 bludgeoning plus 1d6 fire", "DC 22 basic
  Reflex"), and DCs and damage in ability text still adjust with templates and conditions.
  The bestiary browser lists all of them first, the current scenario's and then the campaign's ahead of the rest,
  with a Custom Creatures source filter.
  A custom creature's slot offers Edit Creature… and Delete Custom Creature… (which removes it from every
  encounter and from the other apps, with its art), and the editor's Paste button replaces it with a stat block
  copied from Pluck. A custom pawn made in Pawn Shop has a name, a size and art but no stat block: it is listed in
  every campaign's browser, counts as a level 0, common creature for the browser's filters (so a level range without
  0 or a rarity other than common leaves it out), can be added to an encounter, and takes the campaign and its game
  when given a stat block. A name or size changed in Pawn Shop wins over the stat block's. A creature deleted in
  another app, here or on another device, leaves every encounter.
- R3.5b Stat blocks copied or dragged from Pluck (or pasted as plain text) become custom creatures in the
  encounter. A block for a subtier goes into the variant with that subtier; a summary lists what was added
  and anything kept as text, with Review… to open the editor.
- R3.5c Any creature can be given pasted artwork: Paste (under its battle card; an image copied from Pluck or
  anywhere), Choose Image…, or a drop onto its card or encounter row, plus ⌘V on the Mac. It replaces the bundled art
  everywhere, including the player view, travels with exports and iCloud sync, and can be removed to go back
  to the bundled art.
- R3.5c1 Art pasted onto a bestiary creature carries the creature's name and size, so that Pawn Shop, which has
  no bestiary, can print it as a pawn (Tabletop Kit shared libraries R4.11). Art pasted before this, here or in
  Field Guide, gets them when Turnkeeper next reads the library. Custom creatures' and characters' art needs none.
- R3.5d Each scenario can have handouts: a name and one image (pasted, chosen or dropped), listed under its
  encounters. Show Players shows the image full screen with its name as a caption, on the second screen
  when there is one.
- R3.5f A handout can be copied to another scenario, in the same campaign or another of the same game, with
  Copy To in its menu (#42). The copy keeps the name (with a number when the scenario has one of that name) and
  the image, and is a handout of its own: changing or deleting one leaves the other as it is.
- R3.5g A scenario can be copied to another campaign or event of the same game, with Copy To in its menu (#376).
  What was prepared comes along: its details, notes and cover, its encounters at every difficulty, its handouts
  and its creature notes (those of creatures in its encounters). What happened at a table stays with the original:
  sessions, fights, reports and kept forms. A number follows the name when the campaign has a scenario of that
  name. The two are independent; only custom creatures and pasted art, which every campaign shares, are the same.
- R3.5e Notes come in two kinds, the same text in planning and on the board: creature notes, one per
  creature per scenario (on each encounter row, and under the card on that creature's turn), and the
  encounter's notes. On the board the card, creature notes and encounter notes are a split resized by
  dragging grips; a notes pane dragged small collapses to its header, a tap reopens it, a double-tap on a
  grip resets the split, and the split is remembered on each device.
- R3.5f A battle card, in planning and on the board, is Tabletop Kit's interactive card (shared with Field
  Guide). Tapping an empty part of the card shows its corner icons and a second tap hides them; with a
  pointer, each icon shows while the pointer is over its corner. Taps on linked words and trait or condition
  tags open their popovers instead. The top-right icon turns the card over to show the GM the creature's art
  privately (only when it has art to show); on the board it turns back when the card changes to another
  combatant. The bottom-right icon, or a pinch out, shows the face that's showing full screen (filling the
  window on the Mac); the same icons work there, and the bottom-right one, a pinch in or Escape exits.
- R3.6 The encounter budget shows the XP total and threat for the party's level and size. The threat is the one whose
  budget is nearest, the higher one at exactly halfway: for four characters Low from 50 XP, Moderate from 70, Severe
  from 100, Extreme from 140, and beyond extreme past 160. The bar has the threat's own color within a quarter of the
  gap from its budget, and shades into the next one's between. A skin's gauge has two fills and warns from Severe on.
- R3.7 The scenario page shows every encounter against every variant, with each cell's threat and, under it, its XP.
- R3.8 Planned events trigger at an initiative count, at the start or end of a round, or at the start or
  end of a combatant's turn. An event can recur every round, happen only in round N, or every N rounds
  starting at round M. An event can instead come at the end of combat: ending the fight (from the top bar
  or Victory!) first shows those events, then End Combat closes it.
- R3.9 On the Mac, when a Pawn Shop that takes the request is installed, the context menu of every scenario and
  every encounter in the campaign list offers Open in Pawn Shop: Pawn Shop comes forward with a new sheet holding
  the pawns to print (Tabletop Kit Tableside Shared R6, Pawn Shop R13). Without such a Pawn Shop the item isn't
  shown; installing one shows it the next time Turnkeeper comes forward.
  - R3.9.1 A fight is one encounter at one difficulty. Within a fight, slots that use the same pawn add up,
    whatever their side or template and whether or not they start on the bench. Across fights the largest number
    wins: three encounters with 3 goblins each need 3 goblin pawns, not 9. An encounter's item covers that
    encounter's fights, a scenario's item all its encounters'.
  - R3.9.2 Where the scenario shows several difficulties (Society play), the item is a submenu: All Difficulties,
    then each difficulty. Elsewhere it is one item, for the base difficulty. It is disabled when nothing is
    planned.
  - R3.9.3 A creature's pawn is the art it shows here: its pasted art (R3.5c1), under the creature's pawn ID
    (shared libraries R4.12), which is also a custom creature's; else the art the library matches to its name for
    a portrait (R2.3). Two creatures matched to the same art share a pawn. A creature with no pawn is sent by
    name, and Pawn Shop shows a placeholder for it.
  - R3.9.4 The sheet is named after the scenario, or the scenario and the encounter, with the difficulty when one
    of several was chosen. Pawns are listed in the order the encounters plan them.
  - R3.9.5 The iPad and iPhone can't open a document in another app, so there the item is Share Pawn Sheet, with
    the same submenu, counts, pawns and name (R3.9.1 to R3.9.4). It is always shown, since a shared sheet has
    other uses than Pawn Shop on the same device.
  - R3.9.6 Share Pawn Sheet hands the system's share sheet one of Pawn Shop's sheet files (Tabletop Kit Tableside
    Shared R6.5), named after the sheet. Choosing Pawn Shop opens it there as a sheet (Pawn Shop R13.7); it can
    also be sent to a Mac or to someone else, whose Pawn Shop shows the pawns their own library has. The file is
    written when it is shared, not when the menu opens.

## R4 Combat
- R4.1 Starting combat asks for the party and the variant. The scenario's last-used variant is the
  default.
- R4.2 Combat begins with a Setup phase. Nobody's initiative is rolled for them: the GM enters every total,
  creatures included, by keypad or by voice. Creatures show their initiative modifiers (Perception,
  Stealth and other skills, template and conditions applied) to do the math with. Benched creatures that
  join later get their number entered the same way.
- R4.2a Begin Combat warns, naming them, when anyone on the ladder has no initiative; Go Back outlines
  them, Begin Anyway puts them last.
- R4.3 In Setup only, a Voice Initiative button sits below the ladder (and on the Mac, I does the same). It
  opens a screen that listens the whole time it is open, on the device where it can (else Apple's recognizer),
  and closes only with Done, a pulsing red stop button. A live frequency display shows that it hears the room.
  - Its rows are the PCs in the table's seating order (R4.3a); the selected row is larger and outlined in
    yellow. It starts on the first row without an initiative. Tapping a row selects it.
  - Saying a player's or a character's name (whole words, any case or accents) selects that row at once. When
    two share a name, the first in seating order without an initiative is chosen.
  - A number is recorded when the utterance ends, so "twenty" is not taken before "twenty-three". "Sam
    seventeen" records 17 for Sam. Then the next row without an initiative is selected, wrapping around.
    Saying a number for a row that has one replaces it, and every number can be undone.
  - What was heard and what was recorded ("Heard 17 for Valeros") show at the bottom; a missed number says so
    and never opens the keypad.
  - Before it listens, a short help explains all this, each time until the GM chooses Don't Show Again (a setting
    on the device). The screen's help button opens it any time, without stopping the listening.
  After Begin Combat nothing listens, and strips are dragged to reorder.
- R4.3a The seating order is kept on the party, so it syncs. On the voice screen PC rows are dragged to change
  it; that never changes the initiative order. PCs not yet seated come after the seated ones.
- R4.3b Show all adds the creatures after the PCs, one row each, sorted by Perception (hazards by Stealth),
  highest first, with creatures of the same kind and template next to each other. A selected creature shows
  its initiative modifiers. "Nat 17" or "natural 17" adds the higher of Perception and Stealth for a creature
  or a PC with a linked sheet; a quick PC gets 17. A natural 20 makes the row sparkle for a moment.
- R4.4 Tiles show the name, initiative, HP and conditions, and a creature's or hazard's AC with its template
  and conditions applied (in yellow when they change it). Tiles are colored like magnets: red for
  enemies, blue for PCs, green for NPCs, gray for hazards.
- R4.4a A party member has the player's name and free-text notes (such as their Discord handle), set in the
  party editor. While Show Player Names (in the Fight menu, on unless turned off, kept per device) is on, a PC's
  tile shows the player's name in parentheses after the character's, as in "Valeros (Sam)". The players'
  screen never shows player names.
- R4.5 Creature HP tracks damage, healing and temporary HP. PCs track no HP.
- R4.6 The template can be changed during combat. It recalculates the stats without changing the damage
  already taken.
- R4.7 Conditions are applied from a palette, shown as chips, and change the battle card's numbers.
  Changed numbers are tinted and show their breakdown on long-press or hover.
- R4.7d Each condition in the palette has an icon from game-icons.net, used under CC BY 3.0 and credited
  to its authors. Turnkeeper takes no condition icons from the pf2e system.
- R4.7a In combat, swiping a strip left to right delays it (asking first, for now), and right to left
  marks an enemy creature or hazard dead (R4.7e), where it stays in the order, knocks a PC or an ally out
  (dying 1 plus wounded, with unconscious and prone), moving it to just before the current strip, or, on a
  delaying strip, brings it back where it is. On a dead strip the right-to-left swipe revives it. On
  a dying strip the right-to-left swipe stabilizes it: dying ends, unconscious stays, and
  wounded goes up by 1 (added as wounded 1 when there's none). On the Mac a two-finger trackpad swipe does
  the same as a click and drag. The context menu has the same actions for the Mac and accessibility. There
  are no Delay or Dying drop zones.
- R4.7b A delaying strip stays on the ladder, shifted right and dimmed, and its turns are skipped. Delaying
  on its own turn passes the turn, and the strip waits just below whoever acts next; delaying off its turn
  moves it just below the next strip. As the Delay rule says, a strip delaying on its own turn has its
  end of turn at once (persistent damage, frightened, durations that end); when it returns it finishes that
  turn without start- or end-of-turn reminders again.
- R4.7c Before the turn passes over delaying strips, Next asks which act now: yes or no for one, a list to
  tick for several. Those that act now go top to bottom; the rest move below the next strip that isn't
  delaying. When the last strip that isn't delaying starts its turn, every delaying strip below it comes
  back, so all act that round. A delaying strip can be dragged down, never up. Fights saved with a strip
  in the old Delay zone come back with it delaying just below the current strip.
- R4.7e A dead strip stays on the ladder, grayed out and marked with an X. Its turns are skipped and it
  raises no reminders: none for its conditions or notes, and none for events on its turn. Duration arrows
  anchored to it still count down and report when they end. A strip that dies on its own turn stays current
  until Next. Damage that brings a creature or hazard with tracked HP to 0 HP marks it dead, and healing it
  above 0 HP revives it. The strip menu has Dead for any combatant, and Revive on a dead one, for a misclick
  or a resurrection; Knocked Out stays in the menu for the GM's call, such as nonlethal damage or an important
  NPC, and makes a dead strip dying. A recovery check that takes a combatant to dying 4, lowered by doomed,
  marks it dead. A dead strip can't delay. Marking dead and reviving can be undone.
- R4.8 Benched creatures can be brought into combat at any time.
- R4.8a A creature the plan left out can be added from the board at any time, in setup or in combat: Add,
  then Creature, opens the bestiary (custom creatures included), which stays open so several can be added.
  Joins as chooses the side: an enemy, or an ally such as reinforcements for the party. Each joins at the
  end of the order with no initiative, for the GM to enter one, and is numbered after those of its kind
  already in the fight; nobody is renamed. The encounter's plan doesn't change, and adding can be undone.
- R4.8b A creature's strip menu has Side, which makes an enemy an ally or an ally an enemy.
- R4.8c Every strip's menu has Rename…, in setup and in combat, to tell creatures apart ("Goblin Archer" for
  "Goblin 2") or fix a name. A blank name changes nothing. The new name shows wherever the strip does, the
  player screen included, for this fight only: the encounter's plan and the party keep theirs. Renaming can
  be undone.
- R4.8d Above the battle card of a creature that isn't called what its stat block is, by its plan (R3.5h) or by
  Rename…, the board says both names: "Grisk · Bandit".
- R4.9 Durations and events count down and fire in rules order.
- R4.9a An arrow counted at the end of a turn, and added during that combatant's turn, doesn't count that turn: 1
  round ends at the end of its next turn.
- R4.10 Turn reminders are modal and must be dismissed: slowed, stunned, quickened and dying at the
  start of a turn; persistent damage and frightened at the end of a turn; custom notes at either. Next
  is blocked until every reminder has been dismissed.
- R4.10a Persistent damage goes in the order of the rules: the damage, then the flat check. A fixed amount ("2 bleed")
  is one tap; dice ask for the roll on the number pad. No Damage skips it, such as for an immune creature. The check
  can't be answered before the damage is, and its answer, Failed or Succeeded, closes the card. A combatant without
  tracked HP has the check alone, and one the damage kills has none: the card says it died.
- R4.11 Every turn advance can be undone.
- R4.11a Closing the board never loses a fight: Run resumes the unfinished fight for that encounter and
  difficulty (shown as Resume, with Start Over behind a confirmation).
- R4.11a.1 A fight nobody has an initiative in yet is in setup, not in progress: the planner shows Run, and changing
  its plan doesn't ask. When its plan or party has changed since, or another party is chosen, and its creatures,
  characters or events would now be others, Run and Resume ask: Use New Plan, which drops what was set up on the
  board, Keep This Fight, or Cancel. It is never rebuilt without that answer. A fight changed only on its board
  doesn't ask, nor does a changed encounter or party name or a note while the board is as it was set up. A creature's
  changed name (R3.5h) does ask. Only the dates tell a change of
  the plan from the GM's own on the board: the encounter's for creatures and events, the party's or session's for
  characters. So once the GM has changed a creature or event on the board, any later save of the encounter asks, a
  note included, and once the GM has benched, removed or renamed a character, any later save of the party or session.
  A kept fight keeps its party too, so with another party chosen Run asks each time until the fight starts.
- R4.11b Reset Combat returns the fight to setup from the current plan; it can be undone.
- R4.11c When every enemy that joined the fight is dead or at 0 HP, the app offers to end combat. Benched enemies,
  hazards and allies don't count. Finished fights can be reopened.
- R4.11d Changing an in-progress difficulty's creatures or events in the planner warns that the fight will
  be reset, and ends it if the GM goes ahead.
- R4.11e A fight can be deleted, also while it runs: from the board's menu, from its row on a session's page while it
  is in progress, and from the context menu of a campaign's fights. The app asks first, naming the fight and saying
  when it is still running, since it can't be undone. The board closes when it shows that fight. Run then starts a
  new one, as if the deleted one had never been, at whatever difficulty the GM picks.
- R4.12 The battle card follows the current turn. Tapping a tile pins that card (on an iPhone, in its sheet:
  R1.1a).
- R4.13 A Player Screen toggle on the board's top bar shows the fight to the players: on the iPad on an
  external display or AirPlay screen when one is connected, else covering the iPad's or iPhone's screen until the GM
  taps the X in its corner. A tap anywhere else does nothing, so a player who touches the screen doesn't uncover
  the board;
  on the Mac in the Players window, which the toggle opens and closes. At launch that window never
  comes back without the main window, and the Window menu's Turnkeeper opens a closed main window. Battle cards have no Show Players
  button; a card turned over and shown full screen (R3.5f) is the way to hold one creature's art up.
  The players' own devices can follow the fight too (R9).
- R4.14 The player screen shows the initiative order on one half: the acting strip outlined, delaying strips
  shifted right and dead strips grayed out as on the GM's ladder, benched combatants left out. Each enemy shows how hurt it looks:
  Unharmed (full HP), Healthy (over 75%), Injured (over 50%), Bloodied (over 25%), Near Death, or Down (0 HP,
  dying or dead). PCs and allies show no health. The other half shows the acting combatant's card back (R5.5)
  around its portrait, under the strip's name, so it never tells what a renamed creature is (#73). It never shows a
  stat block or a number.
  - R4.16 For a table that plays by Discord (#211): the board's Fight menu has Copy Player Screen on every device,
    which puts a picture of the player screen on the clipboard and says so, and Share Player Screen… on iPad and
    iPhone, which hands the same picture to the share sheet (so to the Discord app). The picture is 1600 by 900
    points, in the board's style, whatever the device: the encounter and, once combat has begun, the round as a
    caption, then the order with its conditions and the acting combatant's card back. It shows only what the player
    screen does. The Victory Point boards don't have it yet.
  - R4.14.2 Each strip shows its conditions as chips under its name, with their values ("Frightened 2", "Off-Guard",
    "Bleed 1d6"), on PCs and enemies alike, colored as on the board (#210). A GM's custom reminder is never shown.
  - R4.14.1 The player screen is drawn in the board's style (#209): Painted, its strips are the board's plates in
    each side's tint, with the board's painted surface behind them; Flat, as before. A following device draws in
    its own style (R9).

## R5 Battle cards
- R5.1 The cards are Tabletop Kit's battle cards (shared with Field Guide), in a look of their own rather than
  Paizo's Battle Cards': Pathfinder on parchment in a stone frame, the level on a shield; Starfinder on a dark
  panel in steel brackets, the level in a hexagon; elites in a gold frame.
- R5.2 Their UI art comes from the user's own Rexard packs: `make bestiary` copies it into `Generated/CardArt`
  (`REXARD_PACKS`, default `~/Downloads`). Without it the cards are drawn in plain colors.
- R5.3 Complex hazards get a hazard card in the same style.
- R5.3a Every card shows its source book in small text at the bottom.
- R5.3b Words on a card that the Foundry data links to another entry are tappable: spells, items, strike
  effects, traits (on the trait line, Strikes and abilities), and links inside rules text, such as conditions,
  actions and spells. A tap (or click) shows a popover with the entry's name, category, traits and text. Links
  inside that popover open a second popover; links go two deep, and deeper ones read as plain text.
- R5.3c A card lists the immunities a creature's traits grant even when the Foundry data leaves them out:
  construct, mindless and swarm (Tabletop Kit's `TraitImmunities`). Hardness can't be derived, so a creature
  whose hardness is missing upstream has none on its card.
- R5.3d A creature's conditions show as colored tags under its traits, labeled and colored as on its strip
  ("Frightened 2"). A tap on a tag shows the condition's rules text in a popover.
- R5.4 The card fronts are drawn in code, with free fonts. Paizo art comes only from the user's own purchased
  PDFs, read on the device, and is never bundled or committed, except Paizo's Pathfinder-Icons font for the
  action icons: bundled unaltered under the Paizo Compatibility License, and kept out of the repository.
- R5.5 Card backs show the creature in a landscape picked by its traits (Pathfinder) or glowing on a dark texture
  with its name on a terminal plate (Starfinder).

## R6 Player characters
- R6.1 A PC can be added from Demiplane by scanning the QR code on its character sheet (iPad), or by pasting
  the sheet's link, its ID or an image of the QR code. A quick PC (name and level only) can be linked later,
  and a linked one unlinked. Linking or refreshing keeps a name the GM gave, but a placeholder such as "Player 1"
  becomes the character's name. Only characters whose player shares them by link can be imported; a private
  character can't, and the import says so. Campaigns aren't imported: each character is added on its own.
- R6.2 Importing asks Demiplane to export the character sheet PDF and reads the computed numbers from it:
  AC, saves, Perception, skills, speeds, Strikes, spells, actions and reactions, feats, class features,
  items, languages and senses. Refreshing re-imports; a character that hasn't changed comes back at once.
  A refresh always says what happened: what changed ("Updated Eagan Norr: AC 18 → 19."), that nothing did
  (perhaps the player hasn't saved the rebuild), or that the member isn't linked. It never shows an old copy
  of the sheet from a cache.
  Importing again matches by the Demiplane character, so it never duplicates a PC.
  When an import fails, the reason shows in the import sheet at once, not after it closes.
- R6.3 A linked PC's tile pins a PC battle card in the same style as creature cards, with conditions
  applied to its numbers.
- R6.3a A linked member's battle card opens from its row in the party, without the Weak and Elite templates.
- R6.4 The PC card links spells, actions, reactions, feats, class features, items and traits to the
  Foundry glossary (R5.3b), matched by name for the character's game; a name without a match stays plain.
  Actions with a glossary entry show its rules text, else Demiplane's text.
- R6.5 Players track their own HP: PC tiles don't change (R4.4, R4.5). The GM may type a max HP, shown only
  on the card; imports never overwrite it.
- R6.6 On the player screen, a PC's turn shows only its card back, drawn around the Demiplane portrait.
- R6.7 Importing needs no Demiplane account and no sign-in: the app asks Demiplane for a shared character's
  sheet as anyone with its link can, and keeps nothing about Demiplane on the device besides the linked
  characters. Linked PCs and their sheets travel with the party like any other data.
- R6.8 Add Table Buddy, in the party editor, adds an iconic pregen for the campaign's game (such as Ezren or
  Dae) with a battle card and its Community Use portrait. A Table Buddy is never linked to Demiplane, but it
  has a player's name and notes like any member. Its level follows the scenario's scheme (#324), in either game,
  from the scenario's levels as R3.2a2 reads them:
  - A scenario that uses Challenge Points: the "Adding Pregens" chart on the Pathfinder Society Guide's "Challenge
    Points" page. The scenario's lowest allowed level, the number of real PCs (two or three) and their challenge
    points pick level 1, 3 or 5. Two PCs below 8 CP, or three below 12, get the lower level. The chart adds no
    pregens from level 7 up, so a Table Buddy there doesn't count. The chart has rows for two and three real PCs;
    a smaller or larger table uses the nearest row.
  - Any other scenario (Easier, Base and Harder, or one version): "Table Size Scaling" in both guides' "Preparing an
    Adventure" adds Iconic Pregens "at the appropriate level", which are available at 1, 3, 5 and 7, to an adventure
    with a minimum level of 7 or lower, and none from 8 up. The guides don't say which level is appropriate, so the
    app takes the pregen level at or just below the scenario's minimum level: 1 for minimum levels 1 and 2, 3 for 3
    and 4, 5 for 5 and 6, 7 for 7.
  - A home campaign's scenario without levels: the party's level.
  An iconic without a sheet at that level plays at the nearest level it comes at below it.
  The challenge points count each Table Buddy at its level and name it ("20 CP (Amiri at level 3)").
  Starting a fight puts the Table Buddy at that level, with that level's card. A session's pregen seat is not
  settled (R14.20.2): a session seats its Table Buddy at that level and offers the GM a new one when the players
  change (R14.27).
  - R6.8.1 What the app says of a Table Buddy's level says only what is true: "level 3 by the Guide" only for the
    chart's level; "level 3, the pregen level for this adventure's levels 3–6" (or "for the assumed levels 1–4")
    for Table Size Scaling's; "level 4, the table's level, while the scenario has no levels" for a home scenario
    without levels. Where no pregens are added it says why, and that the Guide allows three players if all agree:
    "The Guide adds no pregens to adventures that use Challenge Points from level 7 up; a table of three players
    may play if all agree." or "The Guide adds no pregens to adventures from level 8 up; a table of three players
    may play if all agree." Under a party's challenge points, when its Table Buddies aren't counted, the same
    sentence is followed by "Table Buddies aren't counted." A party's Table Buddy row reads "Level 3: set by the
    scenario when a fight starts".
  - R6.8.2 The Table Buddy picker (Add Table Buddy, Add a Table Buddy…, Play an Iconic…) tells under an iconic
    that has no sheet at the level wanted the level it plays at instead: "No level 7 sheet: plays at level 5". The
    level wanted is the session's Table Buddy level, the party's level, or the level picked for an iconic.

## R7 About
- R7.1 An About screen (the app menu's About Turnkeeper on the Mac, the campaign list's More menu on the iPad and
  the iPhone, and on the iPad also About Turnkeeper in the menu bar, in a window of its own) shows
  the notice Paizo's Community Use Policy requires, the Paizo Compatibility License's trademark line, credits for
  the creature text, the Rexard art, the action icon font and the condition icons, and a link for reaching the
  author. It also lists the full texts of the licenses the bundled content requires: the Open Game License and the
  ORC License (the creature and rules text), each naming every source book the bundled text comes from, the ORC notice
  for GM Core's subsystems, the Apache License for the Roboto fonts, and the condition icons' credits. The README names
  the same licenses.

## R8 App Sandbox
- R8.1 The Mac app runs in the App Sandbox. On its first sandboxed launch the library, the art and the settings
  move into the app's container.
- R8.2 On the Mac and the iPad, Import from Scrollkeeper uses Scrollkeeper's downloads in the Tableside
  Toolkit's shared App Group folder straight away (Scrollkeeper's app-handoff requirements 5 and 6; on the iPad
  from Scrollkeeper 2.0, scrollkeeper#52). It opens the folder picker when they aren't there: Scrollkeeper isn't
  sandboxed yet or is an older iPad version, or downloads to a folder the user chose. Folders watched before the
  move have to be picked once more, or, for Scrollkeeper's own, imported again from the shared folder.

## R9 Sharing the player screen
- R9.1 Share with Players (the board's Fight menu, a subsystem board's More menu, the campaign list's More menu and
  the File menu) shares this device's player screen with other devices on the same network. A Mac, an iPad or an
  iPhone can share, and each can follow any of the others (Follow a Table, in the same menus).
- R9.2 The sharing device shows a 4-digit code, kept for that device, and the names of the devices following;
  a board menu's item counts them. A follower picks the sharing device from those nearby (the only one is
  picked for it) and enters the code once; the table and its code are filled in the next time. A wrong code is
  refused, and says so.
- R9.3 Any number of devices (up to 24) follow at once, each on its own.
- R9.4 Followers see what a second screen would (R4.14, R3.5d, R10.15): for a fight, the initiative order with the
  acting strip outlined and delaying strips shifted, how hurt each enemy looks and the acting combatant's card back;
  for a subsystem, its player screen; and a handout while one is on show. They see it whenever a fight or a subsystem
  is open on the sharing device's board, whether or not its own Player Screen is on; with neither and no handout
  they are told the GM hasn't started a fight. A follower from before the subsystems is told the same while one is
  open.
- R9.5 Only that is sent: names, strip colors, health descriptions, and for a card back the strip's name and the creature's game,
  traits (which pick its landscape) and art. Never a stat block, an HP number, an initiative count, a note or
  anything else of the GM's plan. Of a subsystem, only what its player screen shows is sent (R10.15): never a
  player's own name, a GM note, a threshold or anything the GM hasn't revealed. Art is sent when a follower asks for
  a picture in what is on show, and no other file can be asked for. A follower keeps the art in memory while it
  follows and never saves it.
- R9.6 A tap on a strip shows that combatant's card back large, whoever's turn it is; a tap there goes back to
  the fight. Combatants without a creature (quick PCs) have none.
- R9.7 A follower that loses the sharing device (another app was in front, the phone slept, the network dropped,
  the GM's device restarted sharing) goes back on its own, without the code, and shows the fight as it is now.
  Coming back to Turnkeeper reconnects at once; otherwise it tries again after half a second, then less often,
  up to every five seconds, and says it is reconnecting over what it showed last.
- R9.8 A following device stays awake, and leaves with the button in the corner.
- R9.9 When the table isn't announced on the network within ten seconds, Share with Players says that other devices
  can't find it yet and what to check; sharing stays on and the code stays. Follow a Table does the same when no
  table turns up, and keeps looking. The words go away by themselves, and VoiceOver reads them once, as they appear.
  On an iPhone or iPad a button opens Turnkeeper's page in Settings. The words never claim that Turnkeeper isn't
  allowed to use the local network: the app can't tell that from having no network.

## R10 Victory Point subsystems
GM Core's Victory Point subsystems (pp. 184–201): Victory Points, chases, influence, infiltration and research.
Reputation, which belongs to a campaign rather than an encounter, isn't among them yet.
- R10.1 An encounter is either a fight or one of the five subsystems. A subsystem is planned per difficulty, like a
  fight's creatures, and is run with rounds in which each player acts once, in any order, rather than by initiative.
- R10.2 Encounters and runs of subsystems sync and travel in `.turnkeeper` files. A version of Turnkeeper from
  before them can't drop them: it holds what it receives and asks to be updated, and refuses a file that has one. A
  file without one still opens in that version.
- R10.3 A running subsystem has a board of its own: the totals at the top, the players on the left and the obstacles
  on the right, or on a narrow screen the players in a row above the obstacles. It has no battle cards and no
  initiative order. Running one takes a party with players, and Turnkeeper says so when there is none. An encounter
  that changes its type starts a new run; the old one stays among the saved fights.
- R10.4 Each player takes one turn a round, in any order. The board selects the next player who hasn't acted; the GM
  can tap another. A player who has acted can be given one more turn, and one who is away is left out until brought
  back.
- R10.5 A turn is recorded with one tap: a degree of success, or 1 or 2 points for help without a check. Each button
  says what it will change. No roll is entered.
- R10.6 Whatever has a number of points to reach shows the points so far as a bar that fills toward that number,
  with its thresholds marked. A total that counts down shows what it still has, as a bar that drains. A total
  without an end shows its number. The GM can correct any of these by hand. A bar turns red when a quarter or less
  separates it from an end the party doesn't want: a total that counts down running out, or Awareness or the
  opposition's points filling up.
- R10.7 The GM begins round 1 and moves to each next round. Ending a round that someone hasn't acted in asks first,
  naming them; ending it anyway records that each of them passed.
- R10.8 Reaching a threshold, and each planned round event, is shown to the GM and must be dismissed before the next
  turn. When the subsystem ends, the GM chooses to end it or to keep going. Once the rounds are up, there is no next
  round.
- R10.9 Every change on the board can be undone and redone, and the whole run reset. A closed run resumes as it was,
  and a finished one can be reopened.
- R10.10 Add Encounter, in a scenario's toolbar, menu and list, offers a fight or a subsystem this version can run,
  which can be Victory Points, a chase, influence, infiltration or research. A new one is named by its type and its place in the scenario, such as "Victory
  Points B". One of a type this version can't run says that it needs a newer Turnkeeper, and shows nothing to edit.
- R10.11 A subsystem's planner has the encounter's name, location and notes; for each difficulty its own plan,
  which can be copied from another; the party that runs it; events at the start or end of a round; what the players
  see (the checks' DCs, and how far along each obstacle is where obstacles count points); and Run or Resume. Changing
  a plan that is being run asks first, and ends that run; changing what the players see doesn't ask, and the run
  follows. A run that was closed before Begin follows its plan and its party, unless the GM has changed it on the
  board: then it is being run.
- R10.12 Obstacles are optional, and can be added, edited, reordered and removed. Each has a name, an optional
  level, what the players are told, the GM's notes and the checks that overcome it, typed or pasted as one printed
  line such as "DC 15 Acrobatics or Athletics to weave through, DC 13 Society".
- R10.13 A Victory Points plan sets what the points are called; whether the party earns them toward an end point
  or starts with them and loses at 0, which takes GM Core's results for that way; thresholds, each with a note; the
  scales of GM Core's table as presets; an optional opposition with its own name and end point; what each degree of
  success gives each side; and an optional round limit and the length of a round.
- R10.14 Run is unavailable, and says why, until a party with players is picked. A fight still needs creatures
  instead. A scenario's page shows each subsystem's type and how many obstacles it has at each difficulty.
- R10.15 A subsystem board has the Player Screen toggle of a fight's board. The player screen shows the round, with
  its limit and length; the players at the table, by character, those who have acted dimmed and checked; the totals
  the GM shows, as on the board; and each obstacle the GM has revealed, with its level, what the players are told,
  its checks (with DCs only when the plan shows them) and, when the plan shows points, how far along it is. The two
  halves are side by side on a wide screen, else one above the other.
- R10.16 A Rules button, on a subsystem's board and in its planner, opens its rules for the campaign's game: how to
  run it, what Turnkeeper decides where the rules leave it open, then GM Core's section in full, with its tables and
  sidebars and the book and pages it is from. It is always in the board's bar, as an icon where the bar is compact.
  Opening it changes nothing in the run, and none of it goes to the player screen or to followers.

- R10.17 A chase is planned as Chase Down (the party pursues), Run Away (the party is pursued) or Beat the Clock
  (the party races a round limit, one round per obstacle to start). It names the other side, sets where it starts
  (one ahead or one behind to start), and whether a lead, three obstacles to start, ends it. A start that ends the
  chase at once, or can at the end of round 1, is warned of. The style's explanation is right under the choice. Its
  obstacles are in order, each with the rounds the other side takes there and its Chase Points: a number, or the
  players at the table and some more or fewer ("Party − 1"), set when it is run and when the GM asks on the board.
  Every obstacle's Chase Points can be set at once, and that can be undone. The obstacle editor shows, labeled as a
  preview, the checks it reads from the Overcome line, each with its DC.
- R10.18 On a chase's board the party's obstacle is a full card with the results and Pass (−1); the others are a line
  each, overcome, skipped or with a small bar, and the GM can move the party to any of them, show one to the players
  or skip it. The other side's standing ("The smuggler: 2 ahead") heads the path, with − and +. Chase Points never
  fall below 0; enough of them move the party on and show the next obstacle, and extra points stay behind.
- R10.19 The other side moves by itself, at the start of each round when it is pursued and at the end when it pursues,
  taking the rounds each obstacle sets. The chase ends when the pursuers reach the pursued, when the pursued pass the
  last obstacle, at a lead at the end of a round, or when the rounds run out. The end sheet says it in the party's
  words, and the GM can keep going. Three rounds at one obstacle suggest letting the party around it. Ending a round
  early offers to pass for those who haven't acted (−1 each) or to go on without.
- R10.20 A skipped obstacle, such as the other of two ways around, is passed over by both sides, takes the other side
  no round, isn't counted in how far apart they are and isn't on the player screen. The player screen shows the path
  as a row of steps with both sides on it.

- R10.21 An influence encounter's NPCs follow GM Core's influence stat block: name, level, description, picture,
  Perception and Will, Discovery and Influence skills (each a line as printed, previewed as the checks read from
  it), thresholds with what each gives, resistances, weaknesses and biases, and the GM's notes. It starts with 3
  rounds and warns without a limit.
- R10.22 A turn Influences an NPC (+2, +1, 0, −1 with it) or Discovers (no points); after a Discover the card says how
  many things to reveal, or that it was a false lead, and on a success offers the lowest DC not yet known. The GM shows
  or hides each Influence skill and fact by tapping it. Each NPC's thresholds are announced once reached. The round
  limit can be changed during any subsystem from its board.
- R10.23 An influence NPC can have a picture (other cards later): one of its scenario's handouts, chosen or made from
  a pasted or chosen image and named after the NPC, made only once the image is read, and removed again if the edit
  is canceled or the picture replaced. The board shows it on the card, the player screen large above it, and
  followers fetch it as they do a handout's. Exporting an encounter brings its cards' pictures. Deleting a handout a
  card uses asks first, naming the cards.

- R10.24 Research is a set of topic cards, kept from session to session: each topic has where and what it is, its
  research checks, an optional Maximum RP and what its Research Points uncover. It has no rounds: it is open as soon
  as it is run, any player can research again at any time, and the board has no Begin or Next Round; its subtitle is
  the total Research Points.
- R10.25 A study gives its topic +2, +1, 0 or −1, never past its maximum, and the same to the total. Each finding
  reached is announced; on the card, reached findings are plain and the rest grayed. A topic with nothing more to
  give says so. The players see a topic once it is studied (or shown), with only what it has uncovered.
- R10.26 Run on research of the encounter that is already in progress at another difficulty asks first: open it, or
  start new research.

- R10.27 An infiltration has objectives in order, each needing a number of its obstacles, and a warning when it has
  fewer; each obstacle belongs to an objective, has its Infiltration Points and is overcome by each player alone or by
  the group. Awareness has its thresholds and the total that fails it, with GM Core's usual total (twice the points
  the party needs) as a hint.
- R10.28 A result on an obstacle gives the player (alone) or the group +2 or +1 Infiltration Points, or adds 1 or 2
  Awareness Points; Awareness rises by 1 at each round's end. Each player moves to the next objective by themself; the
  board shows each player's objective, groups the obstacles by objective, checks off who has overcome an individual
  one, and says why a player can't act on one. It succeeds when every player at the table is through the last
  objective, and fails when Awareness reaches its total.
- R10.29 An infiltration has Edge Points: the plan's Edge Points, as many as the planner says the party gained
  preparing, shown to the players with the other totals and changed by hand on the board. On an obstacle, Edge Point
  records a success that spends the party's next one, offered only while one is left; whether it fits the obstacle is
  the GM's call. They are stored in fields every 2.4.0 build reads (the plan's `edges`, the run's `spentEdges`, a
  turn's `edgeID`), with no new track role or turn action, so an older build doesn't drop the encounter.
- R10.30 An infiltration has complications and opportunities, each with its trigger, planned or made on the board.
  The GM brings one into play (`active`); it shows above the obstacles, a complication marked "Overcome this first",
  and on the player screen while in play. A complication's check works like an obstacle's, gaining points only when
  it has some; without them it is over after any attempt, with them when they reach its total. An opportunity gives
  no points, and a once-only one is taken by a success. The GM can set one aside by hand, and bring it up again
  afresh. Edge Point is offered on complications. Stored in fields every 2.4.0 build reads.

## R11 Painted boards (#152)
- R11.1 The fight board and the subsystem board can be painted from the user's Rexard packs: carved stone and
  parchment for Pathfinder, a starship console for Starfinder (tabletop-kit's painted skins). The planner is painted
  as R11.7 says.
- R11.2 Style, Painted or Flat, is one setting for the whole app, kept on each device; Painted is the default. It is
  in the board's menu and the Campaigns ⋯ menu, and in the View menu on the Mac (tabletop-kit#191), and takes effect
  at once. A choice made before it moved there is kept. Without the art a game's boards are Flat and the choice
  isn't offered.
- R11.3 A combatant's strip is colored by side: enemies red, PCs blue, allies green, hazards gray. Whoever is up has a
  brighter strip with a gold frame in Pathfinder, and a filled hexagon in Starfinder, where names are in the battle
  card's type.
- R11.4 Chosen Flat, battle cards on this device, the player screen's included, are drawn without the Rexard art. A
  card in an export keeps it: the other device decides.
- R11.5 Painting a board changes no size, text or identifier, and every text on paint is readable (4.5 to 1). The
  painted planner keeps the text and identifiers, but sets its own type (R11.7), and a long name wraps to two lines.
- R11.6 Painted, a Starfinder board lies on a star field; Flat, on a plain dark console. Flat result buttons are
  filled in their color, so that none looks disabled beside No Check.
- R11.7 The planner follows the same Style (#223). Its Campaigns column groups the campaigns under a Pathfinder and a
  Starfinder heading, in Flat too; painted, the column lies on a neutral dark ground and each game's heading and
  campaigns wear that game's skin, whichever campaign is selected. The columns to its right wear the selected
  campaign's: scenarios, parties and saved fights on plates, a scenario's encounters and handouts on banners indented
  under it, people on banners (a file of cards) with My Card on a plate above them, and the Add rows on the ground in its accent. Starfinder's plates are the battle card's terminal plate:
  glowing cyan type on dark glass, the selected one lit and ending in a cursor. Painted rows are in Roboto Condensed,
  the type of the cards' stat blocks; Pathfinder's campaign names are in gold Cinzel Bold small capitals, after the
  Second Edition trade dress. A Society campaign shows the Pathfinder or Starfinder Society emblem in place of its
  game's symbol, in Flat too. No planner text is in all capitals. The detail column's pages and the sheets take the
  selected campaign's skin too (#336; People's pages that of the campaign selected before People), page by page
  starting with a person's page and My Card, with alerts and confirmation dialogs left as the system draws them; a
  page or sheet not painted yet is Flat. A scenario's page, a party's and a handout's are painted too, with the
  scenario's cover and the handout's picture in their own colors in the skin's frame, and so are New Scenario, the
  event sheet, Export (on iOS) and Add from Demiplane. An Org Play session's page is painted with its start as date
  and time chips, its step and Me or Another GM as chips, and its buttons as plates; Who's here? and the iconic and
  Table Buddy pickers it opens are painted alike, the iconics as the planner's rows. The encounter editor paints its
  difficulties as chips, its budget as the skin's gauge with the threats as ticks, Run and the Add buttons on plates
  and its creatures' art in the skin's portrait; so do the Bestiary, custom creature and event sheets it opens, the
  Bestiary's results on row plates (on iOS; the Mac's Bestiary, a list, stays the system's). The subsystem editors
  paint their choices as chips or accent menus, their switches and steppers in the accent and their targets as rows,
  with Rules on a plate; so do the obstacle, topic and NPC sheets, a card's picture unpainted. The board's hit point
  and initiative pads paint the number in a well and the keys on plates, Damage in red ink, and the conditions sheet
  shows the current conditions as lit chips and the ones to add as chips (on the Mac it stays as the system draws it).
  A subsystem's rules sheet lays its page on a section's face, from the planner and the board. Add Person and Merge
  Two People are painted too, each choice of what to keep in a merge in the accent with its chevron, and so are Share
  with Players and Follow a Table, the code on a face.
  Report to Paizo and the sheets over it are painted too, with its checkboxes as chips, Save and Report to Paizo on
  the skin's bar, and the kept form, beside it and on its own page, in its own colors in a frame; its sign-in and
  paizo.com's page stay as the system draws them.
- R11.8 With a painted skin, the app uses the dark appearance whatever the system's (#229): the window, its title bar,
  toolbar and sidebar, every column, sheets, popovers and alerts, and the player screen. A face of the skin sets its
  own ink on its paint. Flat follows the system.

## R12 Society scenario lookup (#199)
- R12.1 In a Society event, typing a scenario's name, in New Scenario and in the scenario's Name field, searches
  Warhorn's catalog of published adventures for the event's game: Pathfinder Society (2nd edition) or Starfinder
  Society (2nd edition). A number such as "6-04" or "#6-04" finds that scenario; text of 3 or more characters finds
  titles that contain it. Matches show under the field, each a button on a plate of its own with
  its cover, title and levels.
- R12.2 Picking a match sets the scenario's name to the title as paizo.com spells it ("#6-04: An Enkindled Carnival",
  "Bounty #10: Hillcross Roundup"), its levels when they are empty, and its cover. The name can be changed, or another
  match picked, as often as the GM likes: the scenario's code ("#6-04", "Bounty #10") isn't stored but read from the
  name when it's needed, as when reporting a session to Paizo (#200). The cover stays only while the name keeps its
  code: editing the title after the colon keeps it, and a new code, or any change to a name without one, drops it;
  picking the match again brings it back. In New Scenario, a name typed over before Add drops the match.
- R12.3 Without a connection, or with no match, the name stays free text, and the scenario has no cover. A search that
  fails says so in one line under the field, and never stops the typing.
- R12.4 The cover shows on the scenario's page and as a small picture in the scenario's row. Only its address syncs;
  each device downloads and keeps its own copy. A cover that can't be loaded shows the map symbol, as a scenario
  without a cover does.
  - R12.4.1 Where the page is wide enough (the Mac, an iPad's detail column, an iPhone on its side), the cover
    stands at the left of Name, Levels, Variants and Notes, about as tall as they are, and the matches still list
    under the Name. Where it is narrow, the cover is above them. The page's width decides, not the kind of device,
    and it follows the window as it is resized. A scenario without a cover has the plain rows.
- R12.5 Covers come only from Paizo's and Warhorn's image servers (tabletop-kit's `CoverHost`). Covers are Paizo art,
  shown under Paizo's Community Use Policy: whole and with square corners, never cropped or rounded.
- R12.6 Home campaigns, and their adventures, never search Warhorn.
- R12.7 Only the text typed is sent to Warhorn, and only while a Society scenario's name is being typed: opening a
  scenario sends nothing. The demo never searches. The privacy policy says so.
- R12.8 The cover syncs with the scenario. A version from before it holds a scenario with a cover in iCloud and asks
  for an update, rather than saving it without its cover.

## R13 Reporting a Society session to Paizo (#200)
- R13.1 A Society scenario offers Report to Paizo…: a button on its page, under the party it reports, and an item in
  its row's menu. It fills in and saves paizo.com's session reporting form, on iPhone, iPad and Mac. Paizo has no
  reporting API, so Turnkeeper drives the form itself, in a web view it controls.
  - R13.1.1 The button is off, with what is missing under it, while the event has no Event ID, no party is chosen,
    no player of the party is present, or a player lacks an Org Play ID or a character number (paizo.com needs
    both). Players who are away aren't reported and don't count. The GM's ID isn't asked for here: it is entered in
    the sheet.
  - R13.1.2 The row's menu item is there while the scenario has a session not yet reported, and opens that
    session's sheet (R14.24): the one Run for starts on (R14.25). Without one the item is left out. The sheet says
    what is missing (R13.6).
  - R13.1.3 Since sessions (R14), a Society scenario reports only from a session: its page's button reports the
    session Run for picks and is left out for a trial run, so a table from before sessions, which no Society page
    shows any longer, is never reported from there.
- R13.2 The report sheet has: the table (preselected to the scenario's party), the date (today), the GM's Org Play ID
  (from the event's Default GM Org Play ID) and the character getting GM credit, checkboxes A to D, and one row for
  each player who isn't away, with their name, their ID and character number, and Slow track, Replay and Died. A Table
  Buddy without an Org Play ID is a pregen filling out the table, no one's character, and isn't reported. One with an
  Org Play ID is a player's (a new player with an iconic pregen, say) and is reported like any other.
  - R13.2.1 Under the GM's Org Play ID the sheet says whether it is the event's default GM or was changed from it, so
    a report doesn't go in under the wrong GM unseen.
- R13.3 Pathfinder Society has one Reputation for the table: 4, 2, 1 or 0, starting at 4. The GM's credit gets it.
  Slow track halves a player's, rounding up (4 gives 2, 2 gives 1, 1 gives 1). Died sends none. Starfinder Society
  reports no reputation, and the sheet doesn't show it.
- R13.4 The event's sheet offers an Event ID and no Default GM Org Play ID (#278, since 2.5: hosting an event for
  another GM is rare, and the GM's own ID is on My Card, R14.3.1). The GM's ID and the credit character are picked
  per session (R14.8) and kept in the report (and, until it is sent, in what the sheet remembers, R13.14), so a
  host can still report for another GM. A Default GM Org Play ID an older version stored on an event is kept and
  still read, and nothing new writes it: its sessions report from it unless a session names another GM (R14.8,
  R14.24), and an event without one reports from Me as GM's Org Play ID. On a session's page a stored ID that
  isn't Me's starts the session as Another GM with that ID (R14.8). It is not copied onto sessions.
- R13.5 The scenario is found on paizo.com by its code, read from its name when the report is sent (R12.2), or by its
  whole name when it has none. The game picks the session type: Pathfinder Society (second edition) or Starfinder
  Society (second edition).
- R13.6 Report to Paizo, the sheet's button that sends the report (Submit, before #325), is offered when every
  player has an ID and a character number, and the GM's ID is filled in. The sheet says what is missing. Save
  (R14.7) needs none of it.
- R13.7 Turnkeeper signs in to paizo.com for each report, since a sign-in there lasts about ten minutes. The first
  time it asks for the Paizo email and password in its own sheet, which Passwords AutoFill can fill, and keeps them in
  the Keychain only when paizo.com accepts them. A password paizo.com says it no longer accepts stays in
  the Keychain but isn't sent again, also after a relaunch, and Turnkeeper asks for a new one (R13.15.3). One it merely
  didn't take, without saying why, isn't refused. Sign Out, in Accounts (R13.7.1), forgets it.
  paizo.com's cookies are kept in memory only and end with the sheet. The password is typed into paizo.com's own
  sign-in page and nowhere else.
  - R13.7.1 Accounts holds the Paizo Organized Play account (tabletop-kit#190): Settings (⌘,) on the Mac, and
    Accounts… in the Campaigns sidebar's ⋯ menu on the iPad and iPhone. It shows whether an account is kept and its
    email, with Sign In…, Update Password… and Sign Out…, which asks first and says what it removes (the email and
    password in the Keychain, on every device that shares it). It is the account Report to Paizo uses, so an
    account kept before Accounts existed shows there signed in. Turnkeeper never asks for a sign-in at launch.
  - R13.7.2 Sign In and Update Password check the email and password on paizo.com's own sign-in page, in a web view
    of their own that is signed in to nothing (never a report's), and keep them only when paizo.com accepts them and
    the form wasn't canceled meanwhile. A refusal shows paizo.com's reason in the form, and a kept account stays as
    it was. While a report is being sent, they say so and check nothing: paizo.com gets one call at a time.
  - R13.7.3 The report sheet's foot says which account reports go in with, or that the report will ask, and where
    Accounts is; it has no Sign Out of its own. A report's sign-in stays a step of the report (R13.7), in the sheet
    over the report sheet, with Cancel and closing off while it runs: a report is never left half filled in on
    paizo.com because a sign-in form was closed. Signing out in Accounts while a report sheet is open (on the Mac)
    gives the sheet a new page, so the old page's sign-in goes too; a kept password the report itself forgot, because
    paizo.com refused it, doesn't, so the report asks for a new one with paizo.com's reason.
- R13.8 Before filling anything in, it checks that the account may report the event: the Event ID must be among the
  events on My Organized Play's Coordinator page. If it isn't, it says so, and that an event marked completely
  reported can't be reported anymore.
- R13.9 Progress shows as it goes: signing in, finding the event, choosing the scenario, filling in, saving.
- R13.10 paizo.com fills in each character's name and faction from the numbers. A character it doesn't know, such as a
  new player's card that isn't claimed yet, gives a warning that names them, with Submit Anyway (which sends
  Turnkeeper's name for the character), Open Browser and Cancel. Submit Anyway exists for this case only.
- R13.11 A scenario paizo.com doesn't list, or lists more than once, any message paizo.com shows after saving, and
  anything Turnkeeper doesn't expect (a CAPTCHA, a terms page) stop the report and show what happened, with Open
  Browser and Cancel. A value the form has no place for stops it before the report is saved; paizo.com keeps the
  session it opened all the same, so the message says to finish it in Open Browser or to press Delete this Session
  there (#339). Once Save This Session is
  pressed, Turnkeeper never tries again by itself: if what comes back isn't a clean save, it says the session may have
  been saved and to check paizo.com before reporting again. A report under way can't be closed. Open Browser shows the
  same page, filled in as far as it got, with paizo.com's own buttons, inside the app: Safari doesn't share the
  sign-in or the page's state. Turnkeeper never gets past a CAPTCHA itself. A GM who finishes the report on that page
  marks the table reported with Mark as Reported.
- R13.12 A report paizo.com took without a message is recorded: the table, the date, the GM, the checkboxes, and each
  player as sent. The scenario shows when a table was reported, and reporting the same table again asks first. Reports
  sync, aren't exported, and go with their scenario when it is deleted.
  - R13.12.2 The record also keeps what paizo.com called the people it was given: the GM's name and each
    character's, as its form filled them in from the numbers. Under the table's line the scenario shows who was
    reported: the GM, by that name and Org Play ID, and the characters, by those names. A table's members change
    afterward, so the line is what was reported, not who sits at the table now. Where paizo.com gave no name (a
    character it didn't know, a report finished by hand and kept with Mark as Reported, a report from before names
    were kept), the line has the GM's ID alone and the character's name in Turnkeeper when it was sent.
  - R13.12.3 The report goes in under paizo.com's name for each character, as its form fills it in. Where that
    isn't the character's name in Turnkeeper when the report was sent, the report shows an info line for that
    player, on the reported session's page and under its line on the scenario: "<name>: paizo.com has this
    character as “<paizo.com's name>”: remind the player to rename it on paizo.com." It is a reminder, not an
    error: nothing is blocked, and nothing is renamed in Turnkeeper. Names compare ignoring case, accents and
    extra spaces (#332).
  - R13.12.1 A table's line under Reported to Paizo can be removed, for a report that went wrong: a trash button on
    the Mac, a swipe or the row's menu on iPad and iPhone. It asks first, and says that Turnkeeper forgets it
    reported the table and that the session on paizo.com isn't deleted. Every report of that table for the scenario
    is then marked deleted, on every device, and the table can be reported again without being asked.
- R13.13 No report is sent to paizo.com until the GM presses Report to Paizo in the sheet, and a report sends
  nothing but the report and the sign-in. Save sends nothing. Apart from reports, paizo.com gets the sign-in
  check of Accounts (R13.7.2) and the two numbers of a character being looked up (R14.30). The privacy policy
  says so.
- R13.14 (Superseded by R14.24 since Society events report from sessions, #258: a session keeps the sheet's edits
  on itself. The device-only store below is no longer used, and the file an earlier build kept it in, which
  can hold players' Org Play IDs, is deleted when the library opens.) The sheet remembers what was entered. When it
  closes without a report, everything the GM changed in it (the
  date, the GM's ID and credit character, A to D, the reputation, and each player's Slow track, Replay and Died) is
  kept for that scenario and table and is there when the sheet opens again, also after the app was quit. A sheet in
  which nothing was changed keeps nothing, so it opens with today's date the next time.
  - R13.14.1 While something is kept for the table, the sheet says so, with the day it was last changed, and
    offers Start Over, which forgets it and shows the sheet as new. So a date or a checkbox from another day doesn't
    come back unseen.
  - R13.14.2 A report that goes through, and Mark as Reported, forget what was kept for that table.
  - R13.14.3 What is kept stays on the device: it doesn't sync and isn't exported. A player who has left the table
    since is passed over; one who joined has a fresh row.
  - R13.14.4 Each table remembers its own. Choosing another table in the sheet shows what is kept for that table,
    or a fresh sheet when nothing is; nothing entered for one table is carried to another, so looking at a second
    table and coming back can't put its GM or date on the first.
- R13.15 paizo.com's Organized Play pages run on old servers, so every call Turnkeeper makes to them is paced and,
  where that is safe, tried again (#334, the suite's rule). It covers a report's page loads and the form's own
  lookups, Accounts' sign-in check (R13.7.2) and a character lookup (R14.30).
  - R13.15.1 One queue for the whole app: one call at a time, in the order asked for, each half a second after the
    one before finished. A report and a lookup never call at once. A sign-in is one call, from the press of the
    button until paizo.com's answer is in, the wait for it is over or the sign-in is canceled.
  - R13.15.2 A step that fails in passing is tried again at most 5 times, after 1, 2, 3, 4 and 5 seconds: a dropped,
    slow or missing connection, a load paizo.com doesn't answer in time, and a server error (5xx). A report tries
    again only the sign-in and finding the event: paizo.com keeps a session once New Session has opened it (#339),
    so a failure from there on, an error page where the reporting form should be too, stops the report and isn't
    tried again. What paizo.com said in so many words is never tried again: an event the
    account can't report, a scenario it doesn't list, a value the form didn't take. The five are the total: a report
    that starts again because the sign-in ran out goes on with the ones it has left, and a lookup's new sign-in is
    one of them.
  - R13.15.3 A rejected password is never tried again, by a report or a lookup and also after a relaunch, until the
    GM signs in again (#395); and a sign-in is never repeated to see whether it works
    this time: a report types the kept password at most twice (once, and once more when the sign-in ran out or its
    answer was lost), and Accounts' check once. One the GM just typed into a report goes out once for each press of
    the button, never by a retry: it is the one most likely to be mistyped, and pressing again is a person asking.
    When its answer is lost, the next look at the page tells: signed in, the account is kept and the report goes on;
    asked to sign in again, the report stops and says so.
  - R13.15.4 Nothing is tried again from Save This Session on (R13.11): a retry could report the session twice.
    Only the sign-in and finding the event start again from the Coordinator page; the progress line says so
    ("paizo.com didn't answer. Trying again (2 of 5)…"). After the last retry the report stops and says what
    failed, as before.
  - R13.15.5 A call canceled before its turn never goes out, and is no error: a report canceled before Save This
    Session was pressed goes back to the sheet without a word, a canceled lookup leaves no note, and a canceled
    sign-in check keeps nothing and says nothing. Once Save was pressed, a canceled report is told as one that may
    have been saved (R13.11).
    Nothing cancels a report yet. A Cancel button would have to say more than that: once New Session is open,
    paizo.com keeps that session (#339), and sending the report again opens another.

## R14 Org Play sessions and People (#243)
In a Society event the session is the unit of play: one run of a scenario on one day, with the people seated, the GM
and the outcome. It replaces the event's tables. Home campaigns keep their tables (R3) unchanged.
- R14.1 A session is a synced record. It has a scenario (always), a day, a start time (R14.1.4), when it was
  started, the GM, the seats, the difficulty, the fights it ran, the outcome, the GM's notes, and its report to Paizo once there is one. An event's
  sessions are listed newest day first, and on one day the one started last first. Cons and store play are served alike,
  without asking which.
  - R14.1.1 The scenario can be changed until the session is reported, for the wrong one picked: the session's
    page picks it from the event's scenarios. The fights already run stay with the session, and the difficulty
    goes back to the one the new scenario's points pick. After a report it is fixed.
  - R14.1.2 A session goes with its event when the event is deleted, and with its scenario, as a report does.
  - R14.1.3 Deleting a session asks first, and says when its fights go with it: they are deleted too.
  - R14.1.4 A session has a start time: on Start Session the quarter hour nearest now (halfway rounds up, so 2:07
    is 2:00, 2:08 and 2:07:30 are 2:15), which the GM can change on the session's page; changing it moves the day
    with it. A session moved in from a report has none until the GM sets one. Wherever sessions are told apart (the
    event's list, the scenario's page, Run for, the board's title, the scenario's Report to Paizo… and Reported to
    Paizo) a session is named by its day and start, "Sat, Dec 12, 2:00 PM", or by its day alone without a start: at
    a con a GM may run the same scenario back to back. Sessions are listed by day, then start, then when they were
    made, the latest first. Once a session is reported its start can't be changed, since its report went out with
    its day. The start is kept in the device's time zone and shown in the one the device is in: after a con in
    another zone the labels shift, which is accepted: sessions are usually deleted after the con. The report uses
    the stored day.
- R14.2 A session's step is Playing, To report (done playing, R14.7), Handed to HQ, or Reported.
  The session's page shows the steps in a row with the current one marked, the ones it went through checked and
  Handed to HQ struck through when it was skipped; where the row doesn't fit, only the current step.
  A session being played has Done Playing on its page and in its row's menu (R14.7). A session being played or To
  report has Handed to HQ on its page, for a form the event's organizer reports; handed in while being played, it
  is done playing too. A session handed in has Not Handed to HQ, which takes it back to To report. Report to Paizo
  and Mark as Reported are there at every step before Reported.
- R14.3 People: a person (in the code a player) has a name, an Org Play ID (optional), notes, and characters. A
  character has a name, a character number, a level, a faction, a Demiplane link with its sheet, and a max HP the
  GM typed. People are kept once for the whole library, so a store regular who comes to a con is one person, and
  each remembers the events they were seated at and when they were last seated.
  - R14.3.1 One person is the device's owner, Me as GM. Their Org Play ID is the GM's where an event names no
    other (R13.4), and their characters are the ones that get GM credit, which is picked per session. Me is My
    Card in People (R14.13.1), whose page edits Me's Org Play ID (R14.13.6). Me is made the first time something
    is filled in on My Card (a name, an Org Play ID, notes or a character), never just by showing it, with the
    same record ID on every device, so two devices that each fill in My Card make one Me, not twins. A duplicate
    card of the GM is merged with Merge Two… (R14.13.2). The Society events whose Default GM
    Org Play ID was Me's old one take the new one too, so a corrected ID is corrected where it was the same
    number. An event with another GM's ID, or none, keeps it. Me's ID can't be emptied while an event names it:
    the old one is put back, so the new one is typed over it and the event follows.
  - R14.3.2 A character's game follows from its character number, so nothing is stored for it: Pathfinder Society
    below 2701, Starfinder Society from 2701 to 2799. A
    character without a number, or with one that is neither game's, has no known game and is offered in both.
    An iconic a person played (R14.27.3) is for that session alone: next time there may be no need for one, or
    another, so it is not among the characters the person is offered or seated on later. Play an Iconic… gives
    the same character back.
  - R14.3.3 A character's faction is one of the Pathfinder Society's, picked from a menu: No faction, or one of
    the currently active factions of the Pathfinder Society Guide to Organized Play ("Factions and Reputation"):
    Envoys' Alliance, Grand Archive, Horizon Hunters, Radiant Oath, Verdant Wheel and Vigilant Seal. It is the
    faction the character represents now; a character can represent another at a later adventure. The menu is
    offered for a Pathfinder Society character and for one without a known game (R14.3.2), which may be one.
    Starfinder Society has no factions: a Starfinder character shows and asks none. A faction a character
    already has that isn't in the list stays among its choices, so nothing is lost.
- R14.4 A seat is a copy of a person and one of their characters as they sat down: name, Org Play ID, character
  name and number, and level. Later edits to the person never rewrite a played session. Each seat also has Slow
  track, Replay and Died, for the report (R14.24). A person can sit down on an iconic pregen as their
  character, a seat like any other (R14.27.3). A seat can instead be a Table Buddy: an extra pregen someone at the
  table plays, with no person behind it (R14.27).
  - R14.4.1 A seat's row, on the session's page and in Who's here?, shows the character, the level as a menu of 1
    to 20, the player's name under the character ("Unnamed player" for a seat without one), the Org Play ID and
    character number as fields (R14.5), the warning of R14.6, and a Remove button. A Table Buddy's row reads
    "Table Buddy · not reported" in place of a player and has no number fields.
  - R14.4.2 Under the seats, the session's page shows what the seated characters come to (#327), and follows the
    seats as people sit down and leave: for a scenario that uses Challenge Points, "Challenge points" with the
    points and the band they pick ("14 CP · 14–15 CP"); for Easier, Base and Harder, "Party points" with the points
    and the difficulty ("11 points · Base"). Each Table Buddy is named with its level ("12 CP (Amiri at level 3) ·
    12–13 CP", R14.27.1). The difficulty is the one the Encounters section marks "(from points)" (R14.21): points
    outside every band name the nearest band, followed by "(nearest)". For a scenario without typed levels the line
    ends in the levels assumed (R3.2a2), "· assumed levels 1–4", as the Table Buddy note says them (R14.27). Nothing
    shows while no one is seated or
    for a scenario with one version. Who's here?'s table shows the same line after its count (R14.12).
- R14.5 The GM types only what combat needs: player name and character name, and the level. Org Play numbers can
  wait until the report, and can be typed at any time before it: on the seat (R14.4.1), where the GM has the paper
  form at hand, or with a new player (R14.12.2). A number typed on a seat or at report time is saved to the person
  (R14.12.4). For a person playing an iconic the GM picks the pregen and the level. For a Table Buddy the GM only
  picks the pregen: its level comes from the scenario's scheme (R6.8, R14.27).
  - R14.5.1 Every Org Play ID and character number field takes digits only, up to the number's length, and keeps
    every digit typed, however fast, or pasted; a paste's spaces and dashes are left out.
- R14.6 An Org Play ID and character number seen with two different character names warns, and never blocks play.
  An iconic a person played is not such a name (R14.27.4).
- R14.7 Done Playing (#325) is on the page of a session being played and in its row's menu. It opens the
  session's Report to Paizo sheet (R14.24), which is the record of the outcome: A to D, the reputation
  (Pathfinder), and each seat's Slow track, Replay and Died. The sheet ends in two buttons. Save keeps what the
  sheet holds on the session, as closing the sheet does (R14.24), and makes the session To report; it needs
  nothing filled in, and saving again keeps the time of the first (R14.22). Report to Paizo sends the report
  (R13), which makes the session Reported. On the Mac and on an iPad with a keyboard Return saves, also from a field,
  and Report to Paizo takes a click: sending is a deliberate action. The screen's keyboard's Return only leaves
  the field. On the Mac, Report to Paizo and the Form menu are at the sheet's lower left, away from Cancel and Save
  (#441). Cancel closes the sheet and never changes the step. No form scan is
  ever required.
  - R14.7.1 When End Combat ends a session's fight of the scenario's last encounter (in the planner's order),
    while the session is still being played and none of its other fights is unfinished, Turnkeeper offers Done
    Playing, which shows the session and opens its Report to Paizo sheet. Not Now leaves the session as it is;
    the offer is never forced, and Done Playing stays on the session's page. Encounters the GM skips never bring
    the offer.
  - R14.7.2 Before Done Playing, a sheet of its own, Wrap Up Session, made a session To report. It also asked for
    the bonus faction goal and the treasure bundles (Pathfinder) and for each seat's Infamy and XP, which
    paizo.com's report doesn't take and nothing in Turnkeeper read. They are no longer asked or shown. A session
    that holds them keeps them: they are read and written back unchanged, so no build loses them (R14.10).
- R14.8 A session's GM is a choice of two (#278), on the session's page and in its Report to Paizo sheet alike:
  Me, which shows Me's Org Play ID (from My Card, R14.3.1) and credits one of Me's characters of the session's
  game, picked from a menu ("Kyra · 2003"), or another number typed with Another Number…; or Another GM (R14.8.2).
  Nothing stores the choice: it is Me when the session reports under Me's Org Play ID, else Another GM. A session
  starts on Me. Only an event whose Default GM Org Play ID an older version stored names someone else (R13.4)
  starts it on Another GM with that ID; choosing Me there stores Me's own ID on the session. Choosing Me clears the
  other GM's numbers; choosing Another GM clears Me's credit. Without an Org Play ID for Me, Me can't be chosen in
  such an event, and the page says to fill in the Org Play ID on My Card in People, as Me's row does wherever Me
  has none. A reported session's page shows its GM but doesn't change it (R14.1.1).
  - R14.8.1 The page takes digits only and keeps them on the session as the GM types (the number pad has no
    Return), so Report to Paizo and Mark as Reported on the page read what was typed, and the page shows what the
    report sheet kept (#301). Keeping the same Org Play ID keeps the name paizo.com gave for that GM. Another GM
    whose ID field is emptied on the page reports under the event's default GM again, or Me where it names none.
  - R14.8.2 Another GM is picked from People, a menu of everyone with an Org Play ID but Me ("Anna · 654321"),
    or is Someone Not in People. A person picked fills in their Org Play ID, and the credit is a menu of that
    person's characters of the session's game, as Me's is. The session keeps only their Org Play ID and, where
    none is kept yet, their name (the existing GM name, which paizo.com's fills too); the person shown is found
    again by the Org Play ID, and an ID that matches no one shows the two typed fields, their Org Play ID and
    character number, with that ID. Someone Not in People empties both and types them.
- R14.9 Reporting a session (sent, or marked reported by hand) deletes its fights; Handed to HQ doesn't.
  Reporting it again deletes its earlier report, so no report is left without its session.
- R14.10 Older builds never lose data. New data goes only into the session and person records, and a session's kept
  form into a record of its own (R14.28.7), which older builds don't know and leave alone. No field is added to an
  event, table, scenario, encounter, fight or report record. An older build on the same device refuses a library
  that holds sessions, people or kept forms instead of rewriting it without them (R1).
- R14.11 Moving in, when a build with sessions first opens a library, and again once a sync's fetch has finished
  (R14.11.8) and after each import of a `.turnkeeper` file, for the old tables and reports they brought (#244):
  - R14.11.1 Each report to Paizo that no session points to gets one built from it: its scenario, day, GM, checkboxes,
    reputation, and a seat for each reported player, step Reported. The report itself is kept as it was.
  - R14.11.2 The members of every table in a Society event are copied into People, one person per Org Play ID,
    else per player name and character. A Table Buddy without an Org Play ID is a pregen and isn't copied. The
    tables stay, so older builds still show them. A person People already has with that Org Play ID, such as one
    the GM made at Who's here?, is used instead, left as they were, and seated.
  - R14.11.3 The Default GM Org Play ID of the event changed last becomes Me as GM's. The Default GM ID stays on
    each event untouched.
  - R14.11.4 Moving in runs on every device and makes the same records on each, so two devices that move in on
    their own make each record once. It only adds: a record removed after moving in isn't made again, and a person
    already in People isn't changed.
  - R14.11.5 Two devices can each move in a report before the session that reported it arrives. A session moved in
    from a report is deleted once another live session points to the same report; every device decides alike.
    The people made only for its seats go with it (R14.11.9), and a form kept on it moves to that session
    (R14.11.10).
  - R14.11.6 What moving in makes is dated to one old time, the same on every device, never to when it ran. A new
    device that moves in from the old tables and reports before the sessions and people made on another device
    arrive keeps those, with their edits and deletions, over its own copies. A table saved under a session's table
    ID (R14.20) is never moved in.
  - R14.11.7 A table member or reported player with Me as GM's Org Play ID is Me, who also plays at other GMs'
    tables: their characters go on Me and their seats point to Me, never to a second person with that ID. A Me
    made while moving in takes the first player name found for it; a Me already in People is left as it was, and
    only seated.
  - R14.11.8 After a sync, moving in waits until the fetch has finished: a fetch arrives in pages, and a report
    can come a page before the session that sent it. A fetch that failed moves nothing in; the next one that
    finishes does, and so does the next start. Records held back, such as changes to the fight on screen, move
    in when they are applied, unless a fetch is under way. What a move-in still makes of half a change, between
    two fetches or at a start after a fetch was cut short, R14.11.5 and R14.11.9 to R14.11.11 take back (#298).
  - R14.11.9 The people moving in made only for the seats of a session it then deleted (R14.11.5, R14.11.11) are
    deleted with it, while nothing else is known of them: as moving in made them, not Me, with no seat in any
    other session, deleted or not, and not a member of any Society table. Only a double goes: another live
    person must stand for the same player, with the same Org Play ID or, for a person without one, with one of
    the same characters (by number, else by name). The last person for a player stays, as when the GM deleted
    the other one by hand. They are dated just after the move-in, so every device decides alike and any real
    change to one wins (#298).
  - R14.11.10 A form kept on a moved-in session that is deleted as another session's twin (R14.11.5) isn't deleted
    with it, here or when the twin's deletion arrives from another device: it moves to the live session that
    points to the report, the first by ID of several, dated just after its last change, so every device moves it
    alike and a later change to it wins. A session that then has two forms keeps both, and the one changed last
    is its form (R14.28.8), so neither PDF is deleted (#298).
  - R14.11.11 A session can drop its report, forgotten (R13.12.1) or reported again, and reach a device before
    the report's deletion does, so the report is moved in there. A session moved in from a report that a session
    sent (the report's table is that session's, R14.20) and that is then deleted is deleted too, while it is as
    moving in made it and keeps no form (#298). It is dated just after the move-in, so every device decides alike
    and any real change to it wins. A session moved in from a table's report stays when that report is deleted.
- R14.12 Who's here? seats people in a session, on one screen (#320): the table being built, with its seats as on
  the session's page (R14.4.1) under their number and what they come to (R14.4.2: "At the table (3) · 14 CP ·
  14–15 CP"), and the people to seat. On
  an iPad and a Mac the table and the people are side by side; on an iPhone they are one list, the table first,
  which folds to one line ("At the table: Kyra, Valeros, Amiri") while the GM searches. It offers the people
  seated at this event before, the one seated last first; then those seated elsewhere within a year, the same
  way; then everyone else, by name. People seated at the same time, or never, go by name. A search matches a
  player name or any character name, ignoring case, accents and extra spaces; while the GM searches, the people
  found come first, above New player. Me as GM is never offered. A person seated in the session stays listed,
  dimmed, with a checkmark and "seated": a tap on them seats no one again, and points out their seat. A reported
  session's page shows Who's here? greyed out: its table is the one reported. Nothing else of a reported session
  is locked by this (#316).
  - R14.12.1 Seating copies the person and character into the session at the level shown, which goes back to the
    character; the event and the time go back to the person. A new character is added to the person. A person
    already seated in the session keeps their one seat. A deleted person is seated as a fresh copy under a new ID,
    so every seat points at someone in People. A tap seats a person on their last character for the session's
    game (R14.3.2): the one of their newest seat, else the one added last, among their characters of that game
    and those without a known game. A person with none, as a Starfinder regular at a Pathfinder session, is asked
    for a new character's name first. The person's … menu seats them on any of those characters, on a new one
    (New Character…) or on an iconic (R14.27.3). A person sitting down moves into the table in view.
  - R14.12.2 New player makes a person from a name, a character name and a level, picked from a menu, which
    starts at the scenario's lowest level, else 1. Their Org Play ID and character number can be typed with them
    (#321), and are then the person's and the character's from the start; left empty, they wait (R14.5).
  - R14.12.3 A typed player name matches every person with that name. Two or more offer a choice; the app never
    guesses.
  - R14.12.4 A number typed at report time fills the person's empty Org Play ID or the character's empty number.
    One they already have otherwise is kept, and the GM is told. When two devices change a person before they
    sync, an empty name, Org Play ID or notes on the newer side takes the older side's, so a seating never wipes
    a number typed on another device. A number typed on a seat (R14.4.1) stays on the seat with every key, and
    goes to the person the same way when Who's here? closes or the session's page is left, not as it is typed:
    a number may be half typed, and it would fill a person's empty one for good. A number the GM corrects on a
    seat corrects the person's too: when the person's number is the one the seat held when the page was opened
    or Who's here? or the report sheet last closed, or when the seat sat down or took its character since, the
    person takes the typed one. The report sheet saves its own numbers (R14.24), so a number it kept, or kept
    from the person, is never the page's correction: the page saves its own when the sheet opens and begins again
    after each keep of the sheet's (#323). A field emptied on a seat leaves the person's number as it was. The GM is told of a kept number
    only for a seat typed on since then: an old session's seat keeps the numbers it was played with, and looking
    at it tells nothing.
  - R14.12.5 A seat's character can be changed. The character in a seat's row is a menu, also for a person with
    one character: the person's characters for the session's game and those without a known game (R14.3.2), New
    Character…, which asks its name and starts it at the scenario's lowest level (R14.12.2), and Play an Iconic…
    (R14.27.3), which starts on the seat's level. The seat takes the character's name, number and level (from
    an iconic, which has no number, the name and level: the seat keeps the number it had, R14.27.4), and
    keeps its place at the table, the player's name and Org Play ID, its Slow track, Replay and Died, and what
    an earlier build recorded on it (R14.7.2). The person sits down on the character as at a seating (R14.12.1), so a new one is added to them. A
    number typed for the character being left fills that character's empty number first. An iconic's portrait
    leaves the seat with the iconic. A Table Buddy's seat, which has no person, and a seat whose person is gone
    from People show the character's name alone.
  - R14.12.6 Undo takes back the last seating made in Who's here?, whether of a person, a new player, a person on
    an iconic or a Table Buddy. Under the table, "Ben seated" has Undo until the next seating, until that seat is
    removed, or until Who's here? closes. The seat leaves the session, an iconic's portrait with it. A person the
    seating made is deleted. A person who was in People before is as they were before sitting down: their
    characters at the levels they had, without the ones added since, and the events and last seating they had.
    Their name, notes and Org Play ID, and a character number that reached them since, stay.
- R14.13 People is a place of its own (#286): a row at the bottom of the sidebar, under the games, once the
  library has a Society event or anyone in People. It lists everyone in the middle column, where the campaign's
  list is otherwise, with a search, Add Person and Merge Two… at the top; picking a person shows their page
  beside it (R14.13.6). The campaign shown before stays selected under it, so the list wears that campaign's
  game's skin, and picking a campaign in the sidebar leaves People. A Society event's own People still lists
  the people seated at its sessions, each opening their page, and its All People… goes to People. Housekeeping
  in People:
  - R14.13.1 People lists My Card first, always, even before there is a Me (R14.3.1), as Contacts does: "My
    Card", with Me's name (or "Me") and Org Play ID under it, opening the same page as anyone's. Me isn't listed
    again below it, and a search shows My Card only when it matches. Then everyone by name (R14.13.5). People not seated within a year fold
    into "Not seen lately", with their number. A person never seated counts from when the GM added them, so one
    added for next week's game isn't folded away at once; a person moved in and never seated has no such
    time and stays listed, so a library that has just moved in doesn't open with everyone folded away. A search
    finds a person by their name, a character's name or their Org Play ID, and "unnamed" finds the people
    without a name; while the GM searches no one is folded away.
  - R14.13.2 Merging is suggested for two people with the same Org Play ID, or the same player name and a
    character name, never for two with different Org Play IDs. People shows the suggestions above its list ("These
    look like the same person"), each with Merge, and the GM can also pick any two people to merge with Merge
    Two…. The GM chooses only what the two disagree on ("They differ: keep whose?"): the name, when the names
    differ beyond case and spacing; the Org Play ID, when both have one and they differ; the notes, when both
    have notes and they differ (Both, the default, or either's); and the name of each character number both have
    under different names, whatever their IDs (its faction goes with the chosen name). Each starts on the first
    person's, except that the name and Org Play ID start on Me as GM's when Me is one of the two. A value only one of them has is kept, and when nothing conflicts the form says so. A suggestion's
    Merge opens the form when its two conflict, else only the confirmation. The record kept is the first
    person's, or Me as GM's, which is always kept. The one kept gets both's characters (one per character number, else per name; per name only when
    their Org Play IDs differ, since each ID counts its characters from 2001; an iconic one of them played
    (R14.27.3) is one only with the same iconic of the other, and an own character only with an own character,
    so a number an older build left on an iconic never folds the character it belongs to into the iconic, where
    it would no longer be offered, R14.3.2), events and latest seating, both's
    notes (the other's on a new line when they differ), and the name and ID it lacked; the other is deleted. The
    GM confirms each merge: the confirmation names both, what they become, and the Org Play ID dropped, if any. The other's seats point at the one kept and its matching character, so the kept person's
    sessions list them; what a seat copied stays (R14.4). In a session that seats both, the other's seat is left
    as it was, since a person has one seat in a session.
  - R14.13.3 A person, or one of their characters, can be deleted, after the GM confirms; sessions keep their
    seats. Me as GM can't be deleted, and People doesn't offer it.
  - R14.13.4 People can add a person ahead of their first session: a name, an Org Play ID (numbers only) and
    notes, and optionally their first character: its name, character number and level, from a menu of 1 to 20.
    A person isn't added without a name, and a character without a name isn't added with them. Their page
    shows once they are added.
  - R14.13.5 A person without a player name, as one moved in from a table that had none (R14.11.2), is never
    shown under their character's name, which read as if the character were a player (#287). They are "Unnamed
    player", with their Org Play ID when they have one ("Unnamed player · 123456"), and wherever people are
    listed or named in a question their own character added last is beside it ("Unnamed player · 123456 ·
    Kyra"), so the GM can tell who it is and fill in the name; Who's here? shows the character it offers them
    on. An iconic they played is never that character (R14.3.2). People without a name are listed after
    everyone who has one, by that character, then by Org Play ID. The name stays empty in the library. Me as GM
    without a name is "Me as GM", and with one is marked, "A. Player (Me as GM)".
  - R14.13.6 A person's page edits them: their name, Org Play ID (numbers only) and notes, and their own
    characters in one Characters section, under the headings "Pathfinder", "Starfinder" and "No number yet
    (either game)" (R14.3.2), each with its character number first, then its name, level from a menu of 1 to 20
    and, unless it is Starfinder's, faction (R14.3.3). A character moves to its game's heading when its number
    field is left, not while the number is typed. Add Character, last in the section, adds a character of
    either game, as its footer says: a row to fill in, with the keyboard in its number. It is the person's
    once it has a name, and a character's name can't be emptied. A character is removed after the GM confirms (R14.13.3); one added and
    not named yet just goes. What is typed is saved when its field is left, on Return, when the page goes away
    and when the app leaves the foreground or, on a Mac, quits, never with every key, since a value half typed or
    emptied in passing would sync and could beat another device's (R14.12.4); a level or a faction is saved when it
    is picked. Only what the GM edited is written, onto the person as stored then, so a change from another device
    to a field the GM didn't touch stays, and the page shows it. An emptied name makes the person unnamed
    (R14.13.5). Merge with… starts a merge from this person (R14.13.2) and Delete Person… deletes them
    (R14.13.3); Me as GM's page, titled "My Card", has no Delete Person…, and before there is a Me no Merge
    with… either. The iconics a person played aren't among their
    characters (R14.13.7).
  - R14.13.7 A person's page lists their sessions, the newest first: the ones they played, with the character
    of their seat, and the ones they were the GM of ("GM", or "GM · Kyra" for a GM who also played). A session's
    GM is the one it reports for (R14.8), else the one its event names as Default GM (R13.4), else Me as GM. A seat is theirs when it points at them, else when it
    has their Org Play ID; a Table Buddy's seat is no one's. An iconic they played shows here and nowhere else
    on the page (R14.3.2). A session's row shows the session in its event, also from People and from another
    event's list.
- R14.20 A session's seats are its table for the board and the report: one character each, with the seat's name,
  level, player and numbers, and the sheet and max HP of the person's character while People still has it. When
  the person is gone, as after a merge, the sheet comes from a person with the seat's Org Play ID: their character
  with the seat's number, else with its name. The
  table is never saved and is the same table each time, so the board, table sharing and the report see one table.
  Its level is the level most seats play at, the lower one on a tie; the challenge points use each seat's own.
  - R14.20.1 A change made to the table goes back to the session instead: moving a seat on the board reorders the
    seats, and a level set on a member is the seat's. Nothing else on the table maps to a seat and is dropped: a
    member added (such as a Table Buddy), removed or renamed, or a sheet, link or max HP put on one, which belong to
    the person in People. A session's table is never saved as a table, not even a deleted session's.
  - R14.20.2 A session's pregen seat keeps the level the GM gave it, at Who's here? or with the seat's level
    menu (R14.4.1): starting or opening a fight doesn't settle it at the scenario's Table Buddy level (R6.8), and the
    challenge points count it at that level, as every seat. Other tables' Table Buddies still settle. A Table
    Buddy seat (R14.27) keeps its level too: a change the Guide calls for is only offered, never made silently.
- R14.21 The session's difficulty starts on the one its challenge points pick: a CP band, or Easier, Base or Harder.
  Points below every band pick the lowest and above them the highest; a scenario without typed levels counts from
  its assumed ones (R3.2a2), and a scenario with one version starts on it. The GM's choice wins while the scenario still has it.
- R14.22 A fight started for a session is recorded on it once. The session lists its fights in progress and its
  finished ones; an event's fights outside its sessions are Other fights. Done Playing (the report sheet's
  Save, R14.7) and Handed to HQ keep the time they were first done.
- R14.23 Removing a table's line under Reported to Paizo (R13.12.1) also takes the report off the session that
  pointed to it, which is then To report (or Handed to HQ) again.
- R14.24 Report to Paizo from a session starts from the session: a row for each seat but a Table Buddy's
  (R14.27.1; decided by the seat, so a person playing an iconic is reported, Org Play ID or not), the session's day, its GM (the session's other GM, else the event's Default GM, else Me as GM, R13.4),
  the credit character, A to D, the reputation, and each seat's Slow track, Replay and Died. What the GM changes in
  the sheet (the day, the GM, the credit character, A to D, the reputation, each seat's numbers and flags) is kept
  on the session when the sheet closes, by Save, Report to Paizo or Cancel (R14.7), so it syncs, and the numbers
  go to the people (R14.12.4). When the app leaves
  the foreground with the sheet open, where iOS may end it, the changes are kept on the session alone first; the
  people's numbers wait for the sheet to close, as a number may be half typed (#301). A reported
  session's sheet changes nothing (R14.1.1). Report to Paizo always starts from a session: a Society event has no
  tables to report, and a home campaign doesn't report.
- R14.25 In a Society event the scenario's page and its encounters' pages pick Run for in place of a party: one of the
  scenario's sessions not yet reported, shown by its day, start (R14.1.4) and step, or No session (trial run). It starts on the
  newest session being played, else the newest one To report or Handed to HQ, so the page still reports a session
  after Done Playing; the trial run only when there is none. A trial run reports nothing (R13.1.3). A fight started for a session uses its table and is recorded on
  it (R14.22), and Run goes back to that session's own unfinished fight. A trial run seats four stand-ins at the
  scenario's lowest level, else 1, kept in memory and never saved; its fights are Other fights, and Run goes back to
  the newest unfinished one of them, its own or one left open on a table from before sessions, so closing the board
  never strands a fight. Home campaigns keep their party.
  - R14.25.1 An encounter's page starts on the session still being played (not done playing) whose unfinished fight of
    the encounter is the newest, else as the scenario's page does, so Resume shows for that fight. Its difficulty
    starts on that of the unfinished fight Run for would go back to, else on the table's own. A session never takes up another
    session's fight or an Other fight.
  - R14.25.2 A stand-in never becomes a person: neither a trial run's stand-ins nor a table's members nobody named
    ("Player 2", as Add Party made them before sessions) with no player name, Org Play ID, character number, sheet,
    link or notes. Moving in (R14.11) leaves them and any table with a trial run's ID out of People. A person an
    earlier move-in made from a stand-in is deleted while nothing else is known of them (never changed since, no
    seat, no other character or detail), dated just after the move-in, so every device decides alike and any real
    change to them wins.
- R14.27 A Table Buddy is a Society seat (#261): an extra iconic pregen that someone at the table plays when there
  aren't enough players, for no one's credit. Who's here? offers Add a Table Buddy: the GM picks an iconic pregen
  for the event's game, which is seated with its sheet at the level the scenario's scheme gives (R6.8) for its
  levels (typed or assumed, R3.2a2) and, with Challenge Points, the seated players' number and levels (Table
  Buddies left out), or the nearest level the pregen comes at below it. Under Add a Table Buddy… a note says what
  it is and what gives its level (R6.8.1): "An extra iconic someone at the table plays when there aren't enough
  players: level 3 by the Guide, not reported." Where the Guide adds no pregens (Challenge Points from level 7 up,
  any scenario from level 8 up) none can be added, and the section says why in R6.8.1's words.
  - R14.27.1 A Table Buddy seat has no person: it isn't in People, Who's here? never offers it, and Report to Paizo
    leaves it out. It counts for challenge points at its level like any seat, and the
    points name it ("20 CP (Amiri at level 3)"); a person playing an iconic is counted but not named so.
  - R14.27.2 When players sit down or leave and the scheme now gives another level (with Challenge Points, the
    chart's level depends on the players), the session's seats offer "Table Buddy Ezren should be level 3" with
    Change and Keep. Nothing changes until the GM picks one (R14.20.2); Keep stops that offer until that level
    changes again. The GM can also set its level with its seat's
    level menu. Who's here? shows the offer in its table too, as people sit down.
  - R14.27.3 A person who plays an iconic as their character is not a Table Buddy. At Who's here? the GM types a new
    player's name, or opens a person's … menu (which also seats them on any of their characters for the session's
    game or on a new one; a tap on the row still seats them on their last one, R14.12.1), and chooses Play an Iconic…: the pregen, then the level (the GM's, not the Guide's). The
    person gets a character linked to the pregen, with its sheet and max HP at that level or the nearest the pregen
    comes at below, so the board has its full sheet; one who played that iconic before gets the same character back.
    The seat has the person, counts as a player for the Guide's Table Buddy level, keeps the GM's
    level (R14.20.2), and is reported under the person's Org Play ID like any seat, its numbers typed on the seat or
    at report time (R14.5). A person already seated changes to an iconic from their seat's character menu
    (R14.12.5). The iconic's level is picked from a menu of 1 to 20. Only the iconics of the session's game are
    offered.
  - R14.27.4 The character number on an iconic's seat is the character the play is credited to, and it is that
    seat's alone. A player trying out classes may play one iconic at one session and another at the next, both
    credited to the same number, and paizo.com may know that character under a placeholder name until the player
    names it. So the number typed on the seat, or for a new player who plays an iconic, is reported with the
    session and never saved to the person's iconic; their Org Play ID is saved to the person as for any seat
    (R14.5). The iconic character itself has no number: a person who plays an iconic again sits down with the
    number empty, to be typed for that session. The warning of R14.6 leaves iconics out on both sides: a seat
    on an iconic never warns, and an iconic is never one of the other names a number was seen with.
- R14.28 The paper Event Reporting Form can be kept with its session (#245), so the GM reads the handwriting when
  reporting, or shows it months later. A kept form is one PDF of one or more pages. No form is ever required
  (R14.7), and a form can be kept at any step: at sit-down, mid-game, after Done Playing or after the report.
  - R14.28.1 Scan Form is on the session's page, in its row's menu and in Report to Paizo's Form menu. On an iPhone
    or iPad it offers the camera's document scanner, the photo library and files; on the Mac it is Attach Form…,
    which picks PDFs and pictures. PDFs and pictures can also be dropped on the session's page, on the Mac and on
    an iPad. Several pages, pictures or files make one form, in the order given.
  - R14.28.2 When the session already has a form, a new scan asks, once the scanner or picker has closed: Replace,
    which keeps only the new pages, or Add Pages, which puts them after the ones kept. Cancel leaves the form as it
    was. A form added to stays kept from its first page; a replaced one is kept from the new scan. Adding needs the
    kept pages on the device: without them nothing is changed, and the GM is told.
  - R14.28.3 A session with a kept form shows a form mark on its row, and its page says how many pages are kept
    and since when. While the pages haven't arrived on a device, its page says so, and Open is off. A
    download that failed is tried again at the next start (#275), a handout's picture too.
  - R14.28.4 Report to Paizo shows the kept form with its fields, scrollable and zoomable by pinching: to the left
    of them where there is room for both (an iPad on its side, the Mac), else above them. Hide Form in the Form
    menu puts it away, and Show Form brings it back. Opened for a session with a kept form, the report takes the
    whole screen on an iPhone or iPad, and a wider sheet on the Mac.
  - R14.28.5 The session's page shows the kept form in one row, with its pages and when it was kept, Open, and a
    menu with Scan Form Again's sources (Attach Form… on the Mac) under that heading, and Remove Form…. The kept form opens full screen, can be shared as a PDF named after the
    scenario and the session's day, and can be removed, which asks first. Removing it leaves the session as it was.
  - R14.28.6 A form goes with its session: deleting the session deletes its form, and so does deleting the
    session's event or scenario, however late either arrives from another device (R14.1.2). A form on a moved-in
    twin moves to the session that stands for it instead (R14.11.10).
  - R14.28.7 The form syncs to the GM's devices as a record of its own, with the PDF as its file; keeping,
    replacing or removing a form never changes the session's record. An older build skips the record and never
    deletes it, and one on the same device refuses the library (R14.10), which is why a kept form, removed or not,
    needs stored format 7. The PDFs are in a folder of their own, which older builds never sweep. Every change of
    a form's pages is a new file under a new name, and files no kept form points to are swept, but
    not those of a form that waits for this device's update (#274). A device that doesn't have a form's PDF never
    sends that form, so it can't take the PDF off the server.
  - R14.28.8 Two devices can each keep a form for one session before they sync: the one changed last is the
    session's form, on every device alike, and the next scan or removal clears the other.
  - R14.28.9 Exported `.turnkeeper` files hold no sessions and so no forms: a form names the players and their
    Org Play IDs, and stays in the GM's own library and iCloud.
- R14.29 A kept form can be read for the Org Play IDs and character numbers its seats still lack (#246). It is a
  hope, not a promise: handwriting will often defeat it, and everything before it works the same when it reads
  nothing. Only empty fields are ever filled, every number read is shown to the GM first, nothing is sent or
  saved by the reading itself, and a blank beats a guess: a number that might be wrong, or might be someone
  else's, is not proposed. Names and levels are not read, since a seat has them from the start (R14.5).
  - R14.29.1 A number on the form is an Org Play ID of one to eight digits (R14.5.1), a hyphen or a dash with up to two
    spaces on each side, and a character number of three or four digits, as "123456-2003" or "123456 - 2003".
    Inside such a number a letter that text recognition gives for a digit is put right: O and o are 0, I, l and |
    are 1, S is 5 and B is 8. A part of which fewer than half were digits to begin with is a word, no part
    starts with a zero, and a part that doesn't start and end with a digit is left out, since a bar or a letter
    there may be the edge of the form's box. The number must stand by itself: one that touches a letter, a slash or another dash is
    part of a word, a date or a longer number. Its character number must be of the session's game (R14.3: below
    2701 Pathfinder Society's, 2701 to 2799 Starfinder Society's), else it is not read as a number.
  - R14.29.2 A number belongs to a seat when its row names the seat: the row holds the seat's character name or its
    player's name. A row is the number's line and the lines on the same page whose middles are within half a line's
    height of its own, the taller of the two lines counting, since text recognition may give a row's columns as
    lines of their own (the printed form's Org Play ID and the character number after its dash come so; iOS can as
    well return a whole row as one line and lose a gap, which is why a number glued to a letter is not read). A
    number is looked for in the row's pieces side by side, so that those two make one (#360). A row that names no
    seat takes the name from the row above it when that row carries the form's "Character Name" label and lies
    within 5% of the page's height above; a bare name above a number is not its row. A name is held when all of its
    words are there, whole and in their order, whatever their case and diacritics; a word of five letters or more
    may be one letter off (changed, added or left out), a shorter one may not. A name of one letter names no one. A
    Table Buddy's seat has no numbers.
  - R14.29.3 A blank beats a guess. A seat gets a number only when the rows that name it hold one number, and
    that number's rows name no other seat. A field the seat already has is never proposed and never changed,
    so a seat with both numbers gets nothing. A seat whose Org Play ID or character number differs from the
    form's number gets nothing for that row, neither field, and the number is not unassigned either: the form
    was misread or the row is someone else's, and the GM types what is right. A line that text
    recognition is less than half sure of (a confidence below 0.5) is left out, its number and its names alike.
    A number in a row that says "GM" or "Game Master" is the GM's own and no player's.
  - R14.29.4 A number that was read and given to no seat (no row names a seat, or the rows name two, or the seat
    has two numbers) is unassigned: the GM can give it to a seat. It is left out when a seat already has exactly
    that number, and when no seat has an empty field.
  - R14.29.5 The form's text is recognized on the device, by the system's text recognition: no page and no number
    leaves it. Every page of the kept PDF is read, drawn upright at about twice its size and no longer than 2400
    pixels, in English and without language correction, which would turn digits into words. The reading doesn't
    hold up the app, and stops when the GM cancels it.
  - R14.29.6 Read Form… is in the kept form's menu on the session's page (R14.28.5), above Scan Form Again. It is
    off when every seat has both its numbers (a Table Buddy has none, R14.27), and while the form's pages haven't
    arrived on the device.
  - R14.29.7 Read Form… opens a sheet, painted as the session's page is (R11.7), with Cancel and Fill In in its
    bar. While the form is read it says "Reading the form…"; Cancel stops the reading and changes nothing.
    - R14.29.7.1 Each seat a number was read for has a row: the seat as "Kyra (A. Player)", what would be filled
      in ("Org Play ID 123456, character 2003", or the one field the seat lacks), the text of the form's row it
      was read from, small, and a switch that is on.
    - R14.29.7.2 Each unassigned number (R14.29.4) has a row under them: the number, the text of its row, and a
      menu of the seats that still have an empty field and whose filled field, if any, is this number's own
      (an ID 111111 seat isn't offered 222222-2003), which starts at No one. A seat takes one number: a seat
      whose own row is on, or that another number was given to, isn't offered, and turning a seat's row on takes
      back a number given to it.
    - R14.29.7.3 When nothing was read for a seat and nothing is unassigned, the sheet says "Nothing on the form
      could be read with confidence. Type the numbers from the form." and offers Open Form, which shows the kept
      form (R14.28.5) over the sheet. When the pages couldn't be read at all, it says why instead of the first
      sentence.
    - R14.29.7.4 Fill In is off while nothing is on: every row turned off and no number given a seat.
  - R14.29.8 Fill In closes the sheet and writes each number that is on to its seat, as if the GM had typed it
    there (R14.4.1): only into a field that is empty at that moment, so a number typed meanwhile, on this device
    or another, is kept, and not at all to a seat whose filled field is now another number, so no pair is made
    that is on nobody's row. From the seat the numbers go to the person and the character as typed ones do, when the
    session's page is left, and a number People has otherwise is kept and the GM told (R14.12.4). Numbers
    filled in are looked up on paizo.com as typed ones are (R14.30.1). Nothing about the reading is stored: not what
    was read, and not that the form was read.
- R14.30 A character is looked up on paizo.com by its two numbers when the GM types them (#332), so only the
  characters in play are entered, spelled as paizo.com has them. It works as the reporting form's own lookup does
  for a row, through the GM's paizo.com sign-in, and replaces pulling in a player's whole roster (#331).
  - R14.30.1 Where: a character on a person's page (R14.13.6), a new player in Who's here? (R14.12.2), and the
    numbers typed on a seat (R14.5), or filled in there from a read form (R14.29.8). The lookup runs by itself once both numbers stand, an Org Play ID and a
    character number of four digits, after a short pause in typing (0.8 s). There is no button. A small spinner
    shows under the numbers while it runs. A pair of numbers is looked up once, whichever rows show it; one that
    wasn't looked up is asked for again when it is typed again.
  - R14.30.2 A hit fills in the character's name, as paizo.com spells it, and its faction (paizo.com's
    abbreviation, one of the six of R14.3.3; a Starfinder character has none), but only where none is entered. A
    name the GM typed stays as typed, and a faction picked stays: nothing is ever written over, and there is no
    button to take paizo.com's name. Where paizo.com's name isn't the one in Turnkeeper, the row says
    "paizo.com: <name>" in small print. A seat keeps its character's name; a hit gives that character its faction
    where it has none. A new player's faction goes to the character they are seated with.
  - R14.30.3 Warnings, in small print under the numbers, which block nothing: the GM seats and saves as before.
    No hit: "paizo.com doesn't know character <number> for this Org Play ID". A first-edition character
    ("PFS(1ed)", "SFS"), and one of another game than the session's, or on a person's page than the one its
    number tells (R14.3.2): "paizo.com has character <number> as a Starfinder Society character, not Pathfinder
    Society".
  - R14.30.4 Offline first: the use is a con with poor or no network. Looking up never asks the GM anything, and
    never shows a sign-in form: it signs in to paizo.com in the background with the account kept in Accounts
    (R13.7.1), and with none kept it asks paizo.com nothing at all: Sign Out in Accounts ends the lookups, and the
    page they ran on goes with its sign-in. A lookup that can't run leaves the numbers as
    typed and says why in a quiet note under them: "Not looked up: offline", "Not looked up: paizo.com didn't
    answer" (five seconds for an answer, ten for a page), "Not looked up: sign in to paizo.com in Accounts",
    "Not looked up: paizo.com is having trouble". Seating, saving and Who's here? never wait for it.
  - R14.30.5 Lookups wait in the app's one queue for paizo.com and are tried again by its rule (R13.15), in the
    background: the note shows with the spinner while a lookup is tried again, and stays when the retries run
    out. An account paizo.com refuses is typed once and never again until the GM signs in again, and a sign-in whose
    answer was lost is typed twice at most (R13.15.3). An answer that isn't one means the sign-in ran out, so the
    lookup signs in anew, once and without a note, unless it had just signed in. When that brings no answer either, after a CAPTCHA, or after a form that comes back without a word, the
    lookups don't sign in again until a sign-in worked or the app is relaunched. A lookup keeps and forgets no password: a
    refusal in the background never costs the GM the account kept for reporting.
  - R14.30.6 Nothing of a lookup is stored: where it stands lasts as long as the app is open, and what it filled
    in is the person's like anything typed. The page the lookups run on keeps paizo.com's cookies in memory only.
