import Foundation

public enum JSON {
    public static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = parseDate(text) else {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: decoder.codingPath, debugDescription: "Not an RFC 3339 date: \(text)"))
            }
            return date
        }
        return decoder
    }

    public static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    /// The server sends zero to six fractional digits, which no built-in ISO
    /// 8601 parser accepts as a set, so the fraction is handled separately.
    static func parseDate(_ text: String) -> Date? {
        guard let dot = text.firstIndex(of: ".") else {
            return try? Date.ISO8601FormatStyle().parse(text)
        }
        let digits = text[text.index(after: dot)...].prefix(while: \.isNumber)
        guard !digits.isEmpty, let fraction = Double("0.\(digits)"),
              let whole = try? Date.ISO8601FormatStyle().parse("\(text[..<dot])\(text[digits.endIndex...])")
        else { return nil }
        return whole.addingTimeInterval(fraction)
    }
}
