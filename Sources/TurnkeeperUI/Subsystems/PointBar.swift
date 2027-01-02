import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// How far along something with an end is: "1/3" over a bar that fills, with a tick at each threshold. A total that
/// counts down drains instead. The GM's screen and the players' use this one view.
struct PointBar: View {
    let gauge: PointGauge
    var width: CGFloat = 120

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text("\(gauge.points)/\(gauge.total)")
                .font(.callout.monospacedDigit().bold())
                .lineLimit(1)
                .fixedSize()
            SkinGauge(value: Double(gauge.points), total: Double(gauge.total), look: look) {
                ProgressView(value: Double(gauge.points), total: Double(gauge.total))
                    .tint(gauge.isAlarming ? .red : .green)
                    .overlay { ticks }
            }
        }
        .frame(width: width)
    }

    private var look: SkinGaugeLook {
        SkinGaugeLook(isAlarming: gauge.isAlarming,
                      marks: gauge.marks.map { Double($0) / Double(max(gauge.total, 1)) })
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
        gauge.map { "\($0.points)/\($0.total)" } ?? "\(value)"
    }

    private func stepButton(_ title: String, symbol: String, amount: Int) -> some View {
        Button(title, systemImage: symbol) { adjust(amount) }
            .labelStyle(.iconOnly)
            .font(.title2)
            .buttonStyle(.borderless)
    }
}
