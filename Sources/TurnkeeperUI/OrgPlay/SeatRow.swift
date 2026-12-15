import ArtPieces
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A session's seats as rows (R14.4), each followed by its Table Buddy's level offer when the Guide now gives
/// another level (R14.27.2). The session's page and Who's here?'s table both show these.
struct SessionSeatRows: View {
    let session: OrgPlaySession
    @Binding var prompts: SeatPrompts
    /// A seat to point out for a moment, as when its person is tapped again in Who's here?.
    var flashedSeatID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        ForEach(session.seats) { seat in
            SeatRow(seat: seat, session: session, prompts: $prompts)
                .flashed(seat.id == flashedSeatID)
            if let offer = model.tableBuddyLevelOffer(for: seat, in: session) {
                tableBuddyOffer(offer, for: seat)
            }
        }
    }

    /// "Table Buddy should be level 3: Change", offered once players sat down or left; never applied without the GM
    /// (R14.27). Keep stops this offer until the Guide's level changes again.
    private func tableBuddyOffer(_ level: Int, for seat: Seat) -> some View {
        HStack {
            Label("Table Buddy \(seat.characterName) should be level \(level)", systemImage: "arrow.up.arrow.down")
                .quiet()
                .accessibilityIdentifier("tableBuddyLevelOffer")
            Spacer()
            Button("Keep") {
                model.changeOrgPlaySession(session.id) { $0.keepTableBuddyLevel(against: level, seatID: seat.id) }
            }
            .accessibilityIdentifier("keepTableBuddyLevel")
            .paintedButton()
            Button("Change") {
                model.changeOrgPlaySession(session.id) { $0.takeTableBuddyLevel(level, seatID: seat.id) }
            }
            .accessibilityIdentifier("changeTableBuddyLevel")
            .paintedButton()
        }
        // Two buttons in one row of a list: without this a tap anywhere on the row presses both.
        .buttonStyle(.borderless)
    }
}

/// One seat: the character, as a menu of the person's characters for the session's game (R14.12.5), the level, the
/// player under it, the Org Play ID and character number to type (R14.5), a warning when the numbers were seen with
/// another character (R14.6), and Remove. A Table Buddy's seat has no person, so no menu and no numbers.
struct SeatRow: View {
    let seat: Seat
    let session: OrgPlaySession
    @Binding var prompts: SeatPrompts
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                title
                Spacer()
                LevelMenu(level: level)
                    .accessibilityIdentifier("seatLevel.\(seat.characterName)")
                Button("Remove \(seat.characterName) from Session", systemImage: "minus.circle",
                       role: .destructive, action: remove)
                    .labelStyle(.iconOnly)
                    .paintedDanger()
            }
            Text(subtitle).font(.subheadline).quiet()
            if !seat.isTableBuddy { numbers }
            CharacterLookupLine(numbers: seat.numbers, game: model.library.game(of: session),
                                name: seat.characterName)
            if let warning {
                Label(warning, systemImage: "exclamationmark.triangle").font(.caption).seatWarning()
            }
        }
        // Several buttons in one row of a form: without this a tap anywhere on the row presses them all.
        .buttonStyle(.borderless)
        // Numbers typed on the seat are looked up on paizo.com (R14.30); the seat's name stays as it is.
        .looksUpCharacter(seat.numbers, row: seat.id) { model.library.fillFaction(from: $0, forSeat: seat) }
        .contextMenu {
            Button("Remove from Session", systemImage: "person.badge.minus", role: .destructive, action: remove)
        }
    }

    /// The character: a menu while the seat's person is in People, so another character is one tap and a pick away.
    @ViewBuilder
    private var title: some View {
        if let person = model.orgPlayPlayer(seat.playerID), !seat.isTableBuddy {
            SeatCharacterMenu(seat: seat, person: person, session: session, prompts: $prompts)
        } else {
            Text(seat.characterName).bold().paintedValue()
        }
    }

    private var subtitle: String {
        if seat.isTableBuddy { return "Table Buddy · not reported" }
        return seat.playerName.isEmpty ? "Unnamed player" : seat.playerName
    }

    private var numbers: some View {
        // As the number is written on the paper form, "123456 - 2003": each field as wide as what it holds.
        HStack(spacing: 4) {
            DigitsField(prompt: "Org Play #", limit: SocietyNumber.organizedPlayIDLength, value: number(\.societyID))
                .fixedSize()
                .accessibilityIdentifier("seatSocietyID.\(seat.characterName)")
                .paintedField()
            Text("-").quiet()
            DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                        value: number(\.characterNumber))
                .fixedSize()
                .accessibilityIdentifier("seatCharacterNumber.\(seat.characterName)")
                .paintedField()
        }
        .font(.subheadline)
        .monospacedDigit()
    }

    private var warning: String? {
        let others = model.library.otherCharacterNames(for: seat)
        return others.isEmpty ? nil : "Seen as \(others.formatted(.list(type: .or)))"
    }

    /// The seat's level; a change goes to the seat and back to the person's character.
    private var level: Binding<Int> {
        Binding(get: { seat.level }, set: { model.changeLevel(of: seat, to: $0, in: session.id) })
    }

    /// One of the seat's numbers. What's typed stays on the seat with every key, since the number pad has no
    /// Return; it goes to the person when Who's here? closes or the page is left (R14.12.4). Writes only a change
    /// from the live session, so showing the row writes nothing.
    private func number(_ path: WritableKeyPath<Seat, String>) -> Binding<String> {
        Binding {
            seat[keyPath: path]
        } set: { typed in
            model.changeOrgPlaySession(session.id) { session in
                guard let index = session.seats.firstIndex(where: { $0.id == seat.id }),
                      session.seats[index][keyPath: path] != typed else { return }
                session.seats[index][keyPath: path] = typed
            }
        }
    }

    private func remove() {
        withAnimation { model.removeSeat(seat, from: session.id) }
    }
}

/// A seat's character as a menu (R14.12.5): the person's characters for the session's game and those without a
/// number yet, then New Character… and Play an Iconic…. It is a menu even for a person with one character, so a
/// regular's brand-new character is as easy to pick as an old one.
private struct SeatCharacterMenu: View {
    let seat: Seat
    let person: OrgPlayPlayer
    let session: OrgPlaySession
    @Binding var prompts: SeatPrompts
    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            ForEach(person.characters(in: model.library.game(of: session))) { character in
                Button { change(to: character) } label: {
                    if character.id == seat.characterID {
                        Label(text(of: character), systemImage: "checkmark")
                    } else {
                        Text(text(of: character))
                    }
                }
            }
            Divider()
            Button("New Character…", systemImage: "plus", action: askForNewCharacter)
            if !model.tableBuddyChoices(for: session).isEmpty {
                Button("Play an Iconic…", systemImage: "person.crop.square", action: askForIconic)
            }
        } label: {
            HStack(spacing: 4) {
                Text(seat.characterName).bold()
                MenuChevron()
            }
            .paintedValue()
        }
        .fixedSize()
        .accessibilityLabel("Character")
        .accessibilityValue(seat.characterName)
        .accessibilityIdentifier("seatCharacter.\(seat.characterName)")
    }

    private func text(of character: OrgPlayCharacter) -> String {
        "\(character.name) · level \(character.level)"
    }

    private func change(to character: OrgPlayCharacter) {
        guard character.id != seat.characterID else { return }
        model.changeCharacter(of: seat, to: character, in: session.id)
    }

    /// A new character starts at the scenario's lowest level, as a new player's does (R14.12.2).
    private func askForNewCharacter() {
        prompts.newCharacter = NewCharacterPrompt(playerName: person.distinctName) { name in
            let level = model.library.startingLevel(for: session)
            model.changeCharacter(of: seat, to: OrgPlayCharacter(name: name, level: level), in: session.id)
        }
    }

    /// The picker starts on the level the seat plays at.
    private func askForIconic() {
        prompts.iconic = IconicChoice(player: person, level: seat.level) { iconic in
            await model.changeCharacter(to: iconic, in: session.id)
        }
    }
}

private extension View {
    /// A seat pointed out for a moment: the row's background in Flat; painted, the face's accent over the row's part
    /// of the face, whose background is the face's.
    func flashed(_ isFlashed: Bool) -> some View {
        modifier(FlashedSeat(isFlashed: isFlashed))
    }

    /// "Seen as Seelah": orange in Flat; painted, the skin's red that reads on its face.
    func seatWarning() -> some View {
        modifier(SeatWarning())
    }
}

private struct FlashedSeat: ViewModifier {
    let isFlashed: Bool
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            content.background { if isFlashed { ink.accent.color.opacity(0.2).padding(-6) } }
        } else {
            content.listRowBackground(isFlashed ? Color.accentColor.opacity(0.2) : nil)
        }
    }
}

private struct SeatWarning: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content.foregroundStyle(HexColor(palette.danger).color)
        } else {
            content.foregroundStyle(.orange)
        }
    }
}
