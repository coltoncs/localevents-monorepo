import ClerkKit
import ClerkKitUI
import SwiftUI

struct SignInPrompt: View {
    let title: String
    let icon: String
    @Environment(Clerk.self) private var clerk: Clerk?
    @State private var isSigningIn = false

    var body: some View {
        if clerk == nil {
            ContentUnavailableView(
                "Sign-in isn't available", systemImage: "person.crop.circle.badge.xmark",
                description: Text("This build has no Clerk key. See ios/README.md."))
        } else {
            ContentUnavailableView {
                Label(title, systemImage: icon)
            } description: {
                Text("Sign in to save events and sync them with 919events.com.")
            } actions: {
                Button("Sign in") { isSigningIn = true }
                    .buttonStyle(.primary)
            }
            .sheet(isPresented: $isSigningIn) { AuthView() }
            .closesForLinks($isSigningIn)
        }
    }
}
