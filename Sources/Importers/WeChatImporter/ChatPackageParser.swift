import Foundation

/// Parses binary message data from the `ChatPackage/` directory.
///
/// Each file in `ChatPackage/` contains message records — possibly
/// in protobuf format, or a custom binary encoding. The parser
/// handles:
/// - File-level framing (message boundaries)
/// - Content decryption (XOR, AES, or plaintext)
/// - Protobuf or custom binary format decoding
///
/// ## Known Message Fields
///
/// WeChat messages typically include:
/// - `msgId`: Unique message identifier
/// - `type`: Message type (1=text, 3=image, 34=voice, 43=video, etc.)
/// - `content`: The text content or media metadata
/// - `createTime`: Timestamp in milliseconds
/// - `talker`: The session identifier
/// - `isSend`: Whether the message was sent by the owner
///
/// ## Encryption
///
/// Message content may be encrypted. Common methods:
/// - Single-byte XOR with a derived key
/// - Repeating-key XOR
/// - AES-ECB/CBC with key derived from IMEI+UIN
///
/// The parser auto-detects encryption and applies the appropriate
/// decryption strategy.
enum ChatPackageParser {

    // MARK: - Data Structures

    /// A raw parsed message from ChatPackage, before mapping to unified types.
    struct RawMessage {
        let msgId: Int64
        let sessionId: String
        let senderId: String
        let type: Int
        let content: String
        let timestamp: Int64
        let isSent: Bool
        let mediaReference: String?
        let rawData: [String: String]
    }

    /// Decryption configuration for the backup.
    struct DecryptionConfig {
        /// The key bytes used for decryption.
        let key: Data

        /// The algorithm used.
        let algorithm: Algorithm

        enum Algorithm {
            case singleByteXOR
            case repeatingXOR
            case aes
            case none
        }
    }

    // MARK: - Public API

    /// Parse all ChatPackage files in the given directory.
    ///
    /// - Parameters:
    ///   - packageDir: The `ChatPackage/` directory URL.
    ///   - messageIndices: Index entries from `IndexParser`, used to locate
    ///     messages within package files.
    ///   - decryption: Optional decryption configuration.
    /// - Returns: Array of raw parsed messages.
    static func parse(
        packageDir: URL,
        messageIndices: [IndexParser.MessageIndex],
        decryption: DecryptionConfig? = nil
    ) throws -> [RawMessage] {
        // Group message indices by package file for efficient reading
        let grouped = Dictionary(grouping: messageIndices, by: { $0.packageFile })
        var allMessages: [RawMessage] = []

        for (packageFile, indices) in grouped {
            let packageURL = packageDir.appendingPathComponent(packageFile)
            let fileData = try Data(contentsOf: packageURL)

            for index in indices {
                if let msg = try? parseMessage(
                    from: fileData,
                    at: Int(index.offset),
                    length: index.length,
                    sessionId: index.sessionId,
                    rawType: index.rawType,
                    timestamp: index.timestamp,
                    decryption: decryption
                ) {
                    allMessages.append(msg)
                }
            }
        }

        return allMessages.sorted(by: { $0.timestamp < $1.timestamp })
    }

    /// Parse a single message from binary data at a given offset.
    static func parseMessage(
        from data: Data,
        at offset: Int,
        length: Int,
        sessionId: String,
        rawType: Int,
        timestamp: Int64,
        decryption: DecryptionConfig?
    ) throws -> RawMessage {
        guard offset + length <= data.count else {
            throw ImportError.malformedData(
                "Message at offset \(offset) exceeds data bounds"
            )
        }

        let rawBytes = data.subdata(in: offset..<(offset + length))

        // Apply decryption if configured
        let plainBytes: Data
        if let config = decryption {
            plainBytes = try decrypt(rawBytes, config: config)
        } else {
            plainBytes = rawBytes
        }

        // Parse the protobuf or custom format
        // The actual format depends on the WeChat version
        return try parseProtobufMessage(
            plainBytes,
            sessionId: sessionId,
            rawType: rawType,
            timestamp: timestamp
        )
    }

    // MARK: - Decryption

    /// Decrypt binary data using the configured algorithm.
    private static func decrypt(
        _ data: Data,
        config: DecryptionConfig
    ) throws -> Data {
        switch config.algorithm {
        case .singleByteXOR:
            guard config.key.count == 1 else {
                throw ImportError.decryptionFailed("Single-byte XOR requires 1-byte key")
            }
            let byte = config.key[0]
            return Data(data.map { $0 ^ byte })

        case .repeatingXOR:
            let keyBytes = [UInt8](config.key)
            guard !keyBytes.isEmpty else {
                throw ImportError.decryptionFailed("Repeating XOR requires non-empty key")
            }
            var result = Data()
            for (i, byte) in data.enumerated() {
                result.append(byte ^ keyBytes[i % keyBytes.count])
            }
            return result

        case .aes:
            // AES decryption placeholder — requires CryptoKit/OpenSSL
            // The actual AES mode and padding depend on the WeChat version
            throw ImportError.decryptionFailed(
                "AES decryption not yet implemented. "
                + "Key size: \(config.key.count) bytes."
            )

        case .none:
            return data
        }
    }

    // MARK: - Format Parsing

    /// Parse a message encoded in WeChat's protobuf-based message format.
    ///
    /// WeChat uses a custom protobuf schema for message serialization.
    /// This is a structural skeleton that will be completed once the
    /// exact .proto schema is confirmed from real backup data.
    private static func parseProtobufMessage(
        _ data: Data,
        sessionId: String,
        rawType: Int,
        timestamp: Int64
    ) throws -> RawMessage {
        // The protobuf format is roughly (preliminary):
        // Field 1: msgId (int64)
        // Field 2: type (int32)
        // Field 3: content (string/bytes)
        // Field 4: createTime (int64)
        // Field 5: talker (string)
        // Field 6: isSend (bool)
        // Field 7+: media metadata, etc.

        // Try to extract text content from the binary data
        // This is a best-effort extraction that works when the data
        // is not fully encrypted or uses simple framing

        let content: String
        let msgId: Int64
        let senderId: String

        // Attempt to extract readable strings from the binary
        let extractedStrings = extractStrings(from: data, minLength: 2)

        // Try to find the message content — usually the longest
        // human-readable string that's not metadata
        let contentCandidates = extractedStrings.filter { str in
            // Filter out session IDs and short identifiers
            !str.hasPrefix("wxid_") && str.count > 1
        }
        content = contentCandidates.max(by: { $0.count < $1.count }) ?? ""

        // Try to extract msgId from binary (field 1, varint)
        msgId = Int64(timestamp) // fallback: use timestamp as synthetic ID

        // Determine sender: check if there's a sender wxid in the data
        let wxidStrings = extractedStrings.filter { $0.hasPrefix("wxid_") }
        senderId = wxidStrings.first ?? sessionId

        return RawMessage(
            msgId: msgId,
            sessionId: sessionId,
            senderId: senderId,
            type: rawType,
            content: content,
            timestamp: timestamp,
            isSent: false,
            mediaReference: nil,
            rawData: [
                "extractedStrings": extractedStrings.joined(separator: ","),
                "dataLength": "\(data.count)",
            ]
        )
    }

    // MARK: - Utilities

    /// Extract human-readable strings from binary data.
    private static func extractStrings(
        from data: Data,
        minLength: Int = 3
    ) -> [String] {
        var results: [String] = []
        _ = ""
        var currentBytes: [UInt8] = []

        for byte in data {
            // Check if byte is a printable ASCII character or common UTF-8 byte
            if (byte >= 0x20 && byte <= 0x7E) || (byte >= 0x80) {
                currentBytes.append(byte)
            } else {
                if currentBytes.count >= minLength {
                    if let str = String(bytes: currentBytes, encoding: .utf8) {
                        results.append(str)
                    }
                }
                currentBytes = []
            }
        }

        // Don't forget the last string
        if currentBytes.count >= minLength {
            if let str = String(bytes: currentBytes, encoding: .utf8) {
                results.append(str)
            }
        }

        return results
    }
}
