import ClerkKit
import ClerkKitUI
import EventsCore
import StoreKit
import SwiftUI

/// Saves or unsaves an event. Signed out, it asks to sign in first and then
/// completes the save.
struct SaveButton: View {
    let event: Event
    @Environment(AppModel.self) private var app
    @Environment(Clerk.self) private var clerk: Clerk?
    @Environment(\.requestReview) private var requestReview
    @State private var isSigningIn = false
    @State private var problem: String?

    var body: some View {
        let isSaved = app.saved.contains(event.id)
        Button(isSaved ? "Saved" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
            if app.isSignedIn {
                Task {
                    do {
                        try await app.saved.toggle(event)
                        await askForRating()
                    } catch { problem = message(for: error) }
                }
            } else if clerk != nil {
                app.eventToSave = event
                isSigningIn = true
            }
        }
        // Set here because icon-only label styles can drop it.
        .accessibilityLabel(isSaved ? "Saved" : "Save")
        .accessibilityAddTraits(isSaved ? .isSelected : [])
        // Says which event, when moving through a list with VoiceOver.
        .accessibilityHint(event.title)
        .sensoryFeedback(.selection, trigger: isSaved)
        .sheet(isPresented: $isSigningIn) {
            // Closed without signing in.
            if clerk?.user == nil { app.eventToSave = nil }
        } content: {
            AuthView()
        }
        .closesForLinks($isSigningIn)
        .alert("Couldn't change your saved events", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private func askForRating() async {
        guard app.saved.contains(event.id), !AppEnvironment.isStubbed, app.shouldAskForRating() else { return }
        // Lets them see that the save worked first.
        try? await Task.sleep(for: .seconds(2))
        requestReview()
    }

    private func message(for error: any Error) -> String {
        if case APIError.status(404, _) = error { return "This event is no longer listed." }
        return error.userMessage
    }
}
