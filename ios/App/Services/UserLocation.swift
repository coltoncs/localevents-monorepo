import CoreLocation
import EventsCore

enum UserLocation {
    enum Failure: Error {
        case denied, unavailable
    }

    /// Where the phone is now. Asks for permission the first time.
    static func current() async throws(Failure) -> Coordinate {
        let search = Task { try await firstLocation() }
        let timeout = Task {
            try await Task.sleep(for: .seconds(20))
            search.cancel()
        }
        defer { timeout.cancel() }
        do {
            return try await search.value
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
