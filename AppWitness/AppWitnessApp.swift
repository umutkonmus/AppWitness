import SwiftUI
import SwiftData

@main
struct AppWitnessApp: App {
    private let container: ModelContainer
    @State private var model = AppViewModel()

    init() {
        do {
            container = try ModelContainer(for: StoredSession.self)
        } catch {
            fatalError("Could not initialize local storage: \(error.localizedDescription)")
        }
    }

    var body: some Scene {
        WindowGroup("App Witness", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 980, minHeight: 680)
        }
        .modelContainer(container)

        MenuBarExtra {
            StatusMenuView(model: model)
        } label: {
            Label("App Witness — \(model.statusTitle)", systemImage: model.statusSymbol)
        }
        .modelContainer(container)
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .frame(width: 520, height: 420)
        }
        .modelContainer(container)
    }
}
