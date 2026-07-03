import Foundation

/// A person who participates in a chat conversation.
public struct Participant: Codable, Sendable, Identifiable {
    /// Unique identifier for this participant within the platform.
    public let id: String

    /// Display name (nickname or contact name).
    public let displayName: String

    /// URL to the participant's avatar / profile picture.
    /// May be a file:// URL for local backups, or https:// for cloud-sourced data.
    public let avatarURL: String?

    /// Any additional metadata the platform might have.
    /// Examples: phone number, bio, status, role, custom title.
    public let metadata: [String: String]

    public init(
        id: String,
        displayName: String,
        avatarURL: String? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.metadata = metadata
    }
}
