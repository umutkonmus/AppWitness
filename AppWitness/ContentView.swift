import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \StoredSession.startedAt, order: .reverse) private var sessions: [StoredSession]
    @Bindable var model: AppViewModel
    @State private var section: SidebarSection? = .home

    enum SidebarSection: String, CaseIterable, Identifiable {
        case home = "Sessions"
        case search = "Search"
        var id: String { rawValue }
        var symbol: String { self == .home ? "clock.arrow.circlepath" : "magnifyingglass" }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                ForEach(SidebarSection.allCases) { item in
                    Label(item.rawValue, systemImage: item.symbol).tag(item)
                }
                Section("Recent") {
                    ForEach(sessions.prefix(10)) { session in
                        Button {
                            model.selection = session
                            section = nil
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.name).lineLimit(1)
                                Text(session.startedAt, style: .date)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 240)
        } detail: {
            Group {
                if let selected = model.selection, section == nil {
                    ReportView(session: selected) { model.selection = nil; section = .home }
                } else if section == .search {
                    SearchView(sessions: sessions) { session in model.selection = session; section = nil }
                } else {
                    HomeView(model: model, sessions: sessions)
                }
            }
        }
        .toolbar {
            ToolbarItem {
                if model.phase == .active {
                    Button("Finish Session", systemImage: "stop.circle.fill") { model.finish(using: context) }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Bindable var model: AppViewModel
    let sessions: [StoredSession]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("App Witness").font(.system(size: 34, weight: .bold))
                        Text("See exactly what an app changes on your Mac.")
                            .font(.title3).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "eye.circle.fill")
                        .font(.system(size: 54)).foregroundStyle(.tint)
                }

                sessionCard

                if !sessions.isEmpty {
                    Text("Recent Sessions").font(.title2.bold())
                    LazyVGrid(columns: [.init(.adaptive(minimum: 260))], spacing: 14) {
                        ForEach(sessions.prefix(6)) { session in
                            SessionCard(session: session) { model.selection = session }
                        }
                    }
                }
            }
            .padding(36)
            .frame(maxWidth: 1100)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder private var sessionCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                switch model.phase {
                case .idle, .failed:
                    TextField("Session name (optional)", text: $model.activeName)
                        .textFieldStyle(.roundedBorder).font(.title3)
                    TextField("Optional notes", text: $model.activeNotes, axis: .vertical)
                        .lineLimit(2...4)
                    HStack {
                        Button("Start Installation Session", systemImage: "record.circle") {
                            model.start(using: context)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        Spacer()
                        Text("Your data never leaves this Mac.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if case let .failed(message) = model.phase {
                        Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    }
                case .scanningBefore, .scanningAfter:
                    ProgressView().controlSize(.large)
                    Text(model.phase == .scanningBefore ? "Creating the baseline…" : "Comparing changes…")
                        .font(.title2.bold())
                    Text("\(model.scannedFiles.formatted()) files inspected")
                        .foregroundStyle(.secondary)
                    Button("Cancel", role: .cancel) { model.cancel() }
                case .active:
                    Label("Witnessing \(model.activeName)", systemImage: "eye.fill")
                        .font(.title2.bold()).foregroundStyle(.green)
                    Text("Install and launch the app normally. Return here when you’re done.")
                        .foregroundStyle(.secondary)
                    HStack {
                        Button("Finish Session", systemImage: "stop.circle.fill") { model.finish(using: context) }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                        Button("Cancel", role: .cancel) { model.cancel() }
                    }
                }
            }
            .padding(12)
        }
    }
}

struct SessionCard: View {
    let session: StoredSession
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "app.dashed").font(.title2).foregroundStyle(.tint)
                    Spacer()
                    Text(session.startedAt, style: .date).font(.caption).foregroundStyle(.secondary)
                }
                Text(session.name).font(.headline).lineLimit(1)
                if let payload = session.payload {
                    Text("\(payload.changes.count) changes")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}
