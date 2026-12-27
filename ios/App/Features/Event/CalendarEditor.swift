import EventKitUI
import EventsCore
import SwiftUI

/// The system's "New Event" screen, filled in. It runs outside the app, so it
/// needs no calendar permission.
struct CalendarEditor: UIViewControllerRepresentable {
    let event: Event

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let controller = EKEventEditViewController()
        let store = EKEventStore()
        controller.eventStore = store
        controller.event = entry(in: store)
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    private func entry(in store: EKEventStore) -> EKEvent {
        let entry = EKEvent(eventStore: store)
        let dates = event.calendarDates()
        entry.title = event.title
        entry.isAllDay = event.isAllDay
        entry.startDate = dates.start
        entry.endDate = dates.end
        if !event.isAllDay { entry.timeZone = Calendar.eastern.timeZone }
        entry.location = [event.venueName, event.fullAddress].compactMap { $0 }.joined(separator: ", ")
        entry.url = event.webURL
        entry.notes = event.ticketURL.map { "Tickets: \($0)" }
        return entry
    }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        nonisolated func eventEditViewController(
            _ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction
        ) {
            MainActor.assumeIsolated { controller.dismiss(animated: true) }
        }
    }
}
