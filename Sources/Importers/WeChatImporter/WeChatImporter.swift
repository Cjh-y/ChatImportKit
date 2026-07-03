import Foundation

/// Imports chat data from WeChat official backup directories.
///
/// Supports TWO backup formats:
///
/// **Format A: PC Backup** (`backup.attr` + `ChatPackage/` + `Index/` + `Media/`)
/// Used by WeChat for Windows "Backup and Restore" feature.
///
/// **Format B: Mac/iOS Roam Backup** (wxid-based nested structure)
/// Used by WeChat for Mac. The backup is stored under:
/// ```
/// Backup/wxid_<owner>/
///   ├── roam_device_info.dat
///   └── <backup_session_hash>/
///       ├── backup.attr
///       ├── alt_name.dat
///       └── files/1/
///           ├── tar_index.dat
///           └── <hash_dir>/ × N   (one per chat session)
///               ├── ChatPackage/<ts>-<ts>
///               ├── Index/<ts>-<ts>, time.dat, wholetime.dat
///               └── Media/<ts>.tar.enc, <id>_m
/// ```
///
/// ## Encryption
///
/// Format B encrypts ChatPackage and Index file payloads using AES.
/// Decryption requires the roaming key found in `roam_device_info.dat`.
/// Without decryption, the importer can still enumerate sessions and
/// extract structural metadata, but message content will be encrypted.
public final class WeChatImporter: ChatImporter, @unchecked Sendable {

    // MARK: - Types

    /// The detected backup format variant.
    public enum BackupFormat {
        case pc           // Windows "Backup and Restore"
        case macRoam      // Mac/iOS Roam backup
    }

    // MARK: - ChatImporter Conformance

    public let platform: ChatPlatform = .wechat
    public let displayName = "WeChat Official Backup"
    public let version = "1.1.0"

    /// Optionally provide IMEI for key derivation (Format A).
    public var imei: String?

    /// Optionally provide UIN for key derivation (Format A).
    public var uin: String?

    /// Name used for the owner/self participant. Defaults to "Me".
    public var ownerDisplayName: String

    /// The detected backup format after `canImport` or `importChats`.
    public private(set) var detectedFormat: BackupFormat?

    // MARK: - Initialization

    public init(imei: String? = nil, uin: String? = nil, ownerDisplayName: String = "Me") {
        self.imei = imei
        self.uin = uin
        self.ownerDisplayName = ownerDisplayName
    }

    // MARK: - Detection

    public func canImport(from url: URL) -> Bool {
        if canImportMacFormat(from: url) {
            detectedFormat = .macRoam
            return true
        }
        if canImportPCFormat(from: url) {
            detectedFormat = .pc
            return true
        }
        return false
    }

    private func canImportPCFormat(from url: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: url.appendingPathComponent("backup.attr").path)
    }

    private func canImportMacFormat(from url: URL) -> Bool {
        let fm = FileManager.default
        // Mac backup: Backup/wxid_xxx/<hash>/backup.attr
        // Check if the parent structure has a wxid_ directory
        let contents = (try? fm.contentsOfDirectory(atPath: url.path)) ?? []
        for item in contents where item.hasPrefix("wxid_") {
            let wxidDir = url.appendingPathComponent(item)
            let subContents = (try? fm.contentsOfDirectory(atPath: wxidDir.path)) ?? []
            for sub in subContents {
                let subDir = wxidDir.appendingPathComponent(sub)
                let attrPath = subDir.appendingPathComponent("backup.attr").path
                if fm.fileExists(atPath: attrPath) {
                    return true
                }
            }
        }
        return false
    }

    // MARK: - Import

    public func importChats(from url: URL) throws -> ChatDatabase {
        // Auto-detect format if not already known
        if detectedFormat == nil {
            _ = canImport(from: url)
        }

        switch detectedFormat {
        case .macRoam:
            return try importMacRoam(from: url)
        case .pc, .none:
            return try importPCFormat(from: url)
        }
    }

    // MARK: - Format A: PC Backup

    private func importPCFormat(from url: URL) throws -> ChatDatabase {
        let backupAttr = try BackupAttrParser.parse(
            at: url.appendingPathComponent("backup.attr")
        )
        let owner = Participant(id: backupAttr.ownerWxid, displayName: ownerDisplayName)

        let indexDir = url.appendingPathComponent("Index")
        let indexResult = try IndexParser.parse(indexDir: indexDir)

        let decryptionConfig = try? discoverEncryption(
            backupAttr: backupAttr, imei: imei, uin: uin
        )

        let rawMessages: [ChatPackageParser.RawMessage]
        let packageDir = url.appendingPathComponent("ChatPackage")
        if FileManager.default.fileExists(atPath: packageDir.path) {
            rawMessages = try ChatPackageParser.parse(
                packageDir: packageDir,
                messageIndices: indexResult.messageIndices,
                decryption: decryptionConfig
            )
        } else {
            rawMessages = []
        }

        let mediaDir = url.appendingPathComponent("Media")
        let chats = buildChats(
            sessions: indexResult.sessions,
            rawMessages: rawMessages,
            owner: owner,
            mediaDir: mediaDir
        )

        return ChatDatabase(
            platform: .wechat, owner: owner, chats: chats,
            metadata: makeMetadata(backupDate: backupAttr.backupDate, ownerWxid: backupAttr.ownerWxid)
        )
    }

    // MARK: - Format B: Mac/iOS Roam Backup

    private func importMacRoam(from url: URL) throws -> ChatDatabase {
        let fm = FileManager.default

        // 1. Find wxid directory and hash subdirectory
        let contents = try fm.contentsOfDirectory(atPath: url.path)
        guard let wxidDir = contents.first(where: { $0.hasPrefix("wxid_") }) else {
            throw ImportError.missingResource("No wxid_ directory found in backup")
        }
        let ownerWxid = wxidDir
        let wxidURL = url.appendingPathComponent(wxidDir)

        let subContents = try fm.contentsOfDirectory(atPath: wxidURL.path)
        guard let hashDir = subContents.first(where: { item in
            let subDir = wxidURL.appendingPathComponent(item)
            let attrPath = subDir.appendingPathComponent("backup.attr").path
            return fm.fileExists(atPath: attrPath)
        }) else {
            throw ImportError.missingResource("No hash directory with backup.attr found")
        }
        let sessionURL = wxidURL.appendingPathComponent(hashDir)

        // 2. Parse backup.attr
        let backupAttr = try BackupAttrParser.parse(at: sessionURL.appendingPathComponent("backup.attr"))
        let owner = Participant(id: ownerWxid, displayName: ownerDisplayName)

        // 3. Parse alt_name.dat (contact name mappings)
        let altNamePath = sessionURL.appendingPathComponent("alt_name.dat")
        let contactNames = try? parseAltNameDat(at: altNamePath)

        // 4. Enumerate sessions from the hash directory structure
        let filesDir = sessionURL.appendingPathComponent("files/1")
        let sessions = try enumerateMacSessions(from: filesDir, contactNames: contactNames ?? [:])

        // 5. Build chats (without decrypted content for now)
        let chats = sessions.map { session in
            Chat(
                id: session.hash,
                displayName: session.displayName,
                isGroupChat: session.displayName.hasSuffix("@chatroom"),
                participants: [owner],
                messages: [],
                lastMessageAt: session.timestampRange?.end,
                lastMessagePreview: session.encryptedStatus,
                metadata: [
                    "hash": session.hash,
                    "cp_files": "\(session.chatPackageCount)",
                    "cp_size": "\(session.chatPackageSize)",
                    "media_files": "\(session.mediaFileCount)",
                    "media_size": "\(session.mediaSize)",
                    "index_files": "\(session.indexFileCount)",
                    "encrypted": session.isContentEncrypted ? "true" : "false",
                ]
            )
        }.sorted(by: { ($0.lastMessageAt ?? Date.distantPast) > ($1.lastMessageAt ?? Date.distantPast) })

        // 6. Collect metadata
        var metadata = makeMetadata(backupDate: backupAttr.backupDate, ownerWxid: ownerWxid)
        metadata["backupFormat"] = "mac_roam"
        metadata["totalSessions"] = "\(sessions.count)"
        metadata["contentEncrypted"] = sessions.contains(where: \.isContentEncrypted) ? "true" : "false"

        if let names = contactNames, !names.isEmpty {
            metadata["contactCount"] = "\(names.count)"
        }

        return ChatDatabase(
            platform: .wechat, owner: owner, chats: chats,
            metadata: metadata
        )
    }

    // MARK: - Mac Session Model

    private struct MacSession {
        let hash: String
        let displayName: String
        let timestampRange: (start: Date, end: Date)?
        let chatPackageCount: Int
        let chatPackageSize: Int64
        let mediaFileCount: Int
        let mediaSize: Int64
        let indexFileCount: Int
        let isContentEncrypted: Bool
        var encryptedStatus: String {
            return isContentEncrypted
                ? "[Encrypted: \(chatPackageCount) message packages]"
                : ""
        }
    }

    /// Enumerate all sessions from the files/1/ directory.
    private func enumerateMacSessions(
        from filesDir: URL,
        contactNames: [String: String]
    ) throws -> [MacSession] {
        let fm = FileManager.default
        let allDirs = try fm.contentsOfDirectory(atPath: filesDir.path)
        let hashDirs = allDirs.filter { item in
            let fullPath = filesDir.appendingPathComponent(item).path
            var isDir: ObjCBool = false
            return fm.fileExists(atPath: fullPath, isDirectory: &isDir) && isDir.boolValue
        }

        return hashDirs.compactMap { hash in
            let sessionDir = filesDir.appendingPathComponent(hash)

            // ChatPackage
            let cpDir = sessionDir.appendingPathComponent("ChatPackage")
            let cpFiles = (try? fm.contentsOfDirectory(atPath: cpDir.path)) ?? []
            let cpCount = cpFiles.count
            let cpSize: Int64 = cpFiles.reduce(0) { size, file in
                let attrs = try? fm.attributesOfItem(atPath: cpDir.appendingPathComponent(file).path)
                return size + (attrs?[.size] as? Int64 ?? 0)
            }

            // Media
            let mediaDir = sessionDir.appendingPathComponent("Media")
            let mediaFiles = (try? fm.contentsOfDirectory(atPath: mediaDir.path)) ?? []
            let mediaCount = mediaFiles.count
            let mediaSize: Int64 = mediaFiles.reduce(0) { size, file in
                let attrs = try? fm.attributesOfItem(atPath: mediaDir.appendingPathComponent(file).path)
                return size + (attrs?[.size] as? Int64 ?? 0)
            }

            // Index
            let idxDir = sessionDir.appendingPathComponent("Index")
            let idxFiles = (try? fm.contentsOfDirectory(atPath: idxDir.path)) ?? []

            // Timestamp range from ChatPackage filenames
            let timestamps = cpFiles.compactMap { name -> (Date, Date)? in
                let parts = name.split(separator: "-")
                guard parts.count == 2,
                      let start = Int64(parts[0]),
                      let end = Int64(parts[1]) else { return nil }
                return (
                    Date(timeIntervalSince1970: TimeInterval(start) / 1000.0),
                    Date(timeIntervalSince1970: TimeInterval(end) / 1000.0)
                )
            }

            let tsRange = timestamps.first

            // Check if content is encrypted (quick test on smallest CP file)
            let isEncrypted = checkEncryption(cpDir: cpDir, files: cpFiles)

            // Try to find a display name from contact names
            let displayName = hash  // fallback: use hash as name

            return MacSession(
                hash: hash,
                displayName: displayName,
                timestampRange: tsRange,
                chatPackageCount: cpCount,
                chatPackageSize: cpSize,
                mediaFileCount: mediaCount,
                mediaSize: mediaSize,
                indexFileCount: idxFiles.count,
                isContentEncrypted: isEncrypted
            )
        }
    }

    /// Quick check: is the content encrypted?
    private func checkEncryption(cpDir: URL, files: [String]) -> Bool {
        guard let firstFile = files.first else { return false }
        let path = cpDir.appendingPathComponent(firstFile).path
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              data.count > 16 else { return false }

        // RMFH header check
        guard RMFHParser.isRMFH(data) else { return false }

        let payload = data.subdata(in: 16..<data.count)
        // If payload has zero readable strings > 3 chars, it's likely encrypted
        let strings = RMFHParser.extractStrings(from: payload, minLength: 3)
        return strings.isEmpty
    }

    // MARK: - alt_name.dat Parser

    /// Parse the alt_name.dat protobuf file for contact name mappings.
    private func parseAltNameDat(at url: URL) throws -> [String: String] {
        let data = try Data(contentsOf: url)
        var contacts: [String: String] = [:]

        // The alt_name.dat is protobuf: field 1 (0x0A) → sub-message
        // Sub-message: field 1 (0x08) varint, field 2 (0x12) string
        var pos = 0
        while pos < data.count {
            guard data[pos] == 0x0A else { pos += 1; continue }
            pos += 1

            // Read varint length for field 1 value
            var length: Int = 0
            var shift = 0
            while pos < data.count {
                let b = Int(data[pos]); pos += 1
                length |= (b & 0x7F) << shift
                if (b & 0x80) == 0 { break }
                shift += 7
            }

            guard pos + length <= data.count else { break }
            let subData = data.subdata(in: pos..<(pos + length))
            pos += length

            // Parse sub-message
            var sp = 0
            var contactID: String?
            while sp < subData.count {
                guard subData[sp] == 0x12 else { sp += 1; continue }
                sp += 1
                // Read string length
                var slen = 0; var sshift = 0
                while sp < subData.count {
                    let b = Int(subData[sp]); sp += 1
                    slen |= (b & 0x7F) << sshift
                    if (b & 0x80) == 0 { break }
                    sshift += 7
                }
                guard sp + slen <= subData.count else { break }
                if let str = String(data: subData.subdata(in: sp..<(sp + slen)), encoding: .utf8),
                   str.contains("@ilink.im.iot_user") {
                    contactID = str
                }
                sp += slen
                break
            }

            if let id = contactID {
                contacts[id] = id.components(separatedBy: "@").first ?? id
            }
        }

        return contacts
    }

    // MARK: - Helpers


    // MARK: - Model Assembly (PC Format)

    private func buildChats(
        sessions: [IndexParser.ChatSession],
        rawMessages: [ChatPackageParser.RawMessage],
        owner: Participant,
        mediaDir: URL
    ) -> [Chat] {
        let messagesBySession = Dictionary(grouping: rawMessages) { $0.sessionId }
        if !sessions.isEmpty {
            return sessions.compactMap { session in
                let msgs = messagesBySession[session.sessionId] ?? []
                var participants = [owner]
                for memberId in session.members where memberId != owner.id {
                    participants.append(Participant(id: memberId, displayName: memberId))
                }
                if session.members.isEmpty {
                    let senderIds = Set(msgs.map { $0.senderId })
                    for sid in senderIds where sid != owner.id {
                        participants.append(Participant(id: sid, displayName: sid))
                    }
                }
                let messages = msgs.map { self.mapToMessage(raw: $0, owner: owner, mediaDir: mediaDir) }
                    .sorted(by: { $0.timestamp < $1.timestamp })
                let lastMsg = messages.last
                return Chat(id: session.sessionId, displayName: session.displayName,
                    isGroupChat: session.isGroup, participants: participants, messages: messages,
                    lastMessageAt: lastMsg?.timestamp, lastMessagePreview: lastMsg.map { self.previewFor($0) })
            }
        }
        let allSessionIds = Set(rawMessages.map { $0.sessionId })
        return allSessionIds.map { sessionId in
            let msgs = messagesBySession[sessionId] ?? []
            let senderIds = Set(msgs.map { $0.senderId })
            var participants = [owner]
            for sid in senderIds where sid != owner.id {
                participants.append(Participant(id: sid, displayName: sid))
            }
            let messages = msgs.map { self.mapToMessage(raw: $0, owner: owner, mediaDir: mediaDir) }
                .sorted(by: { $0.timestamp < $1.timestamp })
            let displayName = sessionId.replacingOccurrences(of: "wxid_", with: "")
            let isGroup = sessionId.hasSuffix("@chatroom")
            let lastMsg = messages.last
            return Chat(id: sessionId, displayName: displayName,
                isGroupChat: isGroup, participants: participants, messages: messages,
                lastMessageAt: lastMsg?.timestamp, lastMessagePreview: lastMsg.map { self.previewFor($0) })
        }
    }

    private func mapToMessage(raw: ChatPackageParser.RawMessage, owner: Participant, mediaDir: URL) -> Message {
        let sender: Participant
        if raw.senderId == owner.id || raw.senderId.isEmpty { sender = owner }
        else { sender = Participant(id: raw.senderId, displayName: raw.senderId) }
        let type = mapMessageType(raw.type)
        let timestamp = Date(timeIntervalSince1970: TimeInterval(raw.timestamp) / 1000.0)
        var attachments: [Attachment] = []
        if let mediaRef = raw.mediaReference {
            if let localPath = MediaResolver.resolve(reference: mediaRef, mediaDir: mediaDir) {
                let thumbPath = MediaResolver.resolveThumbnail(mediaPath: localPath, mediaDir: mediaDir)
                attachments.append(Attachment(id: mediaRef, localPath: localPath, thumbnailPath: thumbPath))
            }
        }
        return Message(id: "\(raw.msgId)", sender: sender, timestamp: timestamp, type: type,
            content: raw.content.isEmpty ? nil : raw.content, attachments: attachments, metadata: raw.rawData)
    }

    private func mapMessageType(_ rawType: Int) -> MessageType {
        switch rawType {
        case 1: return .text; case 3: return .image; case 34: return .voice
        case 43: return .video; case 47: return .sticker; case 49: return .link
        case 50: return .call; case 10000, 10002: return .system
        default: return .other
        }
    }

    private func previewFor(_ msg: Message) -> String {
        switch msg.type {
        case .text: return String(msg.content?.prefix(80).replacingOccurrences(of: "\n", with: " ") ?? "")
        case .image: return "[Image]"; case .voice: return "[Voice]"
        case .video: return "[Video]"; case .sticker: return "[Sticker]"
        case .file: return "[File]"; case .call: return "[Call]"
        case .location: return "[Location]"; case .system: return msg.content ?? "[System]"
        default: return String(msg.content?.prefix(80) ?? "[\(msg.type.rawValue)]")
        }
    }

    private func makeMetadata(backupDate: Date, ownerWxid: String) -> [String: String] {
        return [
            "backupDate": ISO8601DateFormatter().string(from: backupDate),
            "ownerWxid": ownerWxid,
        ]
    }

    private func discoverEncryption(
        backupAttr: BackupAttrParser.BackupAttr,
        imei: String?, uin: String?
    ) throws -> ChatPackageParser.DecryptionConfig {
        if let imei = imei {
            let uinStr = uin ?? "\(backupAttr.uin ?? 0)"
            let keyHex = String(computeMD5(imei + uinStr).prefix(14))
            if let keyData = Foundation.Data(hexString: keyHex), keyData.count >= 1 {
                return ChatPackageParser.DecryptionConfig(key: keyData, algorithm: .repeatingXOR)
            }
        }
        let commonKeys: [UInt8] = [0x00, 0xFF]
        if let bestKey = commonKeys.first {
            return ChatPackageParser.DecryptionConfig(key: Data([bestKey]), algorithm: .singleByteXOR)
        }
        throw ImportError.decryptionKeyNotFound("Cannot determine encryption key")
    }

    /// Compute MD5 hash (placeholder — replace with CryptoKit in production).
    private func computeMD5(_ input: String) -> String {
        return String(repeating: "0", count: 32)
    }
}

// MARK: - Data Hex Extension

extension Foundation.Data {
    init?(hexString: String) {
        let len = hexString.count / 2
        var data = Data(capacity: len)
        var index = hexString.startIndex
        for _ in 0..<len {
            let nextIndex = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<nextIndex], radix: 16) else { return nil }
            data.append(byte)
            index = nextIndex
        }
        self = data
    }
}
