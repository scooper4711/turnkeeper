import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The session's seats (R14.4): for each the character, the level, the player, the Org Play ID and character number,
/// and a warning when the numbers were seen with another character (R14.6), then what the seated characters come to
/// (R14.4.2) and Who's here? to seat more, which the page opens.
struct OrgPlaySeatsSection: View {
    let session: OrgPlaySession
    @Binding var prompts: SeatPrompts
    let pickPeople: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        PaintedSection("Seats") {
            SessionSeatRows(session: session, prompts: $prompts)
            if session.seats.isEmpty { Text("No one is seated yet.").quiet() }
            if let difficulty = model.library.seatsDifficulty(of: session) {
                HStack {
                    Text(difficulty.title).paintedLabel { $0 }
                    Spacer()
                    SeatsDifficultyText(difficulty: difficulty).skinInk(.primary) { $0.foregroundStyle(.secondary) }
                }
            }
            // A reported session's table is what was reported: Who's here? shows, grayed out.
            Button("Who's here?", systemImage: "person.badge.plus", action: pickPeople)
                .disabled(!session.canChangeSeating)
                .accessibilityIdentifier("whosHere")
                .paintedButton()
        }
    }
}

/// "14 CP (Amiri at level 3) · 12–15 CP": what a session's seated characters come to, on its page and in Who's here?'s
/// table, from one kit function (`Library.seatsDifficulty(of:)`), so the two always agree.
struct SeatsDifficultyText: View {
    let difficulty: SeatsDifficulty

    var body: some View {
        Text(difficulty.text)
            .accessibilityLabel("\(difficulty.title): \(difficulty.text)")
            .accessibilityIdentifier("seatsDifficulty")
    }
}

extension View {
    /// Saves the numbers typed on a session's seats to their people (R14.12.4) when this view, the session's page,
    /// goes away or shows another session, and when Who's here?, shown over it, closes. Until then they are only on
    /// the seats: a number may be half typed, and it would fill a person's empty one for good (#301). The report
    /// sheet saves its own numbers to People, so the page saves its own when the sheet opens and begins again
    /// each time the sheet keeps its edits: a number the sheet kept is not the page's correction (#323).
    func savesSeatNumbers(of sessionID: UUID, whenClosed isPickingPeople: Bool) -> some View {
        modifier(SeatNumbersSaver(sessionID: sessionID, isPickingPeople: isPickingPeople))
    }
}

private struct SeatNumbersSaver: ViewModifier {
    let sessionID: UUID
    let isPickingPeople: Bool
    @Environment(AppModel.self) private var model
    /// What the seats held when the GM came to the page or last left Who's here?; nil before the page shows.
    @State private var sitting: NumbersSitting?

    func body(content: Content) -> some View {
        content
            .onAppear(perform: begin)
            .onDisappear { save(sessionID) }
            .onChange(of: sessionID) { shown, _ in
                save(shown)
                begin()
            }
            .onChange(of: isPickingPeople) { wasPicking, _ in
                guard wasPicking else { return }
                save(sessionID)
                begin()
            }
            .onChange(of: isReportingHere) { _, isOpen in
                guard isOpen else { return }
                save(sessionID)
                begin()
            }
            // Only this session's sheet: another session's keep says nothing about these seats, and beginning
            // again here would drop a number corrected on this page without saving it.
            .onChange(of: model.reportEditsKept) { _, kept in
                if kept.sessionID == sessionID { begin() }
            }
            .onChange(of: seatedCharacters) {
                guard let session = model.orgPlaySession(sessionID) else { return }
                sitting?.follow(session)
            }
    }

    /// Who sits where on which character: a change means a seating or another character, which the sitting takes
    /// in. Typing a number changes none of it.
    private var seatedCharacters: [[UUID]] {
        model.orgPlaySession(sessionID)?.seats.map { [$0.id, $0.characterID] } ?? []
    }

    /// Whether the report sheet is open on this session.
    private var isReportingHere: Bool { model.reportTarget?.orgPlaySessionID == sessionID }

    private func begin() {
        sitting = model.orgPlaySession(sessionID).map(NumbersSitting.init)
    }

    private func save(_ sessionID: UUID) {
        guard let sitting else { return }
        model.saveSeatNumbers(of: sessionID, since: sitting)
    }
}
