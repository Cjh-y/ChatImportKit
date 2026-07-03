import Foundation

/// The chat platform that generated the backup.
///
/// This enum is used for identification and metadata purposes only.
/// No platform-specific logic should ever branch on this value.
/// Instead, each platform has its own dedicated `ChatImporter` implementation.
public enum ChatPlatform: String, Codable, CaseIterable, Sendable {
    case wechat = "wechat"
    case qq = "qq"
    case telegram = "telegram"
    case discord = "discord"
    case whatsapp = "whatsapp"
    case signal = "signal"
    case iMessage = "imessage"
    case unknown = "unknown"
}
