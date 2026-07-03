import Foundation

/// The type of a message, platform-independent.
///
/// Each importer maps its platform-specific message types
/// into this unified enum. Platform-specific types that have no
/// cross-platform equivalent (e.g. WeChat red envelopes, QQ gifts)
/// should map to `.other` and carry their specificity in `Message.metadata`.
public enum MessageType: String, Codable, CaseIterable, Sendable {
    case text = "text"
    case image = "image"
    case voice = "voice"
    case video = "video"
    case file = "file"
    case sticker = "sticker"
    case link = "link"
    case location = "location"
    case contact = "contact"
    /// Voice or video call (Telegram, Discord, WhatsApp, Signal, WeChat).
    case call = "call"
    /// Poll / survey message (Telegram, WhatsApp, Discord).
    case poll = "poll"
    /// System notification (member join/leave, chat rename, pin, etc.).
    case system = "system"
    /// Mixed-content message containing multiple sub-types.
    case mixed = "mixed"
    /// Anything not covered above. Inspect `Message.metadata` for platform details.
    case other = "other"
}
