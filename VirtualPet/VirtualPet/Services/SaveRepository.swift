import Foundation

nonisolated enum SaveLoadResult: Equatable {
    case empty
    case loaded(GameState)
    case corrupted(backupURL: URL?)
    case unsupportedVersion(Int)
}

nonisolated protocol SaveRepository {
    func load() -> SaveLoadResult
    func save(_ state: GameState) throws
    func clear() throws
}

nonisolated struct JSONFileSaveRepository: SaveRepository {
    static let currentVersion = 1
    let fileURL: URL
    private let fileManager: FileManager

    init(fileURL: URL = JSONFileSaveRepository.defaultFileURL(), fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base
            .appendingPathComponent("VirtualPet", isDirectory: true)
            .appendingPathComponent("save.json")
    }

    func load() -> SaveLoadResult {
        guard fileManager.fileExists(atPath: fileURL.path) else { return .empty }
        do {
            let data = try Data(contentsOf: fileURL)
            let probe = try JSONDecoder().decode(VersionProbe.self, from: data)
            if let version = probe.schemaVersion, version > Self.currentVersion {
                return .unsupportedVersion(version)
            }
            let state = try JSONDecoder().decode(GameState.self, from: data)
            return .loaded(state)
        } catch {
            let backupURL = makeBackupURL()
            do {
                try fileManager.moveItem(at: fileURL, to: backupURL)
                return .corrupted(backupURL: backupURL)
            } catch {
                return .corrupted(backupURL: nil)
            }
        }
    }

    func save(_ state: GameState) throws {
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(state)
        try data.write(to: fileURL, options: .atomic)
    }

    func clear() throws {
        guard fileManager.fileExists(atPath: fileURL.path) else { return }
        try fileManager.removeItem(at: fileURL)
    }

    private func makeBackupURL() -> URL {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        return fileURL.deletingLastPathComponent()
            .appendingPathComponent("save.corrupt-\(stamp).json")
    }
}

private nonisolated struct VersionProbe: Decodable {
    let schemaVersion: Int?
}
