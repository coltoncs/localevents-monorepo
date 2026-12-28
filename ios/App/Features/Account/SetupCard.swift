import EventsCore
import SwiftUI

/// Asks someone new to choose their area and offers the digest. A card, not a
/// screen in the way, so it can be ignored.
struct SetupCard: View {
    @Environment(AppModel.self) private var app
    /// Per account, by server ID.
    @AppStorage("setupSkippedFor") private var skippedFor = ""
    @State private var isSettingUp = false

    var body: some View {
        // Stays while the sheet is open: choosing an area would otherwise
        // remove the card, and the sheet with it, before the digest step.
        if let user = app.user, isSettingUp || (user.homeArea == nil && skippedFor != user.id) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Where should we look?")
                    .font(.brand(.headline, .bold))
                    .foregroundStyle(Theme.ink)
                Text("Choose your area to see what's on nearby.")
                    .font(.brand(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
                HStack(spacing: 16) {
                    Button("Choose area") { isSettingUp = true }
                        .buttonStyle(.primary)
                    Button("Not now") { skippedFor = user.id }
                        .font(.brand(.subheadline, .medium))
                        .foregroundStyle(Theme.link)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
            .padding(.horizontal)
            .sheet(isPresented: $isSettingUp) { SetupSheet() }
            .closesForLinks($isSettingUp)
        }
    }
}

private struct SetupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isChoosingDigest = false

    var body: some View {
        NavigationStack {
            LocationSettingsView(area: nil) { isChoosingDigest = true }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
                .navigationDestination(isPresented: $isChoosingDigest) {
                    DigestSettingsView { dismiss() }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Skip") { dismiss() } }
                        }
                        .navigationBarBackButtonHidden()
                }
        }
        .tint(Theme.link)
    }
}
