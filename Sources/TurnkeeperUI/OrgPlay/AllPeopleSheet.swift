import TurnkeeperKit
import SwiftUI

/// Everyone in People (R14.13): picking one shows them in the detail column. Suggested merges come first; a person
/// can be added, two merged, and anyone but Me as GM deleted.
struct AllPeopleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var path: [AllPeopleRoute] = []
    @State private var merging: PeoplePair?
    @State private var deleting: OrgPlayPlayer?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                suggestionsSection
                Section { ForEach(people) { personRow($0) } }
            }
            .overlay { if people.isEmpty { emptyPeople } }
            .navigationTitle("All People")
            .navigationDestination(for: AllPeopleRoute.self) { route in
                switch route {
                case .add: AddPersonForm { path = [] }
                case .merge:
                    MergePeopleForm { merge, removed in
                        path = []
                        merged(merge, removed: removed)
                    }
                }
            }
            .toolbar { toolbar }
            .asksBeforeMerging($merging, then: merged)
            .asksBeforeDeletingPerson($deleting, then: deleted)
        }
        .sheetFrame(minWidth: 360, minHeight: 420)
    }

    private var people: [OrgPlayPlayer] { model.library.activeOrgPlayPlayers }

    @ViewBuilder
    private var suggestionsSection: some View {
        let suggestions = model.library.mergeSuggestions()
        if !suggestions.isEmpty {
            Section("These look like the same person") {
                ForEach(suggestions, id: \.self) { suggestion in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(suggestion.first.displayName) and \(suggestion.second.displayName)")
                            Text(reason(suggestion.reason)).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Merge") { merging = PeoplePair(suggestion.first, suggestion.second) }
                    }
                }
            }
        }
    }

    private func personRow(_ player: OrgPlayPlayer) -> some View {
        Button {
            model.selection = .orgPlayPlayer(player.id)
            dismiss()
        } label: {
            LabeledContent(player.displayName, value: player.societyID)
        }
        .contextMenu {
            if !player.isGM { Button("Delete…", systemImage: "trash", role: .destructive) { deleting = player } }
        }
        // No destructive role: SwiftUI takes such a swipe's row out at once, and deleting the person after the
        // confirmation then made the list remove it again, which crashed it.
        .swipeActions {
            if !player.isGM { Button("Delete…", systemImage: "trash") { deleting = player }.tint(.red) }
        }
    }

    private var emptyPeople: some View {
        ContentUnavailableView("No people yet", systemImage: "person.2",
                               description: Text("People are added when they sit down at a session."))
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
        ToolbarItem(placement: .primaryAction) {
            Button("Add Person", systemImage: "plus") { path = [.add] }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Merge Two…", systemImage: "arrow.triangle.merge") { path = [.merge] }
                .disabled(people.count < 2)
        }
    }

    private func reason(_ reason: MergeSuggestion.Reason) -> String {
        switch reason {
        case .sameSocietyID: "Same Org Play ID"
        case .sameNameAndCharacter: "Same name and character"
        }
    }

    /// Moves the detail column off the person merged away. The dialog named any Org Play ID the merge drops.
    private func merged(_ merge: PeopleMerge, removed: UUID) {
        if model.selection == .orgPlayPlayer(removed) { model.selection = .orgPlayPlayer(merge.player.id) }
    }

    private func deleted(_ id: UUID) {
        if model.selection == .orgPlayPlayer(id) { model.selection = nil }
    }
}

enum AllPeopleRoute: Hashable {
    case add, merge
}

/// Two people about to be merged.
struct PeoplePair: Hashable {
    var first: OrgPlayPlayer
    var second: OrgPlayPlayer

    init(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) {
        self.first = first
        self.second = second
    }

    /// The other's Org Play ID when both have one and they differ: the one kept keeps theirs, and this is dropped.
    var droppedSocietyID: String? {
        let (keep, other) = kept
        let differ = !keep.societyID.isEmpty && !other.societyID.isEmpty && keep.societyID != other.societyID
        return differ ? other.societyID : nil
    }

    /// The one a merge keeps and the one it deletes.
    var kept: (keep: OrgPlayPlayer, other: OrgPlayPlayer) {
        OrgPlayPlayer.keeps(first, over: second) ? (first, second) : (second, first)
    }
}
