import SwiftUI
import SwiftData
import AppKit

struct StatusMenuView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openWindow) private var openWindow
    @Bindable var model: AppViewModel

    var body: some View {
        Label(model.statusTitle, systemImage: model.statusSymbol)

        if model.isScanning {
            Text("\(model.scannedFiles.formatted()) files inspected")
            Button("Cancel Session", role: .destructive) {
                model.cancel()
            }
        } else {
            switch model.phase {
            case .active:
                Button("Finish Session") {
                    model.finish(using: context)
                }
                Button("Cancel Session", role: .destructive) {
                    model.cancel()
                }
            case .idle, .failed:
                Button("Start Session") {
                    model.start(using: context)
                }
            case .scanningBefore, .scanningAfter:
                EmptyView()
            }
        }

        Divider()

        Button("Open App Witness") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }

        SettingsLink {
            Text("Settings…")
        }

        Divider()

        Button("Quit App Witness") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
