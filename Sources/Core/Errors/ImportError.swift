import Foundation

/// Errors that can occur during the chat import process.
///
/// All importers throw `ImportError` instances. This keeps the
/// protocol surface clean and avoids platform-specific error types
/// leaking into Core.
public enum ImportError: Error, LocalizedError, Sendable {
    /// The given URL is not a valid backup source for this importer.
    case invalidSource(URL)

    /// A required file or directory is missing from the backup.
    case missingResource(String)

    /// The backup data is corrupted or in an unexpected format.
    case malformedData(String)

    /// The backup format is recognized but its version is not supported.
    case unsupportedFormat(String)

    /// The backup format version is not supported by this importer.
    case unsupportedVersion(String)

    /// Decryption key could not be discovered or derived.
    case decryptionKeyNotFound(String)

    /// Decryption failed (wrong key, unsupported cipher, etc.).
    case decryptionFailed(String)

    /// No importer was found that can handle the given source.
    case noImporterAvailable(URL)

    /// A general I/O error occurred.
    case ioError(Error)

    /// The importer does not support this platform.
    case unsupportedPlatform(String)

    public var errorDescription: String? {
        switch self {
        case .invalidSource(let url):
            return "Invalid backup source: \(url.path)"
        case .missingResource(let name):
            return "Missing required resource: \(name)"
        case .malformedData(let detail):
            return "Malformed backup data: \(detail)"
        case .unsupportedFormat(let detail):
            return "Unsupported backup format: \(detail)"
        case .unsupportedVersion(let detail):
            return "Unsupported backup version: \(detail)"
        case .decryptionKeyNotFound(let detail):
            return "Decryption key not found: \(detail)"
        case .decryptionFailed(let detail):
            return "Decryption failed: \(detail)"
        case .noImporterAvailable(let url):
            return "No importer available for: \(url.path)"
        case .ioError(let error):
            return "I/O error: \(error.localizedDescription)"
        case .unsupportedPlatform(let detail):
            return "Unsupported platform: \(detail)"
        }
    }
}
