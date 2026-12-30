import EventsCore
import SwiftUI

/// When to be reminded of saved events, on this iPhone.
struct ReminderPicker: View {
    @Environment(AppModel.self) private var app
    @State private var isShowingNotificationsOff = false

    var body: some View {
        Section {
            Picker("Remind me", selection: Binding { app.reminderLead } set: { choose($0) }) {
                Text("Never").tag(Reminder.Lead?.none)
                ForEach(Reminder.Lead.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
            }
            .notificationsOffAlert(isPresented: $isShowingNotificationsOff)
        } header: {
            Text("Saved events")
        } footer: {
            Text("Events saved on the web or Apple Watch get a reminder the next time you open the app.")
        }
    }

    private func choose(_ lead: Reminder.Lead?) {
        Task {
            if await app.setReminders(lead) == false { isShowingNotificationsOff = true }
        }
    }
}

private extension Reminder.Lead {
    var name: String {
        switch self {
        case .hour: "1 hour before"
        case .threeHours: "3 hours before"
        case .day: "The day before"
        }
    }
}
