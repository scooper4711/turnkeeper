import SwiftUI

/// A stepper with its label right beside the arrows. In a form a labeled stepper puts the label at one edge of
/// the row and the arrows at the other. On a painted page the label is in the face's accent and the arrows in its
/// tint (R11.7).
struct AdjacentStepper: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1

    var body: some View {
        HStack(spacing: 4) {
            Text(label).monospacedDigit().paintedLabel()
            Stepper(label, value: $value, in: range, step: step)
                .labelsHidden()
                .paintedAccent(font: .system)
        }
        .fixedSize()
    }
}
