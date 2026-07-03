# backup.attr

**File location**: `Backup/wxid_<owner>/<session_hash>/backup.attr`

**Format**: RMFH container

**Purpose**: Backup session metadata. Contains owner identifier, backup timestamp, device information, and file directory references.

---

## Format Structure

```
backup.attr (258 bytes observed)
├── RMFH Section 1 (header + payload)
│   ├── Header (16 bytes): sessionID=0x603d9dcc, count=1, flags=0x0101
│   └── Payload (124 bytes): 
│       ├── Byte 0-3:   Length prefix (0x0000008c = 140)
│       ├── Byte 4-11:  Chunk ID (1372d1228278076b)
│       └── Byte 12+:   Zeros (no actual data content in this version)
├── RMFT marker (4 bytes)
└── RMFH Section 2 (trailing data, 124 bytes, mostly zeros)
```

### Hex Dump

```
0000: 52 4d 46 48 cc 9d 3d 60  01 00 01 01 00 00 00 00  RMFH..=`........
0010: 00 00 00 8c 13 72 d1 22  82 78 07 6b cf d3 35 00  .....r.".x.k..5.
0020: 00 00 00 00 00 00 00 00  00 00 00 00 00 00 00 00  ................
...   (zeros continue to offset 0x82)
0080: 84 6c 52 4d 46 54 a7 26  b7 33 01 00 ac e9 c3 ac  .lRMFT.&.3......
0090: 49 7e ad 74 e7 7e 78 f8  4b b3 a7 a3 00 00 00 00  I~.t.~x.K.......
...   (zeros to end)
```

---

## Payload Structure

The first RMFH section payload contains:

| Offset | Size | Value (observed) | Interpretation |
|--------|------|-----------------|----------------|
| 0x00 | 4 | `0000008c` (140) | Chunk length prefix (u32 LE) |
| 0x04 | 8 | `1372d1228278076bcfd33500` | Chunk identifier |
| 0x0C | 112 | all zeros | No additional metadata in this version |

The payload uses the same chunk format as ChatPackage: 4-byte length + 8-byte ID + data. The payload content itself appears to be minimal — the backup metadata (wxid, timestamps, device info) may be encoded within the encrypted ID/header fields.

---

## Known Metadata (extracted from directory structure, not from backup.attr)

| Field | Value | Source |
|-------|-------|--------|
| Owner wxid | `wxid_5ov66laxddv612` | Directory name |
| Backup session | `ff0f81b5b4dc5fba598bb3af60b39083` | Hash directory name |
| Backup date | 2025-03-09 (approx) | `roam_device_info.dat` context |
| Device | iPhone 15 | `roam_device_info.dat` context |
| WeChat version | 8.0.56 | `roam_device_info.dat` context |

---

## Observations

1. **Minimal content**: The backup.attr in WeChat 8.0.56 contains almost no readable metadata. This is a change from earlier versions where backup.attr contained wxid strings and timestamps directly.

2. **Encrypted fields**: The chunk ID (`1372d1228278076b...`) may be an encrypted version of the metadata that was previously plaintext.

3. **Two sections**: The file has two RMFH sections separated by RMFT. The second section is mostly zeros and may be a placeholder for future extensions.

---

## Version History

| WeChat Version | Format | Notes |
|---------------|--------|-------|
| 8.0.56 (iPhone) | RMFH v1, encrypted | No readable wxid in payload |

---

**Status**: Format understood. Payload content encrypted. Metadata extracted from directory structure as workaround.
**Confidence**: High (format), Low (payload decryption).
