import PaintedSkins
import CharacterImport
import TurnkeeperKit
import SwiftUI

/// What the table and the people of Who's here? share.
struct WhosHereState {
    var search = ""
    /// The new player being typed. Kept here, so it outlives the people's sections changing places for a search.
    var newPlayer = NewPlayer(name: "", characterName: "")
    var prompts = SeatPrompts()
    var isPickingTableBuddy = false
    /// The last seating, which Undo takes back while its seat is still at the table.
    var lastSeating: LastSeating?
    /// The seat of a seated person who was tapped again, pointed out for a moment.
    var flashedSeatID: UUID?

    var isSearching: Bool { !search.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Remembers a seating for Undo. A try that seated no one leaves the last seating to undo.
    mutating func remember(_ seating: LastSeating?) {
        lastSeating = seating ?? lastSeating
    }
}

/// Who's here? (R14.12): the table being built and the people to seat on one screen, so the GM sees each person sit
/// down. On an iPad and a Mac the table and the people are side by side; on an iPhone they are one list, the table
/// first, folded to one line while the GM searches. Two ways to bring in an iconic pregen are kept apart (R14.27):
/// Play an Iconic… gives a person an iconic as their character, reported like any seat; Add a Table Buddy… seats
/// an extra iconic someone at the table plays, for no one's credit.
struct WhosHereSheet: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var state = WhosHereState()

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Who's here?")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { DoneButton { dismiss() } }
                }
                // Inside the stack, for its bar; after the toolbar, so that Done is on the skin's plate.
                .paintedSheet()
        }
        .whosHereFrame()
        .showsSeatPrompts($state.prompts, pregens: pregenChoices)
        .sheet(isPresented: $state.isPickingTableBuddy) {
            TableBuddyPicker(choices: pregenChoices,
                             tableBuddyLevel: session.flatMap(model.library.tableBuddyLevel(for:))) { key in
                state.remember(await model.seating(in: sessionID) { await model.seatTableBuddy(key, in: sessionID) })
            }
        }
    }

    private var session: OrgPlaySession? { model.orgPlaySession(sessionID) }

    private var pregenChoices: [PregenCatalog.Character] { session.map(model.tableBuddyChoices(for:)) ?? [] }

    @ViewBuilder
    private var content: some View {
        if let session {
            ScrollViewReader { proxy in
                panes(session)
                    .onChange(of: state.flashedSeatID) { _, seatID in
                        guard let seatID else { return }
                        withAnimation { proxy.scrollTo(seatID, anchor: .center) }
                    }
            }
            // A person who sits down, or leaves, moves into or out of the table in view.
            .animation(.default, value: session.seats.map(\.id))
        } else {
            Text("This session was deleted.").quiet()
        }
    }

    @ViewBuilder
    private func panes(_ session: OrgPlaySession) -> some View {
        if sizeClass == .compact {
            Form {
                WhosHereTable(session: session, state: $state, isFolded: state.isSearching)
                WhosHerePeople(session: session, state: $state, hasSearchField: false)
            }
            .formStyle(.grouped)
            .searchable(text: $state.search, prompt: "Player or character")
        } else {
            HStack(spacing: 0) {
                Form {
                    WhosHereTable(session: session, state: $state, isFolded: false)
                }
                .formStyle(.grouped)
                Divider()
                Form {
                    WhosHerePeople(session: session, state: $state, hasSearchField: true)
                }
                .formStyle(.grouped)
            }
        }
    }
}

/// The sheet's Done, the primary plate on a painted sheet. A view of its own, so that it reads the sheet's skin.
private struct DoneButton: View {
    let action: () -> Void

    var body: some View {
        Button("Done", action: action).paintedButton(.primary)
    }
}

private extension View {
    /// Room for the table and the people side by side. The Mac's sheet is as large as its content asks for. An
    /// iPad's sheet has a size of its own, here a page's, and an iPhone's is its screen.
    func whosHereFrame() -> some View {
        #if os(macOS)
        sheetFrame(minWidth: 820, minHeight: 600)
        #else
        sheetFrame(minWidth: 420, minHeight: 520).presentationSizing(.page)
        #endif
    }
}
