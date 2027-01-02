/// A subsystem's round in words, for the GM's board and the players' screen.
public struct RoundTitle: Sendable, Hashable {
    /// "Round 2 of 5", or "Not begun" before round 1.
    public var count: String
    /// "15 minutes each"; empty before round 1, or when the plan gives no length.
    public var length: String

    init(round: Int, limit: Int?, length roundLength: String) {
        guard round > 0 else {
            (count, length) = ("Not begun", "")
            return
        }
        count = limit.map { "Round \(round) of \($0)" } ?? "Round \(round)"
        length = roundLength.isEmpty ? "" : "\(roundLength) each"
    }

    /// "Round 2 of 5 · 15 minutes each", with as much of that as there is.
    public var full: String {
        length.isEmpty ? count : "\(count) · \(length)"
    }
}
