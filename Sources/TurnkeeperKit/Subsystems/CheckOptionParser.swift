import Foundation

/// Reads an Overcome line as GM Core and the adventures print it, such as "DC 15 Acrobatics or Athletics to weave or
/// push through, DC 13 Society to follow the flow", into check options, and writes them back.
public enum CheckOptionParser {
    /// One option per "DC <number>". A line without any, such as "hard or very hard Athletics or Thievery", is one
    /// option with no DC.
    public static func options(from text: String) -> [CheckOption] {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return [] }
        let matches = line.matches(of: /[Dd][Cc]\s*(\d+)/)
        guard !matches.isEmpty else { return [CheckOption(skills: line)] }
        return matches.indices.map { index in
            let end = index + 1 < matches.count ? matches[index + 1].range.lowerBound : line.endIndex
            return option(dc: Int(matches[index].output.1), from: line[matches[index].range.upperBound..<end])
        }
    }

    /// "DC 15 Acrobatics or Athletics to weave or push through, DC 13 Society"; a note that doesn't start with "to"
    /// goes in parentheses.
    public static func text(for options: [CheckOption]) -> String {
        options.map { option in
            let check = option.dc.map { "DC \($0) \(option.skills)" } ?? option.skills
            guard !option.note.isEmpty else { return check }
            return option.note.hasPrefix("to ") ? "\(check) \(option.note)" : "\(check) (\(option.note))"
        }
        .joined(separator: ", ")
    }

    /// The skills run to the first " to " or " (", without a trailing "check" or "save"; the rest is the note.
    private static func option(dc: Int?, from piece: Substring) -> CheckOption {
        let body = trimmingSeparators(String(piece))
        let split = [body.range(of: " to "), body.range(of: " (")].compactMap { $0 }
            .min { $0.lowerBound < $1.lowerBound }
        guard let split else { return CheckOption(skills: withoutCheckWord(body), dc: dc) }
        let skills = withoutCheckWord(String(body[..<split.lowerBound]))
        let isParenthesized = body[split].contains("(")
        let rest = String(body[split.upperBound...])
        let note = isParenthesized ? rest.replacingOccurrences(of: ")", with: "") : "to " + rest
        return CheckOption(skills: skills, dc: dc, note: note.trimmingCharacters(in: .whitespaces))
    }

    /// Drops what separates one option from the next: spaces, commas, semicolons, periods and a trailing "or".
    private static func trimmingSeparators(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespaces)
        while true {
            if let last = result.last, ",;.".contains(last) {
                result.removeLast()
            } else if result.lowercased().hasSuffix(" or") {
                result.removeLast(3)
            } else {
                return result
            }
            result = result.trimmingCharacters(in: .whitespaces)
        }
    }

    private static func withoutCheckWord(_ skills: String) -> String {
        let trimmed = skills.trimmingCharacters(in: .whitespaces)
        for word in [" check", " save"] where trimmed.lowercased().hasSuffix(word) {
            return String(trimmed.dropLast(word.count))
        }
        return trimmed
    }
}
