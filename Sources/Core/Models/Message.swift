import Foundation

/// A single message in a chat conversation.
///
/// This is a platform-independent representation. Each importer
/// is responsible for mapping its native message shape into this struct.
public struct Message: Codable, Sendable, Identifiable {
    /// Stable identifier assigned by the importer.
    public let id: String

    /// Who sent this message.
    public let sender: Participant

    /// When the message was sent.
    public let timestamp: Date

    /// The type of message.
    public let type: MessageType

    /// Text content (for text messages, or captions on media).
    public let content: String?

    /// Attachments (images, videos, files, etc.).
    public let attachments: [Attachment]

    /// Whether this message was recalled/revoked.
    public let isRecalled: Bool

    /// Whether this message was deleted.
    public let isDeleted: Bool

    /// Whether this message has been edited after original send.
    public let isEdited: Bool

    /// When the message was last edited, if applicable.
    public let editedAt: Date?

    /// If this message is a reply to another, the ID of the original message.
    public let replyToMessageID: String?

    /// If this message was forwarded from another chat or user.
    /// Contains the original sender's display name or chat name.
    public let forwardedFrom: String?

    /// User IDs mentioned (@) in this message, if the platform supports it.
    public let mentionedUserIDs: [String]

    /// For system messages, a structured kind identifier
    /// (e.g. "member_join", "member_leave", "chat_rename", "pin").
    /// Empty for non-system messages.
    public let systemMessageKind: String?

    /// Additional platform-specific metadata.
    public let metadata: [String: String]

    public init(
        id: String,
        sender: Participant,
        timestamp: Date,
        type: MessageType,
        content: String? = nil,
        attachments: [Attachment] = [],
        isRecalled: Bool = false,
        isDeleted: Bool = false,
        isEdited: Bool = false,
        editedAt: Date? = nil,
        replyToMessageID: String? = nil,
        forwardedFrom: String? = nil,
        mentionedUserIDs: [String] = [],
        systemMessageKind: String? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.sender = sender
        self.timestamp = timestamp
        self.type = type
        self.content = content
        self.attachments = attachments
        self.isRecalled = isRecalled
        self.isDeleted = isDeleted
        self.isEdited = isEdited
        self.editedAt = editedAt
        self.replyToMessageID = replyToMessageID
        self.forwardedFrom = forwardedFrom
        self.mentionedUserIDs = mentionedUserIDs
        self.systemMessageKind = systemMessageKind
        self.metadata = metadata
    }
}
