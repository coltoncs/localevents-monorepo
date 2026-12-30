import EventsCore
import Foundation
import Observation

@MainActor @Observable
final class WatchModel {
    enum Screen { case saved, today }

    enum Route: Hashable {
        case event(Event)
        case linkedEvent(id: String)
    }

    let api: APIClient
    let saved: SavedEvents
    let today: EventFeed
    /// Where Today looks: the area set in the iPhone app, or all of the Triangle.
    private(set) var area = Triangle.everywhere

    var screen = Screen.saved
    var savedPath: [Route] = []

    private var userID: String?

    init(api: APIClient, savedFile: URL?) {
        self.api = api
        saved = SavedEvents(api: api, file: savedFile)
        today = EventFeed(api: api)
    }

    var isSignedIn: Bool { userID != nil }

    func syncAccount(userID: String?) async {
        guard let userID else {
            // Signing out happens on the iPhone. What was saved shouldn't stay
            // on the watch or its face.
            if self.userID != nil { saved.erase() }
            self.userID = nil
            area = Triangle.everywhere
            return
        }
        await refreshSaved(userID: userID)
        // Keeps the last area if this fails.
        if let user = try? await api.me(), userID == self.userID { area = user.homeArea ?? Triangle.everywhere }
    }

    func refreshSaved(userID: String) async {
        self.userID = userID
        saved.open(for: userID)
        await saved.refresh()
    }

    /// For coming back to the app.
    func refresh() async {
        async let saved: Void = saved.refresh()
        async let today: Void = today.reload()
        _ = await (saved, today)
    }

    func loadToday() async {
        var query = EventQuery(area: area)
        query.dates = .today
        await today.show(query)
    }

    func open(_ link: DeepLink) {
        switch link {
        case .event(let id):
            screen = .saved
            savedPath = [.linkedEvent(id: id)]
        // The weekly notification covers more days than the watch does.
        case .week: screen = .today
        case .venue: break
        }
    }
}
