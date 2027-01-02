import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A line of checks as the book prints it, and below it, labeled as a preview, the checks read from it.
struct CheckLineSection: View {
    let title: String
    let prompt: String
    @Binding var line: String
    let checks: [CheckOption]
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField(title, text: $line, prompt: Text(prompt).paintedPrompt(on: skin), axis: .vertical)
                .lineLimit(1...4)
                .autocorrectionDisabled()
                .labelsHidden()
                .leadingMultiline()
                .paintedField()
            if !checks.isEmpty {
                Label("Preview: the checks Turnkeeper reads", systemImage: "eye")
                    .font(.caption.weight(.semibold))
                    .quiet()
                ForEach(Array(checks.enumerated()), id: \.offset) { _, check in
                    Text(CheckOptionParser.text(for: [check])).font(.callout)
                }
            }
        } header: {
            Text(title)
        } footer: {
            Text("Type or paste the line as the book prints it. Each DC starts a new check.")
        }
    }
}

/// Thresholds: the points and what reaching them does, such as an NPC's Influence thresholds or what a research topic
/// uncovers.
struct PointThresholdRows: View {
    let title: String
    /// What the points are called, such as "Influence Points" or "RP".
    let unit: String
    let prompt: String
    @Binding var thresholds: [Threshold]
    @PageSkin private var skin

    /// A plain `Section`, its rows on the face numbered by hand: swiping keeps the form's own.
    var body: some View {
        let count = thresholds.count + 1
        Section {
            ForEach(Array($thresholds.enumerated()), id: \.element.id) { index, $threshold in
                VStack(alignment: .leading) {
                    AdjacentStepper(label: "\(threshold.points) \(unit)", value: $threshold.points, range: 1...99)
                    TextField("What it does", text: $threshold.note, prompt: Text(prompt).paintedPrompt(on: skin),
                              axis: .vertical)
                        .leadingMultiline()
                        .paintedField()
                }
                .paintedRow(index, of: count, in: "thresholds")
            }
            .onDelete { thresholds.remove(atOffsets: $0) }
            Button("Add Threshold", systemImage: "plus") {
                thresholds.append(Threshold(points: (thresholds.map(\.points).max() ?? 0) + 2, note: ""))
            }
            .paintedButton()
            .paintedRow(thresholds.count, of: count, in: "thresholds")
        } header: {
            Text(title).paintedSectionHeader()
        }
    }
}

/// An NPC's resistances, weaknesses and biases, which the players can discover.
struct NPCFactRows: View {
    @Binding var facts: [Fact]
    @PageSkin private var skin

    /// A plain `Section`, its rows on the face numbered by hand: swiping keeps the form's own.
    var body: some View {
        let count = facts.count + 1
        Section {
            ForEach(Array($facts.enumerated()), id: \.element.id) { index, $fact in
                HStack {
                    kindPicker($fact.kind)
                    TextField("What", text: $fact.text, prompt: Text("Flattery").paintedPrompt(on: skin))
                        .paintedField()
                }
                .paintedRow(index, of: count, in: "facts")
            }
            .onDelete { facts.remove(atOffsets: $0) }
            Button("Add Resistance, Weakness or Bias", systemImage: "plus") {
                facts.append(Fact(kind: .weakness, text: ""))
            }
            .paintedButton()
            .paintedRow(facts.count, of: count, in: "facts")
        } header: {
            Text("Resistances, weaknesses and biases").paintedSectionHeader()
        }
    }

    /// A fact's kind; painted, as the accent text of the kind with a chevron.
    private func kindPicker(_ kind: Binding<Fact.Kind>) -> some View {
        let picker = Picker("Kind", selection: kind) {
            ForEach(Fact.Kind.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
        return PaintedInlineMenuPicker(title: "Kind", selection: kind, options: Self.kinds, flat: picker)
    }

    private static let kinds = Fact.Kind.allCases.map { PaintedOption(value: $0, title: $0.title) }
}
