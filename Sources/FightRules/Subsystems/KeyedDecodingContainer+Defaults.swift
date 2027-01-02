import Foundation

extension KeyedDecodingContainer {
    /// The value under a key, or `fallback` when the key is missing, as it is in a record saved before the field
    /// existed. Subsystem types decode every field that has a default this way, so a field added later never makes
    /// an older record unreadable.
    func decode<T: Decodable>(_ key: Key, or fallback: T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? fallback
    }
}
