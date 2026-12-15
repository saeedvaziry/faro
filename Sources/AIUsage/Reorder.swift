import SwiftUI
import UsageCore

/// The provider being dragged, and the order before the drag, to go back to if it is dropped elsewhere.
struct ProviderDrag: Equatable {
    let id: String
    let order: [String]
}

extension View {
    /// Lets a provider's row be dragged onto another to change the order, in Settings and the overview.
    func reorderable(_ provider: Provider, store: UsageStore, dragging: Binding<ProviderDrag?>, radius: CGFloat = 0) -> some View {
        modifier(Reorderable(provider: provider, store: store, dragging: dragging, radius: radius))
    }
}

/// The rows move while the pointer passes over them, so the dragged row's own place shows where it
/// will land. The drag image is a plain card with the provider's icon and name.
private struct Reorderable: ViewModifier {
    let provider: Provider
    let store: UsageStore
    @Binding var dragging: ProviderDrag?
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(dragging?.id == provider.id ? Theme.fill : .clear, in: .rect(cornerRadius: radius))
            .onDrag {
                dragging = ProviderDrag(id: provider.id, order: store.preferences.order)
                return NSItemProvider(object: provider.id as NSString)
            } preview: {
                HStack(spacing: Theme.gap) {
                    ProviderTile(provider: provider, size: 20)
                    Text(provider.name).font(.system(size: 13)).lineLimit(1)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 8))
            }
            // A drop on a row ends the drag there. Anywhere else the drag ends here, and the
            // rows go back to where they were.
            .onDragSessionUpdated { session in
                guard case .ended = session.phase, let drag = dragging else { return }
                dragging = nil
                withAnimation(.smooth(duration: 0.2)) { store.preferences.order = drag.order }
            }
            .onDrop(of: [.text], delegate: Reorder(target: provider.id, store: store, dragging: $dragging))
            .accessibilityAction(named: "Move up") { store.move(provider, by: -1) }
            .accessibilityAction(named: "Move down") { store.move(provider, by: 1) }
    }
}

/// Moves a provider while it is dragged over another row.
private struct Reorder: DropDelegate {
    let target: String
    let store: UsageStore
    @Binding var dragging: ProviderDrag?

    func validateDrop(info: DropInfo) -> Bool { dragging != nil }
    func dropEntered(info: DropInfo) {
        guard let id = dragging?.id, id != target else { return }
        withAnimation(.smooth(duration: 0.2)) { store.move(id, to: target) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}
