import TurnkeeperKit
import SwiftUI

/// A line of checks as the book prints it, and below it, labeled as a preview, the checks read from it.
struct CheckLineSection: View {
    let title: String
    let prompt: String
    @Binding var line: String
    let checks: [CheckOption]

    var body: some View {
        Section {
            TextField(title, text: $line, prompt: Text(prompt), axis: .vertical)
                .lineLimit(1...4)
                .autocorrectionDisabled()
                .labelsHidden()
            if !checks.isEmpty {
                Label("Preview: the checks Turnkeeper reads", systemImage: "eye")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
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

/// An NPC's Influence thresholds: the points and what reaching them does.
struct NPCThresholdRows: View {
    @Binding var thresholds: [Threshold]

    var body: some View {
        Section {
            ForEach($thresholds) { $threshold in
                VStack(alignment: .leading) {
                    AdjacentStepper(label: "\(threshold.points) Influence Points", value: $threshold.points,
                                    range: 1...50)
                    TextField("What it does", text: $threshold.note, prompt: Text("He lowers the rent"),
                              axis: .vertical)
                }
            }
            .onDelete { thresholds.remove(atOffsets: $0) }
            Button("Add Threshold", systemImage: "plus") {
                thresholds.append(Threshold(points: (thresholds.map(\.points).max() ?? 0) + 2, note: ""))
            }
        } header: {
            Text("Influence thresholds")
        }
    }
}

/// An NPC's resistances, weaknesses and biases, which the players can discover.
struct NPCFactRows: View {
    @Binding var facts: [Fact]

    var body: some View {
        Section {
            ForEach($facts) { $fact in
                HStack {
                    Picker("Kind", selection: $fact.kind) {
                        ForEach(Fact.Kind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    TextField("What", text: $fact.text, prompt: Text("Flattery"))
                }
            }
            .onDelete { facts.remove(atOffsets: $0) }
            Button("Add Resistance, Weakness or Bias", systemImage: "plus") {
                facts.append(Fact(kind: .weakness, text: ""))
            }
        } header: {
            Text("Resistances, weaknesses and biases")
        }
    }
}
