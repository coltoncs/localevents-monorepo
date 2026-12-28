import ClerkKit
import ClerkKitUI
import SwiftUI

struct ProfileView: View {
    @Environment(AppModel.self) private var app
    /// Missing when the build has no Clerk key.
    @Environment(Clerk.self) private var clerk: Clerk?
    @State private var isSigningIn = false
    @State private var signOutFailed = false

    var body: some View {
        NavigationStack {
            content.navigationTitle("Profile")
        }
        .sheet(isPresented: $isSigningIn) { AuthView() }
        .alert("Couldn't sign out", isPresented: $signOutFailed) {} message: {
            Text("Check your connection and try again.")
        }
    }

    @ViewBuilder private var content: some View {
        if clerk == nil {
            ContentUnavailableView(
                "Sign-in isn't available", systemImage: "person.crop.circle.badge.xmark",
                description: Text("This build has no Clerk key. See ios/README.md."))
        } else {
            switch app.account {
            case .signedOut:
                ContentUnavailableView {
                    Label("You're signed out", systemImage: "person.crop.circle")
                } description: {
                    Text("Sign in to save events and sync them with 919events.com.")
                } actions: {
                    Button("Sign in") { isSigningIn = true }
                        .buttonStyle(.primary)
                }
            case .loading:
                ProgressView()
            case .signedIn(let user):
                List {
                    Section("Account") {
                        if let username = user.username { LabeledContent("Username", value: username) }
                        if let email = user.email { LabeledContent("Email", value: email) }
                    }
                    signOutButton
                }
                .font(.brand(.body))
            case .failed(let message):
                VStack {
                    RetryView(title: "Couldn't load your account", message: message) {
                        await app.syncAccount(isSignedIn: clerk?.user != nil)
                    }
                    // A rejected session can only be fixed by signing in again.
                    signOutButton.padding()
                }
            }
        }
    }

    private var signOutButton: some View {
        Button("Sign out", role: .destructive) {
            Task {
                do { try await clerk?.auth.signOut() } catch { signOutFailed = true }
            }
        }
    }
}
