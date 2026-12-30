import Foundation

/// Where saved events are kept, for reading offline and for the watch face.
enum SavedFile {
    static let url = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: "group.com.919events.app")?
        .appending(path: "saved.json")
}
