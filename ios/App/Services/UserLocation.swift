import CoreLocation
import EventsCore

enum UserLocation {
    enum Failure: Error {
        case denied, unavailable, outsideTheTriangle

        var title: String {
            switch self {
            case .denied: "Location is off"
            case .unavailable: "Couldn't find your location"
            case .outsideTheTriangle: "You're outside the Triangle"
            }
        }

        var message: String {
            switch self {
            case .denied: "To see events near you, allow location for 919events in Settings."
            case .unavailable: "Try again in a moment."
            case .outsideTheTriangle: "919events covers the Raleigh, Durham and Chapel Hill area."
            }
        }
    }

    /// Where the phone is now, if that's somewhere the app covers. Asks for
    /// permission the first time.
    static func current() async throws(Failure) -> Coordinate {
        let search = Task { try await firstLocation() }
        let timeout = Task {
            try await Task.sleep(for: .seconds(20))
            search.cancel()
        }
        defer { timeout.cancel() }
        do {
            let place = try await search.value
            guard Triangle.everywhere.center.miles(to: place) <= 50 else { throw Failure.outsideTheTriangle }
            return place
        } catch let failure as Failure {
            throw failure
        } catch {
            throw .unavailable
        }
    }

    private static func firstLocation() async throws -> Coordinate {
        // Permission lasts as long as the session does.
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        for try await update in CLLocationUpdate.liveUpdates() {
            if let location = update.location {
                return Coordinate(
                    latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            }
            if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                throw Failure.denied
            }
        }
        throw Failure.unavailable
    }
}
