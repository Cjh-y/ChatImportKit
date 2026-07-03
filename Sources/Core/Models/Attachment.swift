import Foundation

/// A media attachment associated with a message.
///
/// Does not contain the file data itself -- only metadata and
/// a local path reference if the attachment was found in the backup.
public struct Attachment: Codable, Sendable, Identifiable {
    public let id: String

    /// Original file name, if available.
    public let fileName: String?

    /// MIME type of the attachment (e.g. "image/jpeg").
    public let mimeType: String?

    /// File size in bytes.
    public let fileSize: Int64?

    /// Local file path within the backup (if media was extracted).
    /// This path is relative to the backup root.
    public let localPath: String?

    /// Optional thumbnail path for images/videos.
    public let thumbnailPath: String?

    /// Duration in seconds, for voice/video messages.
    public let duration: TimeInterval?

    /// Image/video dimensions.
    public let width: Int?
    public let height: Int?

    /// Platform-specific metadata.
    public let metadata: [String: String]

    public init(
        id: String,
        fileName: String? = nil,
        mimeType: String? = nil,
        fileSize: Int64? = nil,
        localPath: String? = nil,
        thumbnailPath: String? = nil,
        duration: TimeInterval? = nil,
        width: Int? = nil,
        height: Int? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.fileName = fileName
        self.mimeType = mimeType
        self.fileSize = fileSize
        self.localPath = localPath
        self.thumbnailPath = thumbnailPath
        self.duration = duration
        self.width = width
        self.height = height
        self.metadata = metadata
    }
}
