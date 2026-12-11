import Foundation
import Synchronization

/// A pregen source that builds each pregen once per key and level and hands out the same one after. The pregens
/// are bundled and never change, and building one (reading its sheet and linking it to the glossary) is too slow
/// for a view's body, which asks for a session's Table Buddies on every redraw (R14.27).
public final class CachedPregens: PregenSource {
    private let source: any PregenSource
    private let built = Mutex<[PregenID: Pregen?]>([:])
    private let levelsByKey = Mutex<[String: [Int]]>([:])

    public init(_ source: any PregenSource) {
        self.source = source
    }

    public func levels(of key: String) -> [Int] {
        if let levels = levelsByKey.withLock({ $0[key] }) { return levels }
        let levels = source.levels(of: key)
        levelsByKey.withLock { $0[key] = levels }
        return levels
    }

    public func pregen(_ key: String, level: Int) -> Pregen? {
        let id = PregenID(key: key, level: level)
        if let pregen = built.withLock({ $0[id] }) { return pregen }
        let pregen = source.pregen(key, level: level)
        built.withLock { $0[id] = pregen }
        return pregen
    }

    private struct PregenID: Hashable {
        var key: String
        var level: Int
    }
}
