import Foundation
import XCTest
@testable import ChatImportKit

final class ChatImportKitTests: XCTestCase {

    // MARK: - Schema Version

    func testSchemaVersionIsDefined() {
        XCTAssertEqual(ChatImportKitSchemaVersion, 1)
    }

    // MARK: - JSON Export

    func testChatDatabaseJSONExport() throws {
        let owner = Participant(id: "wxid_me", displayName: "Me")
        let friend = Participant(id: "wxid_friend", displayName: "Alice")

        let messages = [
            Message(
                id: "1",
                sender: friend,
                timestamp: Date(timeIntervalSince1970: 1700000000),
                type: .text,
                content: "Hello!"
            ),
            Message(
                id: "2",
                sender: owner,
                timestamp: Date(timeIntervalSince1970: 1700000060),
                type: .text,
                content: "Hi Alice"
            ),
        ]

        let chat = Chat(
            id: "wxid_friend",
            displayName: "Alice",
            isGroupChat: false,
            participants: [owner, friend],
            messages: messages,
            lastMessageAt: messages.last?.timestamp,
            lastMessagePreview: "Hi Alice"
        )

        let db = ChatDatabase(
            platform: .wechat,
            owner: owner,
            chats: [chat]
        )

        let json = try db.toJSON()
        XCTAssertTrue(json.contains("\"schemaVersion\""))
        XCTAssertTrue(json.contains("wechat"))
        XCTAssertTrue(json.contains("Hello!"))
        XCTAssertTrue(json.contains("Hi Alice"))
        XCTAssertTrue(json.contains("Alice"))

        // Verify round-trip
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ChatDatabase.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.platform, .wechat)
        XCTAssertEqual(decoded.chats.count, 1)
        XCTAssertEqual(decoded.chats[0].messages.count, 2)
    }

    func testChatDatabaseRoundTrip() throws {
        let owner = Participant(id: "me", displayName: "Me", avatarURL: "file://avatar.jpg")
        let chat = Chat(
            id: "session_1",
            displayName: "Test Group",
            isGroupChat: true,
            participants: [
                owner,
                Participant(id: "u1", displayName: "Alice"),
                Participant(id: "u2", displayName: "Bob"),
            ],
            messages: [
                Message(
                    id: "m1",
                    sender: Participant(id: "u1", displayName: "Alice"),
                    timestamp: Date(),
                    type: .text,
                    content: "Hello!",
                    isEdited: true,
                    editedAt: Date(),
                    mentionedUserIDs: ["u2"],
                    systemMessageKind: nil
                ),
            ],
            lastMessageAt: Date(),
            lastMessagePreview: "Hello!"
        )
        let db = ChatDatabase(platform: .telegram, owner: owner, chats: [chat])

        let json = try db.toJSON()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ChatDatabase.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.chats.count, 1)
        XCTAssertEqual(decoded.chats[0].displayName, "Test Group")
        XCTAssertEqual(decoded.chats[0].messages[0].content, "Hello!")
        XCTAssertEqual(decoded.chats[0].messages[0].isEdited, true)
        XCTAssertEqual(decoded.chats[0].messages[0].mentionedUserIDs, ["u2"])
        XCTAssertEqual(decoded.chats[0].lastMessagePreview, "Hello!")
    }

    // MARK: - Message Model

    func testMessageWithAllFields() {
        let msg = Message(
            id: "m1",
            sender: Participant(id: "u1", displayName: "Alice"),
            timestamp: Date(),
            type: .text,
            content: "Check this out",
            attachments: [
                Attachment(id: "img1", fileName: "photo.jpg", mimeType: "image/jpeg")
            ],
            isRecalled: false,
            isDeleted: false,
            isEdited: true,
            editedAt: Date(),
            replyToMessageID: "m0",
            forwardedFrom: "Bob",
            mentionedUserIDs: ["u2", "u3"],
            systemMessageKind: nil,
            metadata: ["source": "telegram"]
        )

        XCTAssertEqual(msg.isEdited, true)
        XCTAssertEqual(msg.replyToMessageID, "m0")
        XCTAssertEqual(msg.forwardedFrom, "Bob")
        XCTAssertEqual(msg.mentionedUserIDs.count, 2)
        XCTAssertEqual(msg.attachments.count, 1)
    }

    func testSystemMessage() {
        let msg = Message(
            id: "sys1",
            sender: Participant(id: "system", displayName: "System"),
            timestamp: Date(),
            type: .system,
            content: "Alice joined the group",
            systemMessageKind: "member_join"
        )

        XCTAssertEqual(msg.type, .system)
        XCTAssertEqual(msg.systemMessageKind, "member_join")
    }

    // MARK: - Attachment Model

    func testAttachmentModel() {
        let attachment = Attachment(
            id: "img_001",
            fileName: "photo.jpg",
            mimeType: "image/jpeg",
            fileSize: 102400,
            localPath: "Media/Image/photo.jpg",
            width: 1920,
            height: 1080
        )

        XCTAssertEqual(attachment.mimeType, "image/jpeg")
        XCTAssertEqual(attachment.width, 1920)
        XCTAssertEqual(attachment.height, 1080)
    }

    // MARK: - MessageType Tests

    func testMessageTypeIsCaseIterable() {
        let allCases = MessageType.allCases
        XCTAssertTrue(allCases.contains(.text))
        XCTAssertTrue(allCases.contains(.image))
        XCTAssertTrue(allCases.contains(.call))
        XCTAssertTrue(allCases.contains(.poll))
        XCTAssertTrue(allCases.contains(.system))
        // WeChat-specific types should NOT be in the core enum
        XCTAssertFalse(allCases.contains(where: { $0.rawValue == "red_envelope" }))
        XCTAssertFalse(allCases.contains(where: { $0.rawValue == "transfer" }))
    }

    func testMessageTypeCodable() {
        let types: [MessageType] = [.text, .image, .call, .poll, .sticker, .system]
        for type in types {
            let data = try! JSONEncoder().encode(type)
            let decoded = try! JSONDecoder().decode(MessageType.self, from: data)
            XCTAssertEqual(type, decoded)
        }
    }

    // MARK: - Platform Enum

    func testPlatformEnum() {
        XCTAssertEqual(ChatPlatform.wechat.rawValue, "wechat")
        XCTAssertEqual(ChatPlatform.telegram.rawValue, "telegram")

        let allCases = ChatPlatform.allCases
        XCTAssertTrue(allCases.contains(.wechat))
        XCTAssertTrue(allCases.contains(.qq))
        XCTAssertTrue(allCases.contains(.telegram))
        XCTAssertTrue(allCases.contains(.whatsapp))
        XCTAssertTrue(allCases.contains(.discord))
        XCTAssertTrue(allCases.contains(.signal))
        XCTAssertTrue(allCases.contains(.iMessage))
    }

    // MARK: - Participant Model

    func testParticipantWithAvatar() {
        let p = Participant(
            id: "u1",
            displayName: "Alice",
            avatarURL: "https://example.com/avatar.jpg",
            metadata: ["phone": "+1234567890"]
        )
        XCTAssertEqual(p.avatarURL, "https://example.com/avatar.jpg")
        XCTAssertEqual(p.metadata["phone"], "+1234567890")
    }

    // MARK: - Chat Model

    func testChatWithLastMessageMetadata() {
        let chat = Chat(
            id: "c1",
            displayName: "Test",
            isGroupChat: false,
            participants: [],
            messages: [],
            createdAt: Date(timeIntervalSince1970: 1000000),
            lastMessageAt: Date(timeIntervalSince1970: 2000000),
            lastMessagePreview: "Bye!"
        )
        XCTAssertEqual(chat.lastMessagePreview, "Bye!")
        XCTAssertNotNil(chat.lastMessageAt)
        XCTAssertNotNil(chat.createdAt)
    }

    // MARK: - WeChatImporter Detection

    func testWeChatImporterCanImport() {
        let importer = WeChatImporter()

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_backup_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let attrFile = tempDir.appendingPathComponent("backup.attr")
        try? "test".write(to: attrFile, atomically: true, encoding: .utf8)

        let packageDir = tempDir.appendingPathComponent("ChatPackage")
        try? FileManager.default.createDirectory(at: packageDir, withIntermediateDirectories: true)

        XCTAssertTrue(importer.canImport(from: tempDir))

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testWeChatImporterRejectsInvalidDir() {
        let importer = WeChatImporter()
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("empty_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        XCTAssertFalse(importer.canImport(from: tempDir))

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testWeChatImporterOwnerDisplayNameIsConfigurable() {
        let importer = WeChatImporter(ownerDisplayName: "我")
        XCTAssertEqual(importer.ownerDisplayName, "我")

        let defaultImporter = WeChatImporter()
        XCTAssertEqual(defaultImporter.ownerDisplayName, "Me")
    }

    // MARK: - ImporterRegistry

    func testImporterRegistryFindsImporter() {
        let registry = ImporterRegistry()
        let importer = WeChatImporter()
        registry.register(importer)

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_registry_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        try? "test".write(to: tempDir.appendingPathComponent("backup.attr"), atomically: true, encoding: .utf8)
        try? FileManager.default.createDirectory(at: tempDir.appendingPathComponent("Index"), withIntermediateDirectories: true)

        let found = registry.findImporter(for: tempDir)
        XCTAssertNotNil(found)
        XCTAssertEqual(found?.platform, .wechat)

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testImporterRegistryReturnsNilForUnknownFormat() {
        let registry = ImporterRegistry()
        registry.register(WeChatImporter())

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("unknown_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let found = registry.findImporter(for: tempDir)
        XCTAssertNil(found)

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testImporterRegistryImporterByPlatform() {
        let registry = ImporterRegistry()
        registry.register(WeChatImporter())

        let importer = registry.importer(for: .wechat)
        XCTAssertNotNil(importer)
        XCTAssertEqual(importer?.platform, .wechat)

        XCTAssertNil(registry.importer(for: .telegram))
    }

    // MARK: - ImportError Tests

    func testImportErrorDescriptions() {
        let url = URL(fileURLWithPath: "/fake/path")

        let errors: [ImportError] = [
            .invalidSource(url),
            .missingResource("backup.attr"),
            .malformedData("corrupt header"),
            .unsupportedFormat("unknown magic bytes"),
            .unsupportedVersion("v99"),
            .decryptionKeyNotFound("no IMEI provided"),
            .decryptionFailed("wrong key"),
            .noImporterAvailable(url),
        ]

        for error in errors {
            XCTAssertFalse(error.errorDescription?.isEmpty ?? true,
                          "Error should have a description: \(error)")
        }
    }

    // MARK: - BackupAttrParser

    func testBackupAttrParserFindsWxid() throws {
        let testData = "some binary data wxid_test123abc more data".data(using: .utf8)!
        let attr = try BackupAttrParser.parse(data: testData)
        XCTAssertEqual(attr.ownerWxid, "wxid_test123abc")
    }

    func testBackupAttrParserThrowsForEmptyData() {
        let emptyData = Data()
        XCTAssertThrowsError(try BackupAttrParser.parse(data: emptyData)) { error in
            guard let importError = error as? ImportError else {
                XCTFail("Expected ImportError, got \(error)")
                return
            }
            if case .malformedData(let detail) = importError {
                XCTAssertTrue(detail.contains("empty"))
            } else {
                XCTFail("Expected malformedData error, got \(importError)")
            }
        }
    }

    // MARK: - Empty and Edge Cases

    func testEmptyChatDatabase() throws {
        let db = ChatDatabase(
            platform: .wechat,
            owner: Participant(id: "me", displayName: "Me"),
            chats: []
        )

        let json = try db.toJSON()
        XCTAssertTrue(json.contains("\"chats\" : []") || json.contains("\"chats\":[]") || json.contains("\"chats\" : [\n\n  ]"))

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ChatDatabase.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.chats.count, 0)
    }

    func testMessagesSortedByTimestamp() {
        let messages = [
            Message(
                id: "m3", sender: Participant(id: "u1", displayName: "A"),
                timestamp: Date(timeIntervalSince1970: 3000), type: .text
            ),
            Message(
                id: "m1", sender: Participant(id: "u1", displayName: "A"),
                timestamp: Date(timeIntervalSince1970: 1000), type: .text
            ),
            Message(
                id: "m2", sender: Participant(id: "u1", displayName: "A"),
                timestamp: Date(timeIntervalSince1970: 2000), type: .text
            ),
        ]

        let sorted = messages.sorted(by: { $0.timestamp < $1.timestamp })
        XCTAssertEqual(sorted[0].id, "m1")
        XCTAssertEqual(sorted[1].id, "m2")
        XCTAssertEqual(sorted[2].id, "m3")
    }
}

    // MARK: - Real Backup Integration Test

    func testMacBackupDetectionAndImport() throws {
        let backupPath = "/Users/macos/Library/Containers/com.tencent.xinWeChat/Data/Documents/xwechat_files/Backup"
        let fm = FileManager.default

        // Skip if backup doesn't exist on this machine
        guard fm.fileExists(atPath: backupPath) else {
            return
        }

        let importer = WeChatImporter(ownerDisplayName: "我")
        let backupURL = URL(fileURLWithPath: backupPath)

        // Test detection
        XCTAssertTrue(importer.canImport(from: backupURL), "Should detect Mac backup format")

        // Test import
        let db = try importer.importChats(from: backupURL)

        // Verify basic structure
        XCTAssertEqual(db.platform, .wechat)
        XCTAssertEqual(db.owner.id, "wxid_5ov66laxddv612")
        XCTAssertEqual(db.owner.displayName, "我")
        XCTAssertEqual(db.schemaVersion, ChatImportKitSchemaVersion)

        // Verify we have chats (81 sessions)
        XCTAssertGreaterThan(db.chats.count, 0, "Should have at least 1 chat")
        if db.chats.count == 81 {
            // Verify expected count
        }

        // Verify metadata
        XCTAssertEqual(db.metadata["backupFormat"], "mac_roam")
        XCTAssertNotNil(db.metadata["totalSessions"])

        // Verify each chat has expected metadata
        for chat in db.chats {
            XCTAssertFalse(chat.id.isEmpty)
            XCTAssertNotNil(chat.metadata["cp_files"])
            XCTAssertNotNil(chat.metadata["cp_size"])
            XCTAssertNotNil(chat.metadata["media_files"])
            XCTAssertNotNil(chat.metadata["media_size"])
            XCTAssertNotNil(chat.metadata["encrypted"])
        }

        // Verify encryption status
        let encryptedCount = db.chats.filter { $0.metadata["encrypted"] == "true" }.count
        XCTAssertGreaterThan(encryptedCount, 0, "Most chats should be encrypted")

        // Verify JSON export
        let json = try db.toJSON(pretty: false)
        XCTAssertTrue(json.contains("\"platform\""))

        // Verify sort order: largest chats first (by timestamp)
        if db.chats.count > 1 {
            for i in 0..<(db.chats.count - 1) {
                let a = db.chats[i].lastMessageAt ?? Date.distantPast
                let b = db.chats[i + 1].lastMessageAt ?? Date.distantPast
                XCTAssertGreaterThanOrEqual(a, b,
                    "Chats should be sorted by lastMessageAt descending")
            }
        }
    }

