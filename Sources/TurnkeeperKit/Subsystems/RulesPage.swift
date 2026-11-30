import Bestiary
import Foundation

/// A section of a rulebook, as it is kept in `TurnkeeperUI/Resources/Rules`: a small part of Markdown, with blocks
/// parted by blank lines.
public struct RulesPage: Sendable, Hashable {
    public indirect enum Block: Sendable, Hashable {
        case heading(level: Int, text: String)
        /// Text whose emphasis is still Markdown, such as "**Success** The PCs gain 1 Victory Point."
        case paragraph(String)
        case table(Table)
        case sidebar([Block])
    }

    public struct Table: Sendable, Hashable {
        public let header: [String]
        public let rows: [[String]]
    }

    public let blocks: [Block]
    /// Where the text is from, such as "Pathfinder GM Core pp. 184–186"; the last line of the file.
    public let source: String

    /// Reads the Markdown. A last paragraph that is all in italics is the source.
    public init(markdown: String) {
        var chunks = Self.chunks(of: markdown)
        if let last = chunks.last, last.hasPrefix("*"), !last.hasPrefix("**"), last.hasSuffix("*"), last.count > 2 {
            source = String(last.dropFirst().dropLast())
            chunks.removeLast()
        } else {
            source = ""
        }
        blocks = chunks.map(Self.block)
    }

    private static func chunks(of markdown: String) -> [String] {
        markdown.split(separator: "\n", omittingEmptySubsequences: false)
            .split { $0.allSatisfy(\.isWhitespace) }
            .map { $0.joined(separator: "\n") }
    }

    private static func block(_ chunk: String) -> Block {
        if chunk.hasPrefix(">") { return sidebar(chunk) }
        if chunk.hasPrefix("|") { return table(chunk) }
        let level = chunk.prefix { $0 == "#" }.count
        if level > 0 {
            return .heading(level: level, text: chunk.dropFirst(level).trimmingCharacters(in: .whitespaces))
        }
        return .paragraph(chunk.replacingOccurrences(of: "\n", with: " "))
    }

    private static func sidebar(_ chunk: String) -> Block {
        let lines = chunk.split(separator: "\n").map { $0.drop { $0 == ">" }.drop { $0 == " " } }
        return .sidebar(chunks(of: lines.joined(separator: "\n")).map(block))
    }

    /// The second line only parts the header from the rows.
    private static func table(_ chunk: String) -> Block {
        let lines = chunk.split(separator: "\n").map { line in
            line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        return .table(Table(header: lines.first ?? [], rows: Array(lines.dropFirst(2))))
    }
}

/// The rulebooks' sections on the subsystems: a folder per game, with a file per kind.
public struct RulesLibrary: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// The kind's section of the game's GM Core; nil when its text isn't there.
    public func page(for kind: SubsystemKind, in game: Game) -> RulesPage? {
        let file = directory.appending(path: "\(game.rulesFolder)/\(kind.rawValue).md")
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        return RulesPage(markdown: text)
    }
}

private extension Game {
    var rulesFolder: String {
        switch self {
        case .pathfinder: "pathfinder"
        case .starfinder: "starfinder"
        }
    }
}
