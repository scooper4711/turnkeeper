import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Edits an obstacle: what it is, what the players are told, and the checks that get past it. Painted in the selected
/// campaign's skin (R11.7).
struct SubsystemTargetEditor: View {
    let kind: SubsystemKind
    @State var target: SubsystemTarget
    /// An infiltration's objectives, for its obstacles to belong to.
    var objectives: [Objective] = []
    /// Whether a chase has a pursuer; a Beat the Clock chase doesn't, so its obstacles hide "The other side".
    var hasPursuer = true
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    /// The Overcome line as typed; the target's checks are read from it.
    @State private var line = ""

    var body: some View {
        NavigationStack {
            Form {
                identitySection
                overcomeSection
                if kind == .infiltration { InfiltrationTargetSection(target: $target, objectives: objectives) }
                if kind.countsPointsOnTargets, target.infiltrationRole != .opportunity { pointsSection }
            }
            .formStyle(.grouped)
            .navigationTitle(kind == .infiltration ? target.infiltrationRole.title : kind.targetTitle)
            .onAppear { line = target.checksLine }
            .onChange(of: line) { target.setChecks(from: line) }
            .toolbar {
                PaintedBarItem(.cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                PaintedBarItem(.confirmationAction) { Button("Save", action: commit).paintedButton(.primary) }
            }
            // After the toolbar, so that its buttons are on the skin's plates.
            .paintedSheet()
        }
        .sheetFrame(minWidth: 460, minHeight: 480)
    }

    private var identitySection: some View {
        PaintedSection {
            PageSkinReader { skin in
                TextField("Name", text: $target.name, prompt: Text("Crowded Pier").paintedPrompt(on: skin))
                    .titleEntry()
                    .fieldLabel("Name")
            }
            PaintedToggle("Has a level", isOn: presence(\.level, startingAt: 1))
            if let level = target.level {
                AdjacentStepper(label: "Level \(level)", value: number(\.level), range: -1...25)
            }
            PageSkinReader { skin in
                TextField("What the players are told", text: $target.text,
                          prompt: skin.map { Text("What the players are told").paintedPrompt(on: $0) }, axis: .vertical)
                    .lineLimit(2...8)
                    .fieldLabel("What the players are told", stacked: true)
            }
            PageSkinReader { skin in
                TextField("GM notes", text: $target.gmNotes,
                          prompt: skin.map { Text("GM notes").paintedPrompt(on: $0) }, axis: .vertical)
                    .lineLimit(1...8)
                    .fieldLabel("GM notes", stacked: true)
            }
        }
    }

    @ViewBuilder
    private var overcomeSection: some View {
        PaintedSection {
            PageSkinReader { skin in
                TextField("Overcome", text: $line,
                          prompt: Text("DC 15 Athletics to climb over, DC 17 Society").paintedPrompt(on: skin),
                          axis: .vertical)
                    .lineLimit(1...6)
                    .autocorrectionDisabled()
                    // The section's heading already says it.
                    .labelsHidden()
                    .paintedField()
            }
        } header: {
            Text("Overcome")
        } footer: {
            Text("Type or paste the Overcome line as the book prints it. Each DC starts a new check.")
        }
        PaintedSection {
            if target.checks.isEmpty {
                Text("No checks yet").quiet()
            }
            ForEach(Array(target.checks.enumerated()), id: \.offset) { _, check in
                CheckPreviewRow(check: check)
            }
        } header: {
            Label("Preview: the checks Turnkeeper reads", systemImage: "eye")
        } footer: {
            Text("Each check here is a way past the \(kind.targetTitle.lowercased()) on the board.")
        }
    }

    private var pointsSection: some View {
        PaintedSection {
            if kind == .chase {
                Picker("Chase Points", selection: followsTable) {
                    Text("A number").tag(false)
                    Text("Players at the table").tag(true)
                }
                .pickerStyle(.segmented)
                .paintedLabeledChoice("Chase Points", followsTable, options: [
                    PaintedOption(value: false, title: "A number"),
                    PaintedOption(value: true, title: "Players at the table")
                ])
                if let offset = target.goalFromTable {
                    AdjacentStepper(label: "Chase Points: \(ChasePoints.table(offset: offset).title)",
                                    value: number(\.goalFromTable), range: -4...4)
                } else {
                    AdjacentStepper(label: "Chase Points: \(target.goal ?? 1)", value: number(\.goal, or: 1),
                                    range: 1...99)
                }
                if hasPursuer {
                    AdjacentStepper(label: opponentRoundsTitle, value: number(\.opponentRounds, or: 1), range: 1...10)
                }
            } else {
                PaintedToggle("Needs points", isOn: presence(\.goal, startingAt: 1))
                if let goal = target.goal {
                    AdjacentStepper(label: "Points needed: \(goal)", value: number(\.goal), range: 1...99)
                }
            }
        } footer: {
            if kind == .chase, hasPursuer {
                Text("The other side's rounds here: how long the NPCs take to get past it.")
            }
        }
    }

    /// Whether the obstacle's Chase Points follow the players at the table, starting at Party − 1.
    private var followsTable: Binding<Bool> {
        Binding(get: { target.goalFromTable != nil },
                set: { target.chasePoints = $0 ? .table(offset: -1) : .fixed(target.goal ?? 3) })
    }

    private var opponentRoundsTitle: String {
        let rounds = target.opponentRounds ?? 1
        return "The other side: \(rounds) round\(rounds == 1 ? "" : "s")"
    }

    /// Whether the target has an optional number.
    private func presence(_ path: WritableKeyPath<SubsystemTarget, Int?>, startingAt first: Int) -> Binding<Bool> {
        Binding(get: { target[keyPath: path] != nil },
                set: { target[keyPath: path] = $0 ? first : nil })
    }

    /// An optional number the target has, read as `missing` when it has none.
    private func number(_ path: WritableKeyPath<SubsystemTarget, Int?>, or missing: Int = 0) -> Binding<Int> {
        Binding(get: { target[keyPath: path] ?? missing }, set: { target[keyPath: path] = $0 })
    }

    private func commit() {
        target.setChecks(from: line)
        save(target)
        dismiss()
    }
}

/// A check as the Overcome line was read: its DC, its skills and what it does.
private struct CheckPreviewRow: View {
    let check: CheckOption

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(check.dc.map { "DC \($0)" } ?? "No DC")
                .font(.callout.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.tint.opacity(0.15), in: Capsule())
                .paintedLabel { $0 }
            VStack(alignment: .leading, spacing: 1) {
                Text(check.skills).font(.callout.weight(.semibold))
                if !check.note.isEmpty { Text(check.note).font(.caption).quiet() }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("overcomePreview")
    }
}
