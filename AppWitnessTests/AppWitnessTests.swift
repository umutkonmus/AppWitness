import XCTest
@testable import App_Witness

final class AppWitnessTests: XCTestCase {
    func testCategorizer() {
        XCTAssertEqual(Categorizer.category(for: "/Users/me/Library/LaunchAgents/com.test.plist"), .launchAgent)
        XCTAssertEqual(Categorizer.category(for: "/Users/me/.zshrc"), .shell)
        XCTAssertEqual(Categorizer.category(for: "/Users/me/Library/Logs/app.log"), .log)
    }

    func testDiffDetectsCreatedModifiedDeletedAndMove() {
        let date = Date()
        func file(_ path: String, _ hash: String) -> FileRecord {
            .init(path: path, hash: hash, size: 10, createdAt: date, modifiedAt: date, category: .unknown)
        }
        let before = Snapshot(createdAt: date, files: [
            file("/same", "old"), file("/deleted", "d"), file("/old-name", "move")
        ], inaccessiblePaths: [], duration: 0)
        let after = Snapshot(createdAt: date, files: [
            file("/same", "new"), file("/created", "c"), file("/new-name", "move")
        ], inaccessiblePaths: [], duration: 0)
        let result = DiffEngine.compare(before: before, after: after)
        XCTAssertEqual(result.filter { $0.kind == .created }.count, 1)
        XCTAssertEqual(result.filter { $0.kind == .modified }.count, 1)
        XCTAssertEqual(result.filter { $0.kind == .deleted }.count, 1)
        XCTAssertEqual(result.filter { $0.kind == .moved }.count, 1)
    }

    func testPersistedSnapshotMetadataDropsFileInventory() {
        let snapshot = Snapshot(
            createdAt: Date(),
            files: [.init(
                path: "/test",
                hash: "hash",
                size: 12,
                createdAt: nil,
                modifiedAt: nil,
                category: .configuration
            )],
            inaccessiblePaths: ["/private"],
            duration: 1
        )

        XCTAssertTrue(snapshot.metadataOnly.files.isEmpty)
        XCTAssertEqual(snapshot.metadataOnly.inaccessiblePaths, ["/private"])
    }

    func testTemporarySnapshotStoreRemovesBaseline() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "AppWitnessTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        let store = SnapshotStore(directory: directory)
        let id = UUID()
        let snapshot = Snapshot(createdAt: Date(), files: [], inaccessiblePaths: [], duration: 0)

        try await store.save(snapshot, id: id)
        let loaded = try await store.load(id: id)
        XCTAssertEqual(loaded.files.count, 0)
        await store.remove(id: id)

        do {
            _ = try await store.load(id: id)
            XCTFail("Removed baseline should not be loadable")
        } catch SnapshotStore.StoreError.missingBaseline {
            // Expected.
        }
    }

    func testApplicationNameIsInferredFromCreatedApp() {
        let app = FileRecord(
            path: "/Applications/Docker Desktop.app",
            hash: nil,
            size: 0,
            createdAt: nil,
            modifiedAt: nil,
            category: .application
        )
        let changes = [FileChange(kind: .created, file: app)]

        XCTAssertEqual(ApplicationNameDetector.inferredName(from: changes), "Docker Desktop")
    }
}
