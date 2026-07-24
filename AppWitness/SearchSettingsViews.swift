import SwiftUI

struct SearchView: View {
    let sessions: [StoredSession]
    let select: (StoredSession) -> Void
    @State private var query = ""
    @State private var category: FileCategory?

    private var results: [(StoredSession, Int)] {
        guard !query.isEmpty || category != nil else { return sessions.map { ($0, $0.payload?.changes.count ?? 0) } }
        return sessions.compactMap { session in
            guard let payload = session.payload else { return nil }
            let matches = payload.changes.filter {
                (category == nil || $0.file.category == category) &&
                (query.isEmpty || session.name.localizedCaseInsensitiveContains(query) ||
                 $0.file.path.localizedCaseInsensitiveContains(query) ||
                 $0.file.category.rawValue.localizedCaseInsensitiveContains(query))
            }
            return matches.isEmpty ? nil : (session, matches.count)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Search Reports").font(.largeTitle.bold())
            HStack {
                TextField("Application, path, category, or file name", text: $query)
                    .textFieldStyle(.roundedBorder)
                Picker("Category", selection: $category) {
                    Text("All categories").tag(FileCategory?.none)
                    ForEach(FileCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
                }.frame(width: 190)
            }
            List {
                ForEach(results, id: \.0.id) { session, count in
                    Button { select(session) } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(session.name).font(.headline)
                                Text(session.startedAt, style: .date).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(count) matches").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                        }.padding(.vertical, 5)
                    }.buttonStyle(.plain)
                }
            }
        }.padding(30)
    }
}

struct SettingsView: View {
    @AppStorage("ignoreNodeModules") private var ignoreNodeModules = true
    @AppStorage("ignoreDerivedData") private var ignoreDerivedData = true
    @AppStorage("hashLargeFiles") private var hashLargeFiles = false
    @AppStorage("appearance") private var appearance = "System"

    var body: some View {
        Form {
            Section("Scanning") {
                Toggle("Ignore node_modules", isOn: $ignoreNodeModules)
                Toggle("Ignore DerivedData", isOn: $ignoreDerivedData)
                Toggle("Hash files larger than 64 MB", isOn: $hashLargeFiles)
            }
            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    ForEach(["System", "Light", "Dark"], id: \.self, content: Text.init)
                }
            }
            Section("Privacy") {
                Label("No telemetry, analytics, or network access.", systemImage: "lock.shield")
                Text("Some protected folders require Full Disk Access in System Settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped).padding()
    }
}

