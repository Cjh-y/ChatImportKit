import Foundation
import ChatImportKit

// ============================================================
// ChatImportKit — Custom JSON Export Example
// ============================================================
// Demonstrates how to:
//   - Build a ChatDatabase programmatically (no importer needed)
//   - Export as pretty-printed JSON
//   - Export as compact JSON
//   - Round-trip: JSON → ChatDatabase → JSON
// ============================================================

// Build a sample database
let owner = Participant(
    id: "user_001",
    displayName: "Me",
    avatarURL: "file://avatars/me.jpg"
)

let friend = Participant(
    id: "user_002",
    displayName: "Alice",
    metadata: ["phone": "+1-555-0100"]
)

let messages = [
    Message(
        id: "msg_001",
        sender: friend,
        timestamp: Date(),
        type: .text,
        content: "Hey! How are you?"
    ),
    Message(
        id: "msg_002",
        sender: owner,
        timestamp: Date().addingTimeInterval(60),
        type: .text,
        content: "I'm good, thanks!"
    ),
    Message(
        id: "msg_003",
        sender: friend,
        timestamp: Date().addingTimeInterval(120),
        type: .image,
        content: nil,
        attachments: [
            Attachment(
                id: "img_001",
                fileName: "photo.jpg",
                mimeType: "image/jpeg",
                fileSize: 2048000,
                localPath: "Media/Image/photo.jpg",
                width: 1920,
                height: 1080
            )
        ]
    ),
]

let chat = Chat(
    id: "session_alice",
    displayName: "Alice",
    isGroupChat: false,
    participants: [owner, friend],
    messages: messages,
    lastMessageAt: messages.last?.timestamp,
    lastMessagePreview: "[Image]"
)

let db = ChatDatabase(
    platform: .unsupported,  // Use .unsupported for programmatic builds
    owner: owner,
    chats: [chat],
    metadata: [
        "source": "manual_build",
        "purpose": "demo",
    ]
)

// Export as pretty JSON
print("=== Pretty JSON ===")
if let json = try? db.toJSON(pretty: true) {
    print(json)
}

// Export as compact JSON
print("\n=== Compact JSON ===")
if let json = try? db.toJSON(pretty: false) {
    print(json.prefix(200))
}

// Round-trip verification
print("\n=== Round-trip ===")
if let json = try? db.toJSON(pretty: true),
   let data = json.data(using: .utf8) {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    if let decoded = try? decoder.decode(ChatDatabase.self, from: data) {
        print("✅ Round-trip successful: \(decoded.chats.count) chats, \(decoded.chats[0].messages.count) messages")
    } else {
        print("❌ Round-trip failed during decode")
    }
}
EOF
echo "ExportJSON.swift created"