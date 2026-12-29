import SwiftUI

/// Colors from the web's `frontend/src/styles.css`.
enum Theme {
    static let ink = Color(light: 0x07070C, dark: 0xF5F5FA)
    static let inkSoft = Color(light: 0x4A4A58, dark: 0x9A9AB0)
    /// A touch darker than the web's 0066FF, so small text is readable on `background`.
    static let link = Color(light: 0x0062F5, dark: 0x00F0FF)
    /// Text on a `link`-colored background.
    static let onLink = Color(light: 0xFFFFFF, dark: 0x050810)
    static let background = Color(light: 0xF2F2F5, dark: 0x050508)
    static let surface = Color(light: 0xFFFFFF, dark: 0x0C0C14)
    /// The web map's pins, from `mapUtils.ts`.
    static let pin = Color(light: 0x4F46E5, dark: 0x00F0FF)
    static let onPin = Color(light: 0xFFFFFF, dark: 0x03242B)
    static let pinStroke = Color(light: 0xFFFFFF, dark: 0x032026).opacity(0.8)
    /// The circle around the area being searched, also from `mapUtils.ts`.
    static let searchArea = Color(light: 0x4F46E5, dark: 0x60D7CF)
    /// The web's label for events someone paid to feature.
    static let featured = Color(light: 0xFEF3C6, dark: 0xFEF3C6)
    static let onFeatured = Color(light: 0x973C00, dark: 0x973C00)
    static let line = Color(light: 0x07070C, dark: 0x00F0FF).opacity(0.16)
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    fileprivate convenience init(hex: UInt32) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Space Grotesk at the system's sizes, so it follows Dynamic Type.
enum BrandFont: String, CaseIterable {
    case regular = "SpaceGrotesk-Regular"
    case medium = "SpaceGrotesk-Medium"
    case bold = "SpaceGrotesk-Bold"
}

extension Font {
    static func brand(_ style: UIFont.TextStyle, _ font: BrandFont = .regular) -> Font {
        let standard = UITraitCollection(preferredContentSizeCategory: .large)
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: standard).pointSize
        return .custom(font.rawValue, size: size, relativeTo: TextStyle(style))
    }
}

extension Font.TextStyle {
    fileprivate init(_ style: UIFont.TextStyle) {
        self = switch style {
        case .largeTitle: .largeTitle
        case .title1: .title
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption1: .caption
        case .caption2: .caption2
        default: .body
        }
    }
}
