import SwiftUI

/// Marks an event that someone paid to feature.
struct FeaturedBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "star.fill").imageScale(.small).accessibilityHidden(true)
            Text("Featured")
        }
        .font(.brand(.footnote, .bold))
        .foregroundStyle(Theme.onFeatured)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(Theme.featured, in: .capsule)
    }
}
