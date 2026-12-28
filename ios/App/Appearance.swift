import SwiftUI

enum Appearance: String, CaseIterable {
    static let key = "appearance"

    case system, light, dark

    var name: String {
        switch self {
        case .system: "Same as iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
