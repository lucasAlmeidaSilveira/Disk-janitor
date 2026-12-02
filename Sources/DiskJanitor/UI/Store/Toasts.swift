import Observation
import SwiftUI

struct Toast: Identifiable, Equatable {
    enum Kind {
        case success, error, info
    }

    let id = UUID()
    let kind: Kind
    let title: String
    let description: String?
}

@MainActor
@Observable
final class ToastCenter {
    private(set) var toasts: [Toast] = []

    private let duration: Duration = .seconds(4)

    func success(_ title: String, description: String? = nil) {
        show(Toast(kind: .success, title: title, description: description))
    }

    func error(_ title: String, description: String? = nil) {
        show(Toast(kind: .error, title: title, description: description))
    }

    func dismiss(_ id: UUID) {
        toasts.removeAll { $0.id == id }
    }

    private func show(_ toast: Toast) {
        toasts.append(toast)
        Task {
            try? await Task.sleep(for: duration)
            dismiss(toast.id)
        }
    }
}
