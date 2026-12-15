import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Who reports a session (R14.8): Me, credited to one of my characters, or another GM by their Org Play ID and
/// character number. Each field reads from the session and writes to it as the GM types, so the number pad, which
/// has no Return, can't leave Report to Paizo or Mark as Reported with old values (#301), and an edit kept from the
/// report sheet shows here at once. The model saves the library a moment after the last change.
struct OrgPlayGMSection: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        PaintedSection("GM") {
            SessionGMRows(editor: editor, identifiers: .page)
                .disabled(session.reportID != nil)
        }
        // Starts again from the session when the report sheet opens or closes: its Save may have changed the GM.
        .id(model.reportTarget?.id)
    }

    private var editor: SessionGMEditor {
        let library = model.library
        let rule = library.gmRule(of: session)
        let choice = session.gmChoice(by: rule)
        let person = choice == .me ? nil : library.gmPerson(societyID: session.reportingSocietyID(by: rule))
        return SessionGMEditor(
            rule: rule, choice: choice, credits: library.gmCreditCharacters(of: session),
            otherGMID: otherGMID(rule: rule, choice: choice), creditNumber: creditNumber,
            canHoldNoOtherGM: session.gmOverride == nil,
            people: SessionGMPeople(offered: library.gmPeople, shown: person,
                                    credits: library.creditCharacters(of: person, in: session)) { picked in
                model.changeOrgPlaySession(session.id) { $0.reportFor(gm: picked, by: rule) }
            }
        ) { picked in
            model.changeOrgPlaySession(session.id) { $0.choose(picked, by: rule) }
        }
    }

    /// The other GM's Org Play ID; empty while the session is Me's. Writes only a change from the live session.
    private func otherGMID(rule: SessionGMRule, choice: SessionGMChoice) -> Binding<String> {
        Binding {
            choice == .me ? "" : session.reportingSocietyID(by: rule)
        } set: { typed in
            guard let live = model.orgPlaySession(session.id),
                  rule.storedOverride(reportingUnder: typed) != live.gmOverride?.societyID ?? "" else { return }
            model.changeOrgPlaySession(session.id) { $0.reportFor(gmSocietyID: typed, by: rule) }
        }
    }

    /// The character number that gets the GM credit; writes only a change from the live session.
    private var creditNumber: Binding<String> {
        Binding {
            session.creditCharacterNumber
        } set: { typed in
            guard let live = model.orgPlaySession(session.id), typed != live.creditCharacterNumber else { return }
            model.changeOrgPlaySession(session.id) { $0.creditCharacterNumber = typed }
        }
    }
}

/// What the GM rows edit, the session's page or its report sheet: the rule and the choice read from it, Me's
/// characters to credit, the other GM's ID and the credit number, and how a choice is made.
struct SessionGMEditor {
    let rule: SessionGMRule
    let choice: SessionGMChoice
    let credits: [OrgPlayCharacter]
    let otherGMID: Binding<String>
    let creditNumber: Binding<String>
    /// Whether Another GM can be picked with nothing typed for them yet while the choice still reads Me: on the
    /// page, whose session stores no empty other GM, and in the sheet while My Card has no Org Play ID, where an
    /// empty GM ID reads as Me.
    var canHoldNoOtherGM = false
    /// Another GM picked from People.
    let people: SessionGMPeople
    let choose: (SessionGMChoice) -> Void
}

/// Another GM picked from People (R14.8.2): the people offered, the one the other GM's Org Play ID belongs to, their
/// characters to credit, and how a person is picked.
struct SessionGMPeople {
    let offered: [OrgPlayPlayer]
    /// The person the other GM's Org Play ID belongs to; nil for someone not in People, or none typed yet.
    let shown: OrgPlayPlayer?
    let credits: [OrgPlayCharacter]
    let pick: (OrgPlayPlayer) -> Void
}

/// The accessibility identifiers of the GM rows, apart for the page and the sheet, which are on screen together.
struct SessionGMIdentifiers {
    let choice: String
    let person: String
    let societyID: String
    let credit: String

    static let page = SessionGMIdentifiers(choice: "sessionGMChoice", person: "sessionGMPerson",
                                           societyID: "sessionGMSocietyID", credit: "sessionGMCredit")
    static let sheet = SessionGMIdentifiers(choice: "reportGMChoice", person: "reportGMPerson",
                                            societyID: "reportGMSocietyID", credit: "reportGMCredit")
}

/// The GM's rows, the same on the session's page and in Report to Paizo: Me or Another GM, then Me's Org Play ID
/// and the character getting credit, or the other GM picked from People, with their Org Play ID and a character of
/// theirs, or typed for someone not in People.
struct SessionGMRows: View {
    let editor: SessionGMEditor
    let identifiers: SessionGMIdentifiers
    /// Another GM picked while nothing typed says so yet: the session still reads as Me until a digit is typed.
    @State private var picked: SessionGMChoice?
    @State private var typesAnotherNumber = false
    /// Someone not in People picked, whose Org Play ID is typed even once it matches a person's.
    @State private var typesSomeoneElse = false

    var body: some View {
        SessionGMChoicePicker(choice: choice, canChooseMe: editor.rule.canChooseMe, identifier: identifiers.choice)
        if !editor.rule.canChooseMe {
            Text("To report as Me, fill in your Org Play ID on My Card in People.")
                .font(.footnote).quiet()
        }
        if shown == .me { meRows } else { anotherGMRows }
    }

    private static let fillInMyCard = "Fill in your Org Play ID on My Card in People."

    private var shown: SessionGMChoice {
        picked == .anotherGM && editor.choice == .me && editor.canHoldNoOtherGM ? .anotherGM : editor.choice
    }

    private var choice: Binding<SessionGMChoice> {
        Binding {
            shown
        } set: { choice in
            guard choice != shown else { return }
            picked = choice
            typesAnotherNumber = false
            // Another GM with no one named yet starts on the typed fields, and stays there while the GM types,
            // even once the ID typed is someone's in People: the field never goes away under the cursor. A
            // person is picked from the menu; the next time the rows open, a typed ID that is someone's shows them.
            typesSomeoneElse = choice == .anotherGM && !editor.rule.eventNamesAnotherGM
            editor.choose(choice)
        }
    }

    @ViewBuilder private var meRows: some View {
        PaintedLabeledValue("Org Play ID", value: editor.rule.meID.isEmpty ? Self.fillInMyCard : editor.rule.meID)
        GMCreditRow(credits: editor.credits, creditNumber: editor.creditNumber, identifier: identifiers.credit,
                    typesAnotherNumber: $typesAnotherNumber)
    }

    @ViewBuilder private var anotherGMRows: some View {
        if !editor.people.offered.isEmpty { personPicker }
        if let person = shownPerson {
            PaintedLabeledValue("Org Play ID", value: person.societyID)
            GMCreditRow(credits: editor.people.credits, creditNumber: editor.creditNumber,
                        identifier: identifiers.credit, typesAnotherNumber: $typesAnotherNumber)
        } else {
            LabeledContent {
                DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                            value: editor.otherGMID)
                    .accessibilityIdentifier(identifiers.societyID)
                    .paintedField()
            } label: {
                Text("Org Play ID").paintedLabel()
            }
            LabeledContent {
                DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: editor.creditNumber)
                    .accessibilityIdentifier(identifiers.credit)
                    .paintedField()
            } label: {
                Text("Character number").paintedLabel()
            }
        }
    }

    /// The other GM from People, "Anna · 654321", or Someone Not in People, whose numbers are typed.
    private var personPicker: some View {
        Picker(selection: person) {
            Text("Someone Not in People").tag(UUID?.none)
            ForEach(editor.people.offered) { Text($0.listingText).tag(UUID?.some($0.id)) }
        } label: {
            Text("GM").paintedLabel()
        }
        .paintedAccent()
        .accessibilityIdentifier(identifiers.person)
    }

    private var shownPerson: OrgPlayPlayer? {
        typesSomeoneElse ? nil : editor.people.shown
    }

    private var person: Binding<UUID?> {
        Binding {
            shownPerson?.id
        } set: { id in
            guard id != shownPerson?.id else { return }
            picked = .anotherGM
            typesAnotherNumber = false
            if let chosen = editor.people.offered.first(where: { $0.id == id }) {
                typesSomeoneElse = false
                editor.people.pick(chosen)
            } else {
                typesSomeoneElse = true
                editor.otherGMID.wrappedValue = ""
                editor.creditNumber.wrappedValue = ""
            }
        }
    }
}

/// The character getting the GM credit: a menu of the GM's characters of the session's game, "Kyra · 2003", with
/// Another Number… for one not among them, which is typed. With no character to offer, the number is typed.
private struct GMCreditRow: View {
    let credits: [OrgPlayCharacter]
    let creditNumber: Binding<String>
    let identifier: String
    @Binding var typesAnotherNumber: Bool
    private static let anotherNumber = "another"

    var body: some View {
        if isTyped {
            LabeledContent {
                HStack {
                    DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: creditNumber)
                        .accessibilityIdentifier(identifier)
                        .paintedField()
                    if !credits.isEmpty { charactersMenu }
                }
            } label: {
                Text("Character getting credit").paintedLabel()
            }
        } else {
            Picker(selection: pick) {
                Text("None").tag("")
                ForEach(credits) { Text("\($0.name) · \($0.characterNumber)").tag($0.characterNumber) }
                Text("Another Number…").tag(Self.anotherNumber)
            } label: {
                Text("Character getting credit").paintedLabel()
            }
            .paintedAccent()
            .accessibilityIdentifier(identifier)
        }
    }

    private var isTyped: Bool {
        credits.isEmpty || typesAnotherNumber
            || SessionGMRule.isTyped(credit: creditNumber.wrappedValue, among: credits)
    }

    /// The GM's characters, to go back from a typed number to one of them.
    private var charactersMenu: some View {
        Menu {
            ForEach(credits) { character in
                Button("\(character.name) · \(character.characterNumber)") {
                    typesAnotherNumber = false
                    creditNumber.wrappedValue = character.characterNumber
                }
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .paintedMenu()
        .accessibilityLabel("The GM's characters")
        .fixedSize()
    }

    private var pick: Binding<String> {
        Binding {
            creditNumber.wrappedValue
        } set: { picked in
            if picked == Self.anotherNumber {
                typesAnotherNumber = true
                creditNumber.wrappedValue = ""
            } else {
                creditNumber.wrappedValue = picked
            }
        }
    }
}
