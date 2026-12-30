import EventsCore
import SwiftUI

/// What the event and venue forms share: sending, errors, thanks, and not
/// losing what was typed to an accidental swipe.
struct DraftSheet<Fields: View>: View {
    let title: String
    let purpose: DraftPurpose
    let canSend: Bool
    let hasChanges: Bool
    /// Shown while something keeps it from being sent.
    var hint: String?
    let send: () async throws -> Void
    @ViewBuilder let fields: Fields

    @Environment(\.dismiss) private var dismiss
    @State private var isSending = false
    @State private var isSent = false
    @State private var isConfirmingDiscard = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            if isSent { thanks } else { form }
        }
        .tint(Theme.link)
        .interactiveDismissDisabled(hasChanges && !isSent)
    }

    private var form: some View {
        Form {
            fields
            Section {
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if let hint, hasChanges { Text(hint) }
                    if let note = purpose.note { Text(note) }
                }
            }
        }
        .font(.brand(.body))
        // Events happen in Eastern time, wherever the phone is.
        .environment(\.calendar, .eastern)
        .environment(\.timeZone, Calendar.eastern.timeZone)
        .disabled(isSending)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .keepsBarWhileScrolling()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    if hasChanges { isConfirmingDiscard = true } else { dismiss() }
                }
                .confirmationDialog(purpose.discard, isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                    Button("Discard", role: .destructive) { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSending {
                    ProgressView()
                } else {
                    Button(purpose.button) { Task { await submit() } }.disabled(!canSend)
                }
            }
        }
        .alert(purpose.failure, isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private var thanks: some View {
        ContentUnavailableView {
            Label(
                purpose == .suggest ? "Thanks for the suggestion" : "Your event is posted",
                systemImage: "checkmark.circle")
        } description: {
            Text(purpose == .suggest ? "We'll review it soon." : "You can change it from My events, in Profile.")
        } actions: {
            Button("Done") { dismiss() }.buttonStyle(.primary)
        }
    }

    private func submit() async {
        isSending = true
        defer { isSending = false }
        do {
            try await send()
            if purpose == .save { dismiss() } else { isSent = true }
        } catch APIError.status(404, _) {
            problem = "This is no longer listed on 919events."
        } catch {
            problem = error.userMessage
        }
    }
}

/// What happens to what was filled in.
enum DraftPurpose {
    /// Someone reviews it first.
    case suggest
    /// It appears right away.
    case post
    /// Changes something right away.
    case save

    var button: String {
        switch self {
        case .suggest: "Send"
        case .post: "Post"
        case .save: "Save"
        }
    }

    var discard: String {
        switch self {
        case .suggest: "Discard this suggestion?"
        case .post: "Discard this event?"
        case .save: "Discard your changes?"
        }
    }

    var failure: String {
        switch self {
        case .suggest: "Couldn't send your suggestion"
        case .post: "Couldn't post your event"
        case .save: "Couldn't save your changes"
        }
    }

    var note: String? {
        switch self {
        case .suggest: "We review every suggestion before it appears on 919events."
        case .post: "It appears on 919events right away."
        case .save: nil
        }
    }
}

extension View {
    /// A folded iPhone Duo hides the bar while scrolling down, and the button
    /// that sends the form with it.
    @ViewBuilder fileprivate func keepsBarWhileScrolling() -> some View {
        #if compiler(>=6.4)  // Missing from older versions of Xcode.
        if #available(iOS 27, *) { toolbarMinimizationBehavior(.never, for: .navigationBar) } else { self }
        #else
        self
        #endif
    }
}
