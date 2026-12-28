import EventsCore
import SwiftUI

/// The weekly email of events in the person's area.
struct DigestSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var settings: NotificationSettings?
    @State private var loadProblem: String?
    @State private var saveProblem: String?
    @State private var isSaving = false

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
    }

    private func form(_ settings: Binding<NotificationSettings>) -> some View {
        Form {
            Section {
                Toggle("Email me a weekly digest", isOn: settings.emailEnabled)
                    .disabled(missingRequirement != nil && !settings.wrappedValue.emailEnabled)
            } footer: {
                Text(missingRequirement ?? "Every Friday morning, events in your area. Sent to \(app.user?.email ?? "you").")
            }
            if settings.wrappedValue.emailEnabled {
                Section {
                    Picker("Events", selection: settings.digestFormat) {
                        Text("Grouped by day").tag(NotificationSettings.DigestFormat.daily)
                        Text("One list").tag(NotificationSettings.DigestFormat.bulk)
                    }
                    Picker("Style", selection: settings.emailStyle) {
                        Text("Detailed, with images").tag(NotificationSettings.EmailStyle.detailed)
                        Text("Compact").tag(NotificationSettings.EmailStyle.compact)
                    }
                }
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
    }

    /// The server refuses to turn the digest on without these.
    private var missingRequirement: String? {
        if app.user?.email == nil { return "Your account has no email address." }
        if app.user?.homeArea == nil { return "Choose your area first." }
        return nil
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
