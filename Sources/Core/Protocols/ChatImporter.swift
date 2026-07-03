import Foundation

/// The unified protocol that every platform importer must implement.
///
/// ## Design Principle
///
/// - New platforms are added by creating a new struct/class that
///   conforms to this protocol — nothing else changes.
/// - Core code never branches on `platform` or any platform-specific
///   type. It only calls methods on the protocol.
///
/// ## Usage
///
/// ```swift
/// let registry = ImporterRegistry()
/// if let importer = registry.findImporter(for: backupURL) {
///     let db = try importer.importChats(from: backupURL)
///     print(try db.toJSON())
/// }
/// ```
public protocol ChatImporter: AnyObject, Sendable {
    /// The platform this importer handles.
    var platform: ChatPlatform { get }

    /// A human-readable name for this importer (e.g. "WeChat Official Backup").
    var displayName: String { get }

    /// The version of this importer.
    var version: String { get }

    /// Check whether the importer can handle the given directory/file.
    ///
    /// This should do lightweight detection (e.g. check for the presence
    /// of expected files like `backup.attr` or `msg.db`).
    /// It should NOT start the actual import process.
    func canImport(from url: URL) -> Bool

    /// Import all chat data from the given source.
    ///
    /// - Parameter url: The root directory of the backup or a specific
    ///   backup file, depending on the platform.
    /// - Returns: A fully populated `ChatDatabase` in unified format.
    /// - Throws: `ImportError` if the import fails for any reason.
    func importChats(from url: URL) throws -> ChatDatabase
}

// MARK: - Importer Registry

/// A registry that discovers and manages available `ChatImporter` implementations.
///
/// Use `ImporterRegistry` to auto-detect which importer to use for a given
/// backup directory. Register importers once at app startup, then call
/// `findImporter(for:)` whenever you need to import.
///
/// ## Example
///
/// ```swift
/// let registry = ImporterRegistry()
/// registry.register(WeChatImporter())
/// registry.register(QQImporter())     // future
/// registry.register(TelegramImporter()) // future
///
/// if let importer = registry.findImporter(for: someURL) {
///     let db = try importer.importChats(from: someURL)
/// }
/// ```
public final class ImporterRegistry: @unchecked Sendable {
    private var importers: [ChatImporter] = []
    private let lock = NSLock()

    public init() {}

    /// All registered importers.
    public var allImporters: [ChatImporter] {
        lock.lock()
        defer { lock.unlock() }
        return importers
    }

    /// Register a new importer. Thread-safe.
    public func register(_ importer: ChatImporter) {
        lock.lock()
        defer { lock.unlock() }
        // Avoid duplicates by platform
        importers.removeAll { $0.platform == importer.platform }
        importers.append(importer)
    }

    /// Unregister an importer by its platform.
    public func unregister(platform: ChatPlatform) {
        lock.lock()
        defer { lock.unlock() }
        importers.removeAll { $0.platform == platform }
    }

    /// Find the first registered importer that can handle the given URL.
    /// Returns `nil` if no importer matches.
    public func findImporter(for url: URL) -> ChatImporter? {
        lock.lock()
        defer { lock.unlock() }
        return importers.first { $0.canImport(from: url) }
    }

    /// Get the importer for a specific platform, if registered.
    public func importer(for platform: ChatPlatform) -> ChatImporter? {
        lock.lock()
        defer { lock.unlock() }
        return importers.first { $0.platform == platform }
    }
}
