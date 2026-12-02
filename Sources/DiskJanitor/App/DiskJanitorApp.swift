import SwiftUI

@main
struct DiskJanitorApp: App {
    @State private var toasts: ToastCenter
    @State private var store: ScanStore
    @State private var selection = SelectionStore()

    init() {
        let toasts = ToastCenter()
        _toasts = State(initialValue: toasts)
        _store = State(initialValue: ScanStore(toasts: toasts))
    }

    var body: some Scene {
        WindowGroup("Disk Janitor") {
            RootView()
                .environment(store)
                .environment(selection)
                .environment(toasts)
                .frame(minWidth: 1040, minHeight: 620)
        }
        .defaultSize(width: 1180, height: 780)
        .commands {
            // one window: every scan and selection lives in a single shared store
            CommandGroup(replacing: .newItem) {
                Button("Esvaziar Lixeira…") { store.emptyTrashOpen = true }
                    .keyboardShortcut(.delete, modifiers: [.command, .shift])
                    .disabled(store.emptyingTrash)
            }
        }
    }
}
