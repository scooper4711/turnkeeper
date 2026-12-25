import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// Closing, the encounter's name and round, the rules, the player screen, a menu, then Undo and Begin or Next Round.
/// Where the board is stacked, as on a phone, it keeps to icons and the turn buttons sit at the bottom. A phone on its
/// side has no height to spare, so there too the name keeps to one line, beside icons.
struct SubsystemTopBar: View {
    let controller: SubsystemController
    @Environment(AppModel.self) private var model
    @Environment(\.isCompactBoard) private var isCompact
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isShort: Bool { verticalSizeClass == .compact }

    var body: some View {
        HStack(spacing: 12) {
            Button("Close", systemImage: "xmark") { model.closeBoard() }
                .labelStyle(.iconOnly)
                .help("Close the board. The run is kept; Run or Resume brings it back.")
            VStack(alignment: .leading, spacing: 0) {
                Text(controller.session?.name ?? "").font(.headline)
                Text(controller.run.boardSubtitle).font(.caption)
                    .skinInk(.secondary) { $0.foregroundStyle(.secondary) }
            }
            .lineLimit(isCompact || isShort ? 1 : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            options.labelStyle(OptionLabelStyle(isIconOnly: isCompact || isShort))
            if !isCompact {
                UndoButton(controller: controller)
                if controller.run.hasRounds { AdvanceButton(controller: controller) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .skinBar { $0.background(.bar) }
    }

    @ViewBuilder
    private var options: some View {
        SubsystemRulesButton(kind: controller.run.plan.kind).fixedSize()
        PlayerScreenToggle().fixedSize()
        SubsystemMenu(controller: controller)
    }
}

/// One style for both widths, so the toggle stays the same view when a window is resized: it presents the player
/// screen, which would close with it.
private struct OptionLabelStyle: LabelStyle {
    let isIconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if isIconOnly {
            Label(configuration).labelStyle(.iconOnly)
        } else {
            Label(configuration)
        }
    }
}

/// The turn buttons where the board is stacked: Undo and a wide Begin or Next Round, in reach of a thumb.
struct SubsystemTurnButtons: View {
    let controller: SubsystemController

    var body: some View {
        HStack(spacing: 12) {
            UndoButton(controller: controller).labelStyle(.iconOnly)
            if controller.run.hasRounds { AdvanceButton(controller: controller) }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .skinBar { $0.background(.bar) }
    }
}

private struct UndoButton: View {
    let controller: SubsystemController

    var body: some View {
        Button("Undo", systemImage: "arrow.uturn.backward") { controller.undo() }
            .skinButton(.plain) { $0 }
            .disabled(!controller.canUndo)
    }
}

/// Begin before round 1, Next Round after.
private struct AdvanceButton: View {
    let controller: SubsystemController
    @Environment(\.isCompactBoard) private var isCompact

    var body: some View {
        Button {
            controller.advance()
        } label: {
            Label(title, systemImage: symbol).frame(maxWidth: isCompact ? .infinity : nil)
        }
        .skinButton(.primary) { $0.buttonStyle(.borderedProminent) }
        .disabled(!controller.canAdvance)
    }

    private var title: String { controller.run.hasStarted ? "Next Round" : "Begin" }
    private var symbol: String { controller.run.hasStarted ? "forward.end.fill" : "flag.checkered" }
}

/// Player names, sharing, and resetting, ending or deleting the whole run.
private struct SubsystemMenu: View {
    let controller: SubsystemController
    @Environment(AppModel.self) private var model
    @State private var isConfirmingReset = false
    @State private var isChangingLimit = false

    var body: some View {
        Menu("More", systemImage: "ellipsis.circle") {
            PlayerNamesToggle()
            SkinStylePicker(AppSkins.style, isOffered: model.offersStyle)
            ShareWithPlayersButton()
            Divider()
            if controller.run.plan.followsTable {
                Button("Chase Points: Players at the Table (\(controller.run.present.count))",
                       systemImage: "person.3") { controller.matchChasePointsToTable() }
            }
            if controller.run.hasRounds {
                Button("Change Round Limit…", systemImage: "clock") { isChangingLimit = true }
            }
            Button("Reset…", systemImage: "arrow.counterclockwise") { isConfirmingReset = true }
            Button("End", systemImage: "flag.checkered") { controller.end() }
            Button("Delete…", systemImage: "trash", role: .destructive) { model.fightToDelete = controller.session }
        }
        .skinMenu(.plain) { $0 }
        // A Mac's menu would otherwise take all the room the bar has left.
        .fixedSize()
        .confirmationDialog("Reset this encounter?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { controller.reset() }
        } message: {
            Text("The points, turns and round go back to the start. Undo brings it all back.")
        }
        .sheet(isPresented: $isChangingLimit) { RoundLimitSheet(controller: controller) }
        .tint(nil)
    }
}

/// The run's round limit, changed while it is run, such as when a penalty cuts a social event short.
private struct RoundLimitSheet: View {
    let controller: SubsystemController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Limit the rounds", isOn: Binding(get: { controller.run.plan.roundLimit != nil }, set: { isOn in
                    let limit = max(controller.run.round, 1)
                    controller.change { $0.plan.roundLimit = isOn ? limit : nil }
                }))
                if let limit = controller.run.plan.roundLimit {
                    AdjacentStepper(label: "Rounds: \(limit)", value: Binding(get: { limit }, set: { rounds in
                        controller.change { $0.plan.roundLimit = rounds }
                    }), range: max(controller.run.round, 1)...50)
                    .accessibilityIdentifier("roundLimit")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Round Limit")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .sheetFrame(minWidth: 360, minHeight: 220)
    }
}
