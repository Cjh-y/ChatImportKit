# RMFH (Roam File Header)

**Full name**: Roam File Header (推断)

**Purpose**: WeChat's custom binary container format used in Mac/iOS backups. All binary files (`backup.attr`, `ChatPackage/*`, `Index/*`, `Media/*.tar.enc`, `tar_index.dat`) use this format.

---

## Format Structure

```
┌─────────────────────────────────────────────────────────┐
│  RMFH Header (16 bytes)                                  │
│  ┌──────────┬──────────┬───────┬───────┬──────────────┐ │
│  │ Magic    │ SessionID│ Count │ Flags │  Reserved     │ │
│  │ "RMFH"   │ (u32 LE) │ (u16) │ (u16) │  (u32 LE)    │ │
│  │ 4 bytes  │ 4 bytes  │ 2 B   │ 2 B   │  4 bytes     │ │
│  └──────────┴──────────┴───────┴───────┴──────────────┘ │
├─────────────────────────────────────────────────────────┤
│  Payload (variable length)                               │
│  ┌─────────────────────────────────────────────────┐    │
│  │  Encrypted or binary data                        │    │
│  │  (length determined by container, not by header) │    │
│  └─────────────────────────────────────────────────┘    │
├─────────────────────────────────────────────────────────┤
│  Optional: RMFT marker ("RMFT", 4 bytes)                 │
│  May be followed by another RMFH section                 │
└─────────────────────────────────────────────────────────┘
```

---

## Header Fields

| Offset | Size | Type | Name | Description |
|--------|------|------|------|-------------|
| 0x00 | 4 | char[4] | **Magic** | Always `RMFH` (0x52 0x4D 0x46 0x48) |
| 0x04 | 4 | u32 LE | **SessionID** | Consistent value within the same backup session (observed: `0x603d9dcc`) |
| 0x08 | 2 | u16 LE | **SectionCount** | Number of data sections (observed: `0x0001` = 1) |
| 0x0A | 2 | u16 LE | **Flags** | Varies by file type |
| 0x0C | 4 | u32 LE | **Reserved** | Always `0x00000000` in observed files |

### Flags Values Observed

| File Type | Flags | Meaning (Hypothesis) |
|-----------|-------|---------------------|
| `backup.attr` | `0x0101` (257) | Metadata file |
| Small `ChatPackage` (< 1KB) | `0x0101` (257) | Text-only message |
| Medium `ChatPackage` | `0x0201` (513) | Medium-size message(s) |
| Large `ChatPackage` (> 100KB) | `0x0601` (1537) | Multi-message or media descriptor |
| `tar_index.dat` | `0x0601` (1537) | Index file |
| `pkg.attr` | `0x0101` (257) | Package metadata |
| `time.dat` / `wholetime.dat` | `0x0101` (257) | Timestamp files |

---

## Payload

The payload starts immediately after the 16-byte header.

### ChatPackage Payload Structure

ChatPackage payloads have an internal structure:

```
┌──────────────────────────────────────────────────────┐
│  Message Chunks (repeated)                            │
│  ┌──────────┬──────────┬───────────────────────────┐ │
│  │ Length   │ MessageID│  Message Data              │ │
│  │ (u32 LE) │ (8 bytes)│  (variable, encrypted)     │ │
│  │ 4 bytes  │          │                             │ │
│  └──────────┴──────────┴───────────────────────────┘ │
└──────────────────────────────────────────────────────┘
```

- **Length** (4 bytes, u32 LE): Length of the Message Data field that follows the MessageID
- **MessageID** (8 bytes): Unique identifier for this message
- **Message Data**: Encrypted protobuf data. Decryption key derived from `roam_device_info.dat`.

For small ChatPackage files (single message), the payload contains exactly one chunk.
For large files, multiple chunks are concatenated.

### Index Payload Structure

Index files (e.g., `<ts>-<ts>`) contain session metadata in encrypted protobuf format. `time.dat` and `wholetime.dat` contain timestamp data.

### Media Payload Structure

Media files are named `<ts>-<ts>.tar.enc`. The payload is an encrypted tar archive. `<id>_m` files contain media metadata.

---

## Section Chaining

An RMFH file may contain multiple sections, chained as:

```
[RMFH section 1] [RMFT] [RMFH section 2] [RMFT] ...
```

The `RMFT` marker (0x52 0x4D 0x46 0x54 = `RMFT`) acts as a section terminator.
After `RMFT`, the next `RMFH` begins a new section.

This is observed in `backup.attr` (contains two RMFH sections), and in some Index files.

---

## Encryption

**All ChatPackage, Index, and Media payloads are encrypted.**

The encryption appears to be applied at the **payload level** (after the RMFH header, before the RMFT marker). Based on the consistent structure:

- **RMFH header is in plaintext** (contains readable `RMFH` magic)
- **Payload is encrypted** (no readable strings, uniform random distribution)
- **RMFT marker is in plaintext** (serves as section delimiter)

**Status**: Encryption algorithm and key derivation are under investigation.
REQUIRES: Understanding of the AES parameters from `roam_device_info.dat`.

---

## Tools

ChatImportKit provides `RMFHParser` in `Sources/Importers/WeChatImporter/RMFHParser.swift`:

```swift
// Parse all RMFH sections from a file
let sections = try RMFHParser.parseSections(from: fileURL)

// Check if data starts with RMFH
RMFHParser.isRMFH(data)

// Parse header only
let header = RMFHParser.parseHeader(from: data)
```

---

## Version History

| Version | Date | Notes |
|---------|------|-------|
| 1.0 | 2026-07-03 | Initial reverse-engineering from WeChat 8.0.56 iPhone backup |

**Status**: Header format confirmed. Payload encryption confirmed. Internal message chunk format partially confirmed.
**Confidence**: High (header), Medium (payload structure), Low (encryption details).
