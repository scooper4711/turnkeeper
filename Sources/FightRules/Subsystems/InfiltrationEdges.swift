import Foundation

/// An infiltration's Edge Points in play: the plan's `edges`, less the ones in `spentEdges`. Stored the way build 595
/// already reads them, so an older Turnkeeper keeps the encounter.
public extension SubsystemRun {
    /// The Edge Points the party still has, in the order they were gained.
    var edgesLeft: [EdgePoint] {
        plan.edges.filter { !spentEdges.contains($0.id) }
    }

    /// A turn that spends the party's next Edge Point to succeed; nil when none are left.
    func edgeRequest(by participant: UUID, on target: UUID?) -> TurnRequest? {
        guard let edge = edgesLeft.first else { return nil }
        var request = TurnRequest(.check(.success), by: participant, on: target)
        request.edgeID = edge.id
        return request
    }

    /// The GM gives the party Edge Points (a positive amount) or takes some away, by hand.
    mutating func changeEdges(by amount: Int) {
        if amount > 0 {
            for _ in 0..<amount { plan.edges.append(EdgePoint(label: "Edge Point \(plan.edges.count + 1)")) }
        } else {
            spentEdges += edgesLeft.prefix(-amount).map(\.id)
        }
    }

    /// The Edge Points shown to the players, beside the other totals; none in a plan without them.
    internal var edgeTotal: [PlayerScreenSubsystem.Total] {
        guard plan.kind == .infiltration, !plan.edges.isEmpty else { return [] }
        return [.init(id: Self.edgeTotalID, name: "Edge Points", value: edgesLeft.count, gauge: nil)]
    }

    private static let edgeTotalID = UUID(uuidString: "E06E0000-0000-4000-8000-000000000000") ?? UUID()
}
