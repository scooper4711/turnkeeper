import Foundation

/// Reads an Overcome line as GM Core and the adventures print it, such as "DC 15 Acrobatics or Athletics to weave or
/// push through, DC 13 Society to follow the flow", into check options, and writes them back.
public enum CheckOptionParser {
    /// One option per "DC <number>". A line without any, such as "hard or very hard Athletics or Thievery", is one
    /// option with no DC. Skills may also come first, as in "Thievery DC 20, Athletics (DC 15) to climb"; a line
    /// whose options can't be told apart that way is kept whole, as one option with no DC.
    public static func options(from text: String) -> [CheckOption] {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return [] }
        let matches = dcMatches(in: line[...])
        guard let first = matches.first else { return [CheckOption(skills: line)] }
        guard trimmingSeparators(String(line[..<first.range.lowerBound])).isEmpty else { return skillsFirst(line) }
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

    /// A check's text with every "DC <number>" taken out, parentheses and all, for players who aren't shown DCs: a
    /// line kept whole still has its DCs in its words.
    public static func withoutDCs(_ text: String) -> String {
        text.replacing(/\s*\(?[Dd][Cc]\s*\d+\)?/, with: "").trimmingCharacters(in: .whitespaces)
    }

    private static func dcMatches(in text: Substring) -> [Regex<(Substring, Substring)>.Match] {
        text.matches(of: /[Dd][Cc]\s*(\d+)/)
    }

    /// "Thievery DC 20, Crafting DC 18": each option between commas or semicolons has its skills, then one DC.
    private static func skillsFirst(_ line: String) -> [CheckOption] {
        let pieces = line.split { ",;".contains($0) }
        let options = pieces.compactMap(skillsFirstOption)
        return options.count == pieces.count ? options : [CheckOption(skills: line)]
    }

    private static func skillsFirstOption(_ piece: Substring) -> CheckOption? {
        let matches = dcMatches(in: piece)
        guard matches.count == 1, let match = matches.first else { return nil }
        let skills = trimmingSeparators(String(piece[..<match.range.lowerBound]))
        guard !skills.isEmpty else { return nil }
        let rest = trimmingSeparators(String(piece[match.range.upperBound...]))
        let body = rest.isEmpty ? skills : "\(skills) \(rest)"
        return option(dc: Int(match.output.1), from: body[...])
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

    /// Drops what separates one option from the next, or a DC from its skills: spaces, commas, semicolons, periods,
    /// the parentheses around a DC and a trailing "or".
    private static func trimmingSeparators(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespaces)
        while true {
            if let first = result.first, ",;.)".contains(first) {
                result.removeFirst()
            } else if let last = result.last, ",;.(".contains(last) {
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
