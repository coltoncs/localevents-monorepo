import SwiftUI
import Testing
@testable import Events919

@MainActor
struct ThemeTests {
    /// Text needs a contrast of 4.5 to 1 to be readable for most people.
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func textIsReadable(style: UIUserInterfaceStyle) {
        let pairs: [(String, Color, Color)] = [
            ("ink on surface", Theme.ink, Theme.surface),
            ("ink on background", Theme.ink, Theme.background),
            ("inkSoft on surface", Theme.inkSoft, Theme.surface),
            ("inkSoft on background", Theme.inkSoft, Theme.background),
            ("link on surface", Theme.link, Theme.surface),
            ("link on background", Theme.link, Theme.background),
            ("onLink on link", Theme.onLink, Theme.link),
            ("onPin on pin", Theme.onPin, Theme.pin),
            ("onFeatured on featured", Theme.onFeatured, Theme.featured),
        ]
        for (name, text, background) in pairs {
            let levels = [luminance(text, style), luminance(background, style)].sorted()
            let contrast = (levels[1] + 0.05) / (levels[0] + 0.05)
            #expect(contrast >= 4.5, "\(name)")
        }
    }

    /// Relative luminance, as defined by WCAG.
    private func luminance(_ color: Color, _ style: UIUserInterfaceStyle) -> CGFloat {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            .getRed(&red, green: &green, blue: &blue, alpha: nil)
        func linear(_ part: CGFloat) -> CGFloat {
            part <= 0.03928 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
