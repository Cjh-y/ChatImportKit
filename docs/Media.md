# Media

**File location**: `Backup/wxid_<owner>/<session_hash>/files/1/<hash_dir>/Media/`

**Format**: RMFH container with `.tar.enc` extension

**Purpose**: Encrypted media archives (images, videos, voice messages) stored per chat session.

---

## Directory Structure

```
Media/
├── <start_ts>-<end_ts>.tar.enc    # Encrypted tar archive
└── <numeric_id>_m                 # Media metadata file
```

### File Types

| File Pattern | Format | Purpose |
|-------------|--------|---------|
| `*-*.tar.enc` | RMFH + encrypted tar | All media files for a time range |
| `*_m` | RMFH + encrypted | Media metadata (thumbnails, dimensions, etc.) |

---

## .tar.enc Format

These are tar archives that have been encrypted and wrapped in an RMFH container:

```
RMFH Header (16 bytes)
  └── Payload (encrypted tar archive)
```

After decryption, the payload should produce a standard tar archive containing:
- Image files (`.jpg`, `.png`, `.webp`)
- Video files (`.mp4`, `.mov`)
- Voice files (`.amr`, `.silk`)
- Thumbnail files

### Size Statistics (observed)

| Metric | Value |
|--------|-------|
| Sessions with media | 62 / 81 (76%) |
| Total media size | 8.1 GB |
| Largest session media | 3.0 GB |
| Smallest session media | < 1 KB |

---

## Metadata File (`*_m`)

The `_m` suffix files contain media metadata. Format: RMFH with encrypted payload.

Example filename: `535823857469031704_m`

Likely contents (after decryption):
- Media file list
- Image dimensions
- File hashes
- Thumbnail references

---

## Encryption

Same encryption scheme as ChatPackage and Index files. Uses AES with key material from `roam_device_info.dat`.

---

**Status**: Format understood. Content encrypted. No decryption achieved yet.
**Confidence**: High (format), Low (payload decryption).
