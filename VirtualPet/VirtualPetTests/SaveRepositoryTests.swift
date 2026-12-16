import XCTest
@testable import VirtualPet

final class SaveRepositoryTests: XCTestCase {
    private var directory: URL!
    private var fileURL: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("VirtualPetTests-\(UUID().uuidString)", isDirectory: true)
        fileURL = directory.appendingPathComponent("save.json")
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    func testLoadMissingFileReturnsEmpty() {
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        XCTAssertEqual(repo.load(), .empty)
    }

    func testSaveCreatesDirectoryAndRoundTrips() throws {
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        var state = GameState(createdAt: Date(timeIntervalSince1970: 100), petName: "团团")
        state.stats.energy = 55
        state.inventory["seaweed"] = 2
        state.ownedDecorations = ["shell_wind_chime"]
        try repo.save(state)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertEqual(repo.load(), .loaded(state))
    }

    func testCorruptedFileIsBackedUpNotSilentlyDeleted() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let corrupt = Data("{ not valid json".utf8)
        try corrupt.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        let result = repo.load()
        guard case .corrupted(let backupURL) = result else {
            return XCTFail("expected corrupted result, got \(result)")
        }
        let backup = try XCTUnwrap(backupURL)
        XCTAssertEqual(try Data(contentsOf: backup), corrupt)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testMalformedSchemaVersionIsTreatedAsCorrupted() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let corrupt = Data("{\"schemaVersion\":\"2\"}".utf8)
        try corrupt.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        let result = repo.load()
        guard case .corrupted(let backupURL) = result else {
            return XCTFail("expected corrupted result, got \(result)")
        }
        let backup = try XCTUnwrap(backupURL)
        XCTAssertEqual(try Data(contentsOf: backup), corrupt)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testUnsupportedVersionTakesPrecedenceOverInvalidBody() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let raw = Data("{\"schemaVersion\":2,\"createdAt\":\"bad\"}".utf8)
        try raw.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        XCTAssertEqual(repo.load(), .unsupportedVersion(2))
        XCTAssertEqual(try Data(contentsOf: fileURL), raw)
    }

    func testSavedJSONContainsSchemaVersion() throws {
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        try repo.save(GameState(createdAt: Date(timeIntervalSince1970: 100), petName: "团团"))
        let data = try Data(contentsOf: fileURL)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        XCTAssertEqual(json["schemaVersion"] as? Int, 1)
    }

    func testUnsupportedVersionIsReadOnlyNotOverwritten() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let raw = Data("{\"schemaVersion\":2}".utf8)
        try raw.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        XCTAssertEqual(repo.load(), .unsupportedVersion(2))
        XCTAssertEqual(try Data(contentsOf: fileURL), raw)
    }

    func testMissingFieldsAreFilledWithDefaults() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let raw = Data("{\"schemaVersion\":1,\"createdAt\":0,\"petName\":\"阿龟\"}".utf8)
        try raw.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        guard case .loaded(let state) = repo.load() else {
            return XCTFail("expected loaded result")
        }
        XCTAssertEqual(state.petName, "阿龟")
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertTrue(state.ownedDecorations.isEmpty)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.lastUpdatedAt, state.createdAt)
    }
}
