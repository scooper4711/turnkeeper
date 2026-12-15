import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A party's name, level and members. Players track their own HP, so a member is a name and level, linked
/// to a Demiplane character for a battle card if the GM likes. Painted in the campaign's skin (R11.7).
struct PartyEditorView: View {
    let party: Party
    @Environment(AppModel.self) private var model
    @State private var demiplaneTarget: DemiplaneTarget?
    @State private var isPickingTableBuddy = false

    var body: some View {
        Form {
            PaintedSection {
                PageSkinReader { skin in
                    TextField("Name", text: binding(\.name), prompt: skin.map { Text("Name").paintedPrompt(on: $0) })
                        .nameEntry()
                        .fieldLabel("Name")
                }
                Stepper(value: binding(\.level), in: -1...25) {
                    Text("Level \(party.level)").paintedLabel { $0 }
                }
            }
            // A plain section, its rows numbered by hand: members are moved by dragging and removed by a swipe.
            Section {
                ForEach(party.members) { member in
                    // One row per member, so the form's dividers fall between characters.
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                PageSkinReader { skin in
                                    TextField("Name", text: memberBinding(member.id, \.name),
                                              prompt: Text("Character name").paintedPrompt(on: skin))
                                }
                                    .labelsHidden()
                                    .textFieldStyle(.plain)
                                    .nameEntry()
                                    .font(.title3.bold())
                                    .skinInk(member.isAway ? .secondary : .primary) {
                                        $0.foregroundStyle(member.isAway ? .secondary : .primary)
                                    }
                                // Right under the character, where the eye looks for who plays it.
                                PageSkinReader { skin in
                                    TextField("Player", text: memberBinding(member.id, \.playerName),
                                              prompt: Text("Player's name").paintedPrompt(on: skin))
                                }
                                    .labelsHidden()
                                    .textFieldStyle(.plain)
                                    .nameEntry()
                                    .font(.subheadline)
                                    .quiet()
                                if isSociety {
                                    MemberSocietyNumber(
                                        societyID: memberBinding(member.id, \.societyID),
                                        characterNumber: memberBinding(member.id, \.characterNumber))
                                }
                            }
                            // Named, not just an icon, so it reads as the way to bench a player.
                            Toggle(isOn: awayBinding(member.id)) {
                                Label(member.isAway ? "Away" : "At Table",
                                      systemImage: member.isAway ? "moon.zzz.fill" : "person.fill.checkmark")
                                    .paintedChip(selected: !member.isAway)
                            }
                            .toggleStyle(.button)
                            .buttonStyle(.borderless)
                            .labelStyle(.titleAndIcon)
                            .fixedSize()
                            .help(member.isAway ? "Away: not in budgets; waits on the bench in fights"
                                                : "At the table")
                        }
                        if member.isTableBuddy {
                            LabeledContent {
                                Text("set by the scenario when a fight starts").paintedValue()
                            } label: {
                                Text("Level \(member.level ?? party.level)").paintedLabel()
                            }
                        } else {
                            LevelMenu(level: levelBinding(member.id))
                        }
                        MemberNotesRow(notes: memberBinding(member.id, \.notes))
                        MemberLinkRow(member: member, partyID: party.id) {
                            demiplaneTarget = DemiplaneTarget(memberID: member.id)
                        }
                    }
                    .padding(.vertical, 6)
                    .modifier(memberActions(member))
                    .paintedRow(index(of: member), of: membersRowCount, in: "members")
                }
                .onMove { source, target in update { $0.members.move(fromOffsets: source, toOffset: target) } }
                Button("Add Member", systemImage: "plus") {
                    update {
                        $0.members.append(PartyMember(name: PartyMember.placeholderName(number: $0.members.count + 1)))
                    }
                }
                .paintedButton()
                .paintedRow(party.members.count, of: membersRowCount, in: "members")
                Button("Add from Demiplane…", systemImage: "person.crop.rectangle.badge.plus") {
                    demiplaneTarget = DemiplaneTarget(memberID: nil)
                }
                .paintedButton()
                .paintedRow(party.members.count + 1, of: membersRowCount, in: "members")
                if offersTableBuddies {
                    Button("Add Table Buddy…", systemImage: "person.2.badge.plus") { isPickingTableBuddy = true }
                        .help("Add an iconic pregen to fill out a small table")
                        .paintedButton()
                        .paintedRow(party.members.count + 2, of: membersRowCount, in: "members")
                }
            } header: {
                Text("Members").paintedSectionHeader()
            }
            PaintedSection {
                Text("\(party.presentMembers.count) of \(party.members.count) at the table: budgets are worked out "
                     + "for them. Away players wait on the bench in fights, ready to join if they arrive.")
                    .quiet()
            }
        }
        .formStyle(.grouped)
        // Before the sheets, which paint themselves or stay the system's.
        .paintedPage()
        .navigationTitle(party.name)
        .sheet(isPresented: $isPickingTableBuddy) {
            // No wanted level: a home party's level is no pregen's level, so each row would say it has no sheet there.
            TableBuddyPicker(choices: model.tableBuddyChoices) {
                await model.addTableBuddy($0, to: party.id)
            }
        }
        .sheet(item: $demiplaneTarget) { target in
            DemiplaneImportSheet(partyID: party.id, memberID: target.memberID)
        }
    }

    private var offersTableBuddies: Bool { !model.tableBuddyChoices.isEmpty }

    /// The Members section's rows: one for each member, and its Add buttons.
    private var membersRowCount: Int { party.members.count + (offersTableBuddies ? 3 : 2) }

    private func index(of member: PartyMember) -> Int {
        party.members.firstIndex { $0.id == member.id } ?? 0
    }

    /// Swipe right to left to remove a member, left to right to mark them away or back; the context menu
    /// and the Delete key do the same on the Mac.
    private func memberActions(_ member: PartyMember) -> MemberRowActions {
        MemberRowActions(member: member,
                         remove: { update { $0.members.removeAll { $0.id == member.id } } },
                         toggleAway: { awayBinding(member.id).wrappedValue.toggle() })
    }

    private func update(_ change: (inout Party) -> Void) {
        var edited = model.party(party.id) ?? party
        change(&edited)
        model.saveTable(edited)
    }

    private func binding<Value>(_ path: WritableKeyPath<Party, Value>) -> Binding<Value> {
        Binding(get: { (model.party(party.id) ?? party)[keyPath: path] },
                set: { value in update { $0[keyPath: path] = value } })
    }

    /// A member's level, which follows the party's level until it is changed.
    private func levelBinding(_ id: UUID) -> Binding<Int> {
        Binding(get: { party.members.first { $0.id == id }?.level ?? party.level },
                set: { level in update { party in
                    guard let index = party.members.firstIndex(where: { $0.id == id }) else { return }
                    party.members[index].level = level
                } })
    }

    private func awayBinding(_ id: UUID) -> Binding<Bool> {
        Binding(get: { party.members.first { $0.id == id }?.isAway ?? false },
                set: { away in update { party in
                    guard let index = party.members.firstIndex(where: { $0.id == id }) else { return }
                    party.members[index].isAway = away
                } })
    }

    private var isSociety: Bool { model.isSociety(party.campaignID) }

    private func memberBinding(_ id: UUID, _ path: WritableKeyPath<PartyMember, String>) -> Binding<String> {
        Binding(get: { party.members.first { $0.id == id }?[keyPath: path] ?? "" },
                set: { value in update { party in
                    if let index = party.members.firstIndex(where: { $0.id == id }) {
                        party.members[index][keyPath: path] = value
                    }
                } })
    }
}

/// The GM's notes about a member, such as the player's Discord handle.
private struct MemberNotesRow: View {
    @Binding var notes: String
    @PageSkin private var skin

    var body: some View {
        TextField("Notes", text: $notes,
                  prompt: Text("Notes, such as their Discord handle").paintedPrompt(on: skin), axis: .vertical)
            .lineLimit(1...4)
            .fieldLabel("Notes", stacked: true)
    }
}

/// A party member's row actions: Remove and Away (or Back) by swipe, context menu and, for Remove, the
/// Delete key.
private struct MemberRowActions: ViewModifier {
    let member: PartyMember
    let remove: () -> Void
    let toggleAway: () -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .trailing) {
                Button("Remove", systemImage: "trash", role: .destructive, action: remove)
            }
            .swipeActions(edge: .leading) {
                Button(awayTitle, systemImage: awayImage, action: toggleAway).tint(.indigo)
            }
            // The whole row, gaps included, answers a right-click.
            .contentShape(Rectangle())
            .contextMenu {
                Button(awayTitle, systemImage: awayImage, action: toggleAway)
                Button("Remove", systemImage: "trash", role: .destructive, action: remove)
            }
            .deleteCommand(perform: remove)
    }

    private var awayTitle: String { member.isAway ? "Back" : "Away" }
    private var awayImage: String { member.isAway ? "person.fill.checkmark" : "moon.zzz.fill" }
}
