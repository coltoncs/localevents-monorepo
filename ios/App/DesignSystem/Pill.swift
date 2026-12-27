import SwiftUI

struct Pill: View {
    let text: String
    var isSelected = false

    var body: some View {
        Text(text)
            .font(.brand(.subheadline, .medium))
            .foregroundStyle(isSelected ? Theme.onLink : Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? Theme.link : Theme.surface, in: .capsule)
            .overlay { Capsule().strokeBorder(isSelected ? .clear : Theme.line) }
    }
}
