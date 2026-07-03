# ChatImportKit Roadmap

## v0.1.0 — Foundation (Current)

- [x] Unified data model (`ChatDatabase`, `Chat`, `Message`, `Participant`, `Attachment`)
- [x] `ChatImporter` protocol with `ImporterRegistry`
- [x] WeChat Mac/iOS Roam Backup detection and metadata extraction
- [x] WeChat PC Backup format detection
- [x] RMFH container format parsing
- [x] JSON export with `schemaVersion` for compatibility
- [x] Comprehensive format documentation (`docs/`)
- [x] 22 unit tests + integration verification
- [x] MIT License

## v0.2.0 — WeChat Content Decryption (Research)

- [ ] WeChat Roam Backup AES decryption
- [ ] Full ChatPackage message extraction
- [ ] Index file parsing
- [ ] Media `.tar.enc` extraction
- [ ] Contact/group name resolution
- [ ] End-to-end: backup → messages → JSON

> **Status**: Under research. Depends on resolving ECDH key exchange and AES mode discovery.

## v0.3.0 — Additional Platforms

- [ ] QQ Importer
- [ ] Platform detection for QQ backups
- [ ] QQ message type mapping

## v0.4.0 — More Platforms

- [ ] Telegram Importer
- [ ] Telegram JSON export parsing
- [ ] Telegram message type mapping

## v1.0.0 — Stable Release

- [ ] Stable API (no breaking changes)
- [ ] Comprehensive test suite (>80% coverage)
- [ ] Performance benchmarks
- [ ] Documentation website (DocC)
- [ ] CI/CD pipeline

---

## Known Issues

1. **WeChat Roam Backup content is encrypted**  
   ChatPackage, Index, and Media files use AES encryption. The key derivation from `roam_device_info.dat` is not yet understood.  
   *Workaround*: ChatImportKit currently exports session-level metadata (session count, file sizes, timestamps) without message content.

2. **PC Backup format is detected but not fully tested**  
   The `canImport(from:)` method detects the PC format but message parsing has not been validated against real PC backup data.

3. **macOS sandbox prevents test access to `~/Library`**  
   Integration tests against real backups cannot run in SPM test sandbox. Verification is done via standalone scripts.
