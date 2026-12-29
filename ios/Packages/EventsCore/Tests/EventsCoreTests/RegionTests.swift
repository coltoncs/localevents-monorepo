import Testing
@testable import EventsCore

struct RegionTests {
    @Test func triangleCoversItsCities() {
        for city in Triangle.cities {
            #expect(Triangle.everywhere.center.miles(to: city.center) < Triangle.everywhere.radiusMiles)
        }
    }

    @Test func distance() {
        // Raleigh to Durham is about 21 miles in a straight line.
        #expect(abs(Triangle.cities[0].center.miles(to: Triangle.cities[1].center) - 20.8) < 0.5)
    }

    @Test func radiusChoicesIncludeTheCurrentOne() {
        #expect(SearchArea.radiusChoices(including: 10) == [5, 10, 15, 20, 25, 50, 100])
        #expect(SearchArea.radiusChoices(including: 30) == [5, 10, 15, 20, 25, 30, 50, 100])
    }

    @Test func fallsBackToTheTriangle() {
        let richmond = Coordinate(latitude: 37.5407, longitude: -77.436)
        #expect(Triangle.area(near: nil) == Triangle.everywhere)
        #expect(Triangle.area(near: richmond) == Triangle.everywhere)

        let durham = Triangle.cities[1].center
        #expect(Triangle.area(near: durham).center == durham)
    }
}
