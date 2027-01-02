import ArtPieces
import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// The results of a turn, each with what it would change: a degree of success, or help without a check.
struct OutcomeButtons: View {
    let controller: SubsystemController
    /// For the buttons' identifiers, which UI tests find them by.
    let targetName: String
    var targetID: UUID?
    /// Offers a failure turned into a success by one of the party's Edge Points (infiltration).
    var offersEdge = false

    @Environment(\.skin) private var skin
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(DegreeOfSuccess.allCases, id: \.self) { degree in
                button(degree.title, icon: degree.icon, action: .check(degree), key: degree.rawValue)
                    // Flat, filled: a bordered button's pale tint read as disabled beside No Check's gray.
                    .skinButton(.tinted(degree.hex)) {
                        $0.buttonStyle(.borderedProminent).tint(degree.hex.color).modifier(WhiteWhileEnabled())
                    }
            }
            ForEach([1, 2], id: \.self) { points in
                button("No Check", icon: .noCheck, action: .automatic(points: points), key: "automatic\(points)")
                    .skinButton(.plain) { $0 }
            }
            if offersEdge {
                edgeButton
                    .skinButton(.plain) { $0 }
                .disabled(controller.run.edgesLeft.isEmpty)
            }
        }
        .buttonStyle(.bordered)
        .disabled(!controller.canRecord)
    }

    private func button(_ title: String, icon: OutcomeIcon, action: TurnAction, key: String) -> some View {
        Button {
            controller.record(action, on: targetID)
        } label: {
            label(title, icon: icon, preview: controller.preview(action, on: targetID))
        }
        .accessibilityIdentifier("outcome.\(targetName).\(key)")
    }

    /// A failure turned into a success by the party's next Edge Point.
    private var edgeButton: some View {
        Button {
            controller.recordEdge(on: targetID)
        } label: {
            label("Edge Point", icon: .success, preview: controller.previewEdge(on: targetID))
        }
        .accessibilityIdentifier("outcome.\(targetName).edge")
    }

    private func label(_ title: String, icon: OutcomeIcon, preview: String) -> some View {
        HStack(spacing: 6) {
            if skin.id != .flat, let image = skin.art.image(icon.rawValue) {
                image.renderingMode(.template).resizable().scaledToFit().frame(width: 30, height: 30)
            }
            VStack(spacing: 0) {
                Text(title).font(.callout.weight(.semibold))
                Text(preview).font(.caption.monospacedDigit())
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 36)
    }
}

/// White text on a filled button, which the board's ink would otherwise reach. A disabled one keeps the board's ink,
/// which reads on its gray.
private struct WhiteWhileEnabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.foregroundStyle(isEnabled ? AnyShapeStyle(.white) : AnyShapeStyle(.foreground))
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
    /// Each degree's color, in which white text reads at 5 to 1 or more, painted and flat.
    var hex: HexColor {
        switch self {
        case .criticalSuccess: 0x1F7D36
        case .success: 0x1B7A84
        case .failure: 0xA85510
        case .criticalFailure: 0xB83228
        }
    }

    var icon: OutcomeIcon {
        switch self {
        case .criticalSuccess: .criticalSuccess
        case .success: .success
        case .failure: .failure
        case .criticalFailure: .criticalFailure
        }
    }
}
