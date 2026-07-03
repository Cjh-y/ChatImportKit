# roam_device_info.dat

**File location**: `Backup/wxid_<owner>/roam_device_info.dat`

**Format**: Protobuf (Protocol Buffers binary encoding)

**Purpose**: Device roaming authentication and key material for WeChat Mac/iOS backup.

---

## Protobuf Schema (reverse-engineered)

```protobuf
message RoamDeviceInfo {
  string roam_key = 1;       // "_wxroam:<two base64 32-byte segments>"
  bytes  signature = 2;      // DER-encoded ECDSA signature (70 bytes)
  uint64 unknown_3 = 3;      // value: 5978
  uint64 flags = 4;          // value: 1
  string user_id = 5;        // "<id>@ilink.im.sdk"
  uint64 unknown_6 = 6;      // value: 1
}
```

---

## Field Analysis

### Field 1: `_wxroam:<base64_key>`

Contains the string `_wxroam:` followed by 88 characters of base64 data.

The base64 decodes into **two 32-byte segments** when split at the `=` separator:

```
Segment A: DbW59D2COwcYb2sFlnANa4MOjDJ82zXTtnNgXnNljGg=
  → 32 bytes: 0db5b9f43d823b07186f6b0596700d6b830e8c327cdb35d3b673605e73658c68

Segment B: jTKlJpa2TQeM13cAIwFuxoNJSHoRX4DgkdhKnUJw3Fg=
  → 32 bytes: 8d32a52696b64d078cd7770023016ec68349487a115f80e091d84a9d4270dc58
```

**Hypothesis**: These two 32-byte segments are:
- **PossibleKeyMaterial A** (32 bytes)
- **PossibleKeyMaterial B** (32 bytes)

Combined, they form a 64-byte key material. In ECDH on curve secp256r1, a public key consists of (x, y) = (32 bytes, 32 bytes). This suggests Field 1 contains a **secp256r1 public key**.

**Alternative hypothesis**: They could be two independent AES-256 keys (each 32 bytes).

**Status**: UNVERIFIED — needs cryptographic analysis.

### Field 2: DER-encoded ECDSA Signature

```
3044 0220 6de1e3afa1cf93272d...  0220 28f9c09527bcd3fd...
```

Structure:
- `30 44` — ASN.1 DER SEQUENCE, length 68
- `02 20` — INTEGER, length 32 (signature component `r`)
  - `6de1e3afa1cf93272d6ac1982c7942af5d70707e31c6d4e23cea82832977f0d5`
- `02 20` — INTEGER, length 32 (signature component `s`)
  - `28f9c09527bcd3fdefe62dc377aa10f4b3d9214f9cdbaf12160924679708e891`

This is a standard **ECDSA signature** (DER format) using the **secp256r1** (NIST P-256) curve.

**Hypothesis**: This signature authenticates the roaming key (Field 1). The server signs the device's public key to prove it's a legitimate WeChat device.

### Field 3: `5978`

**Status**: UNKNOWN.

Possibly:
- A version number
- A user ID fragment
- A checksum

### Field 4: `1`

Likely a **version** or **flag** indicating this is the first/single entry.

### Field 5: `user_id@ilink.im.sdk`

```
AAYAACHBmWINw14UAdkg-m6cJeh9zczRHE4JfPLwxY8@ilink.im.sdk
```

The prefix `AAYAACHBmWINw14UAdkg` decodes (base64) to:
```
0006000021c199620dc35e1401d920
```
This appears to be a binary user identifier.

The suffix `@ilink.im.sdk` identifies the authentication domain.

### Field 6: `1`

**Status**: UNKNOWN.

---

## Key Architecture Hypothesis

WeChat for Mac backup uses a **server-authenticated ECDH key exchange**:

1. Device generates an ECDH keypair on secp256r1
2. Public key is sent to WeChat server for signing
3. Server returns an ECDSA signature (Field 2) that certifies the device's public key
4. The signed public key (Field 1) is stored in `roam_device_info.dat`
5. During backup, this key is used to derive the AES encryption key for ChatPackage/Index/Media

This is consistent with WeChat's security model where the server authenticates devices.

---

## Open Questions

- [ ] Is the AES key derived directly from the public key, or from a shared secret?
- [ ] What KDF (Key Derivation Function) is used? HKDF? PBKDF2?
- [ ] Is the private key stored elsewhere (Keychain, Secure Enclave)?
- [ ] What additional parameters (salt, IV, context) are used in key derivation?
- [ ] Is the AES mode CBC, GCM, or something else?

---

**Status**: Field structure fully parsed. Cryptographic semantics partially understood.
**Confidence**: Medium — field meanings are educated hypotheses based on standard crypto patterns.
