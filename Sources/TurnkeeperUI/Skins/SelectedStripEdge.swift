import PaintedSkins
import SwiftUI

/// The selected strip's edge: a heavy dark-red frame with a gold glow, on the banner's own outline, so the selected
/// strip stands apart from its siblings, which have none.
struct SelectedStripEdge: View {
    static let pullOut: CGFloat = 10
    let look: SkinRowLook

    var body: some View {
        StripOutline(isBanner: look == .banner)
            .stroke(SkinTable.crimson.color, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            .shadow(color: CampaignName.gold, radius: 4)
            .shadow(color: CampaignName.gold.opacity(0.6), radius: 8)
    }
}

/// A strip's outline: a banner narrows toward its foot, as the kit's banner face is cut; a plate is a rectangle.
/// The cut is a copy of the one in the kit's `SkinFaced.swift`: when that changes, so does this (tabletop-kit#188).
private struct StripOutline: Shape {
    let isBanner: Bool

    func path(in rect: CGRect) -> Path {
        guard isBanner else { return Path(rect) }
        let slope = min(rect.height * 0.2, rect.width * 0.4)
        return Path { path in
            path.addLines([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                           CGPoint(x: rect.maxX - slope, y: rect.maxY), CGPoint(x: rect.minX + slope, y: rect.maxY)])
            path.closeSubpath()
        }
    }
}
