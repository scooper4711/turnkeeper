import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Everyone in People (R14.13), in the planner's middle column: a search, Add Person and Merge Two…, the merges
/// the app suggests, My Card, everyone by name, and the people not seen lately folded away. Picking a person
/// shows their page beside it.
struct PeopleListView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""
    @State private var sheet: PeopleSheet?
    @State private var merging: PeopleMergeChoices?
    @State private var deleting: OrgPlayPlayer?
    @State private var isShowingNotSeen = false

    var body: some View {
        @Bindable var model = model
        let listing = model.library.peopleListing(search: search)
        List(selection: $model.selection) {
            Section {
                PeopleSearchField(search: $search)
                HStack(spacing: 14) {
                    Button("Add Person", systemImage: "plus") { sheet = .add }
                    Button("Merge Two…", systemImage: "arrow.triangle.merge") { sheet = .merge(nil, nil) }
                        .disabled(model.library.activeOrgPlayPlayers.count < 2)
                }
                // Two buttons in one row of a list: without this a tap anywhere on the row presses both.
                .buttonStyle(.borderless)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .plannerAddRow()
            }
            if !isSearching { suggestionsSection }
            myCardSection(listing)
            peopleSection(listing)
            notSeenSection(listing.notSeenLately)
        }
        .plannerPage()
        .navigationTitle("People")
        // On the list, not on a section: a sheet or a dialog there closes itself on the iPad when the section is
        // made again.
        .sheet(item: $sheet, content: form)
        .asksBeforeMerging($merging) { model.showKept($0, insteadOf: $1) }
        .asksBeforeDeletingPerson($deleting) { model.leavePage(ofDeleted: $0) }
        .onChange(of: model.selection, initial: true) { unfoldForSelection() }
    }

    private var isSearching: Bool { !PeopleText.normalized(search).isEmpty }

    @ViewBuilder
    private var suggestionsSection: some View {
        let suggestions = model.library.mergeSuggestions()
        if !suggestions.isEmpty {
            Section {
                ForEach(suggestions, id: \.self) { suggestion in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            PlannerName("\(suggestion.first.distinctName) and \(suggestion.second.distinctName)")
                            Text(suggestion.reason.text).font(.caption).quiet()
                        }
                        Spacer()
                        Button("Merge") { merge(suggestion) }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("mergeSuggestion")
                    }
                    .plannerRow(selected: false)
                }
            } header: {
                Text("These look like the same person").plannerListTitle()
            }
        }
    }

    /// My Card, always first, even before there is a Me (R14.13): it opens the same page as anyone's, and makes
    /// Me once something is filled in. While searching it shows only when it matches.
    @ViewBuilder
    private func myCardSection(_ listing: PeopleListing) -> some View {
        if !isSearching || listing.gm != nil {
            let card = listing.gm ?? model.library.myCard
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 1) {
                        PlannerName("My Card")
                        Text([card.isNamed ? card.name : "Me", card.societyID].filter { !$0.isEmpty }
                                 .joined(separator: " · "))
                            .font(.caption).quiet()
                    }
                } icon: {
                    Image(systemName: "person.crop.circle")
                }
                .plannerRow(selected: model.selection == .orgPlayPlayer(card.id))
                .tag(PlannerSelection.orgPlayPlayer(card.id))
                .accessibilityIdentifier("myCard")
            }
        }
    }

    private func peopleSection(_ listing: PeopleListing) -> some View {
        Section {
            ForEach(listing.people) { personRow($0) }
            if listing.people.isEmpty && listing.notSeenLately.isEmpty && (!isSearching || listing.gm == nil) {
                Text(isSearching ? "No one in People matches the search."
                                 : "No one yet. People are added when they sit down at a session, or here.")
                    .plannerAddRow()
            }
        } header: {
            Text("People").plannerListTitle()
        }
    }

    /// The people not seen lately (R14.13.1), behind a row that says how many they are.
    @ViewBuilder
    private func notSeenSection(_ people: [OrgPlayPlayer]) -> some View {
        if !people.isEmpty {
            Section {
                Button {
                    withAnimation { isShowingNotSeen.toggle() }
                } label: {
                    Label("Not seen lately (\(people.count))",
                          systemImage: isShowingNotSeen ? "chevron.down" : "chevron.right")
                        .fillingRow()
                }
                .plannerAddRow()
                .accessibilityIdentifier("notSeenLately")
                .accessibilityValue(isShowingNotSeen ? "Shown" : "Folded away")
                if isShowingNotSeen { ForEach(people) { personRow($0) } }
            }
        }
    }

    /// A person, on parchment like a card in a file of them; My Card above stays on stone.
    private func personRow(_ player: OrgPlayPlayer) -> some View {
        Label { PlannerName(player.listingText) } icon: {
            Image(systemName: player.isGM ? "person.crop.circle" : "person")
        }
        .plannerRow(selected: model.selection == .orgPlayPlayer(player.id), look: .banner)
        .tag(PlannerSelection.orgPlayPlayer(player.id))
        .contextMenu {
            if !player.isGM { Button("Delete…", systemImage: "trash", role: .destructive) { deleting = player } }
        }
        // No destructive role: SwiftUI takes such a swipe's row out at once, and deleting the person after the
        // confirmation then made the list remove it again, which crashed it. No full swipe either: it pressed
        // Delete… while the row was still sliding shut, and the question it asks never showed.
        .swipeActions(allowsFullSwipe: false) {
            if !player.isGM { Button("Delete…", systemImage: "trash") { deleting = player }.tint(.red) }
        }
    }

    @ViewBuilder
    private func form(_ sheet: PeopleSheet) -> some View {
        switch sheet {
        case .add:
            AddPersonForm { added in
                self.sheet = nil
                model.selection = .orgPlayPlayer(added.id)
            }
            .peopleSheet()
        case let .merge(first, second):
            MergePeopleForm(first: first, second: second) { merge, removed in
                self.sheet = nil
                model.showKept(merge, insteadOf: removed)
            }
            .peopleSheet()
        }
    }

    /// A suggestion's Merge: the form, to choose, when the two disagree on something; else only the confirmation.
    private func merge(_ suggestion: MergeSuggestion) {
        let choices = PeopleMergeChoices(suggestion.first, suggestion.second)
        if choices.hasConflicts {
            sheet = .merge(suggestion.first.id, suggestion.second.id)
        } else {
            merging = choices
        }
    }

    /// Opens Not seen lately when the person on the page is among them, so the list shows who is selected.
    private func unfoldForSelection() {
        guard case let .orgPlayPlayer(id) = model.selection,
              model.library.notSeenLately().contains(where: { $0.id == id }) else { return }
        isShowingNotSeen = true
    }
}

/// The forms People opens as sheets.
private enum PeopleSheet: Hashable, Identifiable {
    case add
    /// Merge Two…, starting on these two people when a suggestion opens it.
    case merge(UUID?, UUID?)

    var id: Self { self }
}

/// The search over People: a row of the list, so it is in the same place on a Mac, an iPad and an iPhone, where
/// the system's search field moves about.
private struct PeopleSearchField: View {
    @Binding var search: String
    @Environment(\.skin) private var skin

    var body: some View {
        if skin.id == .flat {
            field
        } else {
            // On the ground, not on a plate, in the ground's ink.
            field.skinInk(on: .background).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }
    }

    private var field: some View {
        HStack {
            Image(systemName: "magnifyingglass").quiet()
            TextField("Search", text: $search, prompt: Text("Search name, character or Org Play ID"))
                .labelsHidden()
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .accessibilityIdentifier("peopleSearch")
            if !search.isEmpty {
                Button("Clear Search", systemImage: "xmark.circle.fill") { search = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .quiet()
            }
        }
    }
}

private extension MergeSuggestion.Reason {
    /// Why the app thinks two people are one.
    var text: String {
        switch self {
        case .sameSocietyID: "Same Org Play ID"
        case .sameNameAndCharacter: "Same name and character"
        }
    }
}
