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

/// A pill that's easy to hit: at least 44 points tall, including the space around it.
struct PillButton: View {
    let text: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Pill(text: text, isSelected: isSelected)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pill")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
