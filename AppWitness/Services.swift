import Foundation
import CryptoKit
import UniformTypeIdentifiers
import AppKit

struct ScanConfiguration: Sendable {
    var roots: [URL]
    var ignoredNames: Set<String>
    var hashSizeLimit: Int64

    static var standard: Self {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            home.appending(path: "Applications"),
            URL(filePath: "/Applications"),
            URL(filePath: "/Library/LaunchAgents"),
            URL(filePath: "/Library/LaunchDaemons"),
            home.appending(path: "Library/Application Support"),
            home.appending(path: "Library/Preferences"),
            home.appending(path: "Library/LaunchAgents"),
            home.appending(path: "Library/Logs"),
            home.appending(path: "Library/Saved Application State")
        ] + [".zprofile", ".zshrc", ".profile", ".bashrc", ".bash_profile"].map {
            home.appending(path: $0)
        }
        return .init(
            roots: candidates,
            ignoredNames: [".Trash", "DerivedData", "node_modules", ".git", "Caches"],
            hashSizeLimit: 64 * 1_024 * 1_024
        )
    }
}

actor SnapshotEngine {
    private let fileManager = FileManager.default

    func capture(
        configuration: ScanConfiguration = .standard,
        progress: @escaping @Sendable (Int) async -> Void = { _ in }
    ) async throws -> Snapshot {
        let start = Date()
        var records: [FileRecord] = []
        var inaccessible: [String] = []
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey, .isDirectoryKey, .fileSizeKey,
            .creationDateKey, .contentModificationDateKey, .isExecutableKey
        ]

        for root in configuration.roots {
            try Task.checkCancellation()
            guard fileManager.fileExists(atPath: root.path) else { continue }
            if let values = try? root.resourceValues(forKeys: keys), values.isRegularFile == true {
                if let record = record(for: root, values: values, limit: configuration.hashSizeLimit) {
                    records.append(record)
                    await progress(records.count)
                }
                continue
            }

            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { url, _ in
                    inaccessible.append(url.path)
                    return true
                }
            ) else {
                inaccessible.append(root.path)
                continue
            }

            while let url = enumerator.nextObject() as? URL {
                if configuration.ignoredNames.contains(url.lastPathComponent) {
                    enumerator.skipDescendants()
                    continue
                }
                guard let values = try? url.resourceValues(forKeys: keys) else { continue }
                if values.isDirectory == true, url.pathExtension.lowercased() == "app" {
                    records.append(FileRecord(
                        path: url.path,
                        hash: nil,
                        size: 0,
                        createdAt: values.creationDate,
                        modifiedAt: values.contentModificationDate,
                        category: .application
                    ))
                    await progress(records.count)
                    continue
                }
                guard values.isRegularFile == true,
                      let item = record(for: url, values: values, limit: configuration.hashSizeLimit)
                else { continue }
                records.append(item)
                if records.count.isMultiple(of: 100) {
                    try Task.checkCancellation()
                    await progress(records.count)
                    await Task.yield()
                }
            }
        }

        return Snapshot(
            createdAt: Date(),
            files: records.sorted { $0.path < $1.path },
            inaccessiblePaths: Array(Set(inaccessible)).sorted(),
            duration: Date().timeIntervalSince(start)
        )
    }

    private func record(for url: URL, values: URLResourceValues, limit: Int64) -> FileRecord? {
        let size = Int64(values.fileSize ?? 0)
        let digest: String?
        if size <= limit, let data = try? Data(contentsOf: url, options: [.mappedIfSafe]) {
            digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        } else {
            digest = nil
        }
        return FileRecord(
            path: url.path,
            hash: digest,
            size: size,
            createdAt: values.creationDate,
            modifiedAt: values.contentModificationDate,
            category: Categorizer.category(for: url.path, isExecutable: values.isExecutable == true)
        )
    }
}

actor SnapshotStore {
    enum StoreError: LocalizedError {
        case missingBaseline

        var errorDescription: String? {
            "The baseline snapshot is missing. Start a new session."
        }
    }

    private let fileManager = FileManager.default
    private let directory: URL

    init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "AppWitness/ActiveSnapshots", directoryHint: .isDirectory)
    }

    func save(_ snapshot: Snapshot, id: UUID) throws {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder.appWitness.encode(snapshot)
        try data.write(to: url(for: id), options: [.atomic, .completeFileProtection])
    }

    func load(id: UUID) throws -> Snapshot {
        let target = url(for: id)
        guard fileManager.fileExists(atPath: target.path) else {
            throw StoreError.missingBaseline
        }
        return try JSONDecoder.appWitness.decode(Snapshot.self, from: Data(contentsOf: target))
    }

    func remove(id: UUID) {
        try? fileManager.removeItem(at: url(for: id))
    }

    func removeStaleFiles(olderThan age: TimeInterval = 24 * 60 * 60) {
        guard let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return }
        let cutoff = Date().addingTimeInterval(-age)
        for file in files {
            let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            if modified == nil || modified! < cutoff {
                try? fileManager.removeItem(at: file)
            }
        }
    }

    private func url(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).snapshot.json")
    }
}

enum Categorizer {
    static func category(for path: String, isExecutable: Bool = false) -> FileCategory {
        let lower = path.lowercased()
        if lower.hasSuffix(".app") || lower.contains(".app/") { return .application }
        if lower.contains("/launchagents/") { return .launchAgent }
        if lower.contains("/launchdaemons/") { return .launchDaemon }
        if lower.contains("/preferences/") || lower.hasSuffix(".plist") { return .preference }
        if lower.contains("/caches/") { return .cache }
        if lower.contains("/logs/") || lower.hasSuffix(".log") { return .log }
        if lower.contains("application support") { return .applicationSupport }
        if [".zprofile", ".zshrc", ".profile", ".bashrc", ".bash_profile"].contains(where: lower.hasSuffix) { return .shell }
        if lower.hasSuffix(".db") || lower.hasSuffix(".sqlite") || lower.hasSuffix(".sqlite3") { return .database }
        if lower.hasSuffix(".conf") || lower.hasSuffix(".config") || lower.hasSuffix(".json") || lower.hasSuffix(".yaml") { return .configuration }
        if lower.contains("/tmp/") || lower.contains("/temporaryitems/") { return .temporary }
        if isExecutable { return .executable }
        return .unknown
    }
}

enum DiffEngine {
    static func compare(before: Snapshot, after: Snapshot) -> [FileChange] {
        let old = Dictionary(uniqueKeysWithValues: before.files.map { ($0.path, $0) })
        let new = Dictionary(uniqueKeysWithValues: after.files.map { ($0.path, $0) })
        let oldPaths = Set(old.keys)
        let newPaths = Set(new.keys)
        var created: [FileRecord] = newPaths.subtracting(oldPaths).compactMap { new[$0] }
        var deleted: [FileRecord] = oldPaths.subtracting(newPaths).compactMap { old[$0] }
        var changes: [FileChange] = []

        for path in oldPaths.intersection(newPaths) {
            guard let lhs = old[path], let rhs = new[path] else { continue }
            if lhs.hash != rhs.hash || lhs.size != rhs.size {
                changes.append(.init(kind: .modified, file: rhs, confidence: confidence(for: rhs)))
            }
        }

        var movedCreated = Set<String>()
        var movedDeleted = Set<String>()
        for target in created {
            guard let hash = target.hash else { continue }
            let targetSize = target.size
            guard let source = deleted.first(where: { candidate in
                candidate.hash == hash && candidate.size == targetSize
            }) else { continue }
            changes.append(.init(kind: .moved, file: target, previousPath: source.path, confidence: 0.95))
            movedCreated.insert(target.path)
            movedDeleted.insert(source.path)
        }
        created.removeAll { movedCreated.contains($0.path) }
        deleted.removeAll { movedDeleted.contains($0.path) }
        changes += created.map { FileChange(kind: .created, file: $0, confidence: confidence(for: $0)) }
        changes += deleted.map { FileChange(kind: .deleted, file: $0, confidence: confidence(for: $0)) }
        return changes.sorted { $0.file.path < $1.file.path }
    }

    private static func confidence(for file: FileRecord) -> Double {
        switch file.category {
        case .cache, .log, .temporary: 0.55
        case .unknown: 0.72
        default: 0.9
        }
    }
}

enum ApplicationNameDetector {
    static func inferredName(from changes: [FileChange]) -> String? {
        changes
            .filter { $0.kind == .created && $0.file.category == .application }
            .map(\.file.path)
            .sorted { $0.count < $1.count }
            .first
            .map { URL(filePath: $0).deletingPathExtension().lastPathComponent }
    }
}

enum ExportService {
    static func json(for session: SessionPayload) throws -> Data {
        try JSONEncoder.appWitness.encode(session)
    }

    static func markdown(for session: SessionPayload) -> String {
        let changes = session.changes
        let duration = Int((session.finishedAt ?? Date()).timeIntervalSince(session.startedAt))
        let durationText = "\(duration / 60)m \(duration % 60)s"
        var result = """
        # \(session.name)

        - Duration: \(durationText)
        - Created: \(changes.filter { $0.kind == .created }.count)
        - Modified: \(changes.filter { $0.kind == .modified }.count)
        - Deleted: \(changes.filter { $0.kind == .deleted }.count)
        - Moved: \(changes.filter { $0.kind == .moved }.count)

        """
        for kind in ChangeKind.allCases {
            let rows = changes.filter { $0.kind == kind }
            guard !rows.isEmpty else { continue }
            result += "\n## \(kind.rawValue)\n\n"
            result += rows.map { "- `\($0.file.path)` — \($0.file.category.rawValue), \(ByteCountFormatter.string(fromByteCount: $0.file.size, countStyle: .file))" }.joined(separator: "\n")
            result += "\n"
        }
        return result
    }
}
