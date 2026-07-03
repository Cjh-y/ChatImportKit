import Foundation

/// A single chat conversation.
///
/// May be a 1-on-1 chat or a group chat.
public struct Chat: Codable, Sendable, Identifiable {
    /// Platform-specific chat identifier.
    public let id: String

    /// Display name of the chat.
    /// For 1-on-1 chats this is the other person's name.
    /// For group chats this is the group name.
    public let displayName: String

    /// Whether this is a group chat.
    public let isGroupChat: Bool

    /// All participants in this chat.
    public let participants: [Participant]

    /// Messages in chronological order.
    public let messages: [Message]

    /// When the chat was created (if known).
    public let createdAt: Date?

    /// Timestamp of the most recent message, for sorting/display.
    public let lastMessageAt: Date?

    /// A short preview of the most recent message content.
    public let lastMessagePreview: String?

    /// Additional platform metadata.
    public let metadata: [String: String]

    public init(
        id: String,
        displayName: String,
        isGroupChat: Bool,
        participants: [Participant],
        messages: [Message],
        createdAt: Date? = nil,
        lastMessageAt: Date? = nil,
        lastMessagePreview: String? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.displayName = displayName
        self.isGroupChat = isGroupChat
        self.participants = participants
        self.messages = messages
        self.createdAt = createdAt
        self.lastMessageAt = lastMessageAt
        self.lastMessagePreview = lastMessagePreview
        self.metadata = metadata
    }
}
