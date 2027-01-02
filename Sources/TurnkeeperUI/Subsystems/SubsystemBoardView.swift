import FightRules
import TurnkeeperKit
import SwiftUI

/// The board of a subsystem: the totals, then the players beside the obstacles, or on a phone above them.
struct SubsystemBoardView: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model
    @State private var controller: SubsystemController?

    var body: some View {
        Group {
            if let controller {
                SubsystemBoardContent(controller: controller)
            } else {
                ProgressView()
            }
        }
        .task(id: sessionID) {
            self.controller = SubsystemController(sessionID: sessionID, model: model)
        }
    }
}

private struct SubsystemBoardContent: View {
    @Bindable var controller: SubsystemController

    var body: some View {
        GeometryReader { geometry in
            let arrangement = SubsystemArrangement(width: geometry.size.width)
            VStack(spacing: 0) {
                if controller.isFinished {
                    FinishedBanner(message: "This encounter is over.", reopenTitle: "Reopen") { controller.reopen() }
                }
                SubsystemTopBar(controller: controller)
                if !controller.run.plan.tracks.isEmpty { TrackMeters(controller: controller) }
                Divider()
                switch arrangement {
                case .sideBySide: sideBySide(width: geometry.size.width)
                case .stacked: stacked
                }
            }
            .environment(\.isCompactBoard, arrangement == .stacked)
        }
        .background(PadBackground())
        .sheet(isPresented: .readOnly { controller.isBlocked }) { SubsystemSheet(controller: controller) }
        .sheet(item: $controller.newEvent) { event in
            SubsystemTargetEditor(kind: .infiltration, target: event, objectives: controller.run.plan.objectives,
                                  save: controller.bringUpNew)
        }
        .unactedWarning(controller: controller)
        .subsystemKeyboardShortcuts(controller: controller)
        .onChange(of: controller.playerScreen, initial: true) { PlayerDisplay.shared.subsystem = $1 }
        .onDisappear { PlayerDisplay.shared.subsystem = nil }
        .focusable()
        .focusEffectDisabled()
    }

    private func sideBySide(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            ParticipantsColumn(controller: controller)
                .frame(width: SubsystemArrangement.participantsWidth(in: width))
            Divider()
            TargetList(controller: controller)
        }
    }

    @ViewBuilder
    private var stacked: some View {
        ParticipantsRow(controller: controller)
        Divider()
        TargetList(controller: controller)
        SubsystemTurnButtons(controller: controller)
    }
}

/// The obstacles' cards, or the encounter's own when it has none.
private struct TargetList: View {
    let controller: SubsystemController

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                let targets = controller.run.plan.targets
                if controller.run.plan.kind == .chase {
                    ChasePath(controller: controller)
                } else if controller.run.plan.kind == .influence {
                    ForEach(targets) { NPCCard(controller: controller, target: $0) }
                } else if controller.run.plan.kind == .infiltration {
                    InfiltrationBoard(controller: controller)
                } else if controller.run.plan.kind == .research {
                    ForEach(targets) { ResearchCard(controller: controller, target: $0) }
                } else {
                    if targets.isEmpty { EncounterCard(controller: controller) }
                    ForEach(Array(targets.enumerated()), id: \.element.id) { index, target in
                        TargetCard(controller: controller, target: target, number: index + 1)
                    }
                }
            }
            .padding(12)
        }
    }
}

/// The one sheet of the board: the notices in turn, then the ending. One sheet for both, so it doesn't close and
/// open again between them.
private struct SubsystemSheet: View {
    let controller: SubsystemController

    var body: some View {
        Group {
            if controller.notices.isEmpty {
                SubsystemEndSheet(controller: controller)
            } else {
                SubsystemNoticeSheet(controller: controller)
            }
        }
        .fittedSheet()
        .interactiveDismissDisabled()
    }
}

private extension View {
    /// Asks before ending a round someone hasn't acted in. An alert rather than a confirmation dialog, so Go Back is
    /// always there on the iPad.
    func unactedWarning(controller: SubsystemController) -> some View {
        @Bindable var controller = controller
        return alert(controller.run.unactedWarning, isPresented: $controller.isAskingAboutUnacted) {
            Button("Go Back", role: .cancel) {
                // Closing the alert is all it takes: the round goes on.
            }
            if controller.run.plan.kind == .chase {
                Button("Pass for Them (−1 each)") { controller.nextRound() }
                Button("Next Round Anyway") { controller.nextRoundWithoutPassing() }
            } else {
                Button("Next Round Anyway") { controller.nextRound() }
            }
        }
    }

    /// Space or the right arrow for Begin and Next Round, ⌘Z and ⇧⌘Z for undo and redo. The hidden buttons have
    /// titles of their own: UI tests find the ones on screen by title, and hidden ones are found too.
    func subsystemKeyboardShortcuts(controller: SubsystemController) -> some View {
        background {
            Group {
                Button("Advance Round") { controller.advance() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("Advance Round") { controller.advance() }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                Button("Undo Change") { controller.undo() }
                    .keyboardShortcut("z", modifiers: .command)
                Button("Redo Change") { controller.redo() }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }
}
