import Foundation

/// Parses WeChat's custom RMFH (Roam File Header) binary format.
///
/// All binary files in WeChat Mac/iOS backups use this format:
///
/// ```
/// [RMFH header: 16 bytes]
///   - Magic: "RMFH" (4 bytes)
///   - SessionID (4 bytes, LE u32)
///   - SectionCount (2 bytes, LE u16)
///   - Flags (2 bytes, LE u16)
///   - Reserved (4 bytes)
/// [Payload: variable length]
/// [RMFT tail marker: 4 bytes, optional]
/// ```
///
/// Some files contain multiple RMFH sections chained together.
enum RMFHParser {

    /// An RMFH file section.
    struct RMFHSection {
        /// The 4-byte session/crc identifier
        let sessionID: UInt32
        /// Number of sub-sections (usually 1)
        let sectionCount: UInt16
        /// Flags (variant by file type)
        let flags: UInt16
        /// Raw payload bytes
        let payload: Data
    }

    /// An RMFH file header.
    struct RMFHHeader {
        let sessionID: UInt32
        let sectionCount: UInt16
        let flags: UInt16
    }

    // MARK: - Public API

    /// Check if data starts with an RMFH header.
    static func isRMFH(_ data: Data) -> Bool {
        guard data.count >= 4 else { return false }
        return data[0] == 0x52 && data[1] == 0x4d
            && data[2] == 0x46 && data[3] == 0x48
    }

    /// Parse all RMFH sections from a file.
    static func parseSections(from fileURL: URL) throws -> [RMFHSection] {
        let data = try Data(contentsOf: fileURL)
        return parseSections(from: data)
    }

    /// Parse all RMFH sections from raw data.
    static func parseSections(from data: Data) -> [RMFHSection] {
        guard isRMFH(data) else { return [] }

        var sections: [RMFHSection] = []
        var pos = 0

        while pos + 16 <= data.count {
            // Check for RMFH magic
            guard data[pos] == 0x52, data[pos+1] == 0x4d,
                  data[pos+2] == 0x46, data[pos+3] == 0x48 else {
                pos += 1
                continue
            }

            let sessionID = data.withUnsafeBytes {
                $0.loadUnaligned(fromByteOffset: pos + 4, as: UInt32.self)
            }
            let sectionCount = data.withUnsafeBytes {
                $0.loadUnaligned(fromByteOffset: pos + 8, as: UInt16.self)
            }
            let flags = data.withUnsafeBytes {
                $0.loadUnaligned(fromByteOffset: pos + 10, as: UInt16.self)
            }

            // Payload starts at pos + 16
            let payloadStart = pos + 16

            // Find the end: next RMFH marker, RMFT marker, or end of data
            var payloadEnd = data.count

            // Search for next RMFH
            for searchPos in payloadStart..<data.count - 4 {
                if data[searchPos] == 0x52, data[searchPos+1] == 0x4d,
                   data[searchPos+2] == 0x46 {
                    if data[searchPos+3] == 0x48 || data[searchPos+3] == 0x54 {
                        payloadEnd = searchPos
                        break
                    }
                }
            }

            let payload = data.subdata(in: payloadStart..<payloadEnd)
            sections.append(RMFHSection(
                sessionID: sessionID,
                sectionCount: sectionCount,
                flags: flags,
                payload: payload
            ))

            pos = payloadEnd
        }

        return sections
    }

    /// Parse the RMFH header only (first 16 bytes).
    static func parseHeader(from data: Data) -> RMFHHeader? {
        guard isRMFH(data), data.count >= 16 else { return nil }

        let sessionID = data.withUnsafeBytes {
            $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self)
        }
        let sectionCount = data.withUnsafeBytes {
            $0.loadUnaligned(fromByteOffset: 8, as: UInt16.self)
        }
        let flags = data.withUnsafeBytes {
            $0.loadUnaligned(fromByteOffset: 10, as: UInt16.self)
        }

        return RMFHHeader(
            sessionID: sessionID,
            sectionCount: sectionCount,
            flags: flags
        )
    }

    /// Extract readable UTF-8 strings from binary data.
    /// Useful for finding embedded text in otherwise-binary payloads.
    static func extractStrings(from data: Data, minLength: Int = 3) -> [String] {
        var results: [String] = []
        var currentBytes: [UInt8] = []

        for byte in data {
            if (byte >= 0x20 && byte <= 0x7E) || byte >= 0xC0 {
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

        if currentBytes.count >= minLength {
            if let str = String(bytes: currentBytes, encoding: .utf8) {
                results.append(str)
            }
        }

        return results
    }
}
