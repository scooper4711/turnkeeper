import Foundation

/// Wraps a value that might fail to decode, so one bad record doesn't fail the array around it.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? decoder.singleValueContainer().decode(Value.self)
    }
}

extension KeyedDecodingContainer {
    /// An array that may be missing (read as empty) and whose unreadable elements are skipped.
    package func lossyArray<Element: Decodable>(forKey key: Key) throws -> [Element] {
        (try decodeIfPresent([Lossy<Element>].self, forKey: key) ?? []).compactMap(\.value)
    }
}
