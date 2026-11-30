import TurnkeeperKit
import SwiftUI

/// The results of a turn, each with what it would change: a degree of success, or help without a check.
struct OutcomeButtons: View {
    let controller: SubsystemController
    /// For the buttons' identifiers, which UI tests find them by.
    let targetName: String
    var targetID: UUID?

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(DegreeOfSuccess.allCases, id: \.self) { degree in
                button(degree.title, action: .check(degree), key: degree.rawValue)
                    .tint(degree.tint)
            }
            ForEach([1, 2], id: \.self) { points in
                button("No Check", action: .automatic(points: points), key: "automatic\(points)")
            }
        }
        .buttonStyle(.bordered)
        .disabled(!controller.canRecord)
    }

    private func button(_ title: String, action: TurnAction, key: String) -> some View {
        Button {
            controller.record(action, on: targetID)
        } label: {
            VStack(spacing: 0) {
                Text(title).font(.callout.weight(.semibold))
                Text(controller.preview(action, on: targetID)).font(.caption.monospacedDigit())
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 36)
        }
        .accessibilityIdentifier("outcome.\(targetName).\(key)")
    }
}

extension DegreeOfSuccess {
    var title: String {
        switch self {
        case .criticalSuccess: "Critical Success"
        case .success: "Success"
        case .failure: "Failure"
        case .criticalFailure: "Critical Failure"
        }
    }
}

private extension DegreeOfSuccess {
    var tint: Color {
        switch self {
        case .criticalSuccess: .green
        case .success: .teal
        case .failure: .orange
        case .criticalFailure: .red
        }
    }
}
