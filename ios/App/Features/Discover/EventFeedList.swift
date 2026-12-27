import EventsCore
import SwiftUI

/// A feed's cards, which load the next page as the end comes into view.
/// Goes inside a lazy stack.
struct EventFeedList: View {
    let feed: EventFeed

    var body: some View {
        ForEach(feed.events) { event in
            NavigationLink(value: Route.event(event)) { EventCard(event: event) }
                .buttonStyle(.plain)
        }
        if let error = feed.nextPageError {
            VStack(spacing: 10) {
                Text(error)
                    .font(.brand(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                Button("Load more") { Task { await feed.loadMore() } }
            }
            .padding()
        } else if feed.hasMore {
            ProgressView()
                .padding()
                .task { await feed.loadMore() }
                // A new identity after each page, so the task runs again even
                // if the spinner never left the screen.
                .id(feed.events.count)
        }
    }
}
