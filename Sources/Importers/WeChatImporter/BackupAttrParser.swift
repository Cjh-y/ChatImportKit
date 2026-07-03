import Foundation

/// Parses the `backup.attr` file found in WeChat official backups.
///
/// The `backup.attr` file is a binary file that contains:
/// - The owner's WeChat ID (wxid)
/// - Backup timestamp
/// - Device information
/// - Possibly encryption-related data
///
/// ## Format (preliminary)
///
/// The exact binary format is undocumented and reverse-engineered.
/// Common structures observed include:
/// - Header with version magic bytes
/// - Length-prefixed string fields (wxid, device ID, etc.)
/// - Timestamp in WeChat epoch format
/// - Possibly a key derivation seed
///
/// > **Note:** This parser is based on reverse-engineering. The actual
/// > format may vary between WeChat versions. The parser is designed
/// > to be defensive and fail gracefully with informative errors.
enum BackupAttrParser {

    /// Parsed contents of `backup.attr`.
    struct BackupAttr {
        /// The owner's WeChat ID (e.g. "wxid_abc123").
        let ownerWxid: String

        /// The backup creation date.
        let backupDate: Date

        /// Device name or identifier.
        let deviceName: String?

        /// WeChat UIN (User Identification Number), used for key derivation.
        let uin: Int64?

        /// Any additional raw metadata parsed from the file.
        let rawFields: [String: String]
    }

    // MARK: - Public API

    /// Parse a `backup.attr` file at the given URL.
    ///
    /// - Parameter url: The file URL of `backup.attr`.
    /// - Returns: Parsed metadata.
    /// - Throws: `ImportError` if the file cannot be read or parsed.
    static func parse(at url: URL) throws -> BackupAttr {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ImportError.ioError(error)
        }

        return try parse(data: data)
    }

    // MARK: - Internal Parsing

    /// Parse raw data from `backup.attr`.
    ///
    /// The parsing logic tries multiple known format versions and falls
    /// back to heuristic extraction when the exact format is unknown.
    static func parse(data: Data) throws -> BackupAttr {
        guard !data.isEmpty else {
            throw ImportError.malformedData("backup.attr is empty")
        }

        // The first few bytes are often a version marker.
        // Try to detect known format versions.

        // Attempt 1: Look for wxid string pattern
        if let attr = try? extractFromStringPatterns(data) {
            return attr
        }

        // Attempt 2: Fallback heuristic extraction
        // Extract whatever we can — caller will get incomplete data
        // but at minimum the owner wxid should be discoverable.
        return try heuristicExtraction(data)
    }

    // MARK: - Extraction Strategies

    /// Extract fields by scanning for wxid pattern and related strings.
    private static func extractFromStringPatterns(_ data: Data) throws -> BackupAttr {
        let rawString = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .ascii)
            ?? ""

        // wxid pattern: "wxid_" followed by alphanumeric characters
        let wxidPattern = try NSRegularExpression(
            pattern: "wxid_[a-zA-Z0-9]+"
        )
        let range = NSRange(rawString.startIndex..., in: rawString)
        guard let match = wxidPattern.firstMatch(in: rawString, range: range),
              let matchRange = Range(match.range, in: rawString) else {
            throw ImportError.malformedData("Cannot find wxid in backup.attr")
        }
        let ownerWxid = String(rawString[matchRange])

        // Attempt to find a timestamp near the wxid
        // WeChat epoch starts from 1970-01-01 in seconds
        // Look for plausible timestamps in the data
        var backupDate = Date()
        var uin: Int64? = nil
        var deviceName: String? = nil

        // Scan for a 4-byte little-endian integer that looks like
        // a reasonable timestamp (after 2010, before 2100)
        if data.count >= 8 {
            for i in 0..<(data.count - 4) {
                let value: UInt32 = data.withUnsafeBytes { ptr in
                    ptr.loadUnaligned(fromByteOffset: i, as: UInt32.self)
                }
                // WeChat timestamps are typically unix epoch seconds
                // Filter to reasonable range: 2010-01-01 to 2100-01-01
                if value > 1262304000 && value < 4102444800 {
                    backupDate = Date(timeIntervalSince1970: TimeInterval(value))
                    break
                }
            }
        }

        // Try to find UIN — often appears after wxid as a numeric value

        // Try to extract device name
        let devicePattern = try NSRegularExpression(pattern: "iPhone|Android|iPad|Mac")
        if let devMatch = devicePattern.firstMatch(in: rawString, range: range),
           let devRange = Range(devMatch.range, in: rawString) {
            deviceName = String(rawString[devRange])
        }

        return BackupAttr(
            ownerWxid: ownerWxid,
            backupDate: backupDate,
            deviceName: deviceName,
            uin: uin,
            rawFields: ["format": "text_pattern"]
        )
    }

    /// Fallback extraction when the exact format is unknown.
    private static func heuristicExtraction(_ data: Data) throws -> BackupAttr {
        // Convert to hex for pattern analysis
        var foundWxid: String?
        let foundTimestamp: Date = Date()
        var rawFields: [String: String] = [:]

        // Search for "wxid_" in both UTF-8 and ASCII
        let encodings: [String.Encoding] = [.utf8, .ascii]
        for encoding in encodings {
            if let str = String(data: data, encoding: encoding) {
                if let wxidRange = str.range(of: "wxid_") {
                    let remainder = str[wxidRange.lowerBound...]
                    // Extract until non-alphanumeric
                    var wxid = ""
                    for char in remainder {
                        if char.isLetter || char.isNumber || char == "_" {
                            wxid.append(char)
                        } else {
                            break
                        }
                    }
                    if !wxid.isEmpty {
                        foundWxid = wxid
                        rawFields["encoding"] = encoding == .utf8 ? "utf8" : "ascii"
                        break
                    }
                }
            }
        }

        guard let ownerWxid = foundWxid else {
            throw ImportError.malformedData(
                "Cannot identify wxid in backup.attr. The file may be encrypted or in an unknown format."
            )
        }

        return BackupAttr(
            ownerWxid: ownerWxid,
            backupDate: foundTimestamp,
            deviceName: rawFields["encoding"].map { "Unknown (\($0))" },
            uin: nil,
            rawFields: rawFields
        )
    }
}

// MARK: - Data Extension

extension Data {
    /// Load an unaligned value of type T from the given byte offset.
    func loadUnaligned<T>(as type: T.Type, fromByteOffset offset: Int) -> T {
        return self.withUnsafeBytes { buffer in
            let rawPointer = buffer.baseAddress!.advanced(by: offset)
            return rawPointer.loadUnaligned(as: T.self)
        }
    }
}
