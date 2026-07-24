import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    private struct ActiveSession {
        let baselineID: UUID
        let name: String
        let hasUserProvidedName: Bool
        let notes: String
        let startedAt: Date
    }

    enum Phase: Equatable {
        case idle
        case scanningBefore
        case active
        case scanningAfter
        case failed(String)
    }

    var phase: Phase = .idle
    var activeName = ""
    var activeNotes = ""
    var scannedFiles = 0
    var selection: StoredSession?
    var searchText = ""
    var categoryFilter: FileCategory?
    private var activeSession: ActiveSession?
    private let engine = SnapshotEngine()
    private let snapshotStore = SnapshotStore()
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    init() {
        Task { await snapshotStore.removeStaleFiles() }
    }

    var isScanning: Bool { phase == .scanningBefore || phase == .scanningAfter }
    var statusTitle: String {
        switch phase {
        case .idle: "Ready"
        case .scanningBefore: "Creating Baseline"
        case .active: "Watching"
        case .scanningAfter: "Comparing Changes"
        case .failed: "Needs Attention"
        }
    }
    var statusSymbol: String {
        switch phase {
        case .idle: "eye"
        case .scanningBefore, .scanningAfter: "arrow.trianglehead.2.clockwise.rotate.90"
        case .active: "eye.fill"
        case .failed: "exclamationmark.triangle"
        }
    }

    func start(using context: ModelContext) {
        guard phase == .idle || isFailure else { return }
        let enteredName = activeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let startedAt = Date()
        let name = enteredName.isEmpty
            ? "Installation — \(startedAt.formatted(date: .abbreviated, time: .shortened))"
            : enteredName
        let baselineID = UUID()
        phase = .scanningBefore
        scannedFiles = 0
        scanTask = Task {
            do {
                let snapshot = try await engine.capture { [weak self] count in
                    await MainActor.run { self?.scannedFiles = count }
                }
                try Task.checkCancellation()
                try await snapshotStore.save(snapshot, id: baselineID)
                try Task.checkCancellation()
                activeSession = ActiveSession(
                    baselineID: baselineID,
                    name: name,
                    hasUserProvidedName: !enteredName.isEmpty,
                    notes: activeNotes,
                    startedAt: startedAt
                )
                phase = .active
            } catch is CancellationError {
                await snapshotStore.remove(id: baselineID)
                phase = .idle
            } catch {
                phase = .failed(error.localizedDescription)
            }
            scanTask = nil
        }
    }

    func finish(using context: ModelContext) {
        guard let activeSession else { return }
        phase = .scanningAfter
        scannedFiles = 0
        scanTask = Task {
            do {
                let snapshot = try await engine.capture { [weak self] count in
                    await MainActor.run { self?.scannedFiles = count }
                }
                try Task.checkCancellation()
                let baseline = try await snapshotStore.load(id: activeSession.baselineID)
                let changes = DiffEngine.compare(before: baseline, after: snapshot)
                let reportName = activeSession.hasUserProvidedName
                    ? activeSession.name
                    : ApplicationNameDetector.inferredName(from: changes) ?? activeSession.name
                let payload = SessionPayload(
                    name: reportName,
                    notes: activeSession.notes,
                    startedAt: activeSession.startedAt,
                    finishedAt: Date(),
                    before: baseline.metadataOnly,
                    after: snapshot.metadataOnly,
                    changes: changes
                )
                let stored = try StoredSession(payload: payload)
                context.insert(stored)
                try context.save()
                await snapshotStore.remove(id: activeSession.baselineID)
                selection = stored
                self.activeSession = nil
                activeName = ""
                activeNotes = ""
                phase = .idle
            } catch is CancellationError {
                await snapshotStore.remove(id: activeSession.baselineID)
                self.activeSession = nil
                phase = .idle
            } catch {
                phase = .failed(error.localizedDescription)
            }
            scanTask = nil
        }
    }

    func cancel() {
        scanTask?.cancel()
        scanTask = nil
        if let baselineID = activeSession?.baselineID {
            Task { await snapshotStore.remove(id: baselineID) }
        }
        activeSession = nil
        phase = .idle
        scannedFiles = 0
    }

    private var isFailure: Bool {
        if case .failed = phase { return true }
        return false
    }
}
