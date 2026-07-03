# ChatImportKit

**A platform-agnostic, extensible chat import framework.**  
Import chat data from any platform into a unified data model.  
Export as JSON. Extend with new importers.

[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20iOS-lightgrey.svg)](https://github.com)
[![Swift](https://img.shields.io/badge/swift-5.9%2B-orange.svg)](https://swift.org)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

---

## Why ChatImportKit?

Every chat platform stores data differently:

- WeChat uses encrypted SQLite databases and custom RMFH binary files
- Telegram exports JSON
- Discord has API-based exports
- WhatsApp uses encrypted SQLite

**ChatImportKit** abstracts all of this away. You get a unified `ChatDatabase` regardless of the source.

### Design Principles

- **Platform-agnostic Core** — zero platform-specific code in the data model
- **Protocol-driven importers** — new platforms = new `ChatImporter` implementation
- **Extensible** — add QQ, Telegram, Discord without touching existing code
- **Open infrastructure** — designed for ANY chat application, not just one product

---

## Current Status — v0.1.0

### ✅ Working

| Capability | Status |
|-----------|--------|
| WeChat Mac/iOS Roam Backup detection | ✅ |
| WeChat PC Backup detection | ✅ |
| Session enumeration (81 sessions from real backup) | ✅ |
| Metadata extraction (sizes, counts, timestamps) | ✅ |
| Contact name parsing (`alt_name.dat` protobuf) | ✅ |
| RMFH container format parsing | ✅ |
| JSON export with schema versioning | ✅ |
| Importer registry for auto-detection | ✅ |
| 22 unit tests | ✅ |

### ⚠️ Known Limitation

**ChatPackage / Index / Media content is encrypted.**  
The official WeChat backup uses AES encryption on RMFH payloads.  
Decryption is under research (see [docs/ResearchReport.md](docs/ResearchReport.md)).  
For now, ChatImportKit exports session-level metadata without message content.

---

## Installation

### Swift Package Manager

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/your-org/ChatImportKit.git", from: "0.1.0")
],
targets: [
    .target(name: "YourApp", dependencies: ["ChatImportKit"])
]
```

Or in Xcode: **File → Add Packages →** enter the repository URL.

---

## Quick Start

```swift
import ChatImportKit

// 1. Set up the registry
let registry = ImporterRegistry()
registry.register(WeChatImporter(ownerDisplayName: "Me"))

// 2. Auto-detect and import
let backupURL = URL(fileURLWithPath: "/path/to/Backup")
guard let importer = registry.findImporter(for: backupURL) else {
    print("No importer found")
    return
}

// 3. Get unified data
let db = try importer.importChats(from: backupURL)
print("\(db.chats.count) chats imported")

// 4. Export as JSON
let json = try db.toJSON()
print(json)
```

See [Examples/](Examples/) for more.

---

## Architecture

```
ChatImportKit/
├── Core/                          # Platform-independent
│   ├── Models/                    # ChatDatabase, Chat, Message, Participant, Attachment
│   ├── Protocols/                 # ChatImporter protocol + ImporterRegistry
│   └── Errors/                    # ImportError
├── Importers/
│   └── WeChatImporter/            # All WeChat logic, isolated
│       ├── WeChatImporter.swift   # Main importer (both Mac and PC formats)
│       ├── RMFHParser.swift       # RMFH binary format parser
│       ├── BackupAttrParser.swift
│       ├── ChatPackageParser.swift
│       ├── IndexParser.swift
│       └── MediaResolver.swift
├── Examples/                      # ImportExample, ExportJSON
├── Tests/                         # 22 unit tests
└── docs/                          # Format documentation
```

### How to Add a New Platform

```swift
public final class TelegramImporter: ChatImporter, @unchecked Sendable {
    public let platform: ChatPlatform = .telegram
    public let displayName = "Telegram JSON Export"
    public let version = "1.0.0"

    public func canImport(from url: URL) -> Bool {
        // Check for result.json
        return FileManager.default.fileExists(
            atPath: url.appendingPathComponent("result.json").path
        )
    }

    public func importChats(from url: URL) throws -> ChatDatabase {
        // Parse Telegram JSON → ChatDatabase
        // ...
    }
}
```

That's it. Register it and go. No changes to Core.

---

## Documentation

| Document | Description |
|----------|-------------|
| [ROADMAP.md](ROADMAP.md) | Project roadmap and known issues |
| [docs/RMFH.md](docs/RMFH.md) | RMFH container format specification |
| [docs/backup.attr.md](docs/backup.attr.md) | backup.attr file structure |
| [docs/roam_device_info.md](docs/roam_device_info.md) | Device roaming key analysis |
| [docs/tar_index.md](docs/tar_index.md) | Master index file analysis |
| [docs/Media.md](docs/Media.md) | Media file format |
| [docs/ResearchReport.md](docs/ResearchReport.md) | Sprint 1 decryption research |
| [docs/wechat-cli-Research.md](docs/wechat-cli-Research.md) | wechat-cli ecosystem survey |

---

## Project Roadmap

See [ROADMAP.md](ROADMAP.md) for details.

- **v0.1.0** ✅ Foundation — WeChat detection, metadata extraction, JSON export
- **v0.2.0** 🔬 WeChat content decryption (research)
- **v0.3.0** 🔜 QQ Importer
- **v0.4.0** 🔜 Telegram Importer
- **v1.0.0** 🎯 Stable API + production ready

---

## Contributing

ChatImportKit is an open infrastructure project. Contributions welcome:

1. New platform importers (QQ, Telegram, Discord, WhatsApp, Signal, iMessage)
2. Decryption research for WeChat backups
3. Performance improvements
4. Test coverage

---

## License

MIT — see [LICENSE](LICENSE).

---

## Related

- [ChatMemoir](https://github.com) — Chat memoir app built on ChatImportKit
- [wechat-cli](https://github.com/huohuoer/wechat-cli) — WeChat CLI tool (WCDB key extraction)
- [wx-backup-decrypt](https://github.com/duyufansh2008/wx-backup-decrypt) — WeChat .xb database decryption
