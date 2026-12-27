import Foundation

/// Event descriptions as text the app can draw itself. Handles the small
/// amount of HTML that scrapers and the web editor produce, and drops the rest.
public struct TextBlock: Hashable, Sendable {
    public enum Kind: Hashable, Sendable { case paragraph, heading, listItem }

    public struct Run: Hashable, Sendable {
        public internal(set) var text: String
        public let isBold: Bool
        public let isItalic: Bool
        public let link: URL?
    }

    public let kind: Kind
    public let runs: [Run]

    public var text: String { runs.map(\.text).joined() }

    public static func parse(html: String) -> [TextBlock] {
        var parser = HTMLParser(html)
        return parser.parse()
    }
}

private struct HTMLParser {
    private static let blockTags: Set<String> = [
        "p", "div", "section", "article", "ul", "ol", "li", "table", "tr", "blockquote", "hr",
        "h1", "h2", "h3", "h4", "h5", "h6",
    ]
    private static let entities = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "ndash": "–",
        "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "hellip": "…",
        "bull": "•", "eacute": "é", "copy": "©", "reg": "®", "trade": "™",
    ]

    private let html: String
    /// Plain text, whose line breaks matter. In HTML they are just spaces.
    private let keepsNewlines: Bool
    private var blocks: [TextBlock] = []
    private var runs: [TextBlock.Run] = []
    /// The last character added, or nil at the start of a block.
    private var last: Character?
    private var kind = TextBlock.Kind.paragraph
    private var bold = 0
    private var italic = 0
    private var link: URL?

    init(_ html: String) {
        self.html = html
        keepsNewlines = html.range(of: #"</?(p|br|div|li|h[1-6])\b"#, options: [.regularExpression, .caseInsensitive]) == nil
    }

    mutating func parse() -> [TextBlock] {
        var rest = html[...]
        while let next = rest.firstIndex(of: "<") {
            add(rest[..<next])
            rest = rest[next...]
            if rest.hasPrefix("<!--") {
                rest = rest.range(of: "-->").map { rest[$0.upperBound...] } ?? ""
                continue
            }
            let inside = rest.dropFirst()
            guard let first = inside.first, first.isLetter || first == "/" || first == "!",
                  let close = inside.firstIndex(of: ">")
            else {
                add("<")  // Not a tag, as in "ages < 12".
                rest = inside
                continue
            }
            let tag = inside[..<close]
            rest = inside[inside.index(after: close)...]
            let name = handle(tag)
            if name == "script" || name == "style" {
                rest = rest.range(of: "</\(name)", options: .caseInsensitive).map { rest[$0.lowerBound...] } ?? ""
            }
        }
        add(rest)
        endBlock()
        return blocks
    }

    /// Returns the name of an opening tag, or "" for a closing one.
    private mutating func handle(_ tag: Substring) -> String {
        let isClosing = tag.first == "/"
        let name = tag.drop { $0 == "/" }.prefix { $0.isLetter || $0.isNumber }.lowercased()
        switch name {
        case "br":
            addBreak()
        case "b", "strong":
            bold = max(0, bold + (isClosing ? -1 : 1))
        case "i", "em":
            italic = max(0, italic + (isClosing ? -1 : 1))
        case "a":
            link = isClosing ? nil : Self.link(in: tag)
        case _ where Self.blockTags.contains(name):
            // A list item often wraps its text in a paragraph.
            if name == "p", kind == .listItem, !isClosing, last == nil { break }
            endBlock()
            if !isClosing {
                kind = name == "li" ? .listItem : name.first == "h" && name != "hr" ? .heading : .paragraph
            }
        default:
            break
        }
        return isClosing ? "" : name
    }

    private static func link(in tag: Substring) -> URL? {
        guard let match = tag.firstMatch(of: /(?i)\shref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))/) else { return nil }
        let address = match.1 ?? match.2 ?? match.3 ?? ""
        guard let url = URL(string: decode(address).trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https", "mailto", "tel"].contains(url.scheme?.lowercased())
        else { return nil }
        return url
    }

    private mutating func add(_ raw: Substring) {
        var run = ""
        for character in Self.decode(raw) {
            if character.isNewline, keepsNewlines {
                append(run)
                run = ""
                endBlock()
            } else if character.isWhitespace {
                if let last, !last.isWhitespace {
                    run.append(" ")
                    self.last = " "
                }
            } else {
                run.append(character)
                last = character
            }
        }
        append(run)
    }

    private mutating func addBreak() {
        guard last != nil else { return }
        append("\n")
        last = "\n"
    }

    private mutating func append(_ text: String) {
        guard !text.isEmpty else { return }
        runs.append(.init(text: text, isBold: bold > 0, isItalic: italic > 0, link: link))
    }

    private mutating func endBlock() {
        while let end = runs.last?.text.last, end.isWhitespace {
            runs[runs.count - 1].text.removeLast()
            if runs[runs.count - 1].text.isEmpty { runs.removeLast() }
        }
        if !runs.isEmpty { blocks.append(TextBlock(kind: kind, runs: runs)) }
        runs = []
        last = nil
        kind = .paragraph
    }

    private static func decode(_ text: Substring) -> String {
        guard text.contains("&") else { return String(text) }
        return String(text).replacing(/&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/) { match -> String in
            let name = match.1
            if let known = entities[String(name)] { return known }
            let code = name.hasPrefix("#x") || name.hasPrefix("#X")
                ? UInt32(name.dropFirst(2), radix: 16)
                : name.hasPrefix("#") ? UInt32(name.dropFirst()) : nil
            return code.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? String(match.0)
        }
    }
}
