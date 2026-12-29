import EventsCore
import SwiftUI

/// The weekly email and notification about events in the person's area.
struct DigestSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var settings: NotificationSettings?
    @State private var loadProblem: String?
    @State private var saveProblem: String?
    @State private var isSaving = false
    @State private var isShowingNotificationsOff = false

    let onSaved: () -> Void

    var body: some View {
        Group {
            if let settings {
                form(Binding { self.settings ?? settings } set: { self.settings = $0 })
            } else if let loadProblem {
                RetryView(title: "Couldn't load your settings", message: loadProblem) { await load() }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Weekly digest")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(settings == nil || isSaving)
            }
        }
        .task { if settings == nil { await load() } }
        .notificationsOffAlert(isPresented: $isShowingNotificationsOff)
    }

    private func form(_ settings: Binding<NotificationSettings>) -> some View {
        Form {
            Section {
                Toggle("Email", isOn: settings.emailEnabled)
                    .disabled(!canEmail && !settings.wrappedValue.emailEnabled)
                if let isPushOn = settings.wrappedValue.pushEnabled {
                    Toggle("Notification", isOn: Binding { isPushOn } set: { setPush($0) })
                        .disabled(!hasArea && !isPushOn)
                }
            } footer: {
                Text(explanation)
            }
            if settings.wrappedValue.emailEnabled {
                Section("Email") {
                    Picker("Events", selection: settings.digestFormat) {
                        Text("Grouped by day").tag(NotificationSettings.DigestFormat.daily)
                        Text("One list").tag(NotificationSettings.DigestFormat.bulk)
                    }
                    Picker("Style", selection: settings.emailStyle) {
                        Text("Detailed, with images").tag(NotificationSettings.EmailStyle.detailed)
                        Text("Compact").tag(NotificationSettings.EmailStyle.compact)
                    }
                }
            }
            if settings.wrappedValue.emailEnabled || settings.wrappedValue.pushEnabled == true {
                Section {
                    ForEach(EventCategory.all, id: \.self) { category in
                        let isOn = settings.wrappedValue.preferredCategories.contains(category)
                        Toggle(category, isOn: Binding { isOn } set: { isOn in
                            settings.wrappedValue.preferredCategories.removeAll { $0 == category }
                            if isOn { settings.wrappedValue.preferredCategories.append(category) }
                        })
                        .disabled(!isOn && settings.wrappedValue.preferredCategories.count >= 3)
                    }
                } header: {
                    Text("Put these first")
                } footer: {
                    Text("Choose up to three.")
                }
            }
            if let saveProblem {
                Text(saveProblem).foregroundStyle(.red)
            }
        }
        .font(.brand(.body))
        .readableWidth()
    }

    // The server refuses to turn the digest on without these.
    private var hasArea: Bool { app.user?.homeArea != nil }
    private var canEmail: Bool { hasArea && app.user?.email != nil }

    private var explanation: String {
        guard hasArea else { return "Choose your area first." }
        guard let email = app.user?.email else {
            return "Events in your area, every Friday morning. Your account has no address to email."
        }
        return "Events in your area, every Friday morning. Emails go to \(email)."
    }

    /// Asks for permission as soon as it's turned on, not on saving.
    private func setPush(_ isOn: Bool) {
        settings?.pushEnabled = isOn
        guard isOn else { return }
        Task {
            if await !app.allowNotifications() {
                settings?.pushEnabled = false
                isShowingNotificationsOff = true
            }
        }
    }

    private func load() async {
        loadProblem = nil
        do {
            settings = try await app.api.notificationSettings()
        } catch {
            if !Task.isCancelled { loadProblem = error.userMessage }
        }
    }

    private func save() async {
        guard let settings else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            self.settings = try await app.api.update(settings)
            onSaved()
        } catch {
            saveProblem = error.userMessage
        }
    }
}
