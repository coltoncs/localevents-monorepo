import Nuke
import NukeUI
import SwiftUI

/// An event photo that fills the space it's given. Decorative, so VoiceOver
/// skips it.
struct EventImage: View {
    let url: URL
    /// Photos are shrunk to about this width in points before being kept in memory.
    let width: CGFloat

    var body: some View {
        Color.clear
            .overlay {
                LazyImage(url: url) { state in
                    if let image = state.image {
                        image.resizable().scaledToFill()
                    } else {
                        Theme.line
                    }
                }
                .processors([ImageProcessors.Resize(width: width)])
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
