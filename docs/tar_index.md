# tar_index.dat

**File location**: `Backup/wxid_<owner>/<session_hash>/files/1/tar_index.dat`

**Format**: RMFH container, payload in protobuf format

**Purpose**: Master index mapping session hashes to chat data locations and metadata.

---

## Format Structure

```
tar_index.dat (294,299 bytes observed)
├── RMFH Header (16 bytes): sessionID=0x603d9dcc, count=1, flags=0x0601
└── Payload (294,283 bytes): protobuf-encoded index data
    └── Repeated protobuf messages
```

---

## Header

| Field | Value | Notes |
|-------|-------|-------|
| sessionID | `0x603d9dcc` | Same across all files in this backup |
| count | 1 | Single section |
| flags | `0x0601` (1537) | Index/metadata file flag |

---

## Payload: Protobuf Structure

The payload contains multiple protobuf messages. Tags observed (protobuf varint wire type):

| Tag (hex) | Field Number | Wire Type | Count | Interpretation |
|-----------|-------------|-----------|-------|----------------|
| 0x08 | 1 | varint | 37 | Message ID or index entry number |
| 0x10 | 2 | varint | 24 | Session type identifier |
| 0x18 | 3 | varint | 25 | Timestamp or offset |
| 0x20 | 4 | varint | 23 | Unknown |
| 0x28 | 5 | varint | 19 | Unknown |
| 0x30 | 6 | varint | 10 | Unknown |
| 0x38 | 7 | varint | 10 | Unknown |
| 0x40 | 8 | varint | 26 | Unknown |
| 0x48 | 9 | varint | 24 | Unknown |
| 0x50 | 10 | varint | 21 | Unknown |
| 0x58 | 11 | varint | 25 | Unknown |
| 0x60 | 12 | varint | 24 | Unknown |
| 0x68 | 13 | varint | 19 | Unknown |
| 0x70 | 14 | varint | 21 | Unknown |
| 0x78 | 15 | varint | 17 | Unknown |

The varint-only structure with sequential field numbers 1-15 suggests this is a **list of fixed-format index entries**, where each entry has up to 15 numeric fields.

---

## Payload Encryption Status

The protobuf tags are visible (0x08, 0x10, etc.) suggesting either:
1. The protobuf **structure** is not encrypted, only the **values** are
2. OR the entire payload IS encrypted but VARINT field tags happen to match by coincidence

**Leaning toward**: The payload is encrypted. The "protobuf tags" are either:
- Partially correct (some fields are decrypted by the RMFH parser)
- OR just random bytes that happen to match protobuf tag patterns

The fact that `tar_index.dat` has no readable strings, and the field tag distribution is suspiciously uniform (values from 8 to 120 in 8-step increments), suggests the protobuf-like structure might be coincidental.

---

## Relationship to Hash Directories

The hash directories under `files/1/` are organized as:

```
files/1/
├── tar_index.dat          ← THIS FILE
├── backup_time.dat
├── pkg.attr
├── pkg_info.dat
├── detail.dat
├── phoneid.dat
├── phone_history.dat
└── <hash_dir>/             ← 81 directories
    ├── ChatPackage/
    ├── Index/
    └── Media/
```

The `tar_index.dat` is assumed to map:
- Hash directory names → chat session identifiers (wxid or @chatroom)
- Maybe: message counts, timestamp ranges per session

However, since the payload is encrypted, the exact mapping structure is unknown without decryption.

---

## Open Questions

- [ ] What is the exact protobuf schema?
- [ ] How does it map `tar_index` entries to hash directory names?
- [ ] Does it contain friend/group display names?
- [ ] Is the encryption shared with ChatPackage or independent?

---

**Status**: RMFH format confirmed. Protobuf-like structure observed but values are encrypted.
**Confidence**: Medium (container format), Low (payload semantics).
