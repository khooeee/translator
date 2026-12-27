import Foundation

extension URL {
    var nameWithoutExtension: String {
        deletingPathExtension().lastPathComponent
    }

    /// When the file was last written, if it can be read.
    var modificationDate: Date? {
        try? resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
