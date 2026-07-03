# wechat-cli Research Report

**Date**: 2026-07-03  
**Project**: ChatImportKit / ChatMemoir  
**Decision**: STOP — wechat-cli does not help with official backup decryption

---

## 1. Projects Surveyed

| Project | Stars | Language | Key Extraction Method |
|---------|-------|----------|----------------------|
| `huohuoer/wechat-cli` | 1500 | TypeScript | N/A (npm wrapper over native binary, same memory scan approach) |
| `0xd219b/wechat-cli` | 2 | Go | Mach kernel APIs (`task_for_pid` + `mach_vm_region` + `mach_vm_read`) |
| `lopleec/wxchat-export` | 14 | Python | `lldb` / `gdb` / Mach-O binary hook → capture `sqlite3_key()` call at runtime |
| `jackwener/wx-cli` | 3804 | Mixed | Same memory scan family |

All projects share the same fundamental approach: **extract keys from WeChat's running process memory**.

---

## 2. Key Architecture (Common to All Projects)

```
┌─────────────────────────────────────────────────────────────┐
│                    WeChat Process (running)                   │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  WCDB (SQLCipher 4) Layer                              │  │
│  │  ┌─────────────────────────────────────────────────┐  │  │
│  │  │  sqlite3_key(db, key, 32)                       │  │  │
│  │  │  Key = 64 hex chars (32 bytes raw)              │  │  │
│  │  │  Salt = stored in DB file header (16 bytes)     │  │  │
│  │  └─────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────┘  │
│                                                              │
│  Memory layout:                                              │
│    x'<64 hex key chars><32 hex salt chars>'                  │
│    Pattern: x'[0-9a-fA-F]{96}'                              │
└─────────────────────────────────────────────────────────────┘
```

### Key Extraction Flow (`0xd219b/wechat-cli`, representative)

```
1. Find WeChat PID (pgrep)
2. task_for_pid() → get Mach task port
3. mach_vm_region() → enumerate memory regions (R+W, non-exec)
4. mach_vm_read() → read 2MB chunks with overlap
5. Pattern scan: x'<96 hex chars>'
6. Extract salt (last 32 chars) from candidate
7. Compare with DB file header salt (first 16 bytes)
8. HMAC-SHA512 verification (SQLCipher 4 page HMAC)
9. Cross-verify key against all databases
```

### Key Capture Flow (`lopleec/wxchat-export`)

```
1. Find WeChat PID / binary path
2. Parse Mach-O binary → find sqlite3_key() call site
3. Attach lldb to WeChat process
4. Set breakpoint at sqlite3_key(x0=key_ptr, x1=32)
5. On break: read x0 register → capture 32-byte key
6. Verify against DB salt
```

### Key Format (WCDB / SQLCipher 4)

```
Key:     64 hex characters = 32 bytes raw key material
Salt:    32 hex characters = 16 bytes stored in DB file header

Storage in memory: x'<key_hex><salt_hex>'
Example:           x'0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef01234567'
                   └─────────── 64 chars key ────────────┘└────────── 32 chars salt ──────────┘
```

---

## 3. What These Keys Unlock

### Unlocked: WCDB Local Databases

```
~/Library/Containers/com.tencent.xinWeChat/Data/Documents/
  xwechat_files/<wxid>/db_storage/
    ├── message_1.db         ← Chat messages
    ├── message_2.db
    ├── contact.db           ← Contacts
    ├── session.db           ← Sessions
    └── ...
```

These are the **live, running** WeChat databases. They use SQLCipher 4 with AES-256-CBC encryption.

### NOT Unlocked: Official Backup Files

```
Backup/wxid_xxx/<hash>/
  └── files/1/<hash>/
      ├── ChatPackage/       ← AES encrypted (NOT SQLCipher)
      ├── Index/             ← AES encrypted (NOT SQLCipher)
      └── Media/             ← AES encrypted (NOT SQLCipher)
```

The official backup uses a **different encryption scheme**:
- **Format**: AES (likely AES-256, mode unknown)
- **Key source**: `roam_device_info.dat` (ECDH public key + ECDSA signature)
- **Key format**: Two 32-byte base64 segments (NOT SQLCipher key)
- **No SQLCipher**: Backup files are NOT SQLite databases

---

## 4. Can WCDB Keys Be Reused for Backup Decryption?

**No. The encryption schemes are fundamentally different.**

| Aspect | WCDB (Local DB) | Backup (RMFH Payload) |
|--------|----------------|----------------------|
| Encryption layer | SQLCipher 4 (AES-256-CBC) | Raw AES (mode TBD) |
| Key source | Process memory (`x'<hex>'`) | `roam_device_info.dat` (ECDH public key) |
| Key derivation | Direct 32-byte key | ECDH key exchange → shared secret → KDF |
| Container | SQLite pages | RMFH binary chunks |
| File format | `.db` (SQLite) | `.dat` (RMFH) |

### Why the Keys Are Different

1. **WCDB keys are database encryption keys** — they encrypt SQLite pages
2. **Backup keys are file encryption keys** — they encrypt the entire RMFH payload
3. **Different key material** — WCDB keys are 32 bytes raw hex; backup keys are ECDH public keys
4. **Different derivation** — WCDB uses direct key; backup uses key exchange + KDF

The only possible connection is if both keys are derived from the same ECDH root key pair. If WeChat's private key (stored in Secure Enclave/Keychain) is used for both:
- Local DB: private key → derive WCDB key via HKDF
- Backup: private key → ECDH with server public key → shared secret → derive AES key

But this is **speculation** — no confirmed evidence.

---

## 5. What We CAN Learn from These Projects

### Architecture Patterns

| Pattern | Value | Applicable? |
|---------|-------|------------|
| Process memory scanning (Mach APIs) | Well-documented, reusable pattern | ✅ For future WCDB DB support |
| Key verification (HMAC-SHA512 + salt) | Robust key validation | ✅ If we add WCDB support |
| LLDB/GDB breakpoint capture | Alternative key extraction | ✅ Non-root approach |
| SQLCipher CLI integration | JSON output mode | ✅ Good pattern |

### Data Models

All projects model WeChat data as:
- `Contact` (wxid, nickname, remark, avatar)
- `Session` (chat/group with last message)
- `Message` (type, sender, timestamp, content)

This aligns with ChatImportKit's unified model — no conflict.

### Code Quality Notes

- `0xd219b/wechat-cli`: Clean Go code, well-structured, good docs
- `huohuoer/wechat-cli`: npm package, good for distribution
- `lopleec/wxchat-export`: Python, uses lldb/gdb for key capture

---

## 6. Recommendation

### STOP further decryption research.

**Reasoning:**

1. **All wechat-cli projects extract WCDB keys** — this is for local live databases, not official backups
2. **The backup uses a completely different encryption scheme** — AES on RMFH payloads, not SQLCipher on SQLite pages
3. **No existing project handles the RMFH backup format** — ChatImportKit's `docs/` is likely the first systematic documentation
4. **Key material in `roam_device_info.dat` is fundamentally different** — ECDH public keys vs. WCDB raw key bytes
5. **The decryption requires either:**
   - Binary reverse-engineering (Hopper/IDA) — outside current scope
   - Private key extraction from Secure Enclave — not feasible
   - Cryptographic attack on ECDH — not feasible

### What to Do Instead

1. **Publish ChatImportKit v0.1.0** with current capabilities
2. **Document the research** as a known limitation
3. **Move decryption to a separate Research branch** — not a blocker for the main project
4. **Focus on ChatMemoir product development** — ChatImportKit's metadata extraction is already valuable

---

## 7. Open Questions (for future research)

- [ ] Does WeChat store the ECDH private key in macOS Keychain?
- [ ] Can the private key be extracted using `security` command-line tool?
- [ ] Is the AES mode GCM (common for iOS/macOS apps using CryptoKit)?
- [ ] Does the AAD (Additional Authenticated Data) include the RMFH session ID?

---

**Status**: Research complete. Recommend STOP.
**Confidence**: High — all evidence points to different encryption schemes.
