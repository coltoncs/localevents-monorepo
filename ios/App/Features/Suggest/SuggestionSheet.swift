import EventsCore
import SwiftUI

/// What suggestion forms share: sending, errors, thanks, and not losing what
/// was typed to an accidental swipe.
struct SuggestionSheet<Fields: View>: View {
    let title: String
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
                    Text("We review every suggestion before it appears on 919events.")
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
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    if hasChanges { isConfirmingDiscard = true } else { dismiss() }
                }
                .confirmationDialog("Discard this suggestion?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                    Button("Discard", role: .destructive) { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSending {
                    ProgressView()
                } else {
                    Button("Send") { Task { await submit() } }.disabled(!canSend)
                }
            }
        }
        .alert("Couldn't send your suggestion", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private var thanks: some View {
        ContentUnavailableView {
            Label("Thanks for the suggestion", systemImage: "checkmark.circle")
        } description: {
            Text("We'll review it soon.")
        } actions: {
            Button("Done") { dismiss() }.buttonStyle(.primary)
        }
    }

    private func submit() async {
        isSending = true
        defer { isSending = false }
        do {
            try await send()
            isSent = true
        } catch APIError.status(404, _) {
            problem = "This is no longer listed on 919events."
        } catch {
            problem = error.userMessage
        }
    }
}
