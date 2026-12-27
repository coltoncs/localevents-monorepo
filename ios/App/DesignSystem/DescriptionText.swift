import EventsCore
import SwiftUI

/// An HTML description, drawn as native text.
struct DescriptionText: View {
    private let blocks: [TextBlock]

    init(html: String) {
        blocks = TextBlock.parse(html: html)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(blocks.indices, id: \.self) { index in
                let block = blocks[index]
                switch block.kind {
                case .heading:
                    Text(block.attributed)
                        .font(.brand(.headline, .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                case .listItem:
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").accessibilityHidden(true)
                        Text(block.attributed)
                    }
                case .paragraph:
                    Text(block.attributed)
                }
            }
        }
        .font(.brand(.body))
        .foregroundStyle(Theme.inkSoft)
        .tint(Theme.link)
        .textSelection(.enabled)
    }
}

extension TextBlock {
    fileprivate var attributed: AttributedString {
        runs.reduce(into: AttributedString()) { result, run in
            var text = AttributedString(run.text)
            var intent: InlinePresentationIntent = []
            if run.isBold { intent.insert(.stronglyEmphasized) }
            if run.isItalic { intent.insert(.emphasized) }
            if !intent.isEmpty { text.inlinePresentationIntent = intent }
            if let link = run.link { text.link = link }
            result += text
        }
    }
}
