import Foundation
import SwiftData

enum FileCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case preference = "Preference"
    case launchAgent = "Launch Agent"
    case launchDaemon = "Launch Daemon"
    case cache = "Cache"
    case log = "Log"
    case database = "Database"
    case temporary = "Temporary"
    case configuration = "Configuration"
    case shell = "Shell"
    case applicationSupport = "Application Support"
    case executable = "Executable"
    case application = "Application"
    case unknown = "Unknown"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .preference: "slider.horizontal.3"
        case .launchAgent, .launchDaemon: "bolt.badge.clock"
        case .cache: "shippingbox"
        case .log: "text.alignleft"
        case .database: "cylinder"
        case .shell: "terminal"
        case .application: "app"
        case .executable: "gearshape.2"
        default: "doc"
        }
    }
}

struct FileRecord: Codable, Hashable, Identifiable, Sendable {
    var id: String { path }
    let path: String
    let hash: String?
    let size: Int64
    let createdAt: Date?
    let modifiedAt: Date?
    let category: FileCategory
}

struct Snapshot: Codable, Sendable {
    let createdAt: Date
    let files: [FileRecord]
    let inaccessiblePaths: [String]
    let duration: TimeInterval

    var metadataOnly: Snapshot {
        Snapshot(
            createdAt: createdAt,
            files: [],
            inaccessiblePaths: inaccessiblePaths,
            duration: duration
        )
    }
}

enum ChangeKind: String, Codable, CaseIterable, Sendable {
    case created = "Created"
    case modified = "Modified"
    case deleted = "Deleted"
    case moved = "Moved"
}

struct FileChange: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let kind: ChangeKind
    let file: FileRecord
    let previousPath: String?
    let confidence: Double

    init(kind: ChangeKind, file: FileRecord, previousPath: String? = nil, confidence: Double = 1) {
        id = UUID()
        self.kind = kind
        self.file = file
        self.previousPath = previousPath
        self.confidence = confidence
    }
}

struct SessionPayload: Codable, Sendable {
    var name: String
    var notes: String
    let startedAt: Date
    var finishedAt: Date?
    var before: Snapshot
    var after: Snapshot?
    var changes: [FileChange]
}

@Model
final class StoredSession {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var startedAt: Date
    var finishedAt: Date?
    var payloadData: Data

    init(id: UUID = UUID(), payload: SessionPayload) throws {
        self.id = id
        name = payload.name
        notes = payload.notes
        startedAt = payload.startedAt
        finishedAt = payload.finishedAt
        payloadData = try JSONEncoder.appWitness.encode(payload)
    }

    var payload: SessionPayload? {
        try? JSONDecoder.appWitness.decode(SessionPayload.self, from: payloadData)
    }

    func update(with payload: SessionPayload) throws {
        name = payload.name
        notes = payload.notes
        finishedAt = payload.finishedAt
        payloadData = try JSONEncoder.appWitness.encode(payload)
    }
}

extension JSONEncoder {
    static var appWitness: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var appWitness: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
