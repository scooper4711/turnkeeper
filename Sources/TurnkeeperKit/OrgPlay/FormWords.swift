import Foundation

/// The words of a name or of a form's row, for telling whose row a number is in (R14.29.2): without case and
/// diacritics, and without what stands between words.
struct FormWords: Hashable {
    let words: [String]

    init(_ text: String) {
        words = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !($0.isLetter || $0.isNumber) }
            .map(String.init)
    }

    /// Whether these words hold a name: all of its words, whole and in their order. A name of one letter is no
    /// name to go by.
    func holds(_ name: FormWords) -> Bool {
        let wanted = name.words
        guard wanted.joined().count > 1, wanted.count <= words.count else { return false }
        return (0...(words.count - wanted.count)).contains { start in
            zip(wanted, words[start...]).allSatisfy(Self.isSameWord)
        }
    }

    /// Whether these words hold a run of words exactly, such as "gm".
    func holds(exactly run: [String]) -> Bool {
        guard !run.isEmpty, run.count <= words.count else { return false }
        return (0...(words.count - run.count)).contains { Array(words[$0..<($0 + run.count)]) == run }
    }

    /// Whether a word read on the form is a name's word: the same, or for a word of five letters or more one
    /// letter off, as handwriting is read. A shorter word one letter off is too often another name.
    static func isSameWord(_ wanted: String, _ read: String) -> Bool {
        if wanted == read { return true }
        return wanted.count >= 5 && isOneEditApart(Array(wanted), Array(read))
    }

    /// Whether one letter changed, added or left out turns one word into the other.
    static func isOneEditApart(_ one: [Character], _ other: [Character]) -> Bool {
        let (short, long) = one.count <= other.count ? (one, other) : (other, one)
        guard long.count - short.count <= 1 else { return false }
        let same = zip(short, long).prefix { $0 == $1 }.count
        guard same < short.count else { return true }
        let rest = short.count == long.count ? short[(same + 1)...] : short[same...]
        return rest.elementsEqual(long[(same + 1)...])
    }
}
