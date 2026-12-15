import SwiftUI
import UsageCore

/// Dragging rows of one list into a new order. The dragged row itself follows the pointer and the
/// others slide out of its way; the order is saved when the row is let go.
@Observable @MainActor final class RowDrag {
    static let space = "reorder"

    /// The row being dragged, and how far it has moved.
    private(set) var id: String?
    private var translation: CGFloat = 0
    /// The rows in their order when the drag began, and where each one sits.
    private var ids: [String] = []
    @ObservationIgnored private var frames: [String: CGRect] = [:]
    /// The press that ended a drag also ends over a row's button: it must not count as a click.
    @ObservationIgnored private(set) var suppressesClick = false
    /// SwiftUI can lose the end of a gesture, which would leave the row lifted. Releasing the mouse
    /// button always ends the drag.
    @ObservationIgnored private var release: Any?
    @ObservationIgnored private weak var store: UsageStore?

    var active: Bool { id != nil }

    /// Each row's place in the list, without the drag's offset.
    func measure(_ row: String, _ frame: CGRect) {
        frames[row] = frame
    }

    func changed(_ row: String, in rows: [String], by dy: CGFloat, store: UsageStore) {
        if id == nil {
            guard frames[row] != nil else { return }
            ids = rows.filter { frames[$0] != nil }
            id = row
            suppressesClick = true
            self.store = store
            release = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
                Task { @MainActor in self?.released() }
                return event
            }
        }
        guard row == id, let frame = frames[row], let top = frames[ids.first!]?.minY,
              let bottom = frames[ids.last!]?.maxY else { return }
        translation = min(max(dy, top - frame.minY), bottom - frame.maxY)
    }

    private func released() {
        if id != nil, let store { ended(store: store) }
    }

    func ended(store: UsageStore) {
        guard let id, let from = ids.firstIndex(of: id) else { return reset() }
        let to = target
        if to == from {
            withAnimation(.smooth(duration: 0.2)) { reset() }
        } else {
            // The rows are already drawn where the new order puts them: save it without moving anything.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                store.move(id, to: ids[to])
                reset()
            }
        }
    }

    func offset(_ row: String) -> CGFloat {
        guard let id, let from = ids.firstIndex(of: id), let frame = frames[id] else { return 0 }
        if row == id { return translation }
        guard let index = ids.firstIndex(of: row) else { return 0 }
        let to = target
        if index > from && index <= to { return -(frame.height + gap) }
        if index < from && index >= to { return frame.height + gap }
        return 0
    }

    /// Where the dragged row would land. Going down it passes a row once its bottom edge is past that
    /// row's middle, going up once its top edge is: rows of any height can trade places.
    private var target: Int {
        guard let id, let from = ids.firstIndex(of: id), let frame = frames[id] else { return 0 }
        let top = frame.minY + translation, bottom = frame.maxY + translation
        let below = ids[(from + 1)...].filter { (frames[$0]?.midY ?? .infinity) < bottom }.count
        let above = ids[..<from].filter { (frames[$0]?.midY ?? -.infinity) > top }.count
        return from + below - above
    }

    /// The space between two rows, such as a divider.
    private var gap: CGFloat {
        guard ids.count > 1, let first = frames[ids[0]], let second = frames[ids[1]] else { return 0 }
        return max(0, second.minY - first.maxY)
    }

    private func reset() {
        if let release { NSEvent.removeMonitor(release) }
        release = nil
        id = nil
        translation = 0
        ids = []
        DispatchQueue.main.async { self.suppressesClick = false }
    }
}

/// A button that draws only its label. Unlike `.plain`, it leaves a drag on it to the row's gesture.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension View {
    /// Makes a provider's row draggable within `rows`, the IDs of the list it is in. `inset` widens
    /// the lifted row's background to the edges of the card around it.
    func reorderable(_ provider: Provider, in rows: [String], drag: RowDrag, store: UsageStore,
                     radius: CGFloat, inset: CGFloat = 0) -> some View {
        modifier(Reorderable(provider: provider, rows: rows, drag: drag, store: store, radius: radius, inset: inset))
    }
}

private struct Reorderable: ViewModifier {
    let provider: Provider
    let rows: [String]
    let drag: RowDrag
    let store: UsageStore
    let radius: CGFloat
    let inset: CGFloat

    func body(content: Content) -> some View {
        let lifted = drag.id == provider.id
        content
            .background {
                RoundedRectangle(cornerRadius: radius)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                    .padding(.horizontal, -inset)
                    .opacity(lifted ? 1 : 0)
            }
            .offset(y: drag.offset(provider.id))
            // Measured outside the offset: where the row sits in the list, not where it is drawn.
            // A row whose drawn place matches its new place after a drop is still measured again.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(RowDrag.space)) } action: {
                drag.measure(provider.id, $0)
            }
            .animation(lifted ? nil : .smooth(duration: 0.2), value: drag.offset(provider.id))
            .zIndex(lifted ? 1 : 0)
            .simultaneousGesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .named(RowDrag.space))
                    .onChanged { drag.changed(provider.id, in: rows, by: $0.translation.height, store: store) }
                    .onEnded { _ in drag.ended(store: store) }
            )
            .accessibilityAction(named: "Move up") { store.move(provider, by: -1) }
            .accessibilityAction(named: "Move down") { store.move(provider, by: 1) }
    }
}
