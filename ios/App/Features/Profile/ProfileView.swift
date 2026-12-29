import ClerkKit
import ClerkKitUI
import EventsCore
import SwiftUI

struct ProfileView: View {
    private enum Page: Hashable {
        case area, digest, myEvents, application
    }

    @Environment(AppModel.self) private var app
    /// Missing when the build has no Clerk key.
    @Environment(Clerk.self) private var clerk: Clerk?
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @State private var path = NavigationPath()
    @State private var isEditingAccount = false
    @State private var isConfirmingDeletion = false
    @State private var isDeleting = false
    @State private var deletionProblem: String?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                account
                if app.isSignedIn { ReminderPicker() }
                Section("App") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    Link("Contact us", destination: Support.page)
                    Link("Privacy policy", destination: URL(string: "https://919events.com/privacy")!)
                    Link("Terms", destination: URL(string: "https://919events.com/terms")!)
                    LabeledContent("Version", value: AppEnvironment.version)
                }
                if app.isSignedIn { leaving }
            }
            .font(.brand(.body))
            .readableWidth()
            .navigationTitle("Profile")
            .eventDestinations(api: app.api)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .area: LocationSettingsView(area: app.user?.homeArea) { path = .init() }
                case .digest: DigestSettingsView { path = .init() }
                case .myEvents: MyEventsView(api: app.api)
                case .application: ApplicationView()
                }
            }
        }
        .sheet(isPresented: $isEditingAccount, onDismiss: finishEditing) { UserProfileView() }
        .closesForLinks($isEditingAccount)
    }

    @ViewBuilder private var account: some View {
        switch app.account {
        case .signedOut:
            SignInPrompt(title: "You're signed out", icon: "person.crop.circle")
        case .loading:
            ProgressView().frame(maxWidth: .infinity)
        case .signedIn(let user):
            Section("Account") {
                if let username = user.username { LabeledContent("Username", value: username) }
                if let email = user.email { LabeledContent("Email", value: email) }
                if clerk != nil { Button("Edit account") { isEditingAccount = true } }
            }
            Section("Events for you") {
                NavigationLink(value: Page.area) {
                    LabeledContent("Your area", value: areaSummary(user.homeArea))
                }
                NavigationLink("Weekly digest", value: Page.digest)
            }
            Section("Your events") {
                if user.canPostEvents {
                    NavigationLink("My events", value: Page.myEvents)
                } else {
                    NavigationLink("Apply to post events", value: Page.application)
                }
            }
        case .failed(let message):
            RetryView(title: "Couldn't load your account", message: message) { await app.retryAccount() }
        }
    }

    private func areaSummary(_ area: SearchArea?) -> String {
        guard let area else { return "Not set" }
        let city = Triangle.cities.first { $0.center.miles(to: area.center) < 0.5 }
        return "\(city?.name ?? "Custom"), \(Int(area.radiusMiles)) miles"
    }

    private var leaving: some View {
        Section {
            Button("Sign out") { Task { await signOut() } }
            Button("Delete account", role: .destructive) { isConfirmingDeletion = true }
                .disabled(isDeleting)
                .confirmationDialog(
                    "Delete your account?", isPresented: $isConfirmingDeletion, titleVisibility: .visible
                ) {
                    Button("Delete account", role: .destructive) { Task { await deleteAccount() } }
                } message: {
                    Text("This permanently deletes your account, saved events and settings, here and on 919events.com. Events you posted stay up without your name.")
                }
                .alert("Couldn't delete your account", isPresented: .constant(deletionProblem != nil)) {
                    Button("OK") { deletionProblem = nil }
                } message: { Text(deletionProblem ?? "") }
        }
    }

    /// Clerk's screens can change the account, sign out of it, or delete it.
    private func finishEditing() {
        if clerk?.user == nil {
            app.forgetAccount()
        } else {
            // The old details stay until the next launch if this fails.
            Task { try? await app.refreshUser() }
        }
    }

    /// Clerk ends the session on the phone even if it can't reach its server.
    private func signOut() async {
        await app.removeDevice()
        try? await clerk?.auth.signOut()
        app.forgetAccount()
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await app.deleteAccount()
            try? await clerk?.auth.signOut()
        } catch {
            deletionProblem = error.userMessage
        }
    }
}
