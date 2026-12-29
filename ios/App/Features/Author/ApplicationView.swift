import EventsCore
import SwiftUI

/// Applies to post events, or shows how the application is going.
struct ApplicationView: View {
    private enum Phase {
        case loading, form, failed(String), sent(AuthorApplication)
    }

    @Environment(AppModel.self) private var app
    @State private var phase = Phase.loading
    @State private var form = ApplicationForm()
    @State private var isSending = false
    @State private var problem: String?

    var body: some View {
        Group {
            if app.user?.canPostEvents == true {
                ContentUnavailableView(
                    "You can post events", systemImage: "checkmark.circle",
                    description: Text("Tap the plus on Discover, or open My events in Profile."))
            } else {
                switch phase {
                case .loading: ProgressView()
                case .form: fields
                case .sent(let application): status(application)
                case .failed(let message):
                    RetryView(title: "Couldn't load your application", message: message) { await load() }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Post events")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var fields: some View {
        SwiftUI.Form {
            Section {
                TextField("Full name", text: $form.name).textContentType(.name)
                TextField("Email", text: $form.email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("About you")
            } footer: {
                Text("Approved authors can post, edit and delete their own events. We review every application.")
            }
            Section {
                TextField("Your experience with local events", text: $form.experience, axis: .vertical).lineLimit(3...)
            } header: {
                Text("Experience")
            } footer: {
                Text("A venue, job or event you're part of is enough.")
            }
            Section("Bio") { TextField("Optional", text: $form.bio, axis: .vertical).lineLimit(3...) }
        }
        .font(.brand(.body))
        .readableWidth()
        .disabled(isSending)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSending {
                    ProgressView()
                } else {
                    Button("Send") { Task { await send() } }.disabled(!form.canSend)
                }
            }
        }
        .alert("Couldn't send your application", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private func status(_ application: AuthorApplication) -> some View {
        let (title, icon) = switch application.status {
        case .pending: ("We're reviewing your application", "hourglass")
        // Until the account's new role arrives.
        case .approved: ("Your application is approved", "checkmark.circle")
        case .rejected: ("Your application wasn't approved", "xmark.circle")
        }
        return ContentUnavailableView {
            Label(title, systemImage: icon)
        } description: {
            Text("Sent on \(application.submittedAt.formatted(date: .long, time: .omitted)).")
            if let notes = application.reviewNotes, !notes.isEmpty { Text(notes) }
        } actions: {
            if application.status == .rejected { Link("Contact us", destination: Support.page) }
        }
    }

    private func load() async {
        do {
            let application = try await app.api.authorApplication()
            if application?.status == .approved { try await app.refreshUser() }
            if let application {
                phase = .sent(application)
            } else if case .form = phase {
                // Keeps what was typed.
            } else {
                form = ApplicationForm(email: app.user?.email ?? "")
                phase = .form
            }
        } catch {
            if !Task.isCancelled { phase = .failed(error.userMessage) }
        }
    }

    private func send() async {
        isSending = true
        defer { isSending = false }
        do {
            phase = .sent(try await app.api.apply(form))
        } catch APIError.status(409, _) {
            // Already sent, perhaps on the website.
            await load()
        } catch {
            problem = error.userMessage
        }
    }
}
