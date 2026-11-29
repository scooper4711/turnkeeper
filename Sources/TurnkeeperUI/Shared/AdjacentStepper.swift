import SwiftUI

/// A stepper with its label right beside the arrows. In a form a labeled stepper puts the label at one edge of
/// the row and the arrows at the other.
struct AdjacentStepper: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1

    var body: some View {
        HStack(spacing: 4) {
            Text(label).monospacedDigit()
            Stepper(label, value: $value, in: range, step: step)
                .labelsHidden()
        }
        .fixedSize()
    }
}
