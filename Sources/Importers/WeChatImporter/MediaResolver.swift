import Foundation

/// Resolves media file references from WeChat backup messages
/// to actual files in the `Media/` directory.
///
/// WeChat stores media files using hash-based naming (MD5 or similar).
/// The message content or metadata contains a hash reference that
/// maps to a file in one of the Media subdirectories:
///
/// ```
/// Media/
/// ├── Image/
/// │   └── <hash>.jpg
/// ├── Video/
/// │   └── <hash>.mp4
/// ├── Voice/
/// │   └── <hash>.amr
/// ├── File/
/// │   └── <hash>.<ext>
/// └── Thumb/
///     └── <hash>_thumb.jpg
/// ```
enum MediaResolver {

    // MARK: - Public API

    /// Resolve a media reference to a local file path, if the file exists.
    ///
    /// - Parameters:
    ///   - reference: A media reference string (hash, filename, or path fragment).
    ///   - mediaDir: The `Media/` directory URL.
    /// - Returns: A relative path to the media file within the backup,
    ///   or nil if the file was not found.
    static func resolve(
        reference: String,
        mediaDir: URL
    ) -> String? {
        // Common media subdirectories in WeChat backups (in search order)
        let subdirs = [
            "Image", "Video", "Voice", "File",
            "Img", "Video", "voice", "file",
            "Thumb", "thumb",
        ]

        // Common file extensions
        let extensions = [
            "jpg", "jpeg", "png", "gif", "webp",
            "mp4", "mov", "avi",
            "amr", "silk", "mp3", "wav",
            "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx",
            "zip", "rar",
        ]

        // Strategy 1: Reference is a full filename (e.g., "abc123.jpg")
        for subdir in subdirs {
            let fileURL = mediaDir
                .appendingPathComponent(subdir)
                .appendingPathComponent(reference)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                return "Media/\(subdir)/\(reference)"
            }
        }

        // Strategy 2: Reference is a hash without extension — try all extensions
        for subdir in subdirs {
            for ext in extensions {
                let filename = "\(reference).\(ext)"
                let fileURL = mediaDir
                    .appendingPathComponent(subdir)
                    .appendingPathComponent(filename)
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    return "Media/\(subdir)/\(filename)"
                }
            }
        }

        // Strategy 3: Reference contains a path fragment
        for subdir in subdirs {
            let dirURL = mediaDir.appendingPathComponent(subdir)
            if let contents = try? FileManager.default.contentsOfDirectory(
                atPath: dirURL.path
            ) {
                for filename in contents {
                    if filename.contains(reference) {
                        return "Media/\(subdir)/\(filename)"
                    }
                }
            }
        }

        return nil
    }

    /// Resolve a thumbnail for a given media file.
    ///
    /// - Parameters:
    ///   - mediaPath: The resolved media path (e.g. "Media/Image/abc.jpg").
    ///   - mediaDir: The `Media/` directory URL.
    /// - Returns: A path to the thumbnail, or nil.
    static func resolveThumbnail(
        mediaPath: String,
        mediaDir: URL
    ) -> String? {
        // WeChat thumbnails are often named: <hash>_thumb.jpg or th_<hash>.jpg
        let filename = (mediaPath as NSString).lastPathComponent
        let basename = (filename as NSString).deletingPathExtension

        let thumbNames = [
            "\(basename)_thumb",
            "th_\(basename)",
            "\(basename)_t",
        ]

        let thumbDirs = ["Thumb", "thumb", "Image"]

        for dir in thumbDirs {
            for name in thumbNames {
                for ext in ["jpg", "jpeg", "png"] {
                    let thumbFile = "\(name).\(ext)"
                    let thumbURL = mediaDir
                        .appendingPathComponent(dir)
                        .appendingPathComponent(thumbFile)
                    if FileManager.default.fileExists(atPath: thumbURL.path) {
                        return "Media/\(dir)/\(thumbFile)"
                    }
                }
            }
        }

        return nil
    }
}
