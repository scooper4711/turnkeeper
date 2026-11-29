import TurnkeeperKit
import SwiftUI

/// What is left of something with an end, drawn like a strip's hit points: "2/3" over a bar that drains, with a tick
/// at each threshold. The GM's screen and the players' use this one view.
struct PointBar: View {
    let gauge: PointGauge
    var width: CGFloat = 120

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text("\(gauge.left)/\(gauge.total)")
                .font(.callout.monospacedDigit().bold())
                .lineLimit(1)
                .fixedSize()
            ProgressView(value: Double(gauge.left), total: Double(gauge.total))
                .tint(gauge.left * 4 <= gauge.total ? .red : .green)
                .overlay { ticks }
        }
        .frame(width: width)
    }

    private var ticks: some View {
        GeometryReader { geometry in
            ForEach(Array(gauge.marks.enumerated()), id: \.offset) { _, mark in
                Rectangle()
                    .frame(width: 2, height: 9)
                    .position(x: geometry.size.width * CGFloat(mark) / CGFloat(gauge.total),
                              y: geometry.size.height / 2)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Points the GM can correct: a bar, or the number where there is no end, which shows − and + when tapped.
struct AdjustablePoints: View {
    let name: String
    let value: Int
    var gauge: PointGauge?
    let adjust: (Int) -> Void
    @State private var isAdjusting = false

    var body: some View {
        HStack(spacing: 10) {
            if isAdjusting { stepButton("Remove Point", symbol: "minus.circle.fill", amount: -1) }
            Button {
                isAdjusting.toggle()
            } label: {
                amount.frame(minHeight: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name) \(spoken)")
            .help("Change the points by hand")
            if isAdjusting { stepButton("Add Point", symbol: "plus.circle.fill", amount: 1) }
        }
    }

    @ViewBuilder
    private var amount: some View {
        if let gauge {
            PointBar(gauge: gauge)
        } else {
            Text("\(value)").font(.title3.monospacedDigit().bold())
        }
    }

    private var spoken: String {
        gauge.map { "\($0.left)/\($0.total)" } ?? "\(value)"
    }

    private func stepButton(_ title: String, symbol: String, amount: Int) -> some View {
        Button(title, systemImage: symbol) { adjust(amount) }
            .labelStyle(.iconOnly)
            .font(.title2)
            .buttonStyle(.borderless)
    }
}
