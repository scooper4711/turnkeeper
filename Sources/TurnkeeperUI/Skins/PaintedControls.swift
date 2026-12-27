import PaintedSkins
import SwiftUI

extension View {
    /// A row's label as the kit's `paintedLabel()`, where Flat styles it itself:
    /// `.paintedLabel { $0.font(.caption).foregroundStyle(.secondary) }`.
    func paintedLabel<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        painted({ $0.paintedLabel() }, flat: flat)
    }
}
