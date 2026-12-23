import Foundation

/// One small JSON file. A failure here never stops the app.
public struct Storage: Sendable {
    public let file: URL
    public init(folder: URL) { file = folder.appendingPathComponent("estado.json") }

    public static var standard: Storage {
        Storage(folder: URL.applicationSupportDirectory.appendingPathComponent("Freno", isDirectory: true))
    }

    /// Defaults on first run. An unreadable file is set aside, not overwritten.
    public func load() -> Snapshot {
        guard let data = try? Data(contentsOf: file) else { return Snapshot() }
        if let state = try? JSONDecoder().decode(Snapshot.self, from: data) { return state.mended }
        let stamp = Int(Date().timeIntervalSince1970)
        try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appendingPathComponent("estado-danado-\(stamp).json"))
        return Snapshot()
    }

    @discardableResult
    public func save(_ state: Snapshot) -> Bool {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(state).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            return true
        } catch { return false }
    }
}
