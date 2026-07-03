import Foundation

/// The current schema version of `ChatDatabase`.
///
/// Increment this when the data model changes in a way that
/// would break downstream consumers. Consumers should check
/// `schemaVersion` before decoding to handle format migrations.
public let ChatImportKitSchemaVersion = 1

/// The top-level container for imported chat data.
///
/// This is the final output of any `ChatImporter`. It contains
/// all chats, participants, messages, and metadata from a single
/// platform backup in a unified format.
///
/// ## JSON Stability
///
/// The `schemaVersion` field allows consumers to detect the format
/// version and apply migrations if needed. Any backwards-incompatible
/// change to the model MUST bump `ChatImportKitSchemaVersion`.
///
/// ## Consumers
///
/// Consumers (like ChatMemoir) should only ever work with this
/// struct and its child types, never with platform-specific types.
public struct ChatDatabase: Codable, Sendable {
    /// Schema version for JSON compatibility.
    /// Consumers can use this to detect and migrate old formats.
    public let schemaVersion: Int

    /// Which platform this data came from.
    public let platform: ChatPlatform

    /// The primary user — the person whose backup this is.
    /// This is "me" in the chat context.
    public let owner: Participant

    /// All imported chat conversations.
    public let chats: [Chat]

    /// When the import was performed.
    public let importedAt: Date

    /// Version of ChatImportKit used for the import.
    public let importerVersion: String

    /// Additional metadata (e.g. backup device info, original backup date).
    public let metadata: [String: String]

    public init(
        platform: ChatPlatform,
        owner: Participant,
        chats: [Chat],
        importedAt: Date = Date(),
        importerVersion: String = "1.0.0",
        metadata: [String: String] = [:]
    ) {
        self.schemaVersion = ChatImportKitSchemaVersion
        self.platform = platform
        self.owner = owner
        self.chats = chats
        self.importedAt = importedAt
        self.importerVersion = importerVersion
        self.metadata = metadata
    }

    /// Export the entire database as JSON.
    public func toJSON(pretty: Bool = true) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty
            ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            : [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(self)
        return String(data: data, encoding: .utf8)!
    }
}
