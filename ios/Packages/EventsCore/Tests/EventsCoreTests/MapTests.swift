import Foundation
import Testing
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EventsCore

struct MapViewportTests {
    private let raleigh = Triangle.cities[0].center

    /// A phone-shaped screen, `miles` wide and twice as tall.
    private func viewport(_ center: Coordinate, miles: Double) -> MapViewport {
        MapViewport(center: center, latitudeDelta: miles * 2 / 69, longitudeDelta: miles / 56)
    }

    @Test func zoomFitsTheArea() {
        #expect(abs(Triangle.everywhere.mapZoom(width: 402, height: 874) - 7.91) < 0.01)
        let half = SearchArea(name: "", center: Triangle.everywhere.center, radiusMiles: 15)
        #expect(abs(half.mapZoom(width: 402, height: 874)
            - Triangle.everywhere.mapZoom(width: 402, height: 874) - 1) < 0.001)
    }

    /// The smallest and largest iPhones, then iPhone Duo closed, open and turned.
    @Test(arguments: [(375.0, 667.0), (402, 874), (440, 956), (466, 678), (951, 669), (669, 951)])
    func fittedAreaNeedsNoSearch(width: Double, height: Double) {
        let area = Triangle.everywhere
        let zoom = area.mapZoom(width: width, height: height)
        let milesPerPoint = 40_075_017 * cos(area.center.latitude * .pi / 180) / 512 / exp2(zoom) / 1609.34
        #expect(area.radiusMiles * 2 / milesPerPoint < min(width, height))
        let shown = MapViewport(
            center: area.center, latitudeDelta: height * milesPerPoint / 69.09,
            longitudeDelta: width * milesPerPoint / 69.09 / cos(area.center.latitude * .pi / 180))
        #expect(!shown.needsSearch(after: area, isCapped: false))
    }

    @Test func outlineIsARingAtTheRadius() {
        let area = Triangle.everywhere
        let ring = area.outline()
        #expect(ring.count == 65 && ring.first == ring.last)
        #expect(ring.allSatisfy { abs(area.center.miles(to: $0) - area.radiusMiles) < 0.1 })
    }

    @Test func searchReachesTheCorners() {
        // Half of 10 by 20 miles: the corner is about 11.2 miles away.
        #expect(abs(viewport(raleigh, miles: 10).searchArea.radiusMiles - 11.2) < 0.2)
        #expect(viewport(raleigh, miles: 500).searchArea.radiusMiles == 50)
        #expect(viewport(raleigh, miles: 0.01).searchArea.radiusMiles == 1)
    }

    @Test func offersSearchOnlyWhenUseful() {
        let everywhere = Triangle.everywhere
        // The starting view, and zooming in within it.
        #expect(!viewport(everywhere.center, miles: 60).needsSearch(after: everywhere, isCapped: false))
        #expect(!viewport(raleigh, miles: 5).needsSearch(after: everywhere, isCapped: false))
        #expect(viewport(raleigh, miles: 5).needsSearch(after: everywhere, isCapped: true))

        let raleighOnly = viewport(raleigh, miles: 5).searchArea
        #expect(!viewport(raleigh, miles: 5).needsSearch(after: raleighOnly, isCapped: true))
        #expect(viewport(Triangle.cities[1].center, miles: 5).needsSearch(after: raleighOnly, isCapped: false))
        #expect(viewport(raleigh, miles: 60).needsSearch(after: raleighOnly, isCapped: false))
    }

    @Test func farAwayIsStillSearchableAtTheLargestSize() {
        let first = viewport(raleigh, miles: 200)
        let second = viewport(.init(latitude: 40, longitude: -78), miles: 200)
        #expect(second.needsSearch(after: first.searchArea, isCapped: false))
        // Already as wide as a search goes, so repeating it finds nothing new.
        #expect(!first.needsSearch(after: first.searchArea, isCapped: false))
    }
}

@MainActor
struct MapFeedTests {
    private func body(_ changes: [[String: Any]]) throws -> Data {
        let events = try changes.enumerated().map { index, change in
            var json = try JSONSerialization.jsonObject(with: fixture("event_full")) as! [String: Any]
            json["ID"] = "e\(index)"
            return json.merging(change) { $1 }
        }
        return try JSONSerialization.data(withJSONObject: ["events": events])
    }

    @Test func leavesOutPastAndUnlocatedEvents() async throws {
        let server = StubServer(body: try body([
            ["StartTime": "2099-06-12T23:45:00Z"],
            [:],
            ["StartTime": "2020-01-01T00:00:00Z", "EndTime": "2020-01-01T01:00:00Z"],
            ["Latitude": 0, "Longitude": 0],
        ]))
        let feed = MapFeed(api: server.client())
        await feed.show(EventQuery(area: Triangle.everywhere))
        #expect(feed.phase == .loaded && !feed.isCapped)
        #expect(feed.events.map(\.id) == ["e1", "e0"])
    }

    @Test func noticesTheServersLimit() async throws {
        let server = StubServer(body: try body(Array(repeating: [:], count: 500)))
        let feed = MapFeed(api: server.client())
        await feed.show(EventQuery(area: Triangle.everywhere))
        #expect(feed.isCapped)
    }

    @Test func fallsBackOnlyWhenEmptyAndFarAway() async throws {
        let durham = EventQuery(area: Triangle.cities[1])
        let charlotte = EventQuery(area: SearchArea(
            name: "Map area", center: .init(latitude: 35.227, longitude: -80.843), radiusMiles: 20))
        let empty = MapFeed(api: StubServer(body: try body([])).client())
        #expect(!empty.shouldFallBack)
        await empty.show(charlotte)
        #expect(empty.shouldFallBack)
        await empty.show(durham)
        #expect(!empty.shouldFallBack)

        let found = MapFeed(api: StubServer(body: try body([[:]])).client())
        await found.show(charlotte)
        #expect(!found.shouldFallBack)
        let offline = MapFeed(api: StubServer(status: 500).client())
        await offline.show(charlotte)
        #expect(!offline.shouldFallBack)
        #expect(Triangle.covers(Triangle.raleigh.center))
    }

    @Test func failure() async {
        let feed = MapFeed(api: StubServer(status: 500).client())
        await feed.show(EventQuery(area: Triangle.everywhere))
        #expect(feed.phase == .failed("Something went wrong. Try again in a moment."))
    }
}
