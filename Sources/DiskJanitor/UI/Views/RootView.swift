import QuickLook
import SwiftUI

struct RootView: View {
    @Environment(ScanStore.self) private var store

    var body: some View {
        @Bindable var store = store

        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 280, ideal: 310, max: 400)
        } detail: {
            detail
        }
        .overlay {
            HistoryDrawer()
        }
        .overlay {
            if let progress = store.cleanupProgress {
                ProgressOverlay(progress: progress)
            }
        }
        .overlay(alignment: .bottom) {
            ToastOverlay()
        }
        .sheet(isPresented: $store.emptyTrashOpen) {
            EmptyTrashSheet()
        }
        .quickLookPreview($store.quickLookURL)
        .task { await store.bootstrap() }
    }

    @ViewBuilder
    private var detail: some View {
        if case .category(let id) = store.selection, let category = store.categories.first(where: { $0.id == id }) {
            CategoryView(category: category).id(category.id)
        } else {
            OverviewView()
        }
    }
}
