import EventsCore
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Picks an event's photo and uploads it right away. The system's picker
/// needs no permission, and the app only sees the photo that was chosen.
struct PhotoField: View {
    @Binding var url: String?
    @Binding var isUploading: Bool
    let api: APIClient

    @State private var item: PhotosPickerItem?
    @State private var problem: String?

    var body: some View {
        if isUploading {
            HStack(spacing: 10) {
                ProgressView()
                Text("Uploading…").foregroundStyle(Theme.inkSoft)
            }
        } else if let url = url.flatMap(URL.init(string:)) {
            EventImage(url: url, width: 440)
                .frame(height: 180)
                .clipShape(.rect(cornerRadius: 12))
        }
        let label = url == nil ? "Choose a photo" : "Change the photo"
        PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .current) {
            Label(label, systemImage: "photo")
        }
        .disabled(isUploading)
        // Not a task of the row's, which would stop when it's scrolled away.
        .onChange(of: item) { Task { await upload() } }
        if url != nil, !isUploading {
            Button("Remove the photo", systemImage: "trash", role: .destructive) { url = nil }
        }
        if let problem { Text(problem).foregroundStyle(.red) }
    }

    private func upload() async {
        guard let item else { return }
        problem = nil
        isUploading = true
        defer { isUploading = false }
        do {
            guard let original = try await item.loadTransferable(type: Data.self),
                  let jpeg = await Self.prepare(original)
            else {
                problem = "That photo couldn't be opened. Try another one."
                self.item = nil
                return
            }
            url = try await api.upload(jpeg: jpeg)
        } catch {
            problem = error.userMessage
        }
        // So that the same photo can be chosen again.
        self.item = nil
    }

    /// Shrinks it, and makes it a JPEG because browsers can't show the
    /// iPhone's own format. This also leaves out where the photo was taken.
    nonisolated static func prepare(_ data: Data) async -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2000,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        let jpeg = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            jpeg, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? jpeg as Data : nil
    }
}
