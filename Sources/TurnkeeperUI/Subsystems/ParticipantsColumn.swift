import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// The players, in order: whose turn is being recorded, who has acted, and who is away.
struct ParticipantsColumn: View {
    let controller: SubsystemController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Players").font(.headline).foregroundStyle(.white)
                ForEach(controller.run.participantsInBoardOrder) { participant in
                    ParticipantButton(controller: controller, participant: participant)
                }
            }
            .padding(12)
        }
    }
}

/// The players as one row that scrolls sideways, above the cards on a phone.
struct ParticipantsRow: View {
    let controller: SubsystemController

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(controller.run.participantsInBoardOrder) { participant in
                        ParticipantButton(controller: controller, participant: participant)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            // A row that scrolls sideways would otherwise draw on under the iPhone Duo's clock.
            .clipped()
            // The one whose turn it is stays in view.
            .onChange(of: controller.actor?.id) { _, id in
                if let id { withAnimation { proxy.scrollTo(id) } }
            }
        }
    }
}

/// A player: a tap selects one who hasn't acted; the menu gives another turn, or marks them away or back.
private struct ParticipantButton: View {
    let controller: SubsystemController
    let participant: Participant
    @AppStorage(PlayerNamesToggle.key) private var showsPlayerNames = true
    @Environment(\.boardTheme) private var theme
    @Environment(\.skin) private var skin

    var body: some View {
        Button {
            if canSelect { controller.selection = .player(participant.id) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).modifier(PlateNameStyle(flat: .body.weight(.semibold))).lineLimit(1)
                    let note = controller.run.boardNote(for: participant.id)
                    if !note.isEmpty { Text(note).font(.caption).lineLimit(1) }
                }
                Spacer(minLength: 0)
                if participant.isAway { Text("Away").font(.caption) }
            }
            .padding(.horizontal, 12 + skin.plateInset)
            .frame(maxWidth: .infinity, minHeight: 44)
            .skinRow(rowState) {
                $0.background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        if isSelected { RoundedRectangle(cornerRadius: 10).stroke(.yellow, lineWidth: 3) }
                    }
                    .foregroundStyle(theme.ink)
            }
            .opacity(hasActed || participant.isAway ? (skin.id == .flat ? 0.55 : 0.8) : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("participant.\(participant.name)")
        .accessibilityValue(status)
        .contextMenu { menu }
    }

    @ViewBuilder
    private var menu: some View {
        if !participant.isAway {
            Button("Take Another Turn", systemImage: "arrow.clockwise") {
                controller.selection = .anotherTurn(participant.id)
            }
            .disabled(!controller.run.hasStarted)
        }
        Button(participant.isAway ? "Back" : "Away",
               systemImage: participant.isAway ? "person.badge.plus" : "person.slash") { toggleAway() }
    }

    private var title: String {
        guard showsPlayerNames, !participant.playerName.isEmpty else { return participant.name }
        return "\(participant.name) (\(participant.playerName))"
    }

    private var rowState: SkinRowState {
        if isSelected { return .selected }
        return hasActed || participant.isAway ? .acted : .waiting
    }

    private var hasActed: Bool { controller.run.hasActed(participant.id) }
    private var isSelected: Bool { controller.actor?.id == participant.id }
    private var canSelect: Bool { !participant.isAway && !hasActed }

    private var symbol: String {
        if participant.isAway { return "person.slash" }
        if isSelected { return "arrowtriangle.right.circle.fill" }
        return hasActed ? "checkmark.circle.fill" : "circle"
    }

    private var status: String {
        if participant.isAway { return "Away" }
        if isSelected { return "Selected" }
        return hasActed ? "Has acted" : "Waiting"
    }

    private func toggleAway() {
        controller.change { run in
            guard let index = run.participants.firstIndex(where: { $0.id == participant.id }) else { return }
            run.participants[index].isAway.toggle()
        }
    }
}
