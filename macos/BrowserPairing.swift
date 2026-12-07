import Foundation

enum BrowserPairing {
    static func code(in directory: URL) throws -> String {
        let files = FileManager.default
        try files.createDirectory(at: directory, withIntermediateDirectories: true,
                                  attributes: [.posixPermissions: 0o700])
        let location = directory.appendingPathComponent("code")
        if files.fileExists(atPath: location.path) {
            return try readCode(at: location)
        }

        var random = SystemRandomNumberGenerator()
        let code = (0..<24).map { _ in
            String(format: "%02x", UInt8.random(in: .min ... .max, using: &random))
        }.joined()
        let temporary = directory.appendingPathComponent(UUID().uuidString)
        guard files.createFile(atPath: temporary.path, contents: Data(code.utf8),
                               attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        defer { try? files.removeItem(at: temporary) }

        do {
            try files.linkItem(at: temporary, to: location)
            return code
        } catch CocoaError.fileWriteFileExists {
            return try readCode(at: location)
        }
    }

    private static func readCode(at location: URL) throws -> String {
        let code = try String(contentsOf: location, encoding: .utf8)
        guard code.range(of: #"\A[0-9a-f]{48}\z"#, options: .regularExpression) != nil else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return code
    }
}
