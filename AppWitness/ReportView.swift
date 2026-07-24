import SwiftUI
import UniformTypeIdentifiers

struct ReportView: View {
    let session: StoredSession
    let close: () -> Void
    @State private var kind: ChangeKind?
    @State private var category: FileCategory?
    @State private var query = ""
    @State private var exportDocument: ExportDocument?
    @State private var exportType: UTType = .plainText

    private var payload: SessionPayload? { session.payload }
    private var filtered: [FileChange] {
        guard let payload else { return [] }
        return payload.changes.filter {
            (kind == nil || $0.kind == kind) &&
            (category == nil || $0.file.category == category) &&
            (query.isEmpty || $0.file.path.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let payload {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        metrics(payload)
                        filters
                        changeList
                    }.padding(30)
                }
            } else {
                ContentUnavailableView("Report unavailable", systemImage: "exclamationmark.triangle")
            }
        }
        .fileExporter(
            isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
            document: exportDocument,
            contentType: exportType,
            defaultFilename: "\(session.name)-app-witness"
        ) { _ in exportDocument = nil }
    }

    private var header: some View {
        HStack {
            Button(action: close) { Image(systemName: "chevron.left") }
            VStack(alignment: .leading) {
                Text(session.name).font(.title.bold())
                Text(session.startedAt.formatted(date: .long, time: .shortened)).foregroundStyle(.secondary)
            }
            Spacer()
            Menu("Export", systemImage: "square.and.arrow.up") {
                Button("Markdown") { export(.plainText) }
                Button("JSON") { export(.json) }
            }
        }.padding(24)
    }

    private func metrics(_ payload: SessionPayload) -> some View {
        let changes = payload.changes
        return LazyVGrid(columns: [.init(.adaptive(minimum: 150))], spacing: 12) {
            MetricCard(title: "Created", value: changes.filter { $0.kind == .created }.count, color: .green, symbol: "plus")
            MetricCard(title: "Modified", value: changes.filter { $0.kind == .modified }.count, color: .orange, symbol: "pencil")
            MetricCard(title: "Deleted", value: changes.filter { $0.kind == .deleted }.count, color: .red, symbol: "minus")
            MetricCard(title: "Moved", value: changes.filter { $0.kind == .moved }.count, color: .blue, symbol: "arrow.right")
        }
    }

    private var filters: some View {
        HStack {
            TextField("Search paths", text: $query).textFieldStyle(.roundedBorder)
            Picker("Change", selection: $kind) {
                Text("All changes").tag(ChangeKind?.none)
                ForEach(ChangeKind.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
            }.frame(width: 150)
            Picker("Category", selection: $category) {
                Text("All categories").tag(FileCategory?.none)
                ForEach(FileCategory.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }.frame(width: 180)
        }
    }

    private var changeList: some View {
        LazyVStack(spacing: 8) {
            ForEach(filtered) { change in
                HStack(spacing: 12) {
                    Image(systemName: change.file.category.symbol)
                        .frame(width: 30).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(change.file.path).font(.system(.body, design: .monospaced)).lineLimit(2)
                        HStack {
                            Text(change.kind.rawValue)
                            Text(change.file.category.rawValue)
                            Text(ByteCountFormatter.string(fromByteCount: change.file.size, countStyle: .file))
                            Text("\(Int(change.confidence * 100))% confidence")
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
            }
            if filtered.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    private func export(_ type: UTType) {
        guard let payload else { return }
        exportType = type
        if type == .json {
            exportDocument = ExportDocument(data: (try? ExportService.json(for: payload)) ?? Data())
        } else {
            exportDocument = ExportDocument(data: Data(ExportService.markdown(for: payload).utf8))
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: Int
    let color: Color
    let symbol: String
    var body: some View {
        HStack {
            Image(systemName: symbol).foregroundStyle(color).font(.title2.bold())
            VStack(alignment: .leading) {
                Text(value.formatted()).font(.title2.bold())
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText, .json] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

