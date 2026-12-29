import SwiftUI

extension View {
    /// Keeps a page of text or settings from stretching across a wide screen
    /// such as an iPad. Goes on the list or scroll view, so its edges scroll too.
    func readableWidth() -> some View { modifier(ReadableWidth()) }
}

private struct ReadableWidth: ViewModifier {
    @State private var margin: CGFloat?

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .onGeometryChange(for: CGFloat?.self) { proxy in
                let side = (proxy.size.width - 700) / 2
                return side > 20 ? side : nil  // Otherwise the usual margins.
            } action: { margin = $0 }
    }
}
